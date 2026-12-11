# -*- coding: utf-8 -*-
"""Publish a verified agent generation by replacing one Linux symlink."""
from __future__ import absolute_import

import base64
import binascii
import hashlib
import json
import logging
import os
import re
import shutil
import subprocess
import tempfile
import time
from contextlib import contextmanager

import pefile
from cryptography import x509
from cryptography.hazmat.primitives import hashes
from cryptography.x509.oid import ExtendedKeyUsageOID

AGENT = 'waptagent.exe'
INVENTORY = AGENT + '.inventory.json'
GENERATIONS = 'agent-generations'
CURRENT = '.agent-current'
STAGING = '.agent-staging'
HASH = re.compile(r'\A[0-9a-f]{64}\Z')
RETENTION_SECONDS = 24 * 60 * 60
MAX_GENERATIONS = 8
INVENTORY_LIMIT = 4 * 1024 * 1024
AGENT_LIMIT = 1024 * 1024 * 1024
UPGRADE_CONTRACT = 'PADIT upgrade retains the historical service and configuration'


def _canonical(data):
    return json.dumps(data, sort_keys=True, separators=(',', ':'), ensure_ascii=True).encode('ascii')


def _stage_file(stream, path, limit):
    digest = hashlib.sha256()
    size = 0
    with open(path, 'wb') as output:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            size += len(block)
            if size > limit:
                raise ValueError('Uploaded agent component exceeds its size limit')
            output.write(block)
            digest.update(block)
        if not size:
            raise ValueError('Uploaded agent component is empty')
        output.flush()
        os.fsync(output.fileno())
    return digest.hexdigest()


def _validate_pair(directory, digest, signing_certificate, signing_ca, timestamp_ca):
    exe = os.path.join(directory, AGENT)
    with open(os.path.join(directory, INVENTORY), 'rb') as stream:
        raw = stream.read(INVENTORY_LIMIT + 1)
    envelope = json.loads(raw.decode('ascii'))
    if (len(raw) > INVENTORY_LIMIT or not isinstance(envelope, dict)
            or set(envelope) != set(('schema_version', 'agent_version', 'agent_sha256', 'inventory'))
            or type(envelope['schema_version']) is not int or envelope['schema_version'] != 1
            or envelope['agent_sha256'] != digest or raw != _canonical(envelope)):
        raise ValueError('Agent inventory does not match the installer')
    version = envelope['agent_version']
    inventory = envelope['inventory']
    if (not isinstance(version, type(u'')) or not re.match(r'\A1\.8\.3\.[0-9]+\Z', version)
            or not isinstance(inventory, dict) or type(inventory.get('schema_version')) is not int
            or inventory['schema_version'] != 3 or not isinstance(inventory.get('effects'), list)
            or not inventory['effects'] or not isinstance(inventory.get('dynamic'), list)
            or UPGRADE_CONTRACT not in inventory['dynamic']):
        raise ValueError('Unsupported PADIT agent inventory')
    marker = b'PI1-' + base64.urlsafe_b64encode(hashlib.sha256(_canonical(inventory)).digest()).rstrip(b'=')
    try:
        pe = pefile.PE(exe, fast_load=True)
    except pefile.PEFormatError:
        raise ValueError('Uploaded agent is not a valid PE')
    resources_found = False
    try:
        pe.parse_data_directories(directories=[pefile.DIRECTORY_ENTRY['IMAGE_DIRECTORY_ENTRY_RESOURCE']])
        resources = getattr(pe, 'FileInfo', None) or []
        # pefile releases differ in whether FileInfo contains nested lists.
        for group in resources:
            for entry in group if isinstance(group, list) else [group]:
                for table in getattr(entry, 'StringTable', []):
                    versions = [value.strip() for key, value in table.entries.items()
                                if key.lower() == b'fileversion']
                    original_names = [value.strip() for key, value in table.entries.items()
                                      if key.lower() == b'originalfilename']
                    if versions != [version.encode('ascii')] or original_names != [marker]:
                        raise ValueError('Agent PE metadata differs from its inventory')
                    resources_found = True
        if not resources_found:
            raise ValueError('Agent PE version resources are missing')
    finally:
        pe.close()

    if not signing_certificate or not signing_ca or not timestamp_ca:
        raise ValueError('Server Authenticode trust is not configured for agent publication')
    with open(signing_certificate, 'rb') as stream:
        pem = stream.read()
    if pem.count(b'-----BEGIN CERTIFICATE-----') != 1:
        raise ValueError('Configure one pinned agent signing certificate')
    cert = x509.load_pem_x509_certificate(pem)
    try:
        eku = cert.extensions.get_extension_for_class(x509.ExtendedKeyUsage).value
    except x509.ExtensionNotFound:
        raise ValueError('Configured agent certificate lacks the code-signing purpose')
    if ExtendedKeyUsageOID.CODE_SIGNING not in eku:
        raise ValueError('Configured agent certificate lacks the code-signing purpose')
    pin = binascii.hexlify(cert.fingerprint(hashes.SHA256())).decode('ascii')
    try:
        verified = subprocess.check_output(
            ['/usr/bin/osslsigncode', 'verify', '-CAfile', signing_ca, '-TSA-CAfile',
             timestamp_ca, '-require-leaf-hash', 'sha256:' + pin, '-in', exe],
            stderr=subprocess.STDOUT, env=dict(os.environ, LC_ALL='C'))
    except OSError:
        raise ValueError('Server Authenticode verifier osslsigncode is unavailable')
    except subprocess.CalledProcessError as error:
        logging.getLogger(__name__).warning(
            'osslsigncode rejected the agent (exit %s): %r', error.returncode,
            error.output[-8192:].decode('utf-8', 'replace').strip())
        raise ValueError('Agent Authenticode verification failed')
    # The Bookworm verifier reports the digest of each embedded signature.
    if re.findall(br'(?m)^Message digest algorithm\s*:\s*([A-Z0-9-]+)\s*$', verified) != [b'SHA256']:
        raise ValueError('The agent must carry one SHA256 Authenticode signature')


