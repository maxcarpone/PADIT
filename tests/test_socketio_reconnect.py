# -*- coding: utf-8 -*-
"""Run with the 7792 waptpython.exe -B, passing its installation directory."""
from __future__ import print_function

import imp
import logging
import os
import struct
import sys
import threading
import unittest
from urlparse import parse_qs, urlsplit

if __name__ != '__main__':
    raise unittest.SkipTest('Run explicitly with the 7792 Windows product runtime')
baseline = '--baseline' in sys.argv
if baseline:
    sys.argv.remove('--baseline')
if len(sys.argv) != 2:
    raise SystemExit('Usage: waptpython.exe -B test_socketio_reconnect.py PRODUCT_ROOT')
runtime = os.path.abspath(sys.argv.pop())
sys.path[:0] = [runtime, os.path.join(runtime, 'Lib'),
                os.path.join(runtime, 'Lib', 'site-packages')]

import requests
import socketIO_client
from socketIO_client import logs, transports
import waptservice.waptservice_socketio as installed_service

candidate = os.path.join(os.path.dirname(__file__), '..', 'waptservice',
                         'waptservice_socketio.py')
service = installed_service if baseline else imp.load_source('socketio_reconnect_candidate', candidate)

MARKER = 'fixture-token-value'


class StopFixture(BaseException):
    pass


class Config(object):
    config_filename = 'fixture.ini'
    websockets_host = 'fixture.invalid'
    websockets_proto = 'https'
    websockets_port = 443
    websockets_root = 'socket.io'
    websockets_verify_cert = True
    websockets_request_timeout = 15000
    websockets_ping = 10
    websockets_hurry_interval = 1
    websockets_retry_delay = 60
    websockets_check_config_interval = 120
    waptserver = type('Server', (), {'proxies': {}})()

    def __init__(self):
        self.changed = False

    def reload_if_updated(self):
        changed, self.changed = self.changed, False
        return changed


class CapturedLog(logging.Handler):
    def __init__(self):
        logging.Handler.__init__(self)
        self.messages = []

    def emit(self, record):
        self.messages.append(record.getMessage())


class Fixture(object):
    def __init__(self, mode):
        self.mode = mode
        self.clock = 0
        self.sleeps = []
        self.token_requests = 0
        self.openings = []
        self.accepted = []
        self.pongs = []
        self.tasks = []
        self.threads = []
        self.sessions = {}
        self.closed = set()
        self.reloads = 0
        self.config = Config()
        self.workers_before = set(threading.enumerate())
        self.worker_counts = []
        self.pending_task = threading.Event()
        self.task_release = threading.Event()
        self.heartbeat_posts = {}
        self.close_posts = []
        self.deferred_cleanup = 0
        self.events = self if mode == 'worker task' else None

    def last_event_id(self):
        self.pending_task.set()
        if not self.task_release.wait(5):
            raise AssertionError('Previous task was not released')
        return 2

    def tasks_status(self):
        return {'fixture_ack': True}

    def time(self):
        return self.clock

    def sleep(self, seconds):
        self.sleeps.append(seconds)
        self.clock += seconds
        limit = {'repeated refusal': 3, 'worker cycles': 31}.get(self.mode, 6)
        if self.sleeps.count(self.config.websockets_retry_delay) >= limit:
            raise StopFixture()

    def wapt(self, **kwargs):
        return Identity(self)

    def send(self, session, request):
        url = urlsplit(request.url)
        query = parse_qs(url.query)
        assert url.hostname in ('fixture.invalid', 'changed.fixture.invalid')
        assert query['transport'] == ['polling']
        if 'sid' not in query:
            if self.mode == 'blocked heartbeat' and self.heartbeat_posts:
                previous, (started, release, heartbeat) = self.heartbeat_posts.popitem()
                assert previous not in self.closed and heartbeat.is_alive()
                assert previous not in self.close_posts
                self.deferred_cleanup += 1
                release.set()
                heartbeat.join(2)
                assert not heartbeat.is_alive(), 'Old heartbeat did not exit after releasing its POST'
            if self.mode == 'worker task' and self.openings:
                assert self.pending_task.is_set()
                self.task_release.set()
                self.pool.wait_completion()
            if self.mode in ('worker task', 'worker cycles'):
                self.worker_counts.append(sum(
                    isinstance(thread, service.Worker) and thread not in self.workers_before
                    for thread in threading.enumerate()))
            assert set(self.sessions) == self.closed, 'Previous HTTP session still open'
            assert not any(thread.is_alive() for thread in self.threads), 'Previous heartbeat still alive'
            token = query.get('token', [None])[0]
            assert token is not None, 'Opening Engine.IO without a token'
            logging.getLogger('urllib3.connectionpool').debug('Request %s', request.url)
            self.sessions[session] = Wire(self, token, session)
            self.openings.append((self.clock, token, url.hostname))
            if self.mode == 'network' and len(self.openings) == 1:
                raise requests.exceptions.ConnectionError('Connection failed: ' + request.url)
        wire = self.sessions[session]
        response = requests.Response()
        response.status_code = 200
        if request.method == 'POST':
            data = request.body.tobytes() if hasattr(request.body, 'tobytes') else request.body
            assert 'fixture_ack' not in data, 'An old task replied after reconnecting'
            if list(transports.decode_engineIO_content(data))[0][0] == 1:
                self.close_posts.append(session)
            if (self.mode == 'blocked heartbeat' and len(self.openings) <= 3 and
                    isinstance(threading.current_thread(), socketIO_client.HeartbeatThread)):
                started, release = wire.post_started, wire.post_release
                self.heartbeat_posts[session] = (started, release, threading.current_thread())
                started.set()
                if not release.wait(5):
                    raise AssertionError('Heartbeat fixture POST was not released')
            if 'wapt_pong' in data:
                assert wire.accepted, 'Pong sent before namespace acceptance'
                self.pongs.append(wire.token)
            response._content = 'ok'
        else:
            raw = wire.receive()
            response._content = bytes(transports.encode_engineIO_content(
                [(int(raw[0]), raw[1:])]))
        return response

    def add_task(self, task):
        self.tasks.append(task)
        return type('TaskResult', (), {'as_dict': lambda self: {}})()


