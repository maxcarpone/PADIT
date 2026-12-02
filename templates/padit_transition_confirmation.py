# -*- coding: utf-8 -*-
"""Confirmation through WAPT's signed update_host inventory exchange."""

import hashlib
import base64
import json
import os
import re
import time
import uuid
from urlparse import urlsplit


class ConfirmationError(RuntimeError):
    pass


class ConfirmationExpired(ConfirmationError):
    pass


def _canonical(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=True)


def _transition_id(value):
    try:
        return str(uuid.UUID(value))
    except (ValueError, AttributeError, TypeError):
        raise ConfirmationError('Invalid transition identifier')


def prepare_inventory(inventory, expected_uuid, expected_version, transition_id):
    """Return the exact bytes to sign and the acknowledgement expected for this attempt."""
    if inventory.get('uuid') != expected_uuid:
        raise ConfirmationError('Local inventory UUID differs from the historical UUID')
    status = inventory.get('wapt_status')
    host = inventory.get('host_info')
    if (not isinstance(status, dict) or status.get('wapt-get-version') != expected_version or
            not re.match(r'\A1\.8\.3\.[0-9]+\Z', expected_version)):
        raise ConfirmationError('Local inventory version differs from the expected PADIT version')
    if not isinstance(host, dict) or not host.get('computer_fqdn'):
        raise ConfirmationError('Fresh host inventory is required')
    payload = dict(inventory)
    payload['transition_id'] = _transition_id(transition_id)
    status, host = dict(status), dict(host)
    nonce = uuid.uuid4().hex
    status['padit_transition_confirmation'] = nonce
    host['padit_transition_confirmation'] = nonce
    payload['wapt_status'] = status
    payload['host_info'] = host
    hashes = dict(payload.get('status_hashes', {}))
    expected_hashes = dict((key, hashlib.sha256(_canonical(payload[key])).hexdigest())
                           for key in ('wapt_status', 'host_info'))
    hashes.update(expected_hashes)
    payload['status_hashes'] = hashes
    return _canonical(payload), expected_hashes, nonce


def _valid_confirmation_utc(value):
    import datetime

    if not isinstance(value, basestring) or not re.match(
            r'\A[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(?:\.[0-9]{3})?Z\Z', value):
        return False
    try:
        datetime.datetime.strptime(value[:19], '%Y-%m-%dT%H:%M:%S')
    except ValueError:
        return False
    return True


def verify_acknowledgement(response, expected_uuid, expected_hashes, nonce, transition_id):
    """Accept only the response to the signed POST over authenticated target HTTPS."""
    if not isinstance(response, dict) or response.get('success') is not True:
        # Unknown hosts and existing hosts lacking a certificate are indistinguishable.
        raise ConfirmationError('Target rejected signed inventory or requires explicit enrollment')
    result = response.get('result')
    if not isinstance(result, dict) or result.get('uuid') != expected_uuid:
        raise ConfirmationError('Target acknowledged the wrong UUID')
    readback = result.get('transition_confirmation')
    if (not isinstance(readback, dict) or readback.get('nonce') != nonce or readback.get('uuid') != expected_uuid or
            readback.get('transition_id') != _transition_id(transition_id) or not readback.get('confirmed_at')):
        raise ConfirmationError('Missing server read-back for this confirmation attempt')
    confirmed = readback['confirmed_at']
    if not _valid_confirmation_utc(confirmed):
        raise ConfirmationError('Invalid server confirmation timestamp')
    hashes = readback.get('inventory_sha256')
    if (not isinstance(hashes, dict) or set(expected_hashes) != set(('wapt_status', 'host_info')) or
            any(hashes.get(key) != value for key, value in expected_hashes.items())):
        raise ConfirmationError('Target did not acknowledge this fresh inventory and version')
    return dict(uuid=expected_uuid, transition_id=_transition_id(transition_id), nonce=nonce,
                confirmed_at=confirmed, inventory_sha256=expected_hashes)


