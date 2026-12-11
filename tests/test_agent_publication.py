from __future__ import absolute_import

import ast
import ctypes
import hashlib
import io
import json
import os
import shutil
import tempfile
import threading
import time
import unittest

import pefile
from contextlib import contextmanager

from flask import Flask, Response, request, send_from_directory
from werkzeug.utils import secure_filename

from waptserver import agent_publication as publication


class WindowsSelector(object):
    """Test adapter for hosts without Linux symlinks or flock.

    On Linux the tests exercise the production filesystem primitives directly.
    """
    name = 'posix'

    def __init__(self):
        self.selector_lock = threading.Lock()

    def __getattr__(self, attr):
        return getattr(os, attr)

    def symlink(self, target, link):
        with open(link, 'w') as stream:
            stream.write(target)

    def readlink(self, link):
        with self.selector_lock:
            with open(link) as stream:
                return stream.read()

    def rename(self, source, target):
        if not target.endswith(publication.CURRENT):
            return os.rename(source, target)
        with self.selector_lock:
            kernel = ctypes.windll.kernel32
            if not kernel.MoveFileExW(type(u'')(source), type(u'')(target), 1):
                raise ctypes.WinError()


class AgentPublicationTest(unittest.TestCase):
    def setUp(self):
        self.repo = tempfile.mkdtemp(prefix='agent-publication-')
        self.addCleanup(shutil.rmtree, self.repo)
        self.replace('_validate_pair', self.verify_fixture)
        if os.name == 'nt':
            mutex = threading.Lock()

            @contextmanager
            def lock(path):
                with mutex:
                    yield

            self.replace('os', WindowsSelector())
            self.replace('_publication_lock', lock)
            self.replace('_sync_directory', lambda path: None)

    def replace(self, name, value):
        self.addCleanup(setattr, publication, name, getattr(publication, name))
        setattr(publication, name, value)

    def verify_fixture(self, directory, digest, signing_certificate, signing_ca, timestamp_ca):
        with open(os.path.join(directory, publication.INVENTORY), 'rb') as stream:
            if stream.read().decode('ascii') != digest:
                raise ValueError('rejected pair')

    def publish(self, payload, inventory=None):
        digest = hashlib.sha256(payload).hexdigest()
        if inventory is None:
            inventory = digest.encode('ascii')
        return publication.publish_agent_pair(self.repo, io.BytesIO(payload), io.BytesIO(inventory), None, None, None)

    def assert_pair(self, directory, content):
        with open(os.path.join(directory, publication.AGENT), 'rb') as stream:
            self.assertEqual(stream.read(), content)
        with open(os.path.join(directory, publication.INVENTORY), 'rb') as stream:
            self.assertEqual(stream.read().decode('ascii'), hashlib.sha256(content).hexdigest())

    def test_refused_validation_leaves_current_pair_and_generation_unchanged(self):
        self.publish(b'first')
        with self.assertRaises(ValueError):
            self.publish(b'bad', b'invalid')
        self.assert_pair(publication.current_agent_directory(self.repo), b'first')
        self.assertEqual(len(os.listdir(os.path.join(self.repo, publication.GENERATIONS))), 1)

    def test_concurrent_publications_leave_one_current_and_both_pairs_complete(self):
        gate, first_ready = threading.Event(), threading.Event()
        results, errors = [], []

        def validate(directory, digest, cert, ca, tsa):
            self.verify_fixture(directory, digest, cert, ca, tsa)
            if digest == hashlib.sha256(b'first').hexdigest():
                first_ready.set()
                if not gate.wait(5):
                    raise RuntimeError('second publication did not reach validation')
            else:
                gate.set()

        publication._validate_pair = validate

        def send(payload):
            try:
                results.append(self.publish(payload))
            except Exception as error:
                errors.append(error)

        threads = [threading.Thread(target=send, args=(data,)) for data in (b'first', b'second')]
        threads[0].start()
        self.assertTrue(first_ready.wait(5))
        threads[1].start()
        for thread in threads:
            thread.join(10)
            self.assertFalse(thread.is_alive())
        self.assertEqual(errors, [])
        self.assertEqual(len(results), 2)
        for data in (b'first', b'second'):
            digest = hashlib.sha256(data).hexdigest()
            self.assert_pair(os.path.join(self.repo, publication.GENERATIONS, digest), data)
        self.assertIn(os.path.basename(publication.current_agent_directory(self.repo)), results)

    def test_download_started_before_switch_finishes_on_the_old_generation(self):
        self.publish(b'first')
        old = publication.current_agent_directory(self.repo)
        with open(os.path.join(old, publication.AGENT), 'rb') as stream:
            self.assertEqual(stream.read(2), b'fi')
            self.publish(b'second')
            self.assertEqual(stream.read(), b'rst')
        self.assert_pair(old, b'first')
        self.assert_pair(publication.current_agent_directory(self.repo), b'second')

    def test_retention_rejects_growth_instead_of_removing_a_recent_generation(self):
        self.replace('MAX_GENERATIONS', 2)
        first = self.publish(b'first')
        self.publish(b'second')
        with self.assertRaises(ValueError):
            self.publish(b'third')
        first_dir = os.path.join(self.repo, publication.GENERATIONS, first)
        self.assert_pair(first_dir, b'first')
        aged = time.time() - publication.RETENTION_SECONDS - 60
        os.utime(first_dir, (aged, aged))
        self.publish(b'third')
        self.assertFalse(os.path.exists(first_dir))
        self.assert_pair(publication.current_agent_directory(self.repo), b'third')

    def http_client(self):
        # Exercise the actual small Flask views without starting PostgreSQL or Socket.IO.
        path = os.path.join(os.path.dirname(__file__), '..', 'waptserver', 'server.py')
        with open(path, 'rb') as stream:
            module = ast.parse(stream.read(), path)
        names = ('upload_waptsetup', 'get_wapt_package', 'get_wapt_agent_generation')
        views = [node for node in module.body if isinstance(node, ast.FunctionDef) and node.name in names]
        self.assertEqual(len(views), len(names))
        for view in views:
            view.decorator_list = []
        module.body = views
        app = Flask(__name__)
        app.conf = dict(wapt_folder=self.repo)
        scope = dict(app=app, request=request, Response=Response, os=os, ujson=json,
                     send_from_directory=send_from_directory, secure_filename=secure_filename,
                     repositories=None)
        for name in ('AGENT', 'INVENTORY', 'GENERATIONS', 'HASH', 'publish_agent_pair', 'current_agent_directory'):
            scope[name] = getattr(publication, name)
        eval(compile(module, path, 'exec'), scope)
        app.add_url_rule('/upload_waptsetup', view_func=scope['upload_waptsetup'], methods=['POST'])
        app.add_url_rule('/wapt/<input_package_name>', view_func=scope['get_wapt_package'])
        app.add_url_rule('/wapt/agent-generations/<generation>/<filename>',
                         view_func=scope['get_wapt_agent_generation'])
        return app.test_client()

    def test_http_pair_required_and_historical_urls_remain_readable(self):
        client = self.http_client()
        with open(os.path.join(self.repo, publication.AGENT), 'wb') as stream:
            stream.write(b'legacy')
        url = '/wapt/' + publication.AGENT
        self.assertEqual(client.get(url).data, b'legacy')
        response = client.post('/upload_waptsetup', data={'file': (io.BytesIO(b'incomplete'), publication.AGENT)})
        self.assertEqual(response.status_code, 400)
        self.assertEqual(client.get(url).data, b'legacy')
        bad = client.post('/upload_waptsetup', data={
            'file': (io.BytesIO(b'bad'), publication.AGENT),
            'inventory': (io.BytesIO(b'invalid'), publication.INVENTORY),
        })
        self.assertEqual(bad.status_code, 400)
        self.assertEqual(client.get(url).data, b'legacy')
        digest = hashlib.sha256(b'pair').hexdigest()
        result = client.post('/upload_waptsetup', data={
            'file': (io.BytesIO(b'pair'), publication.AGENT),
            'inventory': (io.BytesIO(digest.encode('ascii')), publication.INVENTORY),
        })
        self.assertEqual(result.status_code, 200)
        self.assertEqual(client.get(url).data, b'pair')
        self.assertEqual(client.get(url + '.inventory.json').data, digest.encode('ascii'))
        self.publish(b'next')
        self.assertEqual(client.get(url).data, b'next')
        self.assertEqual(client.get('/wapt/agent-generations/%s/%s' % (digest, publication.AGENT)).data, b'pair')