class Identity(object):
    host_uuid = 'fixture-host'

    def __init__(self, fixture):
        self.fixture = fixture

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        pass

    def reload_config_if_updated(self):
        self.fixture.reloads += 1

    def get_auth_token(self, purpose):
        f = self.fixture
        f.token_requests += 1
        if f.token_requests == 1 and f.mode in ('unknown UUID', 'certificate mismatch'):
            raise RuntimeError(f.mode + ' ' + MARKER)
        return '%s-%s' % (MARKER, f.token_requests)

    def get_host_certificate_filename(self):
        return __file__

    def get_host_key_filename(self):
        return __file__


class Wire(object):
    def __init__(self, fixture, token, session):
        self.fixture = fixture
        self.token = token
        self.session = session
        self.post_started = threading.Event()
        self.post_release = threading.Event()
        self.step = 0
        self.accepted = False

    def receive(self):
        f = self.fixture
        self.step += 1
        if self.step == 1:
            return '0{"sid":"fixture","upgrades":[],"pingInterval":25000,"pingTimeout":5000}'
        if self.step == 2:
            if f.mode == 'blocked heartbeat' and len(f.openings) <= 3:
                assert self.post_started.wait(2), 'Heartbeat POST did not start'
                return '44'
            if f.mode == 'worker cycles':
                return '44'
            if (f.mode == 'repeated refusal' or
                    (f.mode == 'expired' and len(f.openings) > 1 and self.token == MARKER + '-1')):
                return '44'
            self.accepted = True
            f.accepted.append(self.token)
            return '40'
        if self.step == 3:
            if f.mode == 'worker task' and len(f.openings) == 1:
                return '421["get_tasks_status",{"uuid":"fixture-host","last_event_id":1}]'
            if f.mode == 'expired' and len(f.openings) == 1:
                raise requests.exceptions.ConnectionError('Disconnected: ?token=' + self.token)
            if f.mode == 'force reconnect' and len(f.openings) == 1:
                return '42["wapt_force_reconnect"]'
            if f.mode == 'remote action':
                return '42["wapt_trigger_update_status",{}]'
            if f.mode == 'configuration' and len(f.openings) == 1:
                f.config.websockets_host = 'changed.fixture.invalid'
                f.config.changed = True
        if self.step == 4 and f.mode == 'worker task' and len(f.openings) == 1:
            assert f.pending_task.wait(2), 'Remote action did not start on a worker'
            raise requests.exceptions.ConnectionError('Fixture transport disconnected')
        f.clock += 31
        if f.clock > 260:
            raise StopFixture()
        raise requests.exceptions.Timeout('Fixture poll timed out')