def _signed_post(target, ca_path, cert, key, endpoint, data, timeout):
    import requests

    try:
        server = urlsplit(target)
        valid_target = (server.scheme == 'https' and server.hostname and
                        not (server.username or server.password or server.query or server.fragment) and
                        not re.search(r'[\\@\s]', target))
    except ValueError:
        valid_target = False
    if not valid_target or not os.path.isfile(ca_path) or not 0 < timeout <= 30:
        raise ConfirmationError('Confirmation requires the approved HTTPS target, CA file and timeout')
    try:
        signature = key.sign_content(hashlib.sha256(data).hexdigest())
    except Exception:
        raise ConfirmationError('Cannot sign request using the existing host identity')
    # time.clock is a monotonic elapsed-time clock on the Windows Python runtime.
    clock = time.clock if os.name == 'nt' else time.time
    deadline = clock() + timeout
    session = requests.Session()
    session.trust_env = False
    response = None
    try:
        response = session.post(target.rstrip('/') + endpoint, data=data, stream=True,
            headers={'Content-Type': 'application/json', 'Accept-Encoding': 'identity',
                     'X-Signature': base64.b64encode(signature), 'X-Signer': cert.cn},
            verify=ca_path, allow_redirects=False, timeout=min(timeout, 5))
        if response.status_code != 200 or clock() >= deadline:
            raise ConfirmationError('Target did not return a timely inventory acknowledgement')
        body = bytearray()
        for byte in response.iter_content(chunk_size=1):
            body.extend(byte)
            if len(body) > 65536 or clock() >= deadline:
                raise ConfirmationError('Target response exceeded confirmation limits')
        if clock() >= deadline:
            raise ConfirmationError('Confirmation deadline exceeded')
        return json.loads(bytes(body))
    except ConfirmationError:
        raise
    except (requests.RequestException, ValueError):
        raise ConfirmationError('Target HTTPS confirmation failed')
    finally:
        if response is not None:
            response.close()
        session.close()


def _load_identity(key_path, cert_path, uuid):
    from waptcrypto import SSLPrivateKey, SSLCertificate

    try:
        key = SSLPrivateKey(filename=key_path)
        cert = SSLCertificate(crt_filename=cert_path)
        if cert.cn.lower() != uuid.lower() or not cert.match_key(key):
            raise ConfirmationError('Existing certificate does not match the historical identity')
        return cert, key
    except ConfirmationError:
        raise
    except Exception:
        raise ConfirmationError('Cannot load the existing host identity')


def enroll_transition_host(target, ca_path, key_path, cert_path, uuid, hostname, transition, timeout=15):
    cert, key = _load_identity(key_path, cert_path, uuid)
    enrollment = dict(transition, transition_id=_transition_id(transition['transition_id']),
                      issued_at=int(time.time()))
    data = _canonical(dict(uuid=uuid, host_info=dict(computer_fqdn=hostname),
                           host_certificate=cert.as_pem(), transition=enrollment))
    response = _signed_post(target, ca_path, cert, key, '/transition/enroll', data, timeout)
    if isinstance(response, dict) and response.get('success') is False:
        raise ConfirmationError('Target refused transition enrollment')
    result = response.get('result') if isinstance(response, dict) else None
    if (not isinstance(result, dict) or response.get('success') is not True or result.get('uuid') != uuid or
            result.get('transition_id') != enrollment['transition_id'] or result.get('state') != 'provisional'):
        raise ConfirmationError('Invalid provisional transition enrollment acknowledgement')
    expires_at = result.get('expires_at')
    now = result.get('server_now', int(time.time()))
    if type(now) not in (int, long) or type(expires_at) not in (int, long) or not 0 < expires_at - now <= 86400:
        raise ConfirmationError('Invalid provisional transition expiration')
    return dict(uuid=uuid, transition_id=enrollment['transition_id'], expires_at=expires_at)


