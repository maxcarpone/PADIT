# -*- coding: utf-8 -*-
"""M3B only: real HTTP/TLS routes and dedicated PostgreSQL, with synthetic hosts."""
import base64
import hashlib
import json
import io
import logging
import re
import socket
import sys
import traceback
import os
import ssl
import threading
import time
import unittest
import uuid

import requests
import ujson
from werkzeug.serving import make_server

from waptcrypto import SSLCertificate, SSLPrivateKey
from waptpackage import PackageEntry

SOCKET = '/tmp/padit-pgtest.szqI6F1M'
ROOT = os.environ['PADIT_M3B_RUN']
DATABASE = os.environ['PADIT_M3B_DB']
CERT = os.path.join(ROOT, 'https.crt')

# Verify the isolated options before importing the WSGI module, which
# initializes the connection pool as a side effect of import.
import ConfigParser

CONFIG = os.path.realpath(os.environ['CONFIG_FILE'])
SOURCE = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
if CONFIG != os.path.join(SOURCE, 'conf', 'waptserver.ini'):
    raise RuntimeError('Only the bundled qualification configuration is allowed')
ini = ConfigParser.RawConfigParser()
if not ini.read(CONFIG):
    raise RuntimeError('Missing qualification configuration')
expected = dict(db_name=DATABASE, db_host=SOCKET, db_port='55432', db_user='postgres',
    wapt_folder=os.path.join(ROOT, 'repository', 'wapt'),
    waptwua_folder=os.path.join(ROOT, 'repository', 'waptwua'),
    known_certificates_folder=os.path.join(ROOT, 'known-certs'))
if any(ini.get('options', k) != v for k, v in expected.items()):
    raise RuntimeError('Qualification configuration is not isolated')
from waptserver import model, server, transition



def diagnostic(stage):
    kind, exc, tb = sys.exc_info()
    if tb is None:
        return
    reason = getattr(exc, 'reason', None)
    if not isinstance(reason, basestring) or not re.match(r'\A[A-Z0-9_]+\Z', reason):
        reason = '-'
    sys.stderr.write('M3B %s: %s, TLS reason=%s\n' % (stage, kind.__name__, reason))
    for filename, line, function, _ in traceback.extract_tb(tb):
        sys.stderr.write('  %s:%d in %s\n' % (os.path.basename(filename), line, function))


class EnrollmentDiagnostic(logging.Filter):
    def filter(self, record):
        if record.msg == 'Transition enrollment rejected (%s)':
            diagnostic('server enrollment')
        return True


def fixture_wsgi(environ, start_response):
    # FlaskApp sets wsgi.input_terminated for uWSGI. Supply an actual
    # terminated stream when the fixture is served by Werkzeug.
    if environ.get('REQUEST_METHOD') == 'POST':
        size = int(environ.get('CONTENT_LENGTH') or 0)
        if environ.get('HTTP_TRANSFER_ENCODING') or not 0 < size <= 1048576:
            start_response('400 Bad Request', [('Content-Length', '0')])
            return []
        try:
            body = environ['wsgi.input'].read(size)
        except Exception:
            diagnostic('server reading HTTPS request body')
            raise
        if len(body) != size:
            start_response('400 Bad Request', [('Content-Length', '0')])
            return []
        environ = environ.copy()
        environ['wsgi.input'] = io.BytesIO(body)
        sys.stderr.write('M3B server request %s: %d bytes read\n' % (environ['PATH_INFO'], size))

    def log_headers(status, headers, exc_info=None):
        framing = dict((key.lower(), value) for key, value in headers)
        sys.stderr.write('M3B server response %s: status=%s length=%s\n' %
                         (environ['PATH_INFO'], status.split()[0], framing.get('content-length', '-')))
        return start_response(status, headers, exc_info)

    return server.app(environ, log_headers)


