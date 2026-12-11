from __future__ import print_function

import os
import unittest


def source(path):
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
    with open(os.path.join(root, path), 'r') as stream:
        return stream.read().replace('\r\n', '\n')


class TransitionInnoTest(unittest.TestCase):
    def test_upgrade_uses_classic_process_handling_without_gpo_changes(self):
        agent = source('waptsetup/wapt.iss')
        common = source('waptsetup/common.iss')
        install = agent.split('procedure CurStepChanged', 1)[1]
        self.assertIn("Exec('net', 'stop waptservice'", install)
        self.assertIn('TransitionMode() and not TransitionWaptStopped()', install)
        self.assertIn('CloseApplications=Yes', agent)
        self.assertIn('Check: CleanAgentRuntime()', agent)
        self.assertNotIn('TransitionContentMap', common)
        gpo = next(line for line in common.splitlines() if 'add-upgrade-shutdown' in line)
        self.assertIn('Check: ClassicInstall()', gpo)

    def test_startup_shortcut_rename_applies_to_classic_install_and_transition(self):
        agent = source('waptsetup/wapt.iss')
        common = source('waptsetup/common.iss')
        deletes = agent.split('[InstallDelete]', 1)[1].split('[UninstallRun]', 1)[0]
        self.assertEqual([line for line in deletes.splitlines() if '{commonstartup}' in line], [
            r'Type: files; Name: "{commonstartup}\WAPT tray helper.lnk";',
            r'Type: files; Name: "{commonstartup}\WAPT session setup.lnk";',
        ])
        tray = next(line for line in agent.splitlines() if r'{commonstartup}\PADIT tray helper' in line)
        session = next(line for line in common.splitlines() if r'{commonstartup}\PADIT session setup' in line)
        self.assertIn('Tasks: autorunTray;', tray)
        self.assertIn('Parameters: "session-setup ALL";', session)
        self.assertNotIn('Check:', tray)
        self.assertNotIn('Check:', session)

    def test_vc9_precedes_install_and_private_cleanup_precedes_python(self):
        agent = source('waptsetup/wapt.iss')
        common = source('waptsetup/common.iss')
        vc9 = agent.split('function PrepareVc9', 1)[1].split('function TransitionWaptStopped', 1)[0]
        self.assertLess(vc9.index('if Vc9Available() then Exit'), vc9.index('vcredist_x86.exe'))
        self.assertIn("'/q /norestart'", vc9)
        self.assertIn('NeedsRestart := True', vc9)
        prepare = common.split('function PrepareToInstall', 1)[1].split('function InstallCertCheck', 1)[0]
        self.assertEqual(prepare.count('PrepareVc9(NeedsRestart)'), 2)
        self.assertLess(prepare.rindex('PrepareVc9(NeedsRestart)'), prepare.index('RuntimeCleanupApproved := True'))
        for filename in ('msvcr90.dll', 'msvcp90.dll', 'msvcm90.dll', 'Microsoft.VC90.CRT.manifest'):
            self.assertIn('Type: files; Name: "{app}\\%s"; Check: CleanAgentRuntime()' % filename, agent)
        self.assertIn('BeforeInstall: RequirePrivateVc9Removed', agent)

    def test_prerequisite_restart_preserves_installation_phase(self):
        engine = source('wapttransition/transitionstate.pas')
        boot = engine.rsplit('procedure RunUpgrade;', 1)[1]
        before = boot.index('if Code = PrerequisiteRestartRequired')
        installed = boot.index("Plan.Booleans['installed'] := True")
        after = boot.index('if Code = RestartRequired')
        self.assertLess(before, installed)
        refund = boot[before:installed]
        self.assertIn("if Plan.Get('prerequisite_restart_refunded', False)", refund)
        self.assertIn("Plan.Integers['attempts'] := Plan.Integers['attempts'] - 1", refund)
        self.assertLess(refund.index("Plan.Booleans['prerequisite_restart_refunded'] := True"),
                        refund.index('SaveObject(Root + PlanName, Plan)'))
        self.assertIn('Exit;', refund)
        self.assertLess(installed, after)

    def test_authenticated_upgrade_can_resume_registration_without_inno(self):
        engine = source('wapttransition/transitionstate.pas')
        boot = engine.rsplit('procedure RunUpgrade;', 1)[1]
        self.assertLess(boot.index('HistoricalUpgradeActive'), boot.index("Plan.Integers['attempts'] := "))
        self.assertLess(boot.index('LockVerifiedPayload'), boot.index('RunLockedInstaller(Payload'))
        self.assertLess(boot.index("Plan.Booleans['installed'] := True"), boot.index('confirm-padit-upgrade'))
        self.assertNotIn('RestoreStartup', boot)
        self.assertNotIn('NOCLOSEAPPLICATIONS', boot)
        self.assertIn('/NORESTART', boot)


    def test_onstart_does_not_consult_legacy_boot_guid_fields(self):
        engine = source('wapttransition/transitionstate.pas')
        boot = engine.rsplit('procedure RunUpgrade;', 1)[1]
        self.assertIn('Definition.Triggers.Create(8)', engine)
        self.assertIn('Settings.AllowDemandStart := False', engine)
        self.assertNotIn('prepared_boot', engine)
        self.assertNotIn('last_boot', engine)
        self.assertLess(boot.index('UpgradeLock(Root, True)'), boot.index('DecideUpgrade'))
        self.assertLess(boot.index('RetryExhausted'), boot.index('DecideUpgrade'))
        self.assertIn('Deferred: another PADIT transition operation', boot)
        self.assertIn('Deferred: Inno requires a Windows restart', boot)

    def test_explicit_rearm_reuses_authenticated_plan_and_retained_identity(self):
        engine = source('wapttransition/transitionstate.pas')
        prepare = engine.rsplit('procedure PrepareUpgrade(', 1)[1].split('procedure PublishReceipt', 1)[0]
        self.assertIn('same authenticated upgrade package', prepare)
        self.assertIn('CheckIdentity(Existing)', prepare)
        self.assertIn("Existing.Integers['registration_attempts'] := 0", prepare)
        self.assertIn("Existing.Integers['attempts'] := 0", prepare)
        self.assertNotIn("Existing.Booleans['installed'] := False", prepare)

    def test_target_is_published_before_start_and_register_at_retained_identity(self):
        engine = source('wapttransition/transitionstate.pas')
        target = engine.split('procedure ApplyTarget', 1)[1].split('procedure CleanupPayload', 1)[0]
        self.assertLess(target.index('StopWaptForTargetChange'), target.index('ReplaceFileW'))
        self.assertLess(target.index("Plan.Strings['target_config_sha256'] := Updated"), target.index('ReplaceFileW'))
        boot = engine.rsplit('procedure RunUpgrade;', 1)[1]
        self.assertLess(boot.index('PublishReceipt'), boot.index('ApplyTarget'))
        self.assertLess(boot.index('ApplyTarget'), boot.index('confirm-padit-upgrade'))
        cli = source('wapt-get.py').split("elif action == 'confirm-padit-upgrade'", 1)[1].split("elif action == 'register'", 1)[0]
        self.assertLess(cli.index('(actual_uuid, actual_mode)'), cli.index('service_start('))
        self.assertLess(cli.index('service_start('), cli.index('result = mywapt.register_computer('))
        self.assertIn('TRANSITION_CONFIG_SHA256', source('waptsetup/common.iss'))


if __name__ == '__main__':
    unittest.main()