class AgentAuthenticodeTest(unittest.TestCase):
    @unittest.skipUnless(os.environ.get('PADIT_TEST_SIGNED_AGENT') and
                         os.environ.get('PADIT_TEST_AGENT_SIGNER') and
                         os.environ.get('PADIT_TEST_AGENT_SIGNING_CA'), 'CA-signed agent fixture required')
    def test_signed_pair_and_tampered_pe_with_recomputed_envelope(self):
        agent = os.environ['PADIT_TEST_SIGNED_AGENT']
        signer = os.environ['PADIT_TEST_AGENT_SIGNER']
        signing_ca = os.environ['PADIT_TEST_AGENT_SIGNING_CA']
        timestamp_ca = os.environ.get('PADIT_TEST_TSA_CA', signing_ca)
        verifier = os.environ.get('PADIT_TEST_VERIFIER')
        if verifier:
            original = publication.subprocess.check_output
            self.addCleanup(setattr, publication.subprocess, 'check_output', original)

            def portable(argv, **kwargs):
                self.assertEqual(argv[0], '/usr/bin/osslsigncode')
                return original([verifier] + argv[1:], **kwargs)

            publication.subprocess.check_output = portable
        directory = tempfile.mkdtemp(prefix='agent-authenticode-')
        self.addCleanup(shutil.rmtree, directory)
        exe = os.path.join(directory, publication.AGENT)
        inventory = os.path.join(directory, publication.INVENTORY)
        shutil.copyfile(agent, exe)
        shutil.copyfile(agent + '.inventory.json', inventory)
        with open(inventory, 'rb') as stream:
            envelope = json.load(stream)
        publication._validate_pair(directory, envelope['agent_sha256'], signer, signing_ca, timestamp_ca)

        with self.assertRaisesRegexp(ValueError, 'trust is not configured'):
            publication._validate_pair(directory, envelope['agent_sha256'], signer, None, timestamp_ca)

        records = []
        handler = publication.logging.Handler()
        handler.emit = records.append
        logger = publication.logging.getLogger(publication.__name__)
        logger.addHandler(handler)
        self.addCleanup(logger.removeHandler, handler)
        with self.assertRaisesRegexp(ValueError, 'Authenticode verification failed'):
            publication._validate_pair(directory, envelope['agent_sha256'], signer, signer, timestamp_ca)
        self.assertIn('unable to get local issuer certificate', records[-1].getMessage().lower())

        pe = pefile.PE(exe, fast_load=True)
        try:
            section = next(section for section in pe.sections if section.Name.startswith(b'.text'))
            offset = section.PointerToRawData + 16
        finally:
            pe.close()
        with open(exe, 'r+b') as stream:
            stream.seek(offset)
            byte = stream.read(1)
            stream.seek(offset)
            stream.write(bytearray([ord(byte) ^ 1]))
            stream.seek(0)
            envelope['agent_sha256'] = hashlib.sha256(stream.read()).hexdigest()
        with open(inventory, 'wb') as stream:
            stream.write(publication._canonical(envelope))
        with self.assertRaisesRegexp(ValueError, 'Authenticode verification failed'):
            publication._validate_pair(directory, envelope['agent_sha256'], signer, signing_ca, timestamp_ca)


if __name__ == '__main__':
    unittest.main()