def current_agent_directory(repository):
    link = os.path.join(repository, CURRENT)
    if not os.path.lexists(link):
        return repository
    target = os.readlink(link)
    prefix = GENERATIONS + '/'
    if not target.startswith(prefix) or not HASH.match(target[len(prefix):]):
        raise ValueError('Invalid current agent generation')
    return os.path.join(repository, target)


def _mkdir(path, mode):
    try:
        os.mkdir(path, mode)
    except OSError:
        if not os.path.isdir(path) or os.path.islink(path):
            raise


def _sync_directory(path):
    descriptor = os.open(path, os.O_RDONLY | os.O_DIRECTORY)
    try:
        os.fsync(descriptor)
    finally:
        os.close(descriptor)


@contextmanager
def _publication_lock(path):
    import fcntl

    with open(path, 'a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        yield


def publish_agent_pair(repository, agent_stream, inventory_stream, signing_certificate, signing_ca, timestamp_ca):
    if os.name != 'posix':
        raise ValueError('Agent pair publication requires a Linux repository')
    staging = os.path.join(repository, STAGING)
    generations = os.path.join(repository, GENERATIONS)
    _mkdir(staging, 0o700)
    _mkdir(generations, 0o755)
    stage = tempfile.mkdtemp(prefix='upload-', dir=staging)
    try:
        digest = _stage_file(agent_stream, os.path.join(stage, AGENT), AGENT_LIMIT)
        _stage_file(inventory_stream, os.path.join(stage, INVENTORY), INVENTORY_LIMIT)
        _validate_pair(stage, digest, signing_certificate, signing_ca, timestamp_ca)
        with _publication_lock(os.path.join(staging, 'publish.lock')):
            previous = current_agent_directory(repository)
            destination = os.path.join(generations, digest)
            if previous == destination:
                return digest
            expired = time.time() - RETENTION_SECONDS
            existing = []
            for name in os.listdir(generations):
                if not HASH.match(name):
                    continue
                path = os.path.join(generations, name)
                if path not in (previous, destination) and os.path.getmtime(path) < expired:
                    shutil.rmtree(path)
                else:
                    existing.append(path)
            if destination not in existing and len(existing) >= MAX_GENERATIONS:
                raise ValueError('Agent generation retention is full; retry after the retention window')
            if destination not in existing:
                os.chmod(stage, 0o755)
                _sync_directory(stage)
                os.rename(stage, destination)
                _sync_directory(generations)
            if previous != repository:
                # The retention window starts when the generation stops being current.
                os.utime(previous, None)
                _sync_directory(previous)
            next_link = os.path.join(staging, 'next')
            if os.path.lexists(next_link):
                os.unlink(next_link)
            os.symlink(GENERATIONS + '/' + digest, next_link)
            # A single rename publishes both names. Readers use immutable paths.
            _sync_directory(repository)
            os.rename(next_link, os.path.join(repository, CURRENT))
            try:
                _sync_directory(repository)
            except OSError:
                # The switch is already visible. Keep both complete generations.
                logging.getLogger('waptserver').exception('Agent switched; selector durability could not be confirmed')
        return digest
    finally:
        if os.path.isdir(stage):
            shutil.rmtree(stage)