def enroll_installed_identity(target, ca_path, key_path, cert_path, config_path, install_dir,
                              working_dir, expected_uuid, expected_mode, transition, verify_snapshot):
    snapshot = verify_snapshot(config_path, install_dir, working_dir, expected_uuid, expected_mode)
    return enroll_transition_host(target, ca_path, key_path, cert_path, expected_uuid,
                                  snapshot['hostname'], transition)


def confirm_enrolled_host(target, ca_path, key_path, cert_path, inventory,
                          expected_uuid, expected_version, transition_id, timeout=15, return_receipt=False):
    cert, key = _load_identity(key_path, cert_path, expected_uuid)
    data, hashes, nonce = prepare_inventory(inventory, expected_uuid, expected_version, transition_id)
    response = _signed_post(target, ca_path, cert, key, '/update_host', data, timeout)
    receipt = verify_acknowledgement(response, expected_uuid, hashes, nonce, transition_id)
    return receipt if return_receipt else hashes['host_info']


def _write_receipt(path, value):
    with open(path, 'r+b') as stream:
        stream.write(_canonical(value))
        stream.truncate()
        stream.flush()
        os.fsync(stream.fileno())


def _read_status(target, ca_path, key_path, cert_path, expected_uuid, transition_id):
    cert, key = _load_identity(key_path, cert_path, expected_uuid)
    challenge = uuid.uuid4().hex
    query = dict(uuid=expected_uuid, transition_id=_transition_id(transition_id), challenge=challenge)
    reply = _signed_post(target, ca_path, cert, key, '/transition/status', _canonical(query), 15)
    result = reply.get('result') if isinstance(reply, dict) and reply.get('success') is True else None
    if (not isinstance(result, dict) or any(result.get(name) != value for name, value in query.items()) or
            type(result.get('server_now')) not in (int, long) or result['server_now'] <= 0):
        raise ConfirmationError('Transition status could not be authenticated')
    return result


def recover_transition_receipt(status, expected_uuid, transition_id, intent=None):
    """Extract proof from the same transition; never treat unknown/expired as authorization to retry."""
    if status.get('state') == 'expired':
        expires = status.get('expires_at')
        if type(expires) not in (int, long) or not 0 < expires <= status['server_now']:
            raise ConfirmationError('Invalid original enrollment expiry')
        raise ConfirmationExpired('Original provisional enrollment expired')
    if intent is None:
        expires = status.get('expires_at')
        if (status.get('state') != 'provisional' or type(expires) not in (int, long) or
                not 0 < expires - status['server_now'] <= 86400):
            raise ConfirmationError('Original enrollment is not still provisionally protected')
        return dict(uuid=expected_uuid, transition_id=_transition_id(transition_id), expires_at=expires)
    nonce, hashes = intent.get('nonce'), intent.get('inventory_sha256')
    if (status.get('state') != 'confirmed' or not isinstance(nonce, basestring) or
            not re.match(r'\A[0-9a-f]{32}\Z', nonce) or not isinstance(hashes, dict)):
        raise ConfirmationError('Original signed inventory is not confirmed')
    reply = {'success': True, 'result': status}
    return verify_acknowledgement(reply, expected_uuid, hashes, nonce, transition_id)