class M3BTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        if not DATABASE.startswith('padit_m3b_') or not os.path.isabs(ROOT):
            raise RuntimeError('Dedicated qualification database and workspace required')
        cls.db = model.wapt_db.obj
        for option in ('db_name', 'db_host', 'db_user', 'wapt_folder', 'waptwua_folder', 'known_certificates_folder'):
            if server.app.conf[option] != expected[option]:
                raise RuntimeError('Server ignored its qualification configuration')
        if server.app.conf['db_port'] != 55432:
            raise RuntimeError('Unexpected configured PostgreSQL port')
        with model.WaptDB():
            live = cls.db.execute_sql(
                "SELECT current_database(), current_setting('data_directory'), inet_server_addr() IS NULL, "
                "current_setting('listen_addresses'), current_setting('port')").fetchone()
            if live != (DATABASE, SOCKET + '/data', True, '', '55432'):
                raise RuntimeError('Unexpected PostgreSQL instance')
            cls.db.create_tables([model.Hosts, model.HostPackagesStatus, model.HostSoftwares, model.HostGroups])
        context = ssl.SSLContext(ssl.PROTOCOL_TLSv1_2)
        context.load_cert_chain(CERT, os.path.join(ROOT, 'https.key'))
        sys.stderr.write('M3B transport: socket=%s SSLContext=%s thread=%s\n' %
                         (socket.socket.__module__, ssl.SSLContext.__module__, threading.Thread.__module__))
        cls.http = make_server('127.0.0.1', 0, fixture_wsgi, ssl_context=context)
        cls.diagnostic = EnrollmentDiagnostic()
        server.logger.addFilter(cls.diagnostic)
        cls.endpoint = 'https://127.0.0.1:%d' % cls.http.server_port
        cls.thread = threading.Thread(target=cls.http.serve_forever)
        cls.thread.daemon = True
        cls.thread.start()

    @classmethod
    def tearDownClass(cls):
        cls.http.shutdown()
        cls.thread.join(5)
        cls.http.server_close()
        server.logger.removeFilter(cls.diagnostic)
        cls.db.close_all()

    def setUp(self):
        self.uuid = str(uuid.uuid4())
        self.tid = str(uuid.uuid4())
        self.key = SSLPrivateKey().create()
        self.cert = self.key.build_sign_certificate(cn=unicode(self.uuid), is_ca=False)
        self.session = requests.Session()
        self.session.trust_env = False
        self.addCleanup(self.session.close)

    def post(self, path, body, bad_signature=False):
        raw = json.dumps(body, sort_keys=True, separators=(',', ':'), ensure_ascii=True)
        signature = 'fixture bad signature' if bad_signature else self.key.sign_content(hashlib.sha256(raw).hexdigest())
        encoded = base64.b64encode(signature)
        if path == '/transition/enroll' and not bad_signature:
            try:
                decoded = ujson.loads(raw)
                cert = SSLCertificate(crt_string=decoded['host_certificate'])
                transition.verify_proof(cert, decoded['uuid'], (raw, encoded.decode('base64')))
            except Exception:
                diagnostic('fixture PEM/JSON/signature round trip')
                raise AssertionError('Fixture enrollment proof rejected before HTTPS')
            sys.stderr.write('PASS fixture enrollment PEM/JSON/signature round trip\n')
        try:
            response = self.session.post(self.endpoint + path, data=raw, verify=CERT,
                timeout=10, allow_redirects=False, stream=True, headers={'Content-Type': 'application/json',
                    'Connection': 'close', 'X-Signer': self.uuid, 'X-Signature': encoded})
        except requests.exceptions.RequestException:
            diagnostic('client awaiting HTTPS response headers')
            raise
        try:
            sys.stderr.write('M3B client response %s: status=%d length=%s transfer=%s\n' %
                             (path, response.status_code, response.headers.get('Content-Length', '-'),
                              response.headers.get('Transfer-Encoding', '-')))
            self.assertEqual(response.status_code, 200)
            try:
                payload = response.content
            except requests.exceptions.RequestException:
                diagnostic('client reading HTTPS response body')
                raise
            sys.stderr.write('M3B client response %s: %d body bytes read\n' % (path, len(payload)))
            return response.json()
        finally:
            response.close()

    def enroll(self):
        reply = self.post('/transition/enroll', dict(uuid=self.uuid, host_certificate=self.cert.as_pem(),
            host_info={'computer_fqdn': 'fixture.invalid'}, transition=dict(transition_id=self.tid,
            source_server='https://source.invalid', source_version='1.8.2.7393',
            target_version='1.8.3.7766', issued_at=int(time.time()))))
        self.assertTrue(reply['success'], reply)
        return reply['result']

    def status(self, bad_signature=False):
        challenge = uuid.uuid4().hex
        reply = self.post('/transition/status',
            dict(uuid=self.uuid, transition_id=self.tid, challenge=challenge), bad_signature)
        if bad_signature:
            self.assertFalse(reply['success'])
            self.assertEqual(reply['error_code'], 'transition_status_rejected')
            return
        self.assertTrue(reply['success'], reply)
        self.assertEqual(reply['result']['challenge'], challenge)
        self.assertEqual(reply['result']['uuid'], self.uuid)
        self.assertEqual(reply['result']['transition_id'], self.tid)
        return reply['result']

    def snapshot(self):
        with model.WaptDB():
            # xmin also detects an UPDATE that wrote back the same values.
            return self.db.execute_sql('SELECT to_jsonb(h), xmin::text FROM hosts h WHERE uuid = %s',
                                       (self.uuid,)).fetchone()

    def inventory(self, nonce):
        return dict(uuid=self.uuid, transition_id=self.tid,
            host_info={'computer_fqdn': 'fixture.invalid', 'computer_name': 'FIXTURE',
                       'description': 'original fixture description', transition.NONCE_FIELD: nonce},
            wapt_status={'wapt-get-version': '1.8.3.7766', 'locales': ['fr'], transition.NONCE_FIELD: nonce},
            installed_packages=[dict(package='fixture-individual', version='1.0-1', install_status='OK',
                                     explicit_by='fixture-operator')],
            installed_softwares=[], dmi={'System_Information': {'Product_Name': 'fixture'}}, wmi={})

    def confirm(self, nonce):
        reply = self.post('/update_host', self.inventory(nonce))
        self.assertTrue(reply['success'], reply)
        return reply['result']['transition_confirmation']

    def test_enrollment_lost_reply_replay_and_expiration(self):
        original = self.enroll()
        self.assertEqual(original['state'], 'provisional')
        self.assertTrue(0 < original['expires_at'] - original['server_now'] <= 86400)
        before = self.snapshot()
        status = self.status()  # Discard the enrollment response and consult by identity.
        self.assertEqual(status['expires_at'], original['expires_at'])
        self.assertEqual(self.enroll()['expires_at'], original['expires_at'])
        self.status(bad_signature=True)
        self.assertEqual(before, self.snapshot())
        with model.WaptDB():
            host = model.Hosts.get_by_id(self.uuid)
            trace = dict(host.padit_transition, expires_at=int(time.time())-1)
            model.Hosts.update(padit_transition=trace).where(model.Hosts.uuid == self.uuid).execute()
        before = self.snapshot()
        expired = self.status()
        self.assertEqual(expired['state'], 'expired')
        self.assertLessEqual(expired['expires_at'], expired['server_now'])
        self.assertEqual(before, self.snapshot())

    def test_confirmation_lost_reply_readonly_and_inventory(self):
        expires = self.enroll()['expires_at']
        machine_sources = os.path.join(ROOT, self.uuid)
        os.makedirs(machine_sources)
        os.makedirs(os.path.join(machine_sources, 'WAPT'))
        machine = PackageEntry(package=self.uuid, version='1-1', section='host',
                               architecture='all', depends='fixture-group,fixture-individual')
        machine.sourcespath = machine_sources
        machine.save_control_to_wapt()
        repository = server.app.conf['wapt_folder'] + '-host'
        if not os.path.isdir(repository):
            os.makedirs(repository)
        machine.build_package(target_directory=repository)
        with open(machine.localpath, 'rb') as stream:
            machine_bytes = stream.read()
        with model.WaptDB():
            model.HostGroups.sync_from_host_package(machine)
            host = model.Hosts.get_by_id(self.uuid)
            stamp = host.created_on
        evidence = self.confirm('a'*32)
        before = self.snapshot()
        status = self.status()
        self.assertEqual(status['transition_confirmation'], evidence)
        self.assertEqual(status['expires_at'], expires)
        self.assertEqual(before, self.snapshot())
        # Compatibility: ordinary repeated signed confirmation may have a different nonce.
        self.assertEqual(self.confirm('b'*32)['nonce'], 'b'*32)
        self.assertEqual(self.status()['transition_confirmation'], evidence)
        with model.WaptDB():
            host = model.Hosts.get_by_id(self.uuid)
            self.assertEqual(host.created_on, stamp)
            self.assertEqual(host.host_info['description'], 'original fixture description')
            self.assertEqual(host.wapt_status['locales'], ['fr'])
            self.assertEqual(set(g.group_name for g in model.HostGroups.select().where(
                model.HostGroups.host == self.uuid)), set(('fixture-group', 'fixture-individual')))
            installed = list(model.HostPackagesStatus.select().where(
                model.HostPackagesStatus.host == self.uuid))
            self.assertTrue(any(p.package == 'fixture-individual' and
                                p.explicit_by == 'fixture-operator' for p in installed))
            past = dict(host.padit_transition, expires_at=int(time.time())-1)
            model.Hosts.update(padit_transition=past).where(model.Hosts.uuid == self.uuid).execute()
        self.assertEqual(self.status()['state'], 'confirmed')
        self.assertEqual(self.status()['transition_confirmation'], evidence)
        with open(machine.localpath, 'rb') as stream:
            self.assertEqual(stream.read(), machine_bytes)

    def test_legacy_trace_without_evidence(self):
        self.enroll()
        self.confirm('a'*32)
        with model.WaptDB():
            host = model.Hosts.get_by_id(self.uuid)
            old = dict(host.padit_transition)
            old.pop('confirmation_evidence')
            old.pop('expires_at')
            model.Hosts.update(padit_transition=old).where(model.Hosts.uuid == self.uuid).execute()
        before = self.snapshot()
        status = self.status()
        self.assertEqual(status['state'], 'confirmed')
        self.assertIsNone(status['transition_confirmation'])
        self.assertIsNone(status['expires_at'])
        self.assertEqual(before, self.snapshot())


if __name__ == '__main__':
    unittest.main(verbosity=2)