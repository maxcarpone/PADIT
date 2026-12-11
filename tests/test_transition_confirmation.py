from __future__ import print_function

import os
import sys
import textwrap
import types
import unittest

from test_transition_inno import source


class ConfirmationTest(unittest.TestCase):
    def setUp(self):
        filename = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', 'wapt-get.py'))
        branch = source('wapt-get.py').split("            elif action == 'confirm-padit-upgrade':", 1)[1]
        branch = branch.split("            elif action == 'register':", 1)[0]
        self.action = compile(textwrap.dedent(branch), filename, 'exec')
        self.version = '1.8.3.7802'
        self.exe = os.path.join(os.path.dirname(filename), 'wapt-get.exe')
        self.started = self.closed = self.registered = self.updated = False
        self.clock = 0
        self.responses = []
        self.default_response = (200, None)
        self.reported_version = self.version
        self.error = type('RequestException', (Exception,), {})

        def reply(*args, **kwargs):
            status, value = self.responses.pop(0) if self.responses else self.default_response

            def parse():
                if isinstance(value, Exception):
                    raise value
                return value

            return self.object(status_code=status, json=parse)

        fake_sys = self.object(platform='win32', getfilesystemencoding=lambda: 'ascii')
        helpers = self.object(running_as_system=lambda: True, get_file_properties=self.properties,
                              service_is_running=lambda name: False, service_start=self.start)
        port_config = self.object(has_option=lambda *args: False)
        agent = self.object(forced_uuid='test-uuid', private_dir=os.path.dirname(filename),
                            dbpath=os.path.join(os.path.dirname(filename), 'wapt.sqlite'),
                            migration_id=lambda: 'receipt', config=port_config, read_param=self.read_param,
                            register_computer=self.register, update_server_status=self.update)
        self.namespace = dict(__file__=filename, sys=fake_sys, setuphelpers=helpers, os=os, mywapt=agent,
                              args=['confirm-padit-upgrade', self.version, 'test-uuid', 'configured',
                                    os.path.join(agent.private_dir, 'test-uuid.pem'), agent.dbpath])
        self.patch_module('requests', Session=lambda: self.object(get=reply, close=self.close),
                          RequestException=self.error)
        self.patch_module('time', time=lambda: self.clock, sleep=self.sleep)

    def object(self, **attributes):
        obj = types.ModuleType('fixture')
        obj.__dict__.update(attributes)
        return obj

    def patch_module(self, name, **attributes):
        previous = sys.modules.get(name)
        self.addCleanup(self.restore_module, name, previous)
        sys.modules[name] = self.object(**attributes)

    @staticmethod
    def restore_module(name, previous):
        if previous is None:
            del sys.modules[name]
        else:
            sys.modules[name] = previous

    def properties(self, path):
        self.assertEqual(path, self.exe)
        self.assertFalse(self.started)
        return {'FileVersion': self.reported_version} if self.reported_version else {}

    def start(self, name, timeout):
        self.assertEqual((name, timeout), ('WAPTService', 30))
        self.started = True

    def close(self):
        self.closed = True

    def sleep(self, seconds):
        self.assertFalse(self.registered)
        self.clock += seconds

    def register(self):
        self.assertTrue(self.closed)
        self.registered = True
        return {'success': True}

    def update(self, force):
        self.assertTrue(force)
        self.assertTrue(self.registered)
        self.updated = True

    def read_param(self, name):
        self.assertEqual(name, 'padit_migration_inventory')
        return 'receipt' if self.updated else None

    def run_confirmation(self):
        eval(self.action, self.namespace)

    def test_confirms_with_native_version_and_ready_service(self):
        self.responses = [(200, {'pending': []})]
        self.run_confirmation()
        self.assertEqual(self.clock, 0)
        self.assertTrue(self.updated)

    def test_retries_null_and_other_unready_responses(self):
        self.responses = [(200, None), (200, ['pending']), (503, None),
                          (200, ValueError('bad JSON')), (200, {'pending': []})]
        self.run_confirmation()
        self.assertEqual(self.clock, 4)
        self.assertTrue(self.updated)

    def test_null_until_deadline_has_readiness_diagnostic(self):
        with self.assertRaisesRegexp(RuntimeError, 'tasks.json has no task status'):
            self.run_confirmation()
        self.assertEqual(self.clock, 30)
        self.assertTrue(self.closed)
        self.assertFalse(self.registered)

    def test_missing_and_mismatched_version_refused_before_starting_service(self):
        for version in (None, '1.8.3.7801'):
            self.reported_version = version
            with self.assertRaisesRegexp(RuntimeError, 'does not match expected version'):
                self.run_confirmation()
            self.assertFalse(self.started)
            self.assertFalse(self.registered)


if __name__ == '__main__':
    unittest.main()