class ReconnectTests(unittest.TestCase):
    def exercise(self, mode):
        f = Fixture(mode)
        patched = []

        def replace(obj, name, value):
            patched.append((obj, name, getattr(obj, name)))
            setattr(obj, name, value)

        replace(service, 'Wapt', f.wapt)
        replace(service, 'WaptServiceConfig', lambda path: f.config)
        replace(service, 'time', f)
        replace(logs, 'time', f)
        replace(transports, 'time', f)
        replace(requests.Session, 'send', lambda session, request, **kw: f.send(session, request))
        close = requests.Session.close

        def record_close(session):
            if session in f.sessions:
                f.closed.add(session)
            return close(session)

        replace(requests.Session, 'close', record_close)
        start = socketIO_client.HeartbeatThread.start

        def record_start(thread):
            f.threads.append(thread)
            start(thread)

        replace(socketIO_client.HeartbeatThread, 'start', record_start)
        root_logger = logging.getLogger()
        previous_level = root_logger.level
        capture = CapturedLog()
        root_logger.setLevel(logging.DEBUG)
        root_logger.addHandler(capture)
        try:
            client = service.WaptSocketIOClient(task_manager=f)
            if mode == 'worker task':
                f.pool = client.remote_call_pool
            with self.assertRaises(StopFixture):
                client.run()
            self.assertIsNone(client.socketio_client)
            self.assertTrue(f.openings)
            self.assertEqual(set(f.sessions), f.closed)
            self.assertTrue(all(not thread.is_alive() for thread in f.threads))
            self.assertTrue(all('token' not in session.params for session in f.sessions))
            self.assertFalse(any(MARKER in msg for msg in capture.messages))
            self.assertTrue(any('[redacted]' in msg for msg in capture.messages))
        finally:
            f.task_release.set()
            for wire in f.sessions.values():
                wire.post_release.set()
            root_logger.removeHandler(capture)
            root_logger.setLevel(previous_level)
            for obj, name, original in reversed(patched):
                setattr(obj, name, original)
        return f

    def test_unknown_uuid(self):
        f = self.exercise('unknown UUID')
        self.assertEqual(f.token_requests, 2)
        self.assertEqual(f.openings[0][0], 60)
        self.assertEqual(f.accepted, [MARKER + '-2'])

    def test_certificate_mismatch(self):
        f = self.exercise('certificate mismatch')
        self.assertEqual(f.token_requests, 2)
        self.assertEqual(f.openings[0][0], 60)
        self.assertEqual(f.accepted, [MARKER + '-2'])

    def test_reconnect_after_expiration(self):
        f = self.exercise('expired')
        self.assertEqual(f.token_requests, 2)
        self.assertEqual(f.accepted, [MARKER + '-1', MARKER + '-2'])

    def test_registered_host(self):
        f = self.exercise('normal')
        self.assertEqual(f.token_requests, 1)
        self.assertTrue(f.pongs)

    def test_network_recovery(self):
        f = self.exercise('network')
        self.assertEqual(f.token_requests, 2)
        self.assertEqual(f.openings[1][0], 60)
        self.assertEqual(f.accepted, [MARKER + '-2'])

    def test_repeated_refusal(self):
        f = self.exercise('repeated refusal')
        self.assertEqual(f.token_requests, 3)
        self.assertEqual([attempt[0] for attempt in f.openings], [0, 60, 120])
        self.assertEqual(f.accepted, [])
        self.assertEqual(f.pongs, [])

    def test_configuration_change(self):
        f = self.exercise('configuration')
        self.assertEqual(f.reloads, 1)
        self.assertEqual([attempt[2] for attempt in f.openings],
                         ['fixture.invalid', 'changed.fixture.invalid'])

    def test_server_forced_reconnect(self):
        f = self.exercise('force reconnect')
        self.assertEqual(f.accepted, [MARKER + '-1', MARKER + '-2'])

    def test_authenticated_remote_action(self):
        f = self.exercise('remote action')
        self.assertEqual(len(f.tasks), 1)
        self.assertEqual(f.tasks[0].created_by, 'waptservice')


    def test_worker_count_after_thirty_reconnects(self):
        f = self.exercise('worker cycles')
        self.assertEqual(len(f.openings), 31)
        self.assertEqual(f.worker_counts, [5] * 31)
        self.assertEqual(len(f.closed), 31)

    def test_worker_task_survives_reconnection(self):
        f = self.exercise('worker task')
        self.assertEqual(f.accepted, [MARKER + '-1', MARKER + '-2'])
        self.assertEqual(f.worker_counts, [5, 5])
        self.assertTrue(f.task_release.is_set())

    def test_blocked_heartbeat_across_successive_reconnects(self):
        f = self.exercise('blocked heartbeat')
        self.assertEqual(f.deferred_cleanup, 3)
        self.assertEqual(len(f.openings), 4)
        self.assertEqual(len(f.closed), 4)
        self.assertEqual(f.accepted, [MARKER + '-4'])


if __name__ == '__main__':
    print('Python %s (%s bits), %s' %
          (sys.version.split()[0], struct.calcsize('P') * 8, socketIO_client.__version__))
    unittest.main(verbosity=2)
