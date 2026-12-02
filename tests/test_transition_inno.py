"""Static checks for effects reserved to classic Inno Setup installs."""
import os
import re
import unittest


SETUP = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'waptsetup')


def recipe(name):
    with open(os.path.join(SETUP, name), 'rb') as source:
        return source.read().decode('latin-1')


class TransitionInnoTest(unittest.TestCase):
    def assert_classic_entries(self, section, fragment, count=1, criteria=()):
        entries = [line for line in section.splitlines()
                   if not line.lstrip().startswith(';') and fragment in line]
        self.assertEqual(len(entries), count, entries)
        for line in entries:
            self.assertRegexCompat(line, r';\s*Check:\s*ClassicInstall\(\)\s*;?\s*$')
            for criterion in criteria:
                self.assertIn(criterion, line)

    def assertRegexCompat(self, text, pattern):
        self.assertIsNotNone(re.search(pattern, text), text)

    def test_transition_excludes_classic_effects_and_keeps_classic_filters(self):
        agent = recipe('wapt.iss')
        run = agent.split('[Run]', 1)[1].split('[Icons]', 1)[0]
        icons = agent.split('[Icons]', 1)[1].split('[Tasks]', 1)[0]
        files = agent.split('[Files]', 1)[1].split('[Dirs]', 1)[0]
        self.assert_classic_entries(run, 'Description: "{cm:SetupACL}"', count=3,
                                    criteria=('Flags: runhidden',))
        self.assertEqual(sum('MinVersion: 6.1' in line for line in run.splitlines()
                             if 'Description: "{cm:SetupACL}"' in line), 2)
        self.assert_classic_entries(run, 'StatusMsg: "{cm:InstallingWAPTservice}"',
                                    criteria=('Tasks:installService',))
        self.assert_classic_entries(run, 'StatusMsg: "{cm:UnregisterWaptService}"',
                                    criteria=('Tasks: not installService',))
        self.assert_classic_entries(icons, r'{commonstartup}\PADIT tray helper',
                                    criteria=('Tasks: autorunTray', 'excludefromshowinnewinstall'))
        self.assert_classic_entries(files, r'cache\icons\unknown.png',
                                    criteria=(r'DestDir: "{app}\cache\icons"',))
        self.assertRegexCompat(agent, r'function ClassicInstall\(\): Boolean;\s*begin\s*'
                               r'Result := not TransitionMode\(\);\s*end;')

    def test_transition_routes_extraction_without_inno_deleting_the_historical_tree(self):
        agent = recipe('wapt.iss')
        cleanup = agent.split('[InstallDelete]', 1)[1]
        entries = [line for line in cleanup.splitlines()
                   if r'{app}\lib\site-packages' in line and 'Type:' in line]
        self.assertEqual(len(entries), 1)
        self.assertIn('Check: ClassicInstall()', entries[0])
        common = recipe('common.iss')
        for field in ('destinations', 'names'):
            self.assertIn("GetIniString('%s'" % field, common)
        self.assertIn('GetSHA256OfFile(TransitionContentMap())', common)
        self.assertIn("if ClassicInstall() then Exit;", common)

    def test_explicit_transition_filename_preserves_classic_fallback(self):
        code = recipe('common.iss').split('function TransitionContentName', 1)[1]
        code = code.split('function TransitionPublishedTrust', 1)[0]
        self.assertRegexCompat(code, r'Result := Original;\s*if ClassicInstall\(\) then Exit;')
        self.assertIn("GetIniString('names', Copy(Entry, 1, Divider - 1), '',", code)
        self.assertIn("if (Name = '')", code)

    def test_product_cleanup_aborts_before_inno_purge(self):
        code = recipe('common.iss').split('function RunProtectedCleanup', 1)[1]
        code = code.split('function TransitionHttpsURL', 1)[0]
        self.assertIn('if not ProductCleanupRequired then Exit;', code)
        self.assertLess(code.index('ProductOpenEngine('), code.index('GetSHA256OfFile('))
        self.assertLess(code.index('GetSHA256OfFile('), code.index('Exec('))
        self.assertIn('ewWaitUntilTerminated', code)
        self.assertIn('if not ProductCleanupSucceeded then', code)
        self.assertIn('if not ProductCleanupRequired then RemoveInstallDir();', code)
        self.assertLess(code.index('usDone:'), code.index('--finish-product-uninstall'))
        self.assertLess(code.index('--finish-product-uninstall'), code.index('DeleteFile(ProductCleanupEngine)'))
        self.assertIn("'Retired'", code)

    def test_retired_receipt_requires_both_paths_absent(self):
        code = recipe('common.iss').split('function ProductPathDefinitelyAbsent', 1)[1]
        code = code.split('function TransitionHttpsURL', 1)[0]
        self.assertIn('((Code = 2) or (Code = 3))', code)
        self.assertIn('ProductPathDefinitelyAbsent(Engine) and', code)
        self.assertIn("ProductPathDefinitelyAbsent(ExtractFileDir(Engine) + '\\' + Name)", code)
        self.assertIn('CompareText(Binding, Marker) <> 0', code)
        self.assertIn('RegGetValueNames', code)
        self.assertIn('Code := DeleteProductMarkerKey', code)
        self.assertIn('if Code <> 0 then RaiseException', code)
        self.assertNotIn('RegDeleteValue', code)

    def test_production_orchestration_boundaries(self):
        def unit(name):
            path = os.path.join(os.path.dirname(SETUP), 'wapttransition', name)
            with open(path, 'rb') as source:
                return source.read().decode('utf-8-sig')

        cli = unit('wapttransition.lpr')
        relay = cli.split('procedure HandleStagedPayload', 1)[1].split('procedure HandlePreparation', 1)[0]
        self.assertIn('if Store.VerifyHistoricalRelay(ParamStr(2), nil, nil, True) = reaClaim then', relay)
        self.assertLess(relay.index('Store.RunLocalOrchestrator'), relay.index('Store.Free'))
        state = unit('transitionstate.pas').split('implementation', 1)[1]
        resume = state.split('function TTransitionStore.ResumeClaimedOrchestration', 1)[1]
        resume = resume.split('procedure TTransitionStore.RecordInstallerOutcome', 1)[0]
        self.assertIn('CheckSettledRelay(nil', resume)
        self.assertNotIn('ScheduleHistoricalRelay', resume)
        install = state.split('function TTransitionStore.InstallApprovedPayload', 1)[1]
        install = install.split('function TTransitionStore.RunFixtureOrchestrator', 1)[0]
        for first, last in (
            ('RequireInstallableRestorePlan;', 'OpenStorageFile(MarkerPath'),
            ('PublishTransitionTrustFiles(', 'RunLockedInstaller('),
            ('RunLockedInstaller(', 'RecordInstallerOutcome(True);'),
            ('RecordInstallerOutcome(True);', 'FinishSettledInstaller'),
            ('RunLockedInstaller(', 'CloseHandle(Map)'),
        ):
            self.assertLess(install.index(first), install.index(last))
        local = state.split('procedure TTransitionStore.CompleteLocalVerification', 1)[1]
        local = local.split('function TTransitionStore.RunLocalOrchestrator', 1)[0]
        for first, last in (
            ('ReconcileInnoFiles(', 'VerifyHistoricalUninstallRegistry('),
            ('VerifyHistoricalUninstallRegistry(', 'PersistUninstallInventory('),
            ('PersistUninstallInventory(', 'RegisterProductUninstall('),
            ('RegisterProductUninstall(', "Data.Add('local_install_verified'"),
        ):
            self.assertLess(local.index(first), local.index(last))
        failure = install.split('if OutcomeSaved then raise;', 1)[1]
        self.assertLess(failure.index('RecordInstallerOutcome(False);'),
                        failure.index('FinishSettledInstaller'))
        self.assertLess(failure.index('FinishSettledInstaller'),
                        failure.index('RestoreSettledTransition('))
        settled = state.split('procedure TTransitionStore.CommitSettledInstaller', 1)[1]
        settled = settled.split('{$IFDEF N6C3B_FIXTURE}', 1)[0]
        self.assertLess(settled.index('DeleteFileW'), settled.index('CommitState(tsRollingBack)'))
        self.assertIn('Remote operations require durable local verification', state)
        self.assertIn('Activation requires durable local installation verification', state)

    def test_existing_transition_guards(self):
        common = recipe('common.iss')
        run = common.split('[Run]', 1)[1].split('[Icons]', 1)[0]
        for fragment in ('add-upgrade-shutdown', '--use-gui --direct register',
                         '--direct --update-packages install', '"--direct update"'):
            self.assert_classic_entries(run, fragment)
        agent = recipe('wapt.iss')
        self.assertRegexCompat(agent, r'if TransitionMode\(\) then\s*begin\s*'
                               r'if CurStep = ssPostInstall then ApplyTransitionConfig\(\);\s*'
                               r'Exit;\s*end;\s*if CurStep = ssInstall then\s*begin\s*'
                               r'(?:[^\n]*\n\s*)?InstallAuthenticodeRootCA\(\);')
        for switch in ('/NOCLOSEAPPLICATIONS', '/NORESTART'):
            self.assertIn("not HasSetupSwitch('%s')" % switch, common)


if __name__ == '__main__':
    unittest.main()