def _run_local_enrollment(state_path, receipt_path, payload, working_dir, confirm=False, reconcile=False, durable=False):
    import imp
    import sys

    with open(state_path, 'rb') as stream:
        state = json.load(stream)
    if state.get('state') != 'VERIFYING':
        raise ConfirmationError('Local transition is not VERIFYING')
    enrollment = state.get('enrollment')
    if confirm:
        if (not isinstance(enrollment, dict) or enrollment.get('status') != 'provisional' or
                type(enrollment.get('expires_at')) not in (int, long) or
                (not durable and enrollment['expires_at'] <= time.time()) or
                state.get('remote_confirmation') != {'status': 'pending'}):
            raise ConfirmationError('Local transition is not armed for inventory confirmation')
    elif enrollment != {'status': 'pending'}:
        raise ConfirmationError('Local transition is not armed for provisional enrollment')
    source, host, target = state['source'], state['host'], state['target']
    sys.path.insert(0, source['install_dir'])
    snapshot = imp.load_source('padit_verified_snapshot', os.path.join(payload, 'setup.py'))
    ca_path = os.path.join(payload, 'certificates', 'https.pem')
    if reconcile:
        snapshot.verify_installed_snapshot(source['config_path'], source['install_dir'],
            working_dir, host['uuid'], host['identification_mode'])
        status = _read_status(target['url'], ca_path, source['key_path'], source['certificate_path'],
                              host['uuid'], state['transition_id'])
        if status.get('state') == 'expired':
            recover_transition_receipt(status, host['uuid'], state['transition_id'])
        intent = None
        if confirm:
            with open(receipt_path + '.intent', 'rb') as stream:
                intent = json.loads(stream.read(4097))
            if not isinstance(intent, dict):
                raise ConfirmationError('Invalid saved confirmation intent')
        receipt = recover_transition_receipt(status, host['uuid'], state['transition_id'], intent)
    elif confirm:
        import setuphelpers
        local = snapshot.verify_installed_snapshot(source['config_path'], source['install_dir'],
            working_dir, host['uuid'], host['identification_mode'])
        if durable:
            from common import Wapt
            agent = Wapt(config_filename=source['config_path'], disable_update_server_status=True)
            inventory = agent.inventory()
        else:
            inventory = dict(host_info=setuphelpers.host_info(), wapt_status={'wapt-get-version':
                setuphelpers.get_file_properties(os.path.join(source['install_dir'], 'wapt-get.exe'))['FileVersion']})
        inventory['uuid'] = local['uuid']
        inventory['host_info']['computer_fqdn'] = local['hostname']
        if durable:
            status = _read_status(target['url'], ca_path, source['key_path'], source['certificate_path'],
                                  host['uuid'], state['transition_id'])
            prior = recover_transition_receipt(status, host['uuid'], state['transition_id'])
            if prior['expires_at'] != enrollment['expires_at']:
                raise ConfirmationError('Protected enrollment deadline changed')
            data, hashes, nonce = prepare_inventory(inventory, host['uuid'], target['agent_version'],
                                                    state['transition_id'])
            _write_receipt(receipt_path + '.intent', dict(nonce=nonce, inventory_sha256=hashes))
            cert, key = _load_identity(source['key_path'], source['certificate_path'], host['uuid'])
            response = _signed_post(target['url'], ca_path, cert, key, '/update_host', data, 15)
            receipt = verify_acknowledgement(response, host['uuid'], hashes, nonce, state['transition_id'])
        else:
            receipt = confirm_enrolled_host(target['url'], ca_path, source['key_path'], source['certificate_path'],
                inventory, host['uuid'], target['agent_version'], state['transition_id'], return_receipt=True)
    else:
        receipt = enroll_installed_identity(target['url'], ca_path,
            source['key_path'], source['certificate_path'], source['config_path'], source['install_dir'],
            working_dir, host['uuid'], host['identification_mode'],
            dict(transition_id=state['transition_id'], source_server=source['url'],
                 source_version=source['agent_version'], target_version=target['agent_version']),
            snapshot.verify_installed_snapshot)
    _write_receipt(receipt_path, receipt)


if __name__ == '__main__':
    import sys
    if len(sys.argv) != 6 or sys.argv[1] not in ('--enroll', '--confirm', '--recover-enroll', '--recover-confirm'):
        sys.exit(2)
    try:
        _run_local_enrollment(*sys.argv[2:], confirm=sys.argv[1].endswith('confirm'),
                              reconcile=sys.argv[1].startswith('--recover-'), durable=True)
    except ConfirmationExpired:
        sys.exit(3)
    except Exception:
        # The native parent keeps the pending marker on every unproven result.
        sys.exit(1)
