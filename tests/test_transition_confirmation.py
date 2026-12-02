# -*- coding: utf-8 -*-
import imp
import json
import os
import sys
import tempfile
import threading
import time
import types
import unittest

confirmation = imp.load_source('padit_transition_confirmation', os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    'templates', 'padit_transition_confirmation.py'))
server = imp.load_source('padit_server_transition', os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'waptserver', 'transition.py'))


TRANSITION_ID = "12345678-1234-4321-8765-123456789abc"


class ConfirmationTest(unittest.TestCase):

    def setUp(self):
        self.inventory = {'uuid': 'fixture-id', 'host_info': {'computer_fqdn': 'fixture.test'},
                          'wapt_status': {'wapt-get-version': '1.8.3.7766'}}

    def prepare(self):
        return confirmation.prepare_inventory(self.inventory, 'fixture-id', '1.8.3.7766', TRANSITION_ID)

    def test_recover_confirmation_checks_status_before_reading_intent(self):
        import shutil
        root = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, root)
        original_path = sys.path[:]
        self.addCleanup(lambda: sys.path.__setitem__(slice(None), original_path))
        self.addCleanup(sys.modules.pop, 'padit_verified_snapshot', None)
        self.addCleanup(setattr, confirmation, '_read_status', confirmation._read_status)
        self.addCleanup(setattr, confirmation, '_signed_post', confirmation._signed_post)
        state_path = os.path.join(root, 'state.json')
        receipt = os.path.join(root, 'receipt')
        with open(os.path.join(root, 'setup.py'), 'wb') as stream:
            stream.write('def verify_installed_snapshot(*args):\n    return {}\n')
        with open(state_path, 'wb') as stream:
            json.dump(dict(state='VERIFYING', transition_id=TRANSITION_ID,
                enrollment=dict(status='provisional', expires_at=10),
                remote_confirmation=dict(status='pending'),
                source=dict(install_dir=root, config_path='ini', key_path='key', certificate_path='cert'),
                host=dict(uuid='fixture-id', identification_mode='configured'),
                target=dict(url='https://fixture.invalid')), stream)
        with open(receipt + '.intent', 'wb'):
            pass
        calls = []
        status = dict(state='expired', expires_at=10, server_now=11)

        def read_status(*args):
            calls.append(args[-1])
            return status

        def reject_submission(*args):
            self.fail('Recovery attempted to submit an inventory')

        confirmation._read_status = read_status
        confirmation._signed_post = reject_submission
        self.assertRaises(confirmation.ConfirmationExpired, confirmation._run_local_enrollment,
            state_path, receipt, root, root, True, True, True)
        status['expires_at'] = 12
        self.assertRaises(confirmation.ConfirmationError, confirmation._run_local_enrollment,
            state_path, receipt, root, root, True, True, True)
        self.assertEqual(calls, [TRANSITION_ID, TRANSITION_ID])
        self.assertFalse(os.path.exists(receipt))

    def test_provisional_enrollment_bridge(self):
        import shutil
        root = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, root)
        original_path = sys.path[:]
        self.addCleanup(lambda: sys.path.__setitem__(slice(None), original_path))
        self.addCleanup(sys.modules.pop, 'padit_verified_snapshot', None)
        state_path = os.path.join(root, 'state.json')
        receipt = os.path.join(root, 'receipt')
        with open(os.path.join(root, 'setup.py'), 'wb') as stream:
            stream.write("def verify_installed_snapshot(config, install, work, uuid, mode):\n"
                         "    if uuid != 'fixture-id' or mode != 'configured':\n"
                         "        raise RuntimeError('Invalid local fixture identity')\n"
                         "    return {'hostname': 'fixture.test'}\n")
        state = dict(state='VERIFYING', enrollment=dict(status='pending'), transition_id=TRANSITION_ID,
            host=dict(uuid='fixture-id', identification_mode='configured'),
            target=dict(url='https://fixture.test', agent_version='1.8.3.7766'),
            source=dict(url='https://source.test', agent_version='1.8.2.7393',
                        install_dir=root, config_path='ini', key_path='key', certificate_path='cert'))
        calls = []
        mode = ['ok']
        saved = [None]
        now = int(time.time())
        class Certificate(object):
            def as_pem(self):
                return 'fixture PEM'

        self.addCleanup(setattr, confirmation, '_load_identity', confirmation._load_identity)
        self.addCleanup(setattr, confirmation, '_signed_post', confirmation._signed_post)
        confirmation._load_identity = lambda *args: (Certificate(), object())

        def post(target, ca_path, cert, key, endpoint, data, timeout):
            calls.append(endpoint)
            self.assertEqual(endpoint, '/transition/enroll')
            self.assertEqual(target, state['target']['url'])
            self.assertEqual(json.loads(data)['host_info']['computer_fqdn'], 'fixture.test')
            if mode[0] == 'uncertain':
                raise confirmation.ConfirmationError('transport interrupted')
            if mode[0] == 'refused':
                return {'success': False}
            request = server.enrollment_trace(json.loads(data)['transition'])
            saved[0] = server.protect_enrollment(saved[0], request, now)
            result = server.enrollment_receipt('fixture-id', saved[0])
            if mode[0] == 'invalid':
                result.pop('expires_at')
            if mode[0] == 'invalid-expiry':
                result['expires_at'] = True
            return {'success': True, 'result': result}

        confirmation._signed_post = post

        def invoke():
            with open(state_path, 'wb') as stream:
                json.dump(state, stream)
            with open(receipt, 'wb'):
                pass
            confirmation._run_local_enrollment(state_path, receipt, root, root)

        invoke()
        with open(receipt, 'rb') as stream:
            self.assertEqual(json.load(stream), dict(transition_id=TRANSITION_ID, uuid='fixture-id',
                                                    expires_at=saved[0]['expires_at']))
        expiry = saved[0]['expires_at']
        self.assertEqual(server.protect_enrollment(saved[0], dict(saved[0], expires_at=expiry + 60),
                                                   now + 60)['expires_at'], expiry)
        for mode[0] in ('refused', 'invalid', 'invalid-expiry', 'uncertain'):
            self.assertRaises(confirmation.ConfirmationError, invoke)
            self.assertEqual(os.path.getsize(receipt), 0)
        count = len(calls)
        state['host']['identification_mode'] = 'fqdn'
        self.assertRaisesRegexp(RuntimeError, 'Invalid local fixture identity', invoke)
        self.assertEqual(len(calls), count)
        with open(state_path, 'rb') as stream:
            actual = json.load(stream)
        self.assertEqual(actual['state'], 'VERIFYING')
        self.assertEqual(actual['enrollment'], {'status': 'pending'})

    def test_signed_inventory_confirmation_bridge(self):
        import hashlib
        import shutil
        from waptcrypto import SSLPrivateKey

        root = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, root)
        previous_path = sys.path[:]
        self.addCleanup(lambda: sys.path.__setitem__(slice(None), previous_path))
        self.addCleanup(sys.modules.pop, 'padit_verified_snapshot', None)
        old_helpers = sys.modules.get('setuphelpers')
        if old_helpers is None:
            self.addCleanup(sys.modules.pop, 'setuphelpers', None)
        else:
            self.addCleanup(sys.modules.__setitem__, 'setuphelpers', old_helpers)
        helpers = types.ModuleType('setuphelpers')
        helpers.get_file_properties = lambda path: {'FileVersion': '1.8.3.7766'}
        helpers.host_info = lambda: {'computer_fqdn': 'unused.test'}
        sys.modules['setuphelpers'] = helpers

        key = SSLPrivateKey().create()
        cert = key.build_sign_certificate(cn='fixture-id')
        self.addCleanup(setattr, confirmation, '_load_identity', confirmation._load_identity)
        self.addCleanup(setattr, confirmation, '_signed_post', confirmation._signed_post)
        confirmation._load_identity = lambda *args: (cert, key)
        with open(os.path.join(root, 'setup.py'), 'wb') as stream:
            stream.write("def verify_installed_snapshot(config, install, work, uuid, mode):\n"
                         "    if mode != 'configured': raise RuntimeError('Invalid fixture mode')\n"
                         "    return {'uuid': uuid, 'hostname': 'historical.test'}\n")
        state = dict(state='VERIFYING', transition_id=TRANSITION_ID,
            enrollment=dict(status='provisional', expires_at=int(time.time()) + 3600),
            remote_confirmation=dict(status='pending'),
            host=dict(uuid='fixture-id', identification_mode='configured'),
            target=dict(url='https://fixture.test', agent_version='1.8.3.7766'),
            source=dict(install_dir=root, config_path='ini', key_path='key', certificate_path='cert'))
        mode = ['ok']
        confirmed = []
        calls = []

        def post(target, ca_path, supplied_cert, signing_key, endpoint, data, timeout):
            self.assertEqual(endpoint, '/update_host')
            calls.append(endpoint)
            signed = json.loads(data)
            self.assertEqual(signed['host_info']['computer_fqdn'], 'historical.test')
            signature = signing_key.sign_content(hashlib.sha256(data).hexdigest())
            if mode[0] == 'signature':
                signature = 'invalid'
            if mode[0] in ('nonce-absent', 'nonce-different'):
                for section in ('host_info', 'wapt_status'):
                    signed[section].pop(server.NONCE_FIELD)
                if mode[0] == 'nonce-different':
                    signed['host_info'][server.NONCE_FIELD] = 'a' * 32
                    signed['wapt_status'][server.NONCE_FIELD] = 'b' * 32
            try:
                server.verify_proof(supplied_cert, signed['uuid'], (data, signature))
                nonce = server.transition_nonce(signed)
            except Exception:
                return {'success': False}
            if mode[0] == 'refused':
                return {'success': False}
            readback = server.inventory_readback(signed, signed, nonce)
            readback.update(transition_id=TRANSITION_ID, confirmed_at='2026-11-30T12:00:00Z')
            confirmed.append(readback.copy())
            if mode[0] == 'interrupted':
                raise confirmation.ConfirmationError('Response lost after confirmation')
            if mode[0] == 'uuid':
                readback['uuid'] = 'other-id'
            if mode[0] == 'transition':
                readback['transition_id'] = '12345678-1234-4321-8765-123456789abb'
            if mode[0] == 'bad-receipt':
                readback['inventory_sha256']['host_info'] = '0' * 64
            return {'success': True, 'result': {'uuid': signed['uuid'], 'transition_confirmation': readback}}

        confirmation._signed_post = post
        state_path = os.path.join(root, 'state.json')
        receipt_path = os.path.join(root, 'receipt')

        def invoke():
            with open(state_path, 'wb') as stream:
                json.dump(state, stream)
            with open(receipt_path, 'wb'):
                pass
            confirmation._run_local_enrollment(state_path, receipt_path, root, root, confirm=True)

        invoke()
        with open(receipt_path, 'rb') as stream:
            receipt = json.load(stream)
        self.assertEqual(receipt, confirmed[-1])
        for mode[0] in ('nonce-absent', 'nonce-different', 'signature', 'uuid', 'transition',
                        'refused', 'bad-receipt', 'interrupted'):
            self.assertRaises(confirmation.ConfirmationError, invoke)
            self.assertEqual(os.path.getsize(receipt_path), 0, mode[0])
        with open(state_path, 'rb') as stream:
            persisted = json.load(stream)
        self.assertEqual(persisted['state'], 'VERIFYING')
        self.assertEqual(persisted['remote_confirmation'], {'status': 'pending'})
        before = len(calls)
        helpers.get_file_properties = lambda path: {'FileVersion': '1.8.3.9999'}
        self.assertRaises(confirmation.ConfirmationError, invoke)
        self.assertEqual(len(calls), before)

    def test_transition_reconciliation_receipts(self):
        now = 1796040000
        host = 'fixture-id'
        challenge = 'b' * 32
        intent = dict(nonce='a' * 32, inventory_sha256={'host_info': '1' * 64, 'wapt_status': '2' * 64})
        trace = dict(transition_id=TRANSITION_ID, state='provisional', issued_at=now-86340, expires_at=now+60)
        provisional = server.transition_status(trace, host, TRANSITION_ID, challenge, now)
        self.assertEqual(confirmation.recover_transition_receipt(provisional, host, TRANSITION_ID)['expires_at'],
                         now+60)
        expired = server.transition_status(trace, host, TRANSITION_ID, challenge, now+60)
        self.assertRaises(confirmation.ConfirmationExpired, confirmation.recover_transition_receipt,
                          expired, host, TRANSITION_ID)
        unknown = server.transition_status(None, host, TRANSITION_ID, challenge, now)
        self.assertRaises(confirmation.ConfirmationError, confirmation.recover_transition_receipt,
                          unknown, host, TRANSITION_ID)
        self.assertRaises(confirmation.ConfirmationError, confirmation.recover_transition_receipt,
                          provisional, host, TRANSITION_ID, intent)
        evidence = dict(intent, uuid=host, transition_id=TRANSITION_ID, confirmed_at='2026-11-30T12:00:00Z')
        trace.update(state='confirmed', confirmation_evidence=evidence)
        confirmed = server.transition_status(trace, host, TRANSITION_ID, challenge, now+86400)
        self.assertEqual(confirmation.recover_transition_receipt(confirmed, host, TRANSITION_ID, intent),
                         evidence)
        self.assertRaises(confirmation.ConfirmationError, confirmation.recover_transition_receipt,
                          confirmed, host, TRANSITION_ID, dict(intent, nonce='c' * 32))
        self.assertEqual(trace['expires_at'], now+60)

        self.addCleanup(setattr, confirmation, '_load_identity', confirmation._load_identity)
        self.addCleanup(setattr, confirmation, '_signed_post', confirmation._signed_post)
        confirmation._load_identity = lambda *args: (None, None)

        def unavailable(target, ca, cert, key, endpoint, data, timeout):
            self.assertEqual(endpoint, '/transition/status')
            raise confirmation.ConfirmationError('Fixture transport unavailable')

        confirmation._signed_post = unavailable
        self.assertRaisesRegexp(confirmation.ConfirmationError, 'unavailable',
            confirmation._read_status, 'https://fixture.invalid', 'ca', 'key', 'cert', host, TRANSITION_ID)

    def test_same_version_requires_new_inventory(self):
        first, old, old_nonce = self.prepare()
        second, current, nonce = self.prepare()
        self.assertNotEqual(first, second)
        payload = json.loads(second)
        self.assertEqual(payload['wapt_status']['wapt-get-version'], '1.8.3.7766')
        old_payload = json.loads(first)
        acknowledgement = {'success': True, 'result': {'uuid': 'fixture-id',
            'transition_confirmation': server.inventory_readback(old_payload, old_payload, old_nonce)}}
        self.assertRaises(confirmation.ConfirmationError, confirmation.verify_acknowledgement,
                          acknowledgement, 'fixture-id', current, nonce, TRANSITION_ID)
        acknowledgement['result']['transition_confirmation'] = dict(
            server.inventory_readback(payload, payload, nonce),
            transition_id=TRANSITION_ID, confirmed_at='2026-11-27T00:00:00Z')
        confirmation.verify_acknowledgement(acknowledgement, 'fixture-id', current, nonce, TRANSITION_ID)
        self.assertNotIn('padit_transition_confirmation', self.inventory['host_info'])

    def test_wrong_uuid_and_version(self):
        self.assertRaises(confirmation.ConfirmationError, confirmation.prepare_inventory,
                          self.inventory, 'other-id', '1.8.3.7766', TRANSITION_ID)
        self.assertRaises(confirmation.ConfirmationError, confirmation.prepare_inventory,
                          self.inventory, 'fixture-id', '1.8.3.7767', TRANSITION_ID)
        _, hashes, nonce = self.prepare()
        ack = {'success': True, 'result': {'uuid': 'other-id', 'status_hashes': hashes}}
        self.assertRaises(confirmation.ConfirmationError, confirmation.verify_acknowledgement,
                          ack, 'fixture-id', hashes, nonce, TRANSITION_ID)

    def test_http_success_without_new_signed_inventory_is_insufficient(self):
        _, hashes, nonce = self.prepare()
        for response in ({}, {'success': True},
                         {'success': False, 'error_code': 'ewaptmissingcertificate'},
                         {'success': True, 'result': {'uuid': 'fixture-id',
                          'status_hashes': hashes}}):
            self.assertRaises(confirmation.ConfirmationError, confirmation.verify_acknowledgement,
                              response, 'fixture-id', hashes, nonce, TRANSITION_ID)

    @unittest.skipUnless(os.environ.get('PADIT_TEST_REAL_RSA') == '1', 'Use the PADIT Python runtime')
    def test_wire_signature_matches_update_host(self):
        from waptcrypto import SSLPrivateKey, sha256_for_data

        raw, _, nonce = self.prepare()
        key = SSLPrivateKey().create()
        cert = key.build_sign_certificate(cn=u'fixture-id', is_ca=False, is_client_auth=True)
        signature = key.sign_content(sha256_for_data(raw))
        self.assertEqual(cert.verify_content(sha256_for_data(raw), signature), u'fixture-id')
        self.assertRaises(Exception, cert.verify_content, sha256_for_data(raw + ' '), signature)
        self.assertEqual(server.transition_nonce(json.loads(raw)), nonce)

    def test_readback_rejects_normalized_or_stale_database_values(self):
        raw, hashes, nonce = self.prepare()
        payload = json.loads(raw)
        stored = json.loads(raw)
        stored['wapt_status']['wapt-get-version'] = '1.8.3.9999'
        self.assertRaises(ValueError, server.inventory_readback, payload, stored, nonce)
        del stored['host_info']['padit_transition_confirmation']
        self.assertRaises(ValueError, server.inventory_readback, payload, stored, nonce)
        payload['status_hashes'] = {'host_info': 'client echo'}
        stored = json.loads(raw)
        acknowledgement = server.inventory_readback(payload, stored, nonce)
        self.assertEqual(acknowledgement['inventory_sha256'], hashes)
        self.assertIsNone(server.transition_nonce(self.inventory))

    def test_identity_policy_and_confirmation_replay(self):
        uuid = '{ABCDEF12-1234-4321-8765-123456789ABC}'

        class Cert(object):
            def __init__(self, crt_string):
                if crt_string not in ('old', 'renewed', 'foreign'):
                    raise ValueError('invalid certificate')
                self.cn = uuid
                self.key = 'old' if crt_string == 'renewed' else crt_string
                self.rsa = self

            def public_numbers(self):
                return type('Numbers', (), {'n': self.key, 'e': 65537})()

            def verify_content(self, digest, signature):
                if signature != self.key:
                    raise ValueError('invalid proof')

        class Host(object):
            def __init__(self, certificate, trace=None):
                self.uuid = uuid
                self.host_certificate = certificate
                self.padit_transition = trace

        requested = server.enrollment_trace(dict(transition_id=TRANSITION_ID,
            source_server='https://source.test', source_version='1.8.3.7766',
            target_version='1.8.3.7766', issued_at=int(time.time())))
        alias = uuid[1:-1].lower()
        self.assertEqual(server.advisory_key(alias), server.advisory_key(uuid))
        self.assertEqual(server.transition_id('{' + TRANSITION_ID.upper() + '}'), TRANSITION_ID)
        self.assertEqual(server.advisory_key('Foo.Example.'), server.advisory_key('foo.example'))
        self.assertNotEqual(server.advisory_key('Custom'), server.advisory_key('custom'))

        def enroll(rows, cert='old', signature='old'):
            return server.guard_identity(rows, alias, {'host_certificate': cert},
                requested, None, ('signed', signature), Cert)

        _, trace, repeat = enroll([])
        self.assertEqual(trace['state'], 'provisional')
        self.assertFalse(repeat)
        self.assertTrue(enroll([Host('old', trace)], 'renewed')[2])
        self.assertRaises(ValueError, enroll, [], 'old', 'foreign')
        self.assertRaises(ValueError, enroll, [Host('old')], 'foreign')
        self.assertRaises(ValueError, enroll, [Host(None)])
        self.assertRaises(ValueError, enroll, [Host('invalid')])

        data = {'host_certificate': 'foreign'}
        self.assertRaises(ValueError, server.guard_identity, [Host('old', trace)], alias,
                          data, None, None, ('signed', 'foreign'), Cert)
        self.assertEqual(server.guard_identity([Host('old')], alias,
                         data, None, None, None, Cert), (alias, None, False))
        classic_same_key = {'host_certificate': 'renewed'}
        server.guard_identity([Host('old', trace)], uuid, classic_same_key, None, None,
                              ('signed', 'old'), Cert)
        self.assertNotIn('host_certificate', classic_same_key)

        confirmed = server.confirm_trace(trace, TRANSITION_ID, '1.8.3.7766')
        self.assertEqual(confirmed['state'], 'confirmed')
        self.assertTrue(server.confirm_trace(confirmed, TRANSITION_ID, '1.8.3.7766') is confirmed)
        self.assertRaises(ValueError, server.confirm_trace, trace, TRANSITION_ID, '1.8.3.9999')
        host = Host('old', confirmed)
        server.guard_identity([host], uuid, {'host_info': {}}, None, None, None, Cert)
        self.assertEqual(host.padit_transition, confirmed)
        replacement = {'host_certificate': 'foreign'}
        self.assertEqual(server.guard_identity([host], uuid, replacement, None, None,
            ('signed', 'foreign'), Cert), (uuid, None, False))
        self.assertEqual(replacement['host_certificate'], 'foreign')
        self.assertEqual(host.padit_transition, confirmed)
        self.assertTrue(enroll([host])[2])
        self.assertRaises(ValueError, enroll, [host], 'foreign', 'foreign')

        now = trace['issued_at'] + 1
        later = dict(requested, transition_id='12345678-1234-4321-8765-123456789abd',
                     issued_at=now, expires_at=now + server.PROVISIONAL_SECONDS)
        subsequent = server.protect_enrollment(confirmed, later, now)
        self.assertEqual(subsequent['last_confirmed'], confirmed)
        self.assertRaises(ValueError, server.protect_enrollment, subsequent, requested, now)
        self.assertRaises(ValueError, server.protect_enrollment, confirmed,
                          dict(later, issued_at=trace['issued_at'] - 1), now)
        abandoned = dict(subsequent, expires_at=int(time.time()))
        expired_host = Host('old', abandoned)
        self.assertEqual(server.guard_identity([expired_host], uuid, replacement, None, None,
            ('signed', 'foreign'), Cert), (uuid, None, False))
        self.assertEqual(expired_host.padit_transition['last_confirmed'], confirmed)
        self.assertRaises(ValueError, server.protect_enrollment, abandoned, later, abandoned['expires_at'])
        self.assertRaises(ValueError, server.confirm_trace, abandoned, later['transition_id'],
                          later['target_version'], abandoned['expires_at'])
        after_expiry = dict(later, transition_id='12345678-1234-4321-8765-123456789abe',
                            issued_at=now + 1)
        self.assertEqual(server.protect_enrollment(abandoned, after_expiry,
            abandoned['expires_at'])['last_confirmed'], confirmed)

        # Simulate serialization by advisory key, then run both conflicting proofs.
        lock = threading.Lock()
        barrier = threading.Event()
        rows, outcomes = [], []

        def attempt(key):
            barrier.wait()
            with lock:
                try:
                    _, record, _ = enroll(rows, key, key)
                    rows[:] = [Host(key, record)]
                    outcomes.append('accepted')
                except ValueError:
                    outcomes.append('refused')

        workers = [threading.Thread(target=attempt, args=(key,)) for key in ('old', 'foreign')]
        for worker in workers:
            worker.start()
        barrier.set()
        for worker in workers:
            worker.join(5)
        self.assertEqual(sorted(outcomes), ['accepted', 'refused'])

    def test_transport_fixture(self):
        fixture = self
        calls = []
        mode = ['ok']
        requests = types.ModuleType('requests')
        requests.RequestException = type('RequestException', (Exception,), {})
        crypto = types.ModuleType('waptcrypto')
        crypto.SSLPrivateKey = lambda **kw: type('Key', (), {
            'sign_content': lambda self, digest: 'fixture signature'})()
        crypto.SSLCertificate = lambda **kw: type('Cert', (), {
            'cn': 'fixture-id', 'match_key': lambda self, key: True,
            'as_pem': lambda self: 'fixture certificate'})()

        class Response(object):
            def __init__(self, code, payload):
                self.status_code = code
                self.payload = payload

            def iter_content(self, chunk_size):
                if mode[0] == 'deadline':
                    raise requests.RequestException('simulated read timeout')
                return iter(json.dumps(self.payload))

            def close(self):
                pass

        class Session(object):
            def post(self, url, **kw):
                calls.append(url)
                fixture.assertFalse(self.trust_env)
                fixture.assertFalse(kw['allow_redirects'])
                fixture.assertEqual(kw['timeout'], 3)
                fixture.assertEqual(kw['verify'], ca_path)
                fixture.assertIn('X-Signature', kw['headers'])
                if mode[0] in ('tls', 'unavailable'):
                    raise requests.RequestException('simulated')
                if mode[0] == 'redirect':
                    return Response(302, {})
                data = json.loads(kw['data'])
                if url.endswith('/transition/enroll'):
                    trace = server.enrollment_trace(data['transition'])
                    fixture.assertEqual(data['host_certificate'], 'fixture certificate')
                    return Response(200, {'success': True, 'result': {
                        'uuid': 'fixture-id', 'transition_id': trace['transition_id'],
                        'state': 'provisional', 'expires_at': trace['expires_at']}})
                return Response(200, {'success': True, 'result': {
                    'uuid': 'fixture-id', 'transition_confirmation':
                    dict(server.inventory_readback(data, data, server.transition_nonce(data)),
                         transition_id=TRANSITION_ID, confirmed_at='2026-11-27T00:00:00Z')}})

            def close(self):
                pass

        requests.Session = Session
        modules = {'requests': requests, 'waptcrypto': crypto}
        old = dict((name, sys.modules.get(name)) for name in modules)
        sys.modules.update(modules)
        handle, ca_path = tempfile.mkstemp()
        os.close(handle)
        try:
            params = ('https://fixture.test', ca_path, 'key', 'cert',
                      self.inventory, 'fixture-id', '1.8.3.7766', TRANSITION_ID, 3)
            confirmation.enroll_transition_host('https://fixture.test', ca_path, 'key', 'cert',
                'fixture-id', 'fixture.test', dict(transition_id=TRANSITION_ID,
                    source_server='https://source.test', source_version='1.8.2.7393',
                    target_version='1.8.3.7766'), 3)
            self.assertEqual(len(confirmation.confirm_enrolled_host(*params)), 64)
            for mode[0] in ('tls', 'unavailable', 'redirect', 'deadline'):
                self.assertRaises(confirmation.ConfirmationError, confirmation.confirm_enrolled_host, *params)
            self.assertEqual(calls, ['https://fixture.test/transition/enroll'] +
                             ['https://fixture.test/update_host'] * 5)
        finally:
            os.unlink(ca_path)
            for name, previous in old.items():
                if previous is None:
                    del sys.modules[name]
                else:
                    sys.modules[name] = previous


if __name__ == '__main__':
    unittest.main()
