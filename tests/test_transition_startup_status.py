from __future__ import print_function

import json
import os
import sqlite3
import subprocess
import sys
import tempfile
import unittest


TEMPLATE = os.path.abspath(os.path.join(os.path.dirname(__file__), '..',
                                       'templates', 'padit_transition_setup.py'))


@unittest.skipUnless(sys.platform == 'win32' and sys.version_info[0] == 2,
                     'Requires the historical Windows Python runtime')
class HistoricalStartupStatusTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.mkdtemp(prefix='padit-startup-status-')
        self.db = os.path.join(self.temp, 'fixture.sqlite')
        self.snapshot = os.path.join(self.temp, 'historical.json')
        self.connection = sqlite3.connect(self.db)
        self.connection.executescript(
            'CREATE TABLE wapt_params (name, value, ptype, create_date);'
            'CREATE TABLE wapt_localstatus (id INTEGER PRIMARY KEY, package, version, install_status);')
        with open(self.snapshot, 'w') as stream:
            json.dump(dict(database_path=self.db, preparation_row_id=17,
                           preparation_package='fixture-transition', preparation_version='7793-1'), stream)

    def tearDown(self):
        self.connection.close()
        os.remove(self.db)
        os.remove(self.snapshot)
        os.rmdir(self.temp)

    def status(self, value):
        self.connection.execute('DELETE FROM wapt_localstatus')
        if value is not None:
            self.connection.execute('INSERT INTO wapt_localstatus VALUES(17,?,?,?)',
                                    ('fixture-transition', '7793-1', value))
        self.connection.commit()
        child = subprocess.Popen([sys.executable, '-B', '-E', TEMPLATE, '--verify-package-ok', self.snapshot],
                                 stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        _, diagnostic = child.communicate()
        return child.returncode, diagnostic

    def test_exact_ok(self):
        code, diagnostic = self.status('OK')
        self.assertEqual(code, 0, diagnostic)

    def test_known_not_ok(self):
        for value in ('ERROR', 'RUNNING', None):
            code, diagnostic = self.status(value)
            self.assertEqual(code, 3, diagnostic)
            self.assertIn('did not finish with OK', diagnostic)

    def test_sql_failure_is_not_definitive_status(self):
        self.connection.execute('ALTER TABLE wapt_params RENAME TO inaccessible_params')
        self.connection.commit()
        code, diagnostic = self.status('OK')
        self.assertEqual(code, 1, diagnostic)
        self.assertIn('query could not be prepared', diagnostic)



class StartupReportSourceTest(unittest.TestCase):
    def source(self, name):
        path = os.path.join(os.path.dirname(TEMPLATE), '..', 'wapttransition', name)
        with open(path, 'r') as stream:
            return stream.read().replace('\r\n', '\n')

    def test_lock_timeout_does_not_consume_relay(self):
        handler = self.source('wapttransition.lpr').split('procedure HandleStagedPayload;', 1)[1]
        handler = handler.split('procedure HandlePreparation;', 1)[0]
        acquire, remainder = handler.split('Store := TTransitionStore.Create', 1)
        self.assertIn('Root, False)', acquire)
        timeout = remainder.split('on E: ETransitionLockTimeout do', 1)[1]
        timeout = timeout.split('    end;\n  end', 1)[0]
        self.assertIn('ExitCode := RelayStartupDeferredCode', timeout)
        self.assertIn('Exit;', timeout)
        self.assertNotIn('BeginHistoricalRelayAttempt', timeout)
        self.assertNotIn('RecordManagedRelayTimeout', timeout)
        verified = handler.split('else if Store.StartupReadyAtBoot', 1)[1]
        self.assertIn('BeginHistoricalRelayAttempt', verified)

    def test_deployment_suspends_and_verifies_before_arming_boot_relay(self):
        state = self.source('transitionstate.pas')
        arm = state.split('procedure TTransitionStore.ArmPreparedStartupRelay', 1)[1]
        arm = arm.split('procedure TTransitionStore.SetStartupSuspended', 1)[0]
        self.assertLess(arm.index('PrepareStartupBackup(Data)'), arm.index('try'))
        prepare, failure = arm.split('except', 1)
        self.assertLess(prepare.index('WaitForHistoricalUpgrade'),
                        prepare.index('SetStartupSuspended(True, False)'))
        self.assertLess(prepare.index('SetStartupSuspended(True, False)'),
                        prepare.index('RequireStartupSuspension(Data, False)'))
        self.assertLess(prepare.index('RequireStartupSuspension(Data, False)'),
                        prepare.index('ScheduleHistoricalRelay('))
        self.assertLess(failure.index('RestoreStartup;'), failure.index('raise;'))

    def test_conflict_and_unhealthy_runtime_defer_before_claim(self):
        state = self.source('transitionstate.pas')
        preboot = state.split('function TTransitionStore.StartupReadyAtBoot', 1)[1]
        preboot = preboot.split('procedure TTransitionStore.RequireStagedRelayImage', 1)[0]
        self.assertLess(preboot.index('WaitForHistoricalUpgrade(Deadline, False)'),
                        preboot.index('CheckRelayInactivity(Data, Deadline)'))
        report = preboot.rsplit('except', 1)[1]
        self.assertIn('Exit(False)', report)
        handler = self.source('wapttransition.lpr').split('else if Store.StartupReadyAtBoot', 1)[1]
        self.assertIn('BeginHistoricalRelayAttempt', handler.split('else ExitCode := RelayStartupDeferredCode', 1)[0])
        self.assertIn('else ExitCode := RelayStartupDeferredCode', handler)

    def test_prepare_probes_before_snapshot_and_reuses_deadline(self):
        with open(TEMPLATE, 'r') as stream:
            template = stream.read()
        snapshot = template.split('def prepare(engine, digest):', 1)[1]
        self.assertLess(snapshot.index('before_snapshot(engine)'), snapshot.index('collect_historical_snapshot'))
        hook = template.split('def install():', 1)[1]
        self.assertEqual(hook.count('ticks() + 5 * 60 * 1000'), 1)
        self.assertIn("'--check-historical-upgrade', deadline", hook)
        self.assertIn("'--program-historical-relay', transition_id, deadline", hook)

    def test_install_checks_suspension_without_trying_to_move_links(self):
        state = self.source('transitionstate.pas')
        install = state.split('function TTransitionStore.InstallApprovedPayload', 1)[1]
        install = install.split('function TTransitionStore.RunFixtureOrchestrator', 1)[0]
        self.assertLess(install.index('RequireStartupSuspension(Data, True)'),
                        install.index('Marker := OpenStorageFile'))
        self.assertIn('on E: EStartupNotSuspended do raise;', install)
        self.assertNotIn('SetStartupSuspended', install)
        verifier = state.split('procedure TTransitionStore.RequireStartupSuspension', 1)[1]
        verifier = verifier.split('function TTransitionStore.StartupReadyAtBoot', 1)[0]
        self.assertIn('SetStartupSuspended(True, Quiesce, True)', verifier)
        self.assertIn('raise EStartupNotSuspended', verifier)

if __name__ == '__main__':
    unittest.main(verbosity=2)
