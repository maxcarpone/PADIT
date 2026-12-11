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
        self.validate_pair = publication._validate_pair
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

    def verify_fixture(self, directory, digest):
        with open(os.path.join(directory, publication.INVENTORY), 'rb') as stream:
            if stream.read().decode('ascii') != digest:
                raise ValueError('rejected pair')

    def publish(self, payload, inventory=None):
        digest = hashlib.sha256(payload).hexdigest()
        if inventory is None:
            inventory = digest.encode('ascii')
        return publication.publish_agent_pair(self.repo, io.BytesIO(payload), io.BytesIO(inventory))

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

        def validate(directory, digest):
            self.verify_fixture(directory, digest)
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

    @unittest.skipUnless(os.environ.get('PADIT_TEST_SIGNED_AGENT'), 'signed agent fixture required')
    def test_http_publish_signed_agent_and_reject_inconsistent_inventory(self):
        agent = os.environ['PADIT_TEST_SIGNED_AGENT']
        publication._validate_pair = self.validate_pair
        client = self.http_client()
        with open(agent + '.inventory.json', 'rb') as stream:
            inventory = stream.read()

        def upload(raw_inventory):
            with open(agent, 'rb') as executable:
                return client.post('/upload_waptsetup', data={
                    'file': (executable, publication.AGENT),
                    'inventory': (io.BytesIO(raw_inventory), publication.INVENTORY),
                })

        response = upload(inventory)
        self.assertEqual(response.status_code, 200, response.data)
        envelope = json.loads(inventory)
        digest = envelope['agent_sha256']
        self.assertEqual(json.loads(response.data)['generation'], digest)
        generation = os.path.join(self.repo, publication.GENERATIONS, digest)
        self.assertEqual(os.path.normpath(publication.current_agent_directory(self.repo)), generation)

        envelope['agent_sha256'] = '0' * 64
        response = upload(publication._canonical(envelope))
        self.assertEqual(response.status_code, 400)
        self.assertIn(b'Agent inventory does not match the installer', response.data)

        envelope = json.loads(inventory)
        envelope['agent_version'] += '0'
        response = upload(publication._canonical(envelope))
        self.assertEqual(response.status_code, 400)
        self.assertIn(b'Agent PE metadata differs from its inventory', response.data)

        envelope = json.loads(inventory)
        envelope['inventory']['effects'].append({})
        response = upload(publication._canonical(envelope))
        self.assertEqual(response.status_code, 400)
        self.assertIn(b'Agent PE metadata differs from its inventory', response.data)

        self.assertEqual(os.path.normpath(publication.current_agent_directory(self.repo)), generation)
        self.assertEqual(os.listdir(os.path.dirname(generation)), [digest])
        with open(os.path.join(generation, publication.INVENTORY), 'rb') as stream:
            self.assertEqual(stream.read(), inventory)


if __name__ == '__main__':
    unittest.main()
