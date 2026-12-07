# -*- coding: utf-8 -*-
"""Offline Windows tests for the PADIT transition package generator."""
import hashlib
import json
import os
import shutil
import sqlite3
import subprocess
import tempfile
import unittest
import zipfile

from iniparse import RawConfigParser

import common
import waptdevutils
from waptcrypto import SSLPrivateKey
from waptpackage import PackageEntry


def _parse_scheduler_xml(text):
    """Parse the registered-task XML supplied as Unicode by COM."""
    import xml.etree.ElementTree as ET

    if not isinstance(text, unicode):
        raise TypeError('Expected Unicode XML from Task Scheduler COM')
    text = text.lstrip(u'\ufeff')
    if text.startswith(u'<?xml '):
        # The old encoding describes the serialization, not this BSTR.
        _, text = text.split(u'?>', 1)
    return ET.fromstring(text.encode('utf-8'))


class OfflineRepository(object):
    def __init__(self):
        self.entries = []
        self.updates = 0
        self.request = None

    def update(self):
        self.updates += 1

    def packages_matching(self, request):
        self.request = request.request
        return self.entries


class OfflineConsole(object):
    sign_digests = ['sha256', 'sha1']
    progress_hook = None

    def __init__(self, base, cert_path, cert, key):
        self.wapt_base_dir = base
        self.personal_certificate_path = cert_path
        self.cert = cert
        self.key = key
        self.config = RawConfigParser()
        self.config.add_section('global')
        self.config.set('global', 'default_package_prefix', 'test-site')
        self.uploads = []
        self.projects = []

    def as_dict(self):
        return {'wapt_base_dir': self.wapt_base_dir}

    def add_pyscripter_project(self, sources):
        common.Wapt.add_pyscripter_project.im_func(self, sources)
        self.projects.append('pyscripter')

    def add_vscode_project(self, sources):
        common.Wapt.add_vscode_project.im_func(self, sources)
        self.projects.append('vscode')

    def personal_certificate(self):
        return [self.cert]

    def private_key(self, private_key_password=None):
        if private_key_password != 'key-password-test':
            raise AssertionError('Wrong signing password')
        return self.key

    def is_available(self, request):
        return []

    is_wapt_package_development_dir = common.Wapt.is_wapt_package_development_dir.im_func
    sign_package = common.Wapt.sign_package.im_func
    build_package = common.Wapt.build_package.im_func

    def http_upload_package(self, path, **options):
        PackageEntry(waptfile=path).unzip_package(
            target_dir=os.path.join(self.wapt_base_dir, 'verified-upload'), cabundle=self.cert)
        self.uploads.append(options)
        return {'success': True, 'result': {'ok': [{'success': True}], 'errors': []},
                'msg': '1 Packages uploaded, 0 errors'}


class TransitionPackageTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.key = SSLPrivateKey().create()
        cls.cert = cls.key.build_sign_certificate(cn='Offline transition tests', is_code_signing=True)

    def setUp(self):
        self.root = tempfile.mkdtemp(prefix='test-padit-transition-')
        self.addCleanup(shutil.rmtree, self.root)
        self.output = os.path.join(self.root, 'output')
        os.mkdir(self.output)
        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        shutil.copytree(os.path.join(root, 'templates'), os.path.join(self.root, 'templates'))
        self.agent = self.write('fixture.exe', 'inert installer fixture')
        self.inventory = dict(schema_version=3, effects=[dict(section='files', mode='both',
                              files=[r'{app}\\wapt-get.exe'])], dynamic=['fixture'])
        self.inventory_envelope = dict(schema_version=1, agent_version='1.8.3.7759',
                                       agent_sha256=hashlib.sha256('inert installer fixture').hexdigest(),
                                       inventory=self.inventory)
        self.inventory_file = self.write('fixture.exe.inventory.json',
                                         waptdevutils._inventory_json(self.inventory_envelope))
        self.write('wapttransition.exe', 'inert engine fixture')
        cert_path = self.write('test.pem', self.cert.as_pem() + self.key.as_pem())
        self.repo = OfflineRepository()
        self.console = OfflineConsole(self.root, cert_path, self.cert, self.key)
        self.arguments = dict(wapt=self.console, mainrepo=self.repo, agent_path=self.agent,
                              source_server_url='http://source.example.test:8080/wapt',
                              target_server_url='https://target.example.test',
                              target_repo_url='https://repo.example.test:8443/wapt',
                              https_certificate_path=cert_path, package_certificate_path=cert_path,
                              target_directory=self.output, key_password='key-password-test')
        self.release_signature_check = waptdevutils._verify_transition_executable
        self.signature_checks = []
        self.addCleanup(setattr, waptdevutils, '_verify_transition_executable', self.release_signature_check)
        def verify_fixture(path):
            self.signature_checks.append(os.path.basename(path))
            with open(path, 'rb') as stream:
                return hashlib.sha256(stream.read()).hexdigest(), 'b' * 64 if os.path.basename(path) == 'waptagent.exe' else 'a' * 64
        waptdevutils._verify_transition_executable = verify_fixture
        original = waptdevutils.get_file_properties
        self.addCleanup(setattr, waptdevutils, 'get_file_properties', original)
        waptdevutils.get_file_properties = self.installer_properties

    def write(self, name, data):
        path = os.path.join(self.root, name)
        with open(path, 'wb') as output:
            output.write(data)
        return path

    def installer_properties(self, path):
        self.assertEqual(os.path.basename(path), 'waptagent.exe')
        with open(path, 'rb') as source:
            self.assertEqual(source.read(), 'inert installer fixture')
        return {'FileVersion': '1.8.3.7759',
                'OriginalFilename': waptdevutils._inventory_pe_reference(self.inventory)}

    def build(self, **options):
        arguments = dict(self.arguments, **options)
        return waptdevutils.build_transition_package(**arguments)

    def build_from_repository(self, cancel_at=None, missing_inventory=False, verify_cert=None, probe_status=200):
        import waptutils

        self.inventory['dynamic'] = list(waptdevutils._INVENTORY_DYNAMIC_EFFECTS)
        self.write('fixture.exe.inventory.json', waptdevutils._inventory_json(self.inventory_envelope))
        target = self.arguments['target_server_url']
        self.repo.repo_url = self.arguments['target_repo_url']
        native_https_root = self.arguments['https_certificate_path']
        self.repo.verify_cert = native_https_root if verify_cert is None else verify_cert
        expected_verify = False if verify_cert is False else native_https_root
        self.repo.timeout = 10
        downloads = []
        steps = []
        probes = []
        self.repository_probes = probes

        class Session(object):
            def __enter__(self):
                return self

            def __exit__(self, *exc):
                pass

            def head(self, url, **kwargs):
                assert not kwargs['allow_redirects']
                with open(kwargs['verify'], 'rb') as stream:
                    probes.append((url, stream.read()))
                self.status_code = probe_status
                return self

            def close(self):
                pass

        def configure_repo_session(session):
            session.verify = self.repo.verify_cert
            return session

        self.repo.get_requests_session = lambda: configure_repo_session(Session())
        self.console.waptserver = Session()
        self.console.waptserver.server_url = target
        self.console.waptserver.verify_cert = self.repo.verify_cert
        self.console.waptserver.timeout = 10
        self.console.waptserver.get_requests_session = lambda **kwargs: Session()
        self.console.authorized_certificates = lambda: [self.cert]
        native_calls = []
        self.addCleanup(setattr, waptdevutils, '_verify_isolated_transition_installer',
                        waptdevutils._verify_isolated_transition_installer)
        waptdevutils._verify_isolated_transition_installer = lambda *args: native_calls.append(args)
        self.repository_native_calls = native_calls

        def progress(show, step, maximum, message):
            self.assertIsNone(message)
            self.assertEqual(maximum, 100)
            steps.append(step)
            return cancel_at is not None and step >= cancel_at

        def download(url, path, printhook, **kwargs):
            filename = os.path.basename(path)
            downloads.append((url, path))
            self.assertEqual(kwargs['requests_session'].verify, expected_verify)
            if filename.endswith('.json') and missing_inventory:
                response = waptdevutils.requests.Response()
                response.status_code = 404
                raise waptdevutils.requests.HTTPError(response=response)
            shutil.copyfile(self.agent if filename == 'waptagent.exe' else self.inventory_file, path)
            printhook(1, 1, 0, url)

        self.console.progress_hook = progress
        self.addCleanup(setattr, waptutils, 'wget', waptutils.wget)
        waptutils.wget = download
        arguments = dict(wapt=self.console, mainrepo=self.repo,
                         source_server_url=self.arguments['source_server_url'],
                         target_server_url=target, target_repo_url=self.repo.repo_url,
                         target_directory=self.output, key_password='key-password-test',
                         native_https_root=native_https_root)
        return arguments, downloads, steps

    def test_repository_transition_export(self):
        arguments, downloads, steps = self.build_from_repository()
        exported = waptdevutils.build_transition_package_from_repository(**arguments)
        self.assertEqual([url.rsplit('/', 1)[-1] for url, path in downloads],
                         ['waptagent.exe', 'waptagent.exe.inventory.json'])
        self.assertEqual(steps, sorted(steps))
        self.assertEqual(self.signature_checks, ['wapttransition.exe', 'wapttransition.exe'])
        self.assertEqual(len(self.repository_native_calls), 2)
        self.assertEqual(self.repository_native_calls[0][3:], self.repository_native_calls[1][3:])
        self.assertEqual(self.console.uploads, [])
        self.assertTrue(all(not os.path.exists(path) for url, path in downloads))
        with zipfile.ZipFile(exported['localpath']) as package:
            self.assertEqual(package.read('agent-inventory.json'),
                             waptdevutils._inventory_json(self.inventory_envelope))
            self.assertEqual(package.read('certificates/packages.pem'), self.cert.as_pem())
            bundle = package.read('certificates/https.pem')
            self.assertEqual(self.repository_probes, [
                (arguments['target_server_url'] + '/ping', bundle),
                (arguments['target_repo_url'] + '/Packages', bundle)])

    def test_repository_reuses_console_server_certificate(self):
        arguments, downloads, steps = self.build_from_repository(verify_cert=False)
        user_cert = self.key.build_sign_certificate(cn='Existing console HTTPS certificate')
        os.mkdir(os.path.join(self.root, 'user-certs'))
        saved = self.write('user-certs/waptworm.crt', user_cert.as_pem())
        arguments['user_https_certificates'] = os.path.dirname(saved)
        exported = waptdevutils.build_transition_package_from_repository(**arguments)
        with zipfile.ZipFile(exported['localpath']) as package:
            self.assertIn(user_cert.as_pem(), package.read('certificates/https.pem'))

    def test_repository_export_cancel_during_final_copy(self):
        arguments, downloads, steps = self.build_from_repository()
        original = self.console.progress_hook

        def cancel_after_first_write(show, step, maximum, message):
            return original(show, step, maximum, message) or (step == 99 and bool(os.listdir(self.output)))

        self.console.progress_hook = cancel_after_first_write
        with self.assertRaises(common.EWaptCancelled):
            waptdevutils.build_transition_package_from_repository(**arguments)
        self.assertEqual(os.listdir(self.output), [])
        self.assertTrue(all(not os.path.exists(path) for url, path in downloads))

    def test_transition_export_does_not_overwrite_existing_file(self):
        result = self.build()
        path = result['localpath']
        with open(path, 'rb') as stream:
            contents = stream.read()
        with self.assertRaisesRegexp(IOError, 'already exists'):
            self.build()
        with open(path, 'rb') as stream:
            self.assertEqual(stream.read(), contents)

    def test_isolated_installer_reports_native_stderr(self):
        import subprocess
        approved = self.write('refusal.der', 'public certificate fixture')

        def refuse(argv, **kwargs):
            self.assertEqual(kwargs['stderr'], subprocess.STDOUT)
            raise subprocess.CalledProcessError(1, argv, output='wapttransition: precise NTFS refusal\r\n')

        self.addCleanup(setattr, subprocess, 'check_output', subprocess.check_output)
        subprocess.check_output = refuse
        with self.assertRaisesRegexp(RuntimeError, 'precise NTFS refusal'):
            self.build(installer_trust='isolated', approved_installer_der_path=approved)
        self.assertEqual(os.listdir(self.output), [])

    def test_repository_https_failure_prevents_signing_and_export(self):
        arguments, downloads, steps = self.build_from_repository(probe_status=503)
        with self.assertRaisesRegexp(ValueError, '/ping.*HTTP 503'):
            waptdevutils.build_transition_package_from_repository(**arguments)
        self.assertEqual(self.signature_checks, ['wapttransition.exe'])
        self.assertEqual(os.listdir(self.output), [])
        self.assertTrue(all(not os.path.exists(path) for url, path in downloads))

    def test_repository_https_modes_use_native_settings(self):
        for mode, setting in [('0', False), ('1', True)]:
            arguments, downloads, steps = self.build_from_repository(verify_cert=setting)
            arguments['target_directory'] = os.path.join(self.output, mode)
            os.mkdir(arguments['target_directory'])
            exported = waptdevutils.build_transition_package_from_repository(**arguments)
            self.assertTrue(os.path.isfile(exported['localpath']))
            self.assertIs(self.repo.verify_cert, setting)
            self.assertTrue(all(not os.path.exists(path) for url, path in downloads))
        self.assertEqual(self.console.uploads, [])

    def test_repository_cancel_before_export_cleans_files(self):
        arguments, downloads, steps = self.build_from_repository(cancel_at=99)
        with self.assertRaises(common.EWaptCancelled):
            waptdevutils.build_transition_package_from_repository(**arguments)
        self.assertEqual(steps[-1], 99)
        self.assertEqual(os.listdir(self.output), [])
        self.assertTrue(all(not os.path.exists(path) for url, path in downloads))

    def test_repository_missing_inventory_requires_agent_generation(self):
        arguments, downloads, steps = self.build_from_repository(missing_inventory=True)
        self.addCleanup(os.environ.__setitem__, 'LOCALAPPDATA', os.environ['LOCALAPPDATA'])
        os.environ['LOCALAPPDATA'] = self.root
        with self.assertRaises(ValueError) as error:
            waptdevutils.build_transition_package_from_repository(**arguments)
        self.assertIn(u'Générez préalablement un agent PADIT', error.exception.args[0])
        self.assertEqual(os.listdir(self.output), [])
        self.assertTrue(all(not os.path.exists(path) for url, path in downloads))

    def test_repository_incompatible_inventory_requires_agent_generation(self):
        arguments, downloads, steps = self.build_from_repository()
        self.inventory['dynamic'] = ['legacy publication']
        self.write('fixture.exe.inventory.json', waptdevutils._inventory_json(self.inventory_envelope))
        with self.assertRaises(ValueError) as error:
            waptdevutils.build_transition_package_from_repository(**arguments)
        self.assertIn(u'Générez préalablement un agent PADIT', error.exception.args[0])
        self.assertEqual(os.listdir(self.output), [])
        self.assertTrue(all(not os.path.exists(path) for url, path in downloads))

    def test_isolated_installer_policy_and_manifest(self):
        der = 'public DER fixture'
        approved = self.write('approved.der', der)
        native_calls = []
        def verify_native(engine, agent, certificate, image_sha, signer_sha):
            self.assertEqual(self.signature_checks, ['wapttransition.exe'])
            with open(certificate, 'rb') as stream:
                self.assertEqual(stream.read(), der)
            self.assertEqual(image_sha, hashlib.sha256('inert installer fixture').hexdigest())
            self.assertEqual(signer_sha, hashlib.sha256(der).hexdigest())
            for locked in (engine, agent, certificate):
                with self.assertRaises(IOError):
                    with open(locked, 'ab'):
                        pass
            native_calls.append((engine, agent))
        original = waptdevutils._verify_isolated_transition_installer
        self.addCleanup(setattr, waptdevutils, '_verify_isolated_transition_installer', original)
        waptdevutils._verify_isolated_transition_installer = verify_native
        result = self.build(installer_trust='isolated', approved_installer_der_path=approved)
        self.assertTrue(result['deployable'])
        self.assertEqual(len(native_calls), 1)
        with zipfile.ZipFile(result['localpath']) as package:
            policy = json.loads(package.read('signer-policy.json'))
            name = 'certificates/authenticode-installer.der'
            self.assertEqual(policy, dict(schema_version=2, installer_trust='isolated-self-signed',
                engine_trust='wapt-pinned-signer',
                engine_sha256='a' * 64, installer_sha256=hashlib.sha256(der).hexdigest(),
                installer_certificate=name))
            self.assertEqual(package.read(name), der)
            manifest = json.loads(package.read('transition.json'))
            self.assertEqual(manifest['components_sha256'][name], hashlib.sha256(der).hexdigest())
            self.assertEqual(manifest['components_sha256']['signer-policy.json'],
                             hashlib.sha256(package.read('signer-policy.json')).hexdigest())

    def test_isolated_installer_rejects_missing_or_invalid_policy(self):
        self.assertRaises(ValueError, self.build, installer_trust='isolated')
        self.assertRaises(ValueError, self.build, installer_trust='unknown')
        approved = self.write('approved.der', '')
        self.assertRaises(ValueError, self.build, installer_trust='isolated',
                          approved_installer_der_path=approved)
        self.assertRaises(ValueError, self.build, approved_installer_der_path=approved)
        self.assertEqual(self.signature_checks, [])
        self.assertEqual(os.listdir(self.output), [])

    def test_isolated_installer_native_refusal_and_errors_fail_closed(self):
        import subprocess
        approved = self.write('wrong.der', 'different public certificate')
        original = subprocess.check_output
        self.addCleanup(setattr, subprocess, 'check_output', original)
        for failure in (subprocess.CalledProcessError(1, 'verifier'), OSError('cannot start'), None):
            self.signature_checks[:] = []
            def child(argv, **kwargs):
                self.assertEqual(self.signature_checks, ['wapttransition.exe'])
                self.assertEqual(argv[1], '--verify-isolated-installer')
                if failure is not None:
                    raise failure
                return 'unexpected output'
            subprocess.check_output = child
            self.assertRaises(RuntimeError, self.build, installer_trust='isolated',
                              approved_installer_der_path=approved)
            self.assertEqual(self.signature_checks, ['wapttransition.exe'])
            self.assertEqual(os.listdir(self.output), [])

    def test_isolated_installer_engine_authentication_precedes_launch(self):
        approved = self.write('approved.der', 'public DER fixture')
        self.addCleanup(setattr, waptdevutils, '_verify_isolated_transition_installer',
                        waptdevutils._verify_isolated_transition_installer)
        def reject_engine(path):
            self.assertEqual(os.path.basename(path), 'wapttransition.exe')
            raise RuntimeError('fixture untrusted engine')
        def forbidden(*args):
            self.fail('Unauthenticated engine was invoked')
        waptdevutils._verify_transition_executable = reject_engine
        waptdevutils._verify_isolated_transition_installer = forbidden
        self.assertRaises(RuntimeError, self.build, installer_trust='isolated',
                          approved_installer_der_path=approved)
        self.assertEqual(os.listdir(self.output), [])

    def test_isolated_installer_rejects_replaced_engine(self):
        approved = self.write('approved.der', 'public DER fixture')
        self.addCleanup(setattr, waptdevutils, '_verify_isolated_transition_installer',
                        waptdevutils._verify_isolated_transition_installer)

        def forbidden(*args):
            self.fail('Changed engine was invoked')

        waptdevutils._verify_isolated_transition_installer = forbidden
        with self.assertRaisesRegexp(RuntimeError, 'changed after repository verification'):
            self.build(installer_trust='isolated', approved_installer_der_path=approved,
                       verified_engine=('c' * 64, 'a' * 64))
        self.assertEqual(self.signature_checks, ['wapttransition.exe'])
        self.assertEqual(os.listdir(self.output), [])

    def test_installer_stays_locked_from_pe_version_to_archive(self):
        checks = []
        original = PackageEntry.build_package
        self.addCleanup(setattr, PackageEntry, 'build_package', original)
        def check_locked(path, phase):
            with self.assertRaises(WindowsError):
                os.remove(path)
            with self.assertRaises(WindowsError):
                os.rename(path, path + '.away')
            with self.assertRaises(IOError):
                with open(path, 'ab'):
                    pass
            checks.append(phase)

        def read_version(path):
            check_locked(path, 'version')
            return self.installer_properties(path)

        def build_package(entry, *args, **kwargs):
            check_locked(os.path.join(entry.sourcespath, 'waptagent.exe'), 'archive')
            return original(entry, *args, **kwargs)

        waptdevutils.get_file_properties = read_version
        PackageEntry.build_package = build_package
        result = self.build()
        self.assertEqual(checks, ['version', 'archive'])
        with zipfile.ZipFile(result['localpath']) as package:
            data = package.read('waptagent.exe')
            manifest = json.loads(package.read('transition.json'))
            self.assertEqual(data, 'inert installer fixture')
            self.assertEqual(manifest['agent_version'], '1.8.3.7759')
            self.assertEqual(manifest['agent_sha256'], hashlib.sha256(data).hexdigest())
            self.assertEqual(manifest['components_sha256']['waptagent.exe'], hashlib.sha256(data).hexdigest())

    def test_structure_hash_signature_and_no_secrets(self):
        result = self.build(wapt_server_user='admin-test', wapt_server_passwd='server-password-test')
        self.assertEqual(result['package'], 'test-site-padit-transition')
        self.assertEqual(result['version'], '1.8.3.7759-1')
        self.assertTrue(result['deployable'])
        self.assertEqual(self.console.uploads, [])
        self.assertEqual(self.console.projects, [])
        path = result['localpath']
        entry = PackageEntry(waptfile=path)
        self.assertEqual(entry.target_os, 'windows')
        self.assertEqual(entry.min_wapt_version, '1.8.2')
        self.assertEqual(entry.impacted_process, 'waptconsole,waptself')
        entry.unzip_package(target_dir=os.path.join(self.root, 'verified'), cabundle=self.cert)
        with zipfile.ZipFile(path) as package:
            names = set(package.namelist())
            self.assertTrue({'WAPT/control', 'setup.py', 'transition.json', 'waptagent.exe',
                             'waptagent.sha256', 'patchs/wapttransition.exe', 'certificates/https.pem',
                             'certificates/packages.pem', 'signer-policy.json', 'WAPT/manifest.sha256',
                             'WAPT/manifest.sha1'}.issubset(names))
            self.assertEqual(package.read('patchs/wapttransition.exe'), 'inert engine fixture')
            self.assertNotIn('patchs/waptdeploy.exe', names)
            self.assertEqual(self.signature_checks, ['waptagent.exe', 'wapttransition.exe'])
            self.assertEqual(package.read('certificates/https.pem'), self.cert.as_pem())
            self.assertEqual(package.read('certificates/packages.pem'), self.cert.as_pem())
            bundle = package.read('certificates/https.pem')
            self.assertEqual(self.repository_probes, [
                (arguments['target_server_url'] + '/ping', bundle),
                (arguments['target_repo_url'] + '/Packages', bundle)])
            self.assertNotIn('WAPT/wapt.psproj', names)
            self.assertNotIn('.env', names)
            self.assertFalse(any(name.startswith('.vscode/') for name in names))
            for name in names:
                content = package.read(name)
                for secret in ('PRIVATE KEY', 'admin-test', 'server-password-test', 'key-password-test'):
                    self.assertNotIn(secret, content)
            transition = json.loads(package.read('transition.json'))
            self.assertEqual(transition['agent_version'], '1.8.3.7759')
            expected_sha256 = hashlib.sha256(package.read('waptagent.exe')).hexdigest()
            self.assertEqual(transition['agent_sha256'], expected_sha256)
            self.assertEqual(package.read('waptagent.sha256'), '%s  waptagent.exe\n' % expected_sha256)
            for field in ('source_server_url', 'target_server_url', 'target_repo_url'):
                self.assertEqual(transition[field], self.arguments[field])
            self.assertTrue(transition['deployable'])
            self.assertEqual(transition['schema_version'], 2)
            self.assertEqual(set(transition['components_sha256']), {
                'waptagent.exe', 'waptagent.sha256', 'patchs/wapttransition.exe',
                'certificates/https.pem', 'certificates/packages.pem', 'signer-policy.json', 'setup.py', 'agent-inventory.json'})
            for name, digest in transition['components_sha256'].items():
                self.assertEqual(hashlib.sha256(package.read(name)).hexdigest(), digest)
            namespace = {}
            eval(compile(package.read('setup.py'), 'setup.py', 'exec'), namespace)
        self.assertEqual(os.listdir(self.output), [result['filename']])

    def test_fixture_hook_to_native_relay(self):
        native = os.environ.get('PADIT_HOOK_NATIVE_FIXTURE')
        for scenario in ('boot', 'immediate', 'prepare-fail', 'trust-fail', 'program-fail', 'interrupted'):
            root = os.path.join(self.root, scenario)
            os.mkdir(root)
            self.arguments['target_directory'] = root
            entry = PackageEntry(waptfile=self.build()['localpath'])
            self.console.cabundle = self.cert
            source = os.path.join(root, 'source')
            entry.unzip_package(target_dir=source, cabundle=self.cert)
            conf = os.path.join(root, 'wapt-get.ini')
            with open(conf, 'wb') as stream:
                stream.write('[global]\nfake_hostname=fixture.invalid\nuuid=fixture-id\ndbpath=fixture.sqlite\n')
            db = sqlite3.connect(os.path.join(root, 'fixture.sqlite'))
            try:
                db.execute('CREATE TABLE wapt_params(name,value,create_date,ptype)')
                db.execute('CREATE TABLE wapt_localstatus(id,package,process_id,install_status)')
                db.execute("INSERT INTO wapt_params VALUES ('uuid','fixture-id','2026-01-01','str')")
                db.commit()
            finally:
                db.close()
            namespace = {}
            with open(os.path.join(source, 'setup.py'), 'rb') as script:
                eval(compile(script.read(), 'setup.py', 'exec'), namespace)

            def signer(path, handle):
                self.assertTrue(handle)
                if scenario == 'trust-fail':
                    return 'c' * 64
                return ('b' if os.path.basename(path) == 'waptagent.exe' else 'a') * 64

            namespace['_windows_authenticode_signer'] = signer
            if not native:
                namespace['_check_protected_payload'] = lambda path: None
            protected = os.path.join(root, 'isolated')
            payload = os.path.join(protected, 'staging', 'payload')
            state_path = os.path.join(protected, 'state.json')
            planned = 'boot' if scenario == 'boot' else 'immediate'
            owner = self

            def invoke(mode, *args, **options):
                child = subprocess.Popen([native, mode, protected] + list(args),
                                         stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                         stderr=subprocess.STDOUT)
                output = child.communicate(options.get('data'))[0]
                if child.returncode:
                    raise RuntimeError(output.strip())
                return output.strip()

            def read_state():
                with open(state_path, 'rb') as stream:
                    return json.load(stream)

            def write_state(state):
                with open(state_path, 'wb') as stream:
                    json.dump(state, stream)

            class Fixture(object):
                failure = scenario

                def stage(self, directory, digest):
                    if self.failure == 'prepare-fail':
                        raise RuntimeError('fixture preparation failed')
                    if native:
                        return invoke('stage', directory, digest)
                    shutil.copytree(directory, payload, ignore=shutil.ignore_patterns('WAPT'))
                    return payload

                def record(self, image, snapshot, digest):
                    expected = os.path.join(payload, 'patchs', 'wapttransition.exe')
                    owner.assertEqual(os.path.normcase(os.path.normpath(image)),
                                      os.path.normcase(os.path.normpath(expected)))
                    owner.assertEqual(json.loads(snapshot)['uuid'], 'fixture-id')
                    if native:
                        invoke('record', digest, data=snapshot + '\n')
                    else:
                        write_state(dict(state='PRECHECK', payload_sha256=digest, transition_id='fixture-id'))

                def program(self):
                    if self.failure == 'interrupted':
                        raise RuntimeError('fixture interrupted before programming')
                    if native:
                        return invoke('program', 'fail' if self.failure == 'program-fail' else planned)
                    if self.failure == 'program-fail':
                        raise RuntimeError('fixture scheduling failure')
                    with open(os.path.join(protected, 'fixture-schedule'), 'wb') as stream:
                        stream.write(planned)
                    return read_state()['transition_id']

                def relay(self, transition_id):
                    if native:
                        return invoke('--historical-relay', transition_id)
                    state = read_state()
                    owner.assertEqual(state['transition_id'], transition_id)
                    owner.assertEqual(state['state'], 'PRECHECK')
                    with open(os.path.join(payload, 'transition.json'), 'rb') as stream:
                        owner.assertEqual(hashlib.sha256(stream.read()).hexdigest(), state['payload_sha256'])
                    state['relay_claimed'] = True
                    write_state(state)
                    return 'READY FOR LOCAL ORCHESTRATOR'

            fixture = Fixture()
            if scenario in ('boot', 'immediate'):
                transition_id = namespace['install_fixture'](
                    self.console, entry, source, fixture, conf, root, root)
            else:
                expected = {'prepare-fail': 'preparation failed', 'trust-fail': 'Unauthorized',
                            'program-fail': 'scheduling failure', 'interrupted': 'interrupted'}[scenario]
                with self.assertRaisesRegexp(RuntimeError, expected):
                    namespace['install_fixture'](self.console, entry, source, fixture, conf, root, root)
                if scenario in ('prepare-fail', 'trust-fail'):
                    self.assertFalse(os.path.isfile(state_path))
                    continue
                self.assertEqual(read_state()['state'], 'PRECHECK')
                self.assertFalse(os.path.isfile(os.path.join(protected, 'fixture-schedule')))
            shutil.rmtree(source)
            if scenario in ('interrupted', 'program-fail'):
                fixture.failure = None
                transition_id = fixture.program()
            with open(os.path.join(protected, 'fixture-schedule'), 'rb') as stream:
                self.assertEqual(stream.read(), planned)
            if native:
                self.assertEqual(os.path.isfile(os.path.join(protected, 'fixture-run-request')), planned == 'immediate')
            self.assertEqual(fixture.relay(transition_id), 'READY FOR LOCAL ORCHESTRATOR')
            self.assertEqual(read_state()['state'], 'PRECHECK')
            self.assertTrue(read_state()['relay_claimed'])

    def _preparation_fixture(self, isolated=False):
        options = {}
        if isolated:
            der = self.write('approved-preparation.der', 'fixture preparation DER')
            original = waptdevutils._verify_isolated_transition_installer
            self.addCleanup(setattr, waptdevutils, '_verify_isolated_transition_installer', original)
            waptdevutils._verify_isolated_transition_installer = lambda *args: None
            options = dict(installer_trust='isolated', approved_installer_der_path=der)
        entry = PackageEntry(waptfile=self.build(**options)['localpath'])
        source = os.path.join(self.root, 'preparation-source')
        entry.unzip_package(target_dir=source, cabundle=self.cert)
        self.console.cabundle = self.cert
        conf = self.write('wapt-get.ini',
            '[global]\nfake_hostname=fixture.invalid\nuuid=fixture-id\ndbpath=fixture.sqlite\n')
        db = sqlite3.connect(os.path.join(self.root, 'fixture.sqlite'))
        try:
            db.execute('CREATE TABLE wapt_params(name,value,create_date,ptype)')
            db.execute('CREATE TABLE wapt_localstatus(id,package,process_id,install_status)')
            db.execute("INSERT INTO wapt_params VALUES ('uuid','fixture-id','2026-01-01','str')")
            db.commit()
        finally:
            db.close()
        namespace = {}
        with open(os.path.join(source, 'setup.py'), 'rb') as stream:
            eval(compile(stream.read(), 'setup.py', 'exec'), namespace)
        namespace['_windows_authenticode_signer'] = lambda path, handle: (
            'a' if os.path.basename(path) == 'wapttransition.exe' else 'b') * 64
        return entry, source, conf, namespace

    def test_local_preparation_records_a_standalone_producer(self):
        entry, source, conf, namespace = self._preparation_fixture()
        collect = namespace['collect_historical_snapshot']
        ordinary = json.loads(collect(conf, self.root, self.root))
        self.assertIsNone(ordinary['preparation_pid'])
        snapshots = []
        namespace['_prepare_authenticated_payload'](self.console, entry, source, conf,
            self.root, self.root, lambda engine, directory, digest, snapshot:
            snapshots.append(json.loads(snapshot)), local_preparation=True)
        self.assertEqual(len(snapshots), 1)
        local = snapshots[0]
        self.assertEqual(local['uuid'], ordinary['uuid'])
        self.assertEqual(local['preparation_pid'], os.getpid())
        self.assertGreater(local['preparation_created'], 0)
        self.assertTrue(os.path.isfile(local['preparation_image']))
        self.assertIsNone(local['preparation_task_id'])
        with self.assertRaises(ValueError):
            collect(conf, self.root, self.root, preparation_row_id=1,
                    preparation_package='fixture-transition', local_preparation=True)

    def test_prepare_only_authenticated_python_boundary(self):
        entry, source, conf, namespace = self._preparation_fixture()
        calls = []

        def capture(engine, directory, digest, snapshot):
            self.assertEqual(directory, source)
            self.assertEqual(json.loads(snapshot)['uuid'], 'fixture-id')
            self.assertEqual(os.path.basename(engine), 'wapttransition.exe')
            for path in (engine, os.path.join(source, 'waptagent.exe'),
                         os.path.join(source, 'transition.json')):
                with self.assertRaises(IOError):
                    with open(path, 'ab'):
                        pass
            calls.append(digest)

        prepare = namespace['_prepare_authenticated_payload']
        prepare(self.console, entry, source, conf, self.root, self.root, capture)
        self.assertEqual(len(calls), 1)
        with open(os.path.join(source, 'transition.json'), 'ab') as stream:
            stream.write(' ')
        with self.assertRaises(Exception):
            prepare(self.console, entry, source, conf, self.root, self.root, capture)
        self.assertEqual(len(calls), 1)

    def test_prepare_only_isolated_policy_dispatch(self):
        entry, source, conf, namespace = self._preparation_fixture(isolated=True)
        events = []

        def verify(engine, installer, certificate, digest, pin):
            self.assertEqual(os.path.basename(engine), 'wapttransition.exe')
            self.assertEqual(os.path.basename(installer), 'waptagent.exe')
            self.assertEqual(os.path.basename(certificate), 'authenticode-installer.der')
            with self.assertRaises(IOError):
                with open(certificate, 'ab'):
                    pass
            events.append('verified')

        namespace['_verify_isolated_installer'] = verify
        namespace['_prepare_authenticated_payload'](self.console, entry, source, conf,
            self.root, self.root, lambda *args: events.append('prepare'))
        self.assertEqual(events, ['verified', 'prepare'])

    def test_prepare_only_native_lifecycle(self):
        driver = os.environ.get('PADIT_N6A_DRIVER')
        if not driver:
            self.skipTest('Elevated isolated NTFS driver required')
        entry, source, conf, namespace = self._preparation_fixture()

        def run(mode, root, *args, **kwargs):
            process = subprocess.Popen([driver, mode, root] + list(args), stdin=subprocess.PIPE,
                                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            output = process.communicate(kwargs.get('data'))[0].strip()
            return process.returncode, output

        def read(path):
            with open(path, 'rb') as stream:
                return stream.read()

        root = os.path.join(self.root, 'stable-store')
        interrupted = os.path.join(self.root, 'interrupted-store')
        pending = os.path.join(interrupted, 'state.json')
        manifest_digest = hashlib.sha256(read(os.path.join(source, 'transition.json'))).hexdigest()

        def capture(engine, directory, digest, snapshot):
            rc, transition_id = run('prepare-only', root, directory, digest, data=snapshot + '\n')
            self.assertEqual(rc, 0, transition_id)
            state_path = os.path.join(root, 'state.json')
            before = read(state_path)
            state = json.loads(before)
            self.assertEqual(state['state'], 'PRECHECK')
            self.assertEqual(state['transition_id'], transition_id)
            self.assertEqual(state['payload_sha256'], manifest_digest)
            self.assertEqual(read(os.path.join(root, 'staging', 'historical.json')), snapshot)
            self.assertFalse(os.path.exists(os.path.join(root, 'fixture-schedule')))
            rc, text = run('prepare-only', root, directory, digest, data=snapshot + '\n')
            self.assertNotEqual(rc, 0)
            self.assertIn('already exists', text)
            self.assertEqual(read(state_path), before)
            return before, snapshot

        before, snapshot = namespace['_prepare_authenticated_payload'](
            self.console, entry, source, conf, self.root, self.root, capture)
        # Fault after Initialize and staging has started, before committing approval.
        with open(os.path.join(source, 'certificates', 'https.pem'), 'ab') as stream:
            stream.write(' ')
        rc, text = run('prepare-only', interrupted, source, manifest_digest, data=snapshot + '\n')
        self.assertNotEqual(rc, 0)
        self.assertIn('source component SHA256 differs', text)
        partial = read(pending)
        self.assertNotIn('payload_sha256', json.loads(partial))
        rc, text = run('prepare-only', interrupted, source, manifest_digest, data=snapshot + '\n')
        self.assertNotEqual(rc, 0)
        self.assertIn('Interrupted preparation preserved', text)
        self.assertEqual(read(pending), partial)
        self.assertFalse(os.path.exists(os.path.join(interrupted, 'fixture-schedule')))
        shutil.rmtree(source)
        os.remove(entry.localpath)
        rc, text = run('check-prepared', root, manifest_digest)
        self.assertEqual(rc, 0, text)
        self.assertIn('PASS protected preparation reopened', text)
        self.assertEqual(read(os.path.join(root, 'state.json')), before)

    def test_preparation_reopen_and_abandon(self):
        driver = os.environ.get('PADIT_N6A_DRIVER')
        if not driver:
            self.skipTest('Elevated isolated NTFS driver required')
        entry, source, conf, namespace = self._preparation_fixture()
        snapshot = namespace['collect_historical_snapshot'](conf, self.root, self.root)
        digest = hashlib.sha256(self._read_preparation_file(source, 'transition.json')).hexdigest()
        root = os.path.join(self.root, 'preparation-complete')
        partial = os.path.join(self.root, 'preparation-partial')
        ordinary = os.path.join(self.root, 'preparation-abandon')
        wrong_id = '{00000000-0000-0000-0000-000000000000}'

        def run(mode, path, *args, **kwargs):
            child = subprocess.Popen([driver, mode, path] + list(args), stdin=subprocess.PIPE,
                                     stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            output = child.communicate(kwargs.get('data'))[0].strip()
            error = kwargs.get('error')
            if error is None:
                self.assertEqual(child.returncode, 0, output)
            else:
                self.assertNotEqual(child.returncode, 0, output)
                self.assertIn(error, output)
            return output

        def write_at(path, data):
            with open(path, 'wb') as stream:
                stream.write(data)

        def state_at(path):
            return json.loads(self._read_preparation_file(path, 'state.json'))

        def seed(path, state):
            write_at(os.path.join(path, 'state.json'), json.dumps(state))

        # Nominal persistence and reopening use the same protected implementation.
        identifier = run('prepare-only', root, source, digest, data=snapshot + '\n')
        initial = state_at(root)
        self.assertEqual(initial['historical_sha256'], hashlib.sha256(snapshot).hexdigest())
        self.assertEqual(run('reopen-preparation', root, identifier), identifier)
        self.assertEqual(state_at(root), initial)
        run('reopen-preparation', root, wrong_id, error='No matching')
        historical = os.path.join(root, 'staging', 'historical.json')
        write_at(historical, snapshot + ' ')
        run('reopen-preparation', root, identifier, error='snapshot SHA256 mismatch')
        write_at(historical, snapshot)
        old = dict(initial)
        del old['historical_sha256']
        seed(root, old)
        run('reopen-preparation', root, identifier, error='lacks approved')
        seed(root, initial)
        run('abandon-preparation', root, identifier, error='cannot be abandoned')

        # Fault before approval. Preserve both the partial staging and its log.
        component = 'certificates/https.pem'
        original = self._read_preparation_file(source, component)
        write_at(os.path.join(source, component), original + ' ')
        run('prepare-only', partial, source, digest, data=snapshot + '\n',
            error='source component SHA256 differs')
        run('prepare-only', ordinary, source, digest, data=snapshot + '\n',
            error='source component SHA256 differs')
        write_at(os.path.join(source, component), original)
        ordinary_id = state_at(ordinary)['transition_id']
        self.assertEqual(run('abandon-preparation', ordinary, ordinary_id), ordinary_id)
        archived_ordinary = os.path.join(ordinary, 'archive', ordinary_id)
        self.assertTrue(state_at(archived_ordinary)['preparation_archiving'])
        self.assertFalse(os.path.exists(os.path.join(ordinary, 'state.json')))
        incomplete = state_at(partial)
        previous_id = incomplete['transition_id']
        run('abandon-preparation', partial, wrong_id, error='No preparation matches')
        for path, value, error in (
                ('fixture-schedule', 'boot', 'Existing historical relay'),
                ('fixture-schedule', 'unknown', 'Invalid fixture schedule'),
                ('backup/refuse.flag', 'backup', 'cannot be abandoned'),
                ('staging/installer.pending', 'unknown', 'cannot be abandoned')):
            marker = os.path.join(partial, *path.split('/'))
            write_at(marker, value)
            run('abandon-preparation', partial, previous_id, error=error)
            self.assertEqual(state_at(partial), incomplete)
            os.remove(marker)
        pending = dict(incomplete, state='PRECHECK_FAILED', previous_state='PRECHECK',
                       last_error='fixture failure')
        seed(partial, pending)
        run('abandon-preparation', partial, previous_id, error='cannot be abandoned')
        seed(partial, incomplete)

        # A colliding destination cannot be reused until this fixture models
        # the already-persisted archival intent. The real operation then moves
        # staging but stops on the conflicting logs directory.
        run('simulate-archive-move', partial, previous_id)
        archived = os.path.join(partial, 'archive', previous_id)
        run('abandon-preparation', partial, previous_id, error='archive already exists')
        self.assertEqual(state_at(partial), incomplete)
        intent = dict(incomplete, preparation_archiving=True)
        seed(partial, intent)
        run('abandon-preparation', partial, previous_id, error='conflicting source and destination')
        self.assertEqual(state_at(partial), intent)
        self.assertTrue(os.path.isfile(os.path.join(archived, 'staging', 'payload', 'transition.json')))
        self.assertFalse(os.path.exists(os.path.join(archived, 'state.json')))
        self.assertFalse(os.path.isfile(os.path.join(partial, 'staging', 'payload', 'transition.json')))
        run('prepare-only', partial, source, digest, data=snapshot + '\n',
            error='Interrupted preparation preserved')
        os.rmdir(os.path.join(archived, 'logs'))  # remove the artificial empty conflict only
        self.assertEqual(run('abandon-preparation', partial, previous_id), previous_id)
        self.assertEqual(state_at(archived), intent)
        self.assertTrue(os.path.isfile(os.path.join(archived, 'logs', 'transition.log')))
        self.assertFalse(os.path.exists(os.path.join(partial, 'state.json')))
        self.assertEqual(run('abandon-preparation', partial, previous_id), previous_id)
        next_id = run('prepare-only', partial, source, digest, data=snapshot + '\n')
        self.assertNotEqual(next_id, previous_id)
        self.assertEqual(run('reopen-preparation', partial, next_id), next_id)
        self.assertEqual(state_at(archived), intent)

    def _read_preparation_file(self, path, name):
        with open(os.path.join(path, name), 'rb') as stream:
            return stream.read()

    def _n6b_driver(self):
        driver = os.environ.get('PADIT_N6A_DRIVER')
        if not driver:
            self.skipTest('Elevated isolated NTFS driver required')
        return driver

    def _n6b_call(self, mode, root, *args, **kwargs):
        child = subprocess.Popen([self._n6b_driver(), mode, root] + list(args),
                                 stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        output = child.communicate(kwargs.get('data'))[0].strip()
        error = kwargs.get('error')
        if error is None:
            self.assertEqual(child.returncode, 0, output)
        else:
            self.assertNotEqual(child.returncode, 0, output)
            self.assertIn(error, output)
        return output

    def _n6b_prepare(self, source, namespace, conf, name):
        root = os.path.join(self.root, name)
        snapshot = namespace['collect_historical_snapshot'](conf, self.root, self.root)
        digest = hashlib.sha256(self._read_preparation_file(source, 'transition.json')).hexdigest()
        identifier = self._n6b_call('prepare-only', root, source, digest, data=snapshot + '\n')
        return root, identifier

    def test_prepared_relay_modes_and_lock(self):
        self._n6b_driver()
        entry, source, conf, namespace = self._preparation_fixture()
        root, identifier = self._n6b_prepare(source, namespace, conf, 'n6b-immediate')
        wrong_id = '{00000000-0000-0000-0000-000000000000}'
        self._n6b_call('n6b-program', root, wrong_id, 'immediate', error='No matching')
        with open(os.path.join(root, 'staging', 'historical.json'), 'ab') as stream:
            stream.write(' ')
        self._n6b_call('n6b-program', root, identifier, 'immediate', error='snapshot SHA256 mismatch')
        self.assertFalse(os.path.exists(os.path.join(root, 'fixture-schedule')))

        boot, boot_id = self._n6b_prepare(source, namespace, conf, 'n6b-boot')
        self._n6b_call('n6b-program', boot, boot_id, 'register-error', error='Cannot register')
        self.assertFalse(os.path.exists(os.path.join(boot, 'fixture-schedule')))
        self.assertEqual(self._n6b_call('n6b-program', boot, boot_id, 'boot'), boot_id)
        self.assertEqual(self._n6b_call('n6b-program', boot, boot_id, 'boot'), boot_id)
        self.assertEqual(self._read_preparation_file(boot, 'fixture-schedule'), 'boot')
        self.assertFalse(os.path.exists(os.path.join(boot, 'fixture-run-request')))

        nominal, nominal_id = self._n6b_prepare(source, namespace, conf, 'n6b-nominal-now')
        self.assertEqual(self._n6b_call('n6b-program', nominal, nominal_id, 'immediate'), nominal_id)
        self.assertEqual(self._read_preparation_file(nominal, 'fixture-schedule'), 'immediate')
        self.assertEqual(self._read_preparation_file(nominal, 'fixture-run-request'),
                         'PADIT-Transition-' + nominal_id[1:-1])

        immediate, immediate_id = self._n6b_prepare(source, namespace, conf, 'n6b-run')
        self._n6b_call('n6b-program', immediate, immediate_id, 'run-uncertain', error='launch outcome is uncertain')
        self.assertEqual(self._read_preparation_file(immediate, 'fixture-schedule'), 'immediate')
        self.assertEqual(self._read_preparation_file(immediate, 'fixture-run-request'),
                         'PADIT-Transition-' + immediate_id[1:-1])
        self._n6b_call('n6b-program', immediate, immediate_id, 'immediate', error='uncertain launch outcome')

        driver = self._n6b_driver()
        holder = subprocess.Popen([driver, 'n6b-hold-lock', immediate],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        try:
            self.assertEqual(holder.stdout.readline().strip(), 'READY')
            self._n6b_call('n6b-wait-lock', immediate, '250', error='lock wait expired')
            waiter = subprocess.Popen([driver, 'n6b-wait-lock', immediate, '5000'],
                                      stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            self.assertIsNone(waiter.poll())
        finally:
            holder.communicate('\n')
        output = waiter.communicate()[0].strip()
        self.assertEqual(waiter.returncode, 0, output)
        self.assertIn('PASS lock acquired', output)

    def test_relay_timeout_resume_fixtures(self):
        driver = self._n6b_driver()
        entry, source, conf, namespace = self._preparation_fixture()

        def trace(root, status, last_run, code):
            with open(os.path.join(root, 'fixture-observation'), 'wb') as stream:
                stream.write('%s\n%d\n%d\n' % (status, last_run, code))

        def attempt(root):
            return json.loads(self._read_preparation_file(root, 'staging/relay-attempt.json'))

        root, identifier = self._n6b_prepare(source, namespace, conf, 'resume-immediate')
        state = self._read_preparation_file(root, 'state.json')
        manifest = self._read_preparation_file(root, 'staging/payload/transition.json')
        self._n6b_call('n6b4-fixture-program', root, identifier, 'immediate')
        first = attempt(root)
        trace(root, 'ready', 100, 4)
        self._n6b_call('n6b4-fixture-resume', root, identifier, error='not attributable')
        trace(root, 'busy', 100, 0)
        nonce = self._n6b_call('n6b4-fixture-start', root, identifier)
        self.assertEqual(nonce, first['nonce'])
        self._n6b_call('n6b4-fixture-resume', root, identifier, error='active or queued')
        trace(root, 'ready', 100, 1)
        self._n6b_call('n6b4-fixture-resume', root, identifier, error='not attributable')
        self._n6b_call('n6b4-fixture-timeout', root, nonce)
        trace(root, 'ready', 100, 4)
        schedule = os.path.join(root, 'fixture-schedule')
        with open(schedule, 'wb') as stream:
            stream.write('inconsistent')
        self._n6b_call('n6b4-fixture-resume', root, identifier, error='Invalid fixture schedule')
        with open(schedule, 'wb') as stream:
            stream.write('immediate')
        self.assertEqual(attempt(root), first)

        holder = subprocess.Popen([driver, 'n6b-hold-lock', root],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        try:
            self.assertEqual(holder.stdout.readline().strip(), 'READY')
            self._n6b_call('n6b4-fixture-resume', root, identifier, error='holds the transition lock')
            self.assertEqual(attempt(root), first)
        finally:
            holder.communicate('\n')
        self._n6b_call('n6b4-fixture-resume', root, identifier)
        second = attempt(root)
        self.assertEqual(second['transition_id'], identifier)
        self.assertNotEqual(second['nonce'], nonce)
        self.assertEqual(second['baseline'], '100')
        trace(root, 'busy', 100, 0)
        second_nonce = self._n6b_call('n6b4-fixture-start', root, identifier)
        self._n6b_call('n6b4-fixture-timeout', root, second_nonce)
        trace(root, 'ready', 100, 4)  # previous scheduler answer, even with a new receipt
        self._n6b_call('n6b4-fixture-resume', root, identifier, error='not attributable')
        self.assertEqual(attempt(root), second)
        self.assertEqual(self._read_preparation_file(root, 'state.json'), state)
        self.assertEqual(self._read_preparation_file(root, 'staging/payload/transition.json'), manifest)

        boot, boot_id = self._n6b_prepare(source, namespace, conf, 'resume-boot')
        self._n6b_call('n6b4-fixture-program', boot, boot_id, 'boot')
        armed = attempt(boot)
        self._n6b_call('n6b4-fixture-resume', boot, boot_id)
        self.assertEqual(attempt(boot), armed)
        self.assertEqual(self._read_preparation_file(boot, 'fixture-schedule'), 'boot')
        self.assertFalse(os.path.exists(os.path.join(boot, 'fixture-run-request')))
        trace(boot, 'busy', 200, 0)
        boot_nonce = self._n6b_call('n6b4-fixture-start', boot, boot_id)
        self.assertEqual(self._read_preparation_file(boot, 'fixture-schedule'), 'disabled')
        self._n6b_call('n6b4-fixture-timeout', boot, boot_nonce)
        self._n6b_call('n6b4-fixture-start', boot, boot_id, error='already consumed')
        trace(boot, 'ready', 200, 4)
        self._n6b_call('n6b4-fixture-resume', boot, boot_id)
        self.assertEqual(self._read_preparation_file(boot, 'fixture-schedule'), 'boot')
        self.assertNotEqual(attempt(boot)['nonce'], boot_nonce)
        self.assertFalse(os.path.exists(os.path.join(boot, 'fixture-run-request')))

    def test_relay_claimed_resolution_fixtures(self):
        self._n6b_driver()
        _, source, conf, namespace = self._preparation_fixture()

        def trace(root, observation):
            with open(os.path.join(root, 'fixture-observation'), 'wb') as stream:
                stream.write(observation)

        def read(root, name):
            return self._read_preparation_file(root, name)

        root, identifier = self._n6b_prepare(source, namespace, conf, 'claim-resolution')
        self._n6b_call('n6b4-fixture-program', root, identifier)
        trace(root, 'busy\n100\n0\n')
        nonce = self._n6b_call('n6b4-fixture-start', root, identifier)
        self._n6b_call('n6b4-fixture-claim', root, identifier, 'busy', error='fixture inactivity failed')
        state = read(root, 'state.json')
        attempt = read(root, 'staging/relay-attempt.json')
        self.assertTrue(json.loads(state)['relay_claimed'])
        self._n6b_call('n6b4-fixture-resolve', root, identifier, error='not disabled and idle')
        self._n6b_call('n6b4-fixture-abandon', root, identifier, error='not disabled and idle')
        trace(root, 'ready\n100\n1\n')
        self.assertEqual(self._n6b_call('n6b4-fixture-resolve', root, identifier), 'PASS fixture inactivity')
        self.assertEqual(read(root, 'state.json'), state)
        self.assertEqual(read(root, 'staging/relay-attempt.json'), attempt)
        pending = os.path.join(root, 'staging', 'installer.pending')
        with open(pending, 'wb') as stream:
            stream.write('uncertain')
        self._n6b_call('n6b4-fixture-resolve', root, identifier, error='cannot be resolved')
        self._n6b_call('n6b4-fixture-abandon', root, identifier, error='cannot be abandoned')
        os.remove(pending)
        self._n6b_call('n6b4-fixture-abandon', root, identifier)
        archive = os.path.join(root, 'archive', identifier)
        self.assertFalse(os.path.exists(os.path.join(root, 'state.json')))
        self.assertFalse(os.path.exists(os.path.join(root, 'fixture-schedule')))
        self.assertEqual(read(archive, 'staging/relay-attempt.json'), attempt)
        self.assertTrue(os.path.isfile(os.path.join(archive, 'staging', 'relay-started-' + nonce)))
        self.assertTrue(json.loads(read(archive, 'state.json'))['relay_claimed'])
        self._n6b_call('n6b4-fixture-abandon', root, identifier)

        interrupted, interrupted_id = self._n6b_prepare(source, namespace, conf, 'claim-interrupted')
        self._n6b_call('n6b4-fixture-program', interrupted, interrupted_id)
        trace(interrupted, 'busy\n200\n0\n')
        self._n6b_call('n6b4-fixture-start', interrupted, interrupted_id)
        self._n6b_call('n6b4-fixture-claim', interrupted, interrupted_id, 'interrupt',
                       error='fixture interrupted after claim')
        self.assertTrue(json.loads(read(interrupted, 'state.json'))['relay_claimed'])
        trace(interrupted, 'ready\n200\n77\n')
        self.assertEqual(self._n6b_call('n6b4-fixture-resolve', interrupted, interrupted_id),
                         'PASS fixture inactivity')

        missing, missing_id = self._n6b_prepare(source, namespace, conf, 'registration-interrupted')
        self._n6b_call('n6b4-fixture-stage-attempt', missing, missing_id)
        attempt = read(missing, 'staging/relay-attempt.json')
        self._n6b_call('n6b4-fixture-program', missing, missing_id, error='explicit relay resumption')
        self._n6b_call('n6b4-fixture-resume', missing, missing_id)
        self.assertEqual(read(missing, 'staging/relay-attempt.json'), attempt)
        self.assertIn(missing_id[1:-1], read(missing, 'fixture-run-request'))
        self._n6b_call('n6b4-fixture-resume', missing, missing_id, error='not attributable')
        os.remove(os.path.join(missing, 'fixture-schedule'))
        self._n6b_call('n6b4-fixture-resume', missing, missing_id, error='uncertain execution')
        self.assertEqual(read(missing, 'staging/relay-attempt.json'), attempt)

    def test_relay_timeout_resume_real_scheduler(self):
        if os.environ.get('PADIT_N6B_REAL_SCHEDULER') != 'fixture-only':
            self.skipTest('Explicit real scheduler qualification opt-in required')
        from win32com.client import Dispatch
        import time

        driver = self._n6b_driver()
        with open(driver, 'rb') as stream:
            self.write('wapttransition.exe', stream.read())
        entry, source, conf, namespace = self._preparation_fixture()
        root, identifier = self._n6b_prepare(source, namespace, conf, 'resume-real')
        state = self._read_preparation_file(root, 'state.json')
        name = 'PADIT-Transition-' + identifier[1:-1]
        scheduler = Dispatch('Schedule.Service')
        scheduler.Connect()
        folder = scheduler.GetFolder('\\')

        def wait_until(predicate):
            deadline = time.time() + 40
            while not predicate():
                self.assertLess(time.time(), deadline, 'Scheduler did not settle')
                time.sleep(0.1)

        try:
            self._n6b_call('n6b4-real-timeout', root, identifier)
            task = folder.GetTask(name)
            wait_until(lambda: task.State not in (2, 4) and task.GetInstances(0).Count == 0
                       and task.LastTaskResult == 4)
            self.assertEqual(self._read_preparation_file(root, 'fixture-system-entry'), 'S-1-5-18')
            self.assertEqual(self._read_preparation_file(root, 'state.json'), state)
            self._n6b_call('n6b4-real-resume', root, identifier)
            wait_until(lambda: os.path.isfile(os.path.join(root, 'fixture-system-result')) and
                       task.State not in (2, 4) and task.GetInstances(0).Count == 0 and task.LastTaskResult == 0)
            self.assertEqual(folder.GetTask(name).Name, name)
            self.assertEqual(self._read_preparation_file(root, 'fixture-system-result'), 'PASS SYSTEM relay claimed')
            settled = json.loads(self._read_preparation_file(root, 'state.json'))
            self.assertEqual(settled['transition_id'], identifier)
            self.assertTrue(settled['relay_claimed'])
            self.assertEqual(settled['state'], 'PRECHECK')
        finally:
            self._n6b_call('n6b-real-cleanup', root, identifier)

    def test_prepared_relay_real_scheduler(self):
        if os.environ.get('PADIT_N6B_REAL_SCHEDULER') != 'fixture-only':
            self.skipTest('Explicit real scheduler qualification opt-in required')
        driver = self._n6b_driver()
        from pywintypes import com_error
        from win32com.client import Dispatch
        scheduler = Dispatch('Schedule.Service')
        scheduler.Connect()
        folder = scheduler.GetFolder('\\')

        def task_name(identifier):
            return 'PADIT-Transition-' + identifier[1:-1]

        def cleanup(root, identifier):
            self._n6b_call('n6b-real-cleanup', root, identifier)
            try:
                folder.GetTask(task_name(identifier))
            except com_error as exc:
                codes = [exc.hresult]
                if exc.excepinfo and exc.excepinfo[5] is not None:
                    codes.append(exc.excepinfo[5])
                if any(code & 0xffffffff == 0x80070002 for code in codes):
                    return
                raise
            self.fail('Fixture task remains registered: ' + task_name(identifier))

        with open(driver, 'rb') as stream:
            self.write('wapttransition.exe', stream.read())
        entry, source, conf, namespace = self._preparation_fixture()

        immediate, identifier = self._n6b_prepare(source, namespace, conf, 'n6b-real-immediate')
        try:
            self.assertEqual(self._n6b_call('n6b-real-program', immediate, identifier, 'immediate'), identifier)
            import time
            deadline = time.time() + 35
            while not os.path.isfile(os.path.join(immediate, 'fixture-system-result')):
                self.assertLess(time.time(), deadline, 'SYSTEM did not report the result')
                time.sleep(0.1)
            self.assertEqual(self._read_preparation_file(immediate, 'fixture-system-entry'), 'S-1-5-18')
            self.assertEqual(self._read_preparation_file(immediate, 'fixture-system-result'), 'PASS SYSTEM relay claimed')
            state = json.loads(self._read_preparation_file(immediate, 'state.json'))
            self.assertEqual(state['state'], 'PRECHECK')
            self.assertTrue(state['relay_claimed'])
        finally:
            cleanup(immediate, identifier)

        boot, boot_id = self._n6b_prepare(source, namespace, conf, 'n6b-real-boot')
        try:
            self.assertEqual(self._n6b_call('n6b-real-program', boot, boot_id, 'boot'), boot_id)
            self.assertEqual(self._n6b_call('n6b-real-program', boot, boot_id, 'boot'), boot_id)
            document = _parse_scheduler_xml(folder.GetTask(task_name(boot_id)).Xml)
            ns = '{http://schemas.microsoft.com/windows/2004/02/mit/task}'
            self.assertEqual(len(document.findall('.//' + ns + 'BootTrigger')), 1)
            self.assertFalse(os.path.exists(os.path.join(boot, 'fixture-system-entry')))
            state_path = os.path.join(boot, 'state.json')
            state = json.loads(self._read_preparation_file(boot, 'state.json'))
            del state['historical_sha256']  # Simulate incomplete state with an extant task.
            with open(state_path, 'wb') as stream:
                json.dump(state, stream)
            self._n6b_call('n6b-real-abandon', boot, boot_id, error='Existing historical relay')
            self.assertEqual(json.loads(self._read_preparation_file(boot, 'state.json')), state)
        finally:
            cleanup(boot, boot_id)
        self._n6b_call('n6b-real-abandon', boot, boot_id)
        self.assertTrue(os.path.isfile(os.path.join(boot, 'archive', boot_id, 'state.json')))
        self.assertFalse(os.path.exists(os.path.join(boot, 'state.json')))

    def test_historical_signer_policy_gate(self):
        entry = PackageEntry(waptfile=self.build()['localpath'])
        source = os.path.join(self.root, 'authenticated')
        entry.unzip_package(target_dir=source, cabundle=self.cert)
        stage = os.path.join(self.root, 'fixture-stage')
        shutil.copytree(source, stage)
        self.console.cabundle = self.cert
        namespace = {}
        with open(os.path.join(source, 'setup.py'), 'rb') as script:
            eval(compile(script.read(), 'setup.py', 'exec'), namespace)
        checks, launches = [], []
        namespace['_check_protected_payload'] = lambda path: None
        pins = {'wapttransition.exe': 'a' * 64, 'waptagent.exe': 'b' * 64}

        def signer(path, handle):
            self.assertTrue(handle)
            checks.append(os.path.basename(path))
            return pins[os.path.basename(path)]

        real_signer = namespace['_windows_authenticode_signer']
        namespace['_windows_authenticode_signer'] = signer

        def launch(path, digest):
            self.assertEqual(checks[-2:], ['wapttransition.exe', 'waptagent.exe'])
            self.assertEqual(path, os.path.join(stage, 'patchs', 'wapttransition.exe'))
            with open(os.path.join(source, 'transition.json'), 'rb') as stream:
                self.assertEqual(digest, hashlib.sha256(stream.read()).hexdigest())
            launches.append(path)

        def gated():
            namespace['with_verified_transition_engine'](self.console, entry, source, stage, launch)

        namespace['_windows_authenticode_signer'] = real_signer
        with self.assertRaisesRegexp(RuntimeError, 'Authenticode verification failed'):
            gated()
        self.assertEqual(launches, [])
        namespace['_windows_authenticode_signer'] = signer
        gated()
        pins['wapttransition.exe'] = 'c' * 64
        with self.assertRaisesRegexp(RuntimeError, 'Unauthorized.*engine'):
            gated()
        pins.update({'wapttransition.exe': 'b' * 64, 'waptagent.exe': 'a' * 64})
        with self.assertRaisesRegexp(RuntimeError, 'Unauthorized.*engine'):
            gated()
        original_archive = entry.localpath
        entry.localpath = source
        with self.assertRaisesRegexp(RuntimeError, 'authenticated WAPT archive'):
            gated()
        entry.localpath = original_archive

        policy_path = os.path.join(source, 'signer-policy.json')
        with open(policy_path, 'rb') as policy:
            original = policy.read()
        for bad in ('{}', original + ' ', None):
            if bad is None:
                os.remove(policy_path)
            else:
                with open(policy_path, 'wb') as policy:
                    policy.write(bad)
            with self.assertRaises(Exception):
                gated()
        self.assertEqual(len(launches), 1)

    def test_historical_isolated_policy_gate(self):
        der = 'approved DER fixture'
        certificate = self.write('approved.der', der)
        self.addCleanup(setattr, waptdevutils, '_verify_isolated_transition_installer',
                        waptdevutils._verify_isolated_transition_installer)
        waptdevutils._verify_isolated_transition_installer = lambda *args: None
        entry = PackageEntry(waptfile=self.build(installer_trust='isolated',
            approved_installer_der_path=certificate)['localpath'])
        source = os.path.join(self.root, 'authenticated-v2')
        entry.unzip_package(target_dir=source, cabundle=self.cert)
        stage = os.path.join(self.root, 'fixture-stage-v2')
        shutil.copytree(source, stage)
        self.console.cabundle = self.cert
        namespace = {}
        with open(os.path.join(source, 'setup.py'), 'rb') as script:
            eval(compile(script.read(), 'setup.py', 'exec'), namespace)
        calls = []
        namespace['_check_protected_payload'] = lambda path: None

        def signer(path, handle):
            self.fail('VM must use the authenticated image digest for the first engine launch')

        def isolated(engine, agent, cert, digest, signer_pin):
            self.assertEqual(digest, hashlib.sha256('inert installer fixture').hexdigest())
            self.assertEqual(signer_pin, hashlib.sha256(der).hexdigest())
            for locked in (engine, agent, cert):
                with self.assertRaises(IOError):
                    with open(locked, 'ab'):
                        pass
            calls.append('isolated')

        def gated():
            namespace['with_verified_transition_engine'](self.console, entry, source, stage,
                lambda engine, digest: calls.append('launch'))

        namespace['_windows_authenticode_signer'] = signer
        namespace['_verify_isolated_installer'] = isolated
        gated()
        self.assertEqual(calls, ['isolated', 'launch'])
        del calls[:]
        staged_engine = os.path.join(stage, 'patchs', 'wapttransition.exe')
        with open(staged_engine, 'rb') as stream:
            engine_bytes = stream.read()
        with open(staged_engine, 'ab') as stream:
            stream.write('tampered')
        with self.assertRaisesRegexp(RuntimeError, 'image differs'):
            gated()
        self.assertEqual(calls, [])
        with open(staged_engine, 'wb') as stream:
            stream.write(engine_bytes)
        staged_der = os.path.join(stage, 'certificates', 'authenticode-installer.der')
        os.remove(staged_der)
        with self.assertRaisesRegexp(RuntimeError, 'Missing or unsafe'):
            gated()
        with open(staged_der, 'wb') as stream:
            stream.write('changed')
        with self.assertRaisesRegexp(RuntimeError, 'DER differs'):
            gated()
        self.assertEqual(calls, [])
        with open(staged_der, 'wb') as stream:
            stream.write(der)
        with open(os.path.join(stage, 'transition.json'), 'ab') as stream:
            stream.write(' ')
        with self.assertRaisesRegexp(RuntimeError, 'approval documents differ'):
            gated()
        self.assertEqual(calls, [])

    def test_historical_policy_v2_fails_closed(self):
        namespace = {}
        template = os.path.join(self.root, 'templates', 'padit_transition_setup.py')
        with open(template, 'rb') as stream:
            eval(compile(stream.read(), template, 'exec'), namespace)
        der = 'approved fixture DER'
        pin = hashlib.sha256(der).hexdigest()
        policy = dict(schema_version=2, installer_trust='isolated-self-signed',
                      installer_certificate=namespace['_INSTALLER_DER'], engine_sha256='a' * 64,
                      installer_sha256=pin)
        authenticated = []
        namespace['_authenticate_transition_package'] = lambda *args: authenticated.append(True)

        def reject(candidate, der_in_manifest, error):
            raw_policy = json.dumps(candidate)
            hashes = {'signer-policy.json': hashlib.sha256(raw_policy).hexdigest()}
            if der_in_manifest:
                hashes[namespace['_INSTALLER_DER']] = pin
            docs = {'signer-policy.json': raw_policy, 'transition.json': json.dumps(dict(
                schema_version=2, deployable=True, components_sha256=hashes))}
            def read(name, limit):
                self.assertTrue(authenticated)
                return docs[name]
            with self.assertRaisesRegexp(RuntimeError, error):
                namespace['_approval_for_locked_package'](None, None, None, None, {}, read, None)
            del authenticated[:]

        reject(dict(policy, schema_version=3), True, 'Unsupported')
        reject(dict(policy, installer_trust='windows'), True, 'Unsupported')
        reject(dict(policy, installer_sha256='bad'), True, 'fingerprint')
        reject(dict(engine_sha256='a' * 64, installer_sha256=pin), True, 'does not match')
        reject(policy, False, 'does not match')

    def test_release_signature_policy_rejects_unsigned_fixture(self):
        waptdevutils._verify_transition_executable = self.release_signature_check
        with self.assertRaises(RuntimeError) as error:
            self.build()
        self.assertIn('valid Authenticode', str(error.exception))
        self.assertEqual(os.listdir(self.output), [])

    @unittest.skipUnless(os.environ.get('PADIT_HANDOFF_FIXTURE'), 'Build the native handoff fixture')
    def test_controlled_native_handoff(self):
        executable = os.environ['PADIT_HANDOFF_FIXTURE']
        package = self.build()['localpath']
        source = os.path.join(self.root, 'source')
        PackageEntry(waptfile=package).unzip_package(target_dir=source, cabundle=self.cert)
        manifest = os.path.join(source, 'transition.json')
        with open(manifest, 'rb') as stream:
            approved = hashlib.sha256(stream.read()).hexdigest()
        namespace = {}
        with open(os.path.join(source, 'setup.py'), 'rb') as stream:
            eval(compile(stream.read(), 'setup.py', 'exec'), namespace)

        def invoke(args, data=None):
            child = subprocess.Popen([executable] + args, stdin=subprocess.PIPE,
                                     stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            out, _ = child.communicate(data)
            return child.returncode, out

        def prepare(root, digest):
            return invoke(['prepare', root, source, digest], '{"uuid":"fixture"}\n')

        helper = os.path.join(source, 'certificates', 'https.pem')
        with open(helper, 'ab') as stream:
            stream.write('# modified')
        bad_root = os.path.join(self.root, 'modified')
        code, out = prepare(bad_root, approved)
        self.assertNotEqual(code, 0)
        self.assertIn('source component SHA256', out)
        self.assertFalse(os.path.exists(os.path.join(bad_root, 'staging', 'historical.json')))
        code, out = invoke(['relay', bad_root, os.path.join(self.root, 'unused.sqlite')])
        self.assertNotEqual(code, 0)
        self.assertIn('No fully staged', out)
        with zipfile.ZipFile(package) as archive:
            with open(helper, 'wb') as stream:
                stream.write(archive.read('certificates/https.pem'))
        code, out = prepare(os.path.join(self.root, 'wrong-manifest'), '0' * 64)
        self.assertNotEqual(code, 0)
        self.assertIn('source component SHA256', out)

        root = os.path.join(self.root, 'transition')
        def native_fixture(package_dir, digest, snapshot):
            code, out = invoke(['prepare', root, package_dir, digest], snapshot + '\n')
            self.assertEqual(code, 0, out)

        namespace['prepare_fixture_handoff']('{"uuid":"fixture"}', source, approved, native_fixture)
        self.assertNotEqual(prepare(root, approved)[0], 0)
        os.rename(source, source + '-removed')
        with open(os.path.join(root, 'state.json'), 'rb') as stream:
            state = json.load(stream)
        self.assertEqual(state['payload_sha256'], approved)
        self.assertEqual(state['state'], 'PRECHECK')
        db_path = os.path.join(self.root, 'fixture.sqlite')
        with sqlite3.connect(db_path) as database:
            database.execute('create table test (id)')
        database.close()

        # Failed relay creation leaves the staged attempt intact and unresolved.
        with self.assertRaises(WindowsError):
            subprocess.Popen([os.path.join(self.root, 'no-relay.exe')])
        self.assertFalse(os.path.exists(os.path.join(root, 'staging', 'fixture-handoff.ready')))
        code, out = invoke(['relay', root, db_path])
        self.assertEqual(code, 0, out)
        self.assertIn('PASS relay', out)

    def test_signed_inventory_manifest_fixture(self):
        result = self.build()
        entry = PackageEntry()
        entry.load_control_from_wapt(result['localpath'])
        entry.unzip_package(target_dir=os.path.join(self.root, 'inventory-verified'), cabundle=self.cert)
        with zipfile.ZipFile(result['localpath']) as package:
            raw = package.read('agent-inventory.json')
            manifest = json.loads(package.read('transition.json'))
            self.assertEqual(raw, waptdevutils._inventory_json(self.inventory_envelope))
            self.assertEqual(manifest['components_sha256']['agent-inventory.json'],
                             hashlib.sha256(raw).hexdigest())
            self.assertEqual(manifest['agent_sha256'], self.inventory_envelope['agent_sha256'])

    def test_signed_inventory_rejects_missing_altered_and_other_agent(self):
        os.unlink(self.inventory_file)
        with self.assertRaisesRegexp(ValueError, 'inventory is required'):
            self.build()
        other = dict(self.inventory_envelope, agent_sha256='0' * 64)
        self.write('fixture.exe.inventory.json', waptdevutils._inventory_json(other))
        with self.assertRaisesRegexp(ValueError, 'does not match'):
            self.build()
        altered = dict(self.inventory_envelope, inventory=dict(self.inventory, dynamic=['different']))
        self.write('fixture.exe.inventory.json', waptdevutils._inventory_json(altered))
        with self.assertRaisesRegexp(ValueError, 'signed PE reference'):
            self.build()
        self.assertEqual(os.listdir(self.output), [])

    def test_inventory_compile_holds_source_and_ancestor_locks(self):
        import subprocess
        source = os.path.join(self.root, 'payload', 'agent.dll')
        os.makedirs(os.path.dirname(source))
        self.write('payload/agent.dll', 'approved bytes')
        recipe = os.path.join(self.root, 'agent.iss')
        frozen = os.path.join(self.root, 'frozen.iss')
        agent = os.path.join(self.root, 'agent.exe')
        original_prepare = waptdevutils._prepare_agent_inventory
        original_compile = subprocess.check_call
        runs = []

        def prepare(compiler, input_recipe, output_recipe, output_agent, pin):
            pin(source)
            self.assertEqual(open(source, 'rb').read(), 'approved bytes')
            self.write('frozen.iss', 'fixture recipe')
            return '{}'

        def compile_fixture(command):
            runs.append(command)
            self.assertFalse(os.path.exists(agent + '.inventory-pending.json'))
            self.assertEqual(command[1], frozen)
            with self.assertRaises(IOError):
                with open(source, 'r+b') as writable:
                    writable.write('changed')
            with self.assertRaises(OSError):
                os.rename(source, source + '.replaced')
            with self.assertRaises(OSError):
                os.rename(os.path.dirname(source), os.path.dirname(source) + '.replaced')
            with open(source, 'rb') as readable:
                self.assertEqual(readable.read(), 'approved bytes')

        try:
            waptdevutils._prepare_agent_inventory = prepare
            subprocess.check_call = compile_fixture
            waptdevutils._compile_agent_inventory('fixture ISCC', recipe, frozen, agent)
        finally:
            waptdevutils._prepare_agent_inventory = original_prepare
            subprocess.check_call = original_compile
        self.assertEqual(len(runs), 1)
        self.assertTrue(os.path.isfile(agent + '.inventory-pending.json'))
        os.rename(source, source + '.released')
        os.rename(source + '.released', source)
        os.unlink(agent + '.inventory-pending.json')
        runs = []
        try:
            waptdevutils._prepare_agent_inventory = prepare
            subprocess.check_call = lambda command: runs.append(command)
            with open(source, 'r+b'):
                waptdevutils._compile_agent_inventory('fixture ISCC', recipe, frozen, agent)
        finally:
            waptdevutils._prepare_agent_inventory = original_prepare
            subprocess.check_call = original_compile
        self.assertEqual(runs, [['fixture ISCC', recipe]])
        self.assertFalse(os.path.exists(agent + '.inventory-pending.json'))

    def test_frozen_agent_inventory_entries(self):
        product = os.path.join(self.root, 'inputs')
        os.makedirs(os.path.join(product, 'empty'))
        os.makedirs(os.path.join(product, 'nested'))
        self.write('inputs/root.dll', 'fixture')
        self.write('inputs/nested/plugin.dll', 'fixture')
        self.write('inputs/nested/skip.dll', 'fixture')
        recipe = r'''
[Setup]
AppId=WAPT
CloseApplications=Yes
RestartApplications=No
RestartIfNeededByRun=False
ChangesEnvironment=True
OutputBaseFilename=waptagent
PrivilegesRequired=admin
[Files]
Source: "inputs\*.dll"; DestDir: "{app}\DLLs"; Excludes: "skip.dll"; Flags: recursesubdirs createallsubdirs
Source: "inputs\root.dll"; DestDir: "{app}"; DestName: "bootstrap.dll"; Check: ClassicInstall()
Source: "inputs\root.dll"; DestDir: "{app}"; DestName: "transition.dll"; Check: TransitionMode()
Source: "inputs\optional.dll"; DestDir: "{app}"; Flags: skipifsourcedoesntexist
[Dirs]
Name: "{app}\private"
[InstallDelete]
Type: files; Name: "{app}\*.pyc"; Check: CleanAgentRuntime()
[Code]
'''
        original = waptdevutils._INVENTORY_CODE_SHA256
        try:
            waptdevutils._INVENTORY_CODE_SHA256 = waptdevutils._inventory_code_digest([])
            frozen = []
            result = waptdevutils._describe_agent_recipe(recipe, self.root, frozen)
            self.write('inputs/nested/late.dll', 'appears after expansion')
            effective = '\n'.join(frozen)
            self.assertNotIn('late.dll', effective)
            self.assertNotIn('*.dll', effective)
            self.assertNotIn('skip.dll', effective)
            self.assertNotIn('optional.dll', effective)
            self.assertTrue(result['effects'][3]['absent'])
            with self.assertRaisesRegexp(ValueError, 'Unsafe Inno inventory destination'):
                waptdevutils._describe_agent_recipe(recipe.replace('transition.dll', 'BOOTST~1.DLL'),
                                                    self.root, [])
            self.assertIn('TransitionContentName|', effective)
            self.assertIn('destname: "bootstrap.dll"', effective)
            self.assertIn('|transition.dll}', effective)
            self.assertIn('check: "ClassicInstall()"', effective)
            self.assertIn('check: "TransitionMode()"', effective)
            private_files = [line for line in frozen if 'TransitionContentName|' in line]
            classic_files = [line for line in private_files if 'check: "ClassicInstall()"' in line]
            transition_files = [line for line in private_files if 'check: "TransitionMode()"' in line]
            self.assertEqual(len(classic_files), 2)
            self.assertEqual(len(transition_files), 3)
            self.assertTrue(all('ignoreversion' not in line for line in classic_files))
            self.assertTrue(all('flags: "ignoreversion"' in line for line in transition_files))
            self.assertIn(r'name: "{app}\DLLs\empty"', effective)
            with self.assertRaisesRegexp(ValueError, 'Required Inno source'):
                waptdevutils._describe_agent_recipe(recipe.replace('skipifsourcedoesntexist', 'ignoreversion'),
                                                    self.root, [])
            with self.assertRaisesRegexp(ValueError, 'Uncovered Inno file effect'):
                waptdevutils._describe_agent_recipe(recipe.replace('Check: ClassicInstall()',
                    'Check: ClassicInstall() and X or True'), self.root, [])
            with self.assertRaisesRegexp(ValueError, 'Conflicting Inno file destinations'):
                waptdevutils._describe_agent_recipe(recipe.replace('transition.dll', 'BOOTSTRAP.DLL'),
                                                    self.root, [])
            self.assertEqual(result['effects'][0]['files'],
                             [r'{app}\DLLs\nested\plugin.dll', r'{app}\DLLs\root.dll'])
            self.assertIn(r'{app}\DLLs\empty', result['effects'][0]['directories'])
            self.assertEqual(result['effects'][1]['files'], [r'{app}\bootstrap.dll'])
            self.assertEqual(result['effects'][1]['mode'], 'classic')
            self.assertEqual(result['effects'][2]['mode'], 'transition')
            self.assertIn('{param:TRANSITION_INI}', ' '.join(result['dynamic']))
            with self.assertRaisesRegexp(ValueError, 'Unreviewed Inno code'):
                waptdevutils._describe_agent_recipe(recipe + 'procedure new_effect;', self.root)
            with self.assertRaisesRegexp(ValueError, 'Uncovered Inno file effect'):
                waptdevutils._describe_agent_recipe(recipe.replace('Flags: recursesubdirs',
                                                                  'Flags: regserver recursesubdirs'), self.root)
        finally:
            waptdevutils._INVENTORY_CODE_SHA256 = original

    def test_finalization_waits_for_current_inventory(self):
        class PendingMigration(object):
            def migration_id(self, active_only=False):
                if not active_only:
                    raise AssertionError('Finalization must use the active transition')
                return 'current-transition'

            def read_param(self, name):
                if name != 'padit_migration_inventory':
                    raise AssertionError('Unexpected parameter')
                return 'previous-transition'

        original = common.subprocess.check_call
        self.addCleanup(setattr, common.subprocess, 'check_call', original)
        calls = []
        common.subprocess.check_call = lambda *args, **kwargs: calls.append(args)
        common.Wapt.finalize_migration.im_func(PendingMigration())
        self.assertEqual(calls, [])

    def test_closed_migration_provenance_matches_endpoint(self):
        from win32com.shell import shell
        root = os.path.join(self.root, 'PADIT', 'Transition')
        os.makedirs(root)
        original = shell.SHGetFolderPath
        self.addCleanup(setattr, shell, 'SHGetFolderPath', original)
        shell.SHGetFolderPath = lambda *args: unicode(self.root, 'mbcs')
        identifier = '028684ff-2d55-46ba-aa3c-f2d40a69dc28'
        class WaptStatus(object):
            host_uuid = 'fixture'
            wapt_base_dir = r'C:\PADIT'

        class Server(object):
            server_url = 'https://target.example.test'

        status = WaptStatus()
        status.waptserver = Server()
        with open(os.path.join(root, 'migration.json'), 'wb') as stream:
            json.dump(dict(state='COMPLETED', local_install_verified='plan',
                           transition_id=identifier, host=dict(uuid=status.host_uuid),
                           source=dict(install_dir=status.wapt_base_dir),
                           target=dict(url=status.waptserver.server_url)), stream)
        self.assertEqual(common.Wapt.migration_id.im_func(status), identifier)
        self.assertIsNone(common.Wapt.migration_id.im_func(status, active_only=True))
        status.waptserver.server_url = 'https://another.example.test'
        self.assertIsNone(common.Wapt.migration_id.im_func(status))

    def test_inventory_normalization_excludes_transition_code(self):
        before = ["function PrepareToInstall(var NeedsRestart: Boolean): String;",
                  "begin", "result := '';", "end;"]
        after = before[:]
        after[2] = "result := 'refuse';"
        self.assertNotEqual(waptdevutils._inventory_code_digest(before),
                            waptdevutils._inventory_code_digest(after))
        before[0] = "function GetRepoURL(Param:String):String;"
        after[0] = before[0]
        self.assertEqual(waptdevutils._inventory_code_digest(before),
                         waptdevutils._inventory_code_digest(after))

    def test_inventory_cache_and_upgrade_package_transfer(self):
        original = os.environ.get('LOCALAPPDATA')
        if original is None:
            self.addCleanup(os.environ.pop, 'LOCALAPPDATA', None)
        else:
            self.addCleanup(os.environ.__setitem__, 'LOCALAPPDATA', original)
        os.environ['LOCALAPPDATA'] = os.path.join(self.root, 'console-a')
        raw = waptdevutils._inventory_json(self.inventory_envelope)
        digest = self.inventory_envelope['agent_sha256']
        properties = dict(FileVersion=self.inventory_envelope['agent_version'],
                          OriginalFilename=waptdevutils._inventory_pe_reference(self.inventory))
        waptdevutils._retain_agent_inventory(digest, raw)
        self.assertEqual(os.listdir(waptdevutils._agent_inventory_store(digest)),
                         ['waptagent.exe.inventory.json'])
        os.unlink(self.inventory_file)
        self.assertEqual(waptdevutils._read_agent_inventory(self.agent, properties, digest), raw)

        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        sources = os.path.join(self.root, 'transfer-upgrade')
        shutil.copytree(os.path.join(root, 'waptupgrade'), sources)
        shutil.copyfile(self.agent, os.path.join(sources, 'waptagent.exe'))
        with open(os.path.join(sources, 'waptagent.exe.inventory.json'), 'wb') as stream:
            stream.write(raw)
        self.write('waptdeploy.exe', 'inert upgrade engine')
        waptdevutils.get_file_properties = lambda path: {'FileVersion': '1.8.3.7759'}
        waptdevutils.build_waptupgrade_package(self.console, self.repo, sources_directory=sources,
            target_directory=self.output, key_password='key-password-test',
            wapt_server_user='fixture-admin', wapt_server_passwd='fixture-password')
        os.environ['LOCALAPPDATA'] = os.path.join(self.root, 'console-b')
        received = os.path.join(self.root, 'verified-upload', 'waptagent.exe')
        self.assertTrue(os.path.isfile(received))
        self.assertEqual(waptdevutils._read_agent_inventory(received, properties, digest), raw)

    def test_normal_edit_and_build_handle_development_files(self):
        result = self.build(source_server_url='https://[2001:db8::1]:8443/wapt')
        target = os.path.join(self.root, 'edit')
        entry = common.Wapt.edit_package.im_func(
            self.console, result['localpath'], target_directory=target, cabundle=self.cert)
        self.assertEqual(self.console.projects, ['pyscripter', 'vscode'])
        entry.build_package(target_directory=self.root)
        with zipfile.ZipFile(entry.localpath) as package:
            for path in ('WAPT/wapt.psproj', '.env', '.vscode/launch.json', '.vscode/settings.json'):
                self.assertIn(path, package.namelist())

    def test_configured_prefix_and_revision_from_latest_package(self):
        self.console.config.set('global', 'default_package_prefix', 'another-site')
        name = 'another-site-padit-transition'
        self.repo.entries = [PackageEntry(name, '1.8.3.7749-7'),
                             PackageEntry(name, '1.8.3.7748-12')]
        result = self.build()
        self.assertEqual(result['package'], name)
        self.assertEqual(self.repo.request, name)
        self.assertEqual(result['version'], '1.8.3.7759-8')

    def test_required_parameters_and_credentials_in_urls(self):
        arguments = dict(self.arguments)
        del arguments['source_server_url']
        with self.assertRaises(TypeError):
            waptdevutils.build_transition_package(**arguments)
        for field, value in (('agent_path', os.path.join(self.root, 'absent.exe')),
                             ('source_server_url', None),
                             ('source_server_url', 'ftp://source.example.test'),
                             ('source_server_url', 'https://user:secret@source.example.test'),
                             ('source_server_url', 'https://source.example.test?token=secret'),
                             ('source_server_url', 'https://source.example.test/#fragment'),
                             ('source_server_url', 'https://source.example.test:65536'),
                             ('source_server_url', 'https://source.example.test:'),
                             ('source_server_url', 'https://[2001:db8::xyz]/wapt'),
                             ('source_server_url', 'https://[2001:::1]/wapt'),
                             ('source_server_url', 'https://source..example.test'),
                             ('target_server_url', 'http://target.example.test'),
                             ('target_server_url', ''),
                             ('target_repo_url', 'https://admin:password@target.example.test/wapt'),
                             ('target_repo_url', 'https://target.example.test/wapt?token=secret'),
                             ('https_certificate_path', None),
                             ('package_certificate_path', None)):
            with self.assertRaises(ValueError):
                self.build(**{field: value})
            self.assertEqual(os.listdir(self.output), [])
        self.console.config.remove_option('global', 'default_package_prefix')
        with self.assertRaises(ValueError):
            self.build()

    def test_transition_is_exported_for_the_historical_server(self):
        with self.assertRaises(RuntimeError) as error:
            self.build(publish=True)
        self.assertIn('historical server', str(error.exception))
        self.assertEqual(self.console.uploads, [])
        self.assertEqual(self.repo.updates, 0)
        self.assertEqual(os.listdir(self.output), [])

    def test_cleanup_on_signing_error(self):
        def fail_sign(*args, **kwargs):
            raise RuntimeError('Simulated signing error')

        self.addCleanup(setattr, PackageEntry, 'sign_package', PackageEntry.sign_package.im_func)
        PackageEntry.sign_package = fail_sign
        with self.assertRaises(RuntimeError) as error:
            self.build()
        self.assertEqual(str(error.exception), 'Simulated signing error')
        self.assertEqual(self.console.uploads, [])
        self.assertEqual(os.listdir(self.output), [])

    def test_waptupgrade_still_builds_signs_and_uploads(self):
        root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        sources = os.path.join(self.root, 'upgrade')
        shutil.copytree(os.path.join(root, 'waptupgrade'), sources)
        waptdevutils.get_file_properties = lambda path: {'FileVersion': '1.8.3.7759'}
        result = waptdevutils.build_waptupgrade_package(
            self.console, self.repo, sources_directory=sources,
            target_directory=self.output, key_password='key-password-test',
            wapt_server_user='admin-test', wapt_server_passwd='server-password-test')
        self.assertEqual(result['package'], 'test-site-waptupgrade')
        self.assertEqual(result['version'], '1.8.3.7759-1')
        self.assertEqual(len(self.console.uploads), 1)
        self.assertEqual(self.repo.updates, 2)

if __name__ == '__main__':
    unittest.main()
