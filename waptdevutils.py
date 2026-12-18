#!/usr/bin/python
# -*- coding: utf-8 -*-
# -----------------------------------------------------------------------
#    This file is part of WAPT
#    Copyright (C) 2013  Tranquil IT Systems http://www.tranquil.it
#    WAPT aims to help Windows systems administrators to deploy
#    setup and update applications on users PC.
#
#    WAPT is free software: you can redistribute it and/or modify
#    it under the terms of the GNU General Public License as published by
#    the Free Software Foundation, either version 3 of the License, or
#    (at your option) any later version.
#
#    WAPT is distributed in the hope that it will be useful,
#    but WITHOUT ANY WARRANTY; without even the implied warranty of
#    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#    GNU General Public License for more details.
#
#    You should have received a copy of the GNU General Public License
#    along with WAPT.  If not, see <http://www.gnu.org/licenses/>.
#
# -----------------------------------------------------------------------
"""
 A collection of utility python functions for WaptConsole lazarus application.

 This module is imported in waptconsole using python4delphi.

 Some tasks are easier to script in Python than to use raw Freepascal
 as common.Wapt class already implements many use full mechanisms.

 Notes :
  - This module will be less and less used as Wapconsole will use waptserver
    exported functions instead of local Wapt functions (except crypto signatures)

"""
from __future__ import absolute_import
from __future__ import print_function
from waptutils import __version__

import sys,os
import base64
import hashlib
import re
import shutil
import psutil
import common
import json
import jinja2
import requests

if os.name == "nt":
    import active_directory

import codecs
from iniparse import RawConfigParser
import getpass

import tempfile
from contextlib import contextmanager
from tempfile import mkdtemp

from shutil import rmtree

from setuphelpers import makepath,filecopyto,run
from setuphelpers import mkdirs,isfile,remove_file,get_file_properties,messagebox
from setuphelpers import uac_enabled,inifile_readstring,shell_launch

if sys.platform == 'win32':
    from setuphelpers import registered_organization

from waptutils import ensure_list,ensure_unicode,Version,default_http_headers
from waptcrypto import check_key_password,SSLCABundle,SSLCertificate,SSLPrivateKey
from waptcrypto import NOPASSWORD_CALLBACK,sha256_for_file
from waptpackage import PackageEntry,WaptRemoteRepo,PackageVersion,HostCapabilities,PackageRequest

from common import Wapt,WaptServer,WaptHostRepo,logger

def get_private_key_encrypted(certificate_path,password=None):
    """Load certificate and finc matching Key in same dir.
        Return path to private_key if key is encrypted
    Args:
        certificate_path (str): path to personal certificate

    Returns
        str: path to matching private key
    """
    cert = SSLCertificate(certificate_path)
    if isinstance(password,unicode):
        password = password.encode('utf8')
    try:
        if password is None or password == '':
            key = cert.matching_key_in_dirs(password_callback=NOPASSWORD_CALLBACK,private_key_password = None)
        else:
            key = cert.matching_key_in_dirs(private_key_password = password)
        if key:
            return key.private_key_filename
        else:
            return ''
    except Exception as e:
        print(e)
        return ''

_AGENT_INVENTORY = 'agent-inventory.json'
_INVENTORY_MARKER = 'PI1-'
_UPGRADE_INSTALLER_CONTRACT = 'PADIT upgrade retains the historical service and configuration'
_INVENTORY_LIMIT = 4 * 1024 * 1024
_INVENTORY_CODE_SHA256 = '8958efcf629e7925c3991667a8a9cf04851fb0ab14f858495b03f3d144d39aa3'

_INVENTORY_DYNAMIC_EFFECTS = [
    r'Inno transition trust: install {app}\padit-transition-https.cabundle',
    r'Inno transition trust: install {param:TRANSITION_PACKAGES_DIR}\padit-transition-packages.pem',
    'Inno uninstall: resolve uninstall executable and data file under {app} and WAPT_is1 registry metadata',
    'Inno ChangesEnvironment: environment-change notification',
    'Inno stops WAPT processes on both upgrade paths',
    _UPGRADE_INSTALLER_CONTRACT,
]


_PRIVATE_VC9_FILES = frozenset(('vcredist_x86.exe', 'mfc90.dll', 'mfc90u.dll',
                                 'mfcm90.dll', 'mfcm90u.dll', 'microsoft.vc90.mfc.manifest'))


def _check_vc9_payload(effects):
    # Also reject an older agent when publishing or preparing a transition.
    for effect in effects:
        for path in effect.get('files', []):
            if os.path.basename(path).lower() in _PRIVATE_VC9_FILES:
                raise ValueError('Agent contains a private VC9 component: %s' % path)


def _inventory_json(data):
    return json.dumps(data, sort_keys=True, separators=(',', ':'), ensure_ascii=True)


def _inventory_pe_reference(inventory):
    digest = hashlib.sha256(_inventory_json(inventory)).digest()
    return _INVENTORY_MARKER + base64.urlsafe_b64encode(digest).rstrip('=')


def _inventory_fields(line):
    fields = {}
    pattern = re.compile(r'\s*([A-Za-z]+):\s*("(?:[^"]|"")*"|[^;]*)(?:;|$)')
    while line.strip():
        match = pattern.match(line)
        if not match or match.group(1).lower() in fields:
            raise ValueError('Unsupported Inno inventory entry')
        key, value = match.groups()
        fields[key.lower()] = value.strip().strip('"')
        line = line[match.end():]
    return fields


def _inventory_destination(value):
    if not re.match(r'^\{app\}(?:\\[^<>:"|/\r\n{}]+)*$', value, re.I):
        raise ValueError('Unsupported Inno inventory destination')
    for part in value.split('\\')[1:]:
        if (not part or part in ('.', '..') or part.endswith((' ', '.')) or
                re.search(r'~[0-9]+(?:\.|$)', part) or
                re.match(r'(?i)^(?:CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(?:\.|$)', part)):
            raise ValueError('Unsafe Inno inventory destination')
    return value


_CLASSIC_INVENTORY_CHECKS = frozenset((
    'ClassicInstall()', "ClassicInstall() and NeedsAddPath('{app}')",
    'ClassicInstall() and VCRedistNeedsInstall()', 'ClassicInstall() and InstallCertCheck()',
    'ClassicInstall() and CopyPackagesTrustedCACheck()', 'ClassicInstall() and CopyServersTrustedCACheck()',
    'ClassicInstall() and MustChangeServerConfig',
    'ClassicInstall() and MustChangeHostUUID', 'ClassicInstall() and Not IsWaptAgent()',
))


_STARTUP_ICONS = {
    r'{commonstartup}\PADIT tray helper': dict(filename=r'{app}\wapttray.exe',
        tasks='autorunTray', flags='excludefromshowinnewinstall'),
    r'{commonstartup}\PADIT session setup': dict(filename=r'{app}\wapt-get.exe',
        parameters='session-setup ALL', flags='runminimized excludefromshowinnewinstall'),
}
_LEGACY_STARTUP_LINKS = frozenset((
    r'{commonstartup}\WAPT tray helper.lnk',
    r'{commonstartup}\WAPT session setup.lnk',
))


def _inventory_code_digest(lines):
    # Only the named classic configuration functions may interpolate these
    # literals. All other code, including PrepareToInstall, is covered verbatim.
    params = dict(installcertcheck='InstallCerts', gethiberboot_enabled='DisableHiberBoot',
                  getstartpackages='StartPackages', relocatecertdirwaptbase='verify_cert',
                  mustchangehostuuid='use_random_uuid', gethostprofiles='append_host_profiles',
                  getwaptaudittaskperiod='waptaudit_task_period')
    url_keys = dict(getrepourl='repo_url', getwaptserverurl='wapt_server')
    routine = ''
    normalized = []
    for line in lines:
        line = line.strip()
        header = re.match(r'(?i)^(?:function|procedure)\s+(\w+)', line)
        if header:
            routine = header.group(1).lower()
        if routine in url_keys:
            line = re.sub(r"^result := '[^']*';$", "result := '<value>';", line)
            prefix = re.escape("GetIniString('Global', '%s'," % url_keys[routine])
            line = re.sub(r"(" + prefix + r")'[^']*'(, ExpandConstant)", r"\1'<value>'\2", line)
        # The console embeds a single certificate filename, never an Inno expression.
        if routine == 'relocatecertdirwaptbase' and re.match(
                r"^certdir := ExpandConstant\('\{param:verify_cert\|\{app\}\\ssl\\server\\"
                r"[\w-][\w .-]*\.[A-Za-z0-9]+\}'\);$", line, re.U):
            line = "certdir := ExpandConstant('{param:verify_cert|<value>}');"
        if routine in params:
            prefix = re.escape('{param:' + params[routine] + '|')
            line = re.sub(r'(' + prefix + r")[^'{}]*(\})", r"\1<value>\2", line)
        if line:
            normalized.append(line)
    return hashlib.sha256(u'\n'.join(normalized).encode('utf-8')).hexdigest()


def _explicit_inno_entry(fields):
    return '; '.join('%s: "%s"' % (key, value.replace('"', '""'))
                     for key, value in sorted(fields.items()))


def _inventory_matches(source, excludes, flags, recipe_dir):
    """Use Win32 wildcard matching, including short-name aliases."""
    import pywintypes
    import win32file

    source = os.path.join(recipe_dir, source)
    root, pattern = os.path.split(source)
    if '*' in root or '?' in root or not pattern:
        raise ValueError('Unsupported Inno source path')
    filters = []
    for value in excludes:
        value = value.strip().lower()
        if value:
            prefix = '^' if value.startswith('\\') else r'(?:^|\\)'
            pattern_re = re.escape(value.lstrip('\\')).replace(r'\*', '.*').replace(r'\?', '.')
            filters.append(re.compile(prefix + pattern_re + '$'))

    def entries(path):
        try:
            return win32file.FindFilesW(path)
        except pywintypes.error as exc:
            if exc.winerror in (2, 3):
                return []
            raise

    def excluded(path):
        return any(pattern.search(path.lower()) for pattern in filters)

    files, directories = [], []
    def visit(directory, relative):
        for info in entries(os.path.join(directory, pattern)):
            name = info[8]
            path = os.path.join(relative, name)
            if info[0] & 16 or excluded(path):
                continue
            if info[0] & 1024:
                raise ValueError('Reparse point in agent build inputs')
            files.append(path)
        if 'recursesubdirs' not in flags:
            return
        for info in entries(os.path.join(directory, '*')):
            name = info[8]
            path = os.path.join(relative, name)
            if not (info[0] & 16) or name in ('.', '..') or excluded(path):
                continue
            if info[0] & 1024:
                raise ValueError('Reparse point in agent build inputs')
            if 'createallsubdirs' in flags:
                directories.append(path)
            visit(os.path.join(directory, name), path)
    visit(root, '')
    return sorted(files, key=lambda value: value.lower()), sorted(directories)


def _describe_agent_recipe(text, recipe_dir, frozen=None, lock_input=None):
    sections = {}
    source_lines = text.splitlines()
    file_lines, dir_lines, directory_entries = [], [], []
    replacements = {}
    destinations = {}
    lines = []
    for index, line in enumerate(source_lines):
        stripped = line.strip()
        if re.match(r'^\[[A-Za-z]+\]$', stripped):
            lines = sections.setdefault(stripped[1:-1].lower(), [])
        elif stripped and (lines is sections.get('code') or not stripped.startswith(';')):
            lines.append(stripped)
            if lines is sections.get('files'):
                file_lines.append(index)
            elif lines is sections.get('dirs'):
                dir_lines.append(index)
    allowed = set('setup languages tasks custommessages code files dirs installdelete ini registry run icons uninstallrun'.split())
    if set(sections) - allowed:
        raise ValueError('Unsupported Inno section in agent inventory')
    if _inventory_code_digest(sections.get('code', [])) != _INVENTORY_CODE_SHA256:
        raise ValueError('Unreviewed Inno code in agent inventory')
    setup = {}
    for line in sections.get('setup', []):
        key, sep, value = line.partition('=')
        if not sep or key.lower() in setup:
            raise ValueError('Unsupported Inno setup directive')
        setup[key.lower()] = value.strip()
    expected = dict(appid='WAPT', setuplogging='yes', closeapplications='Yes', restartapplications='No',
                    restartifneededbyrun='False', changesenvironment='True',
                    outputbasefilename='waptagent', privilegesrequired='admin')
    metadata = set('appname appversion uninstalldisplayname versioninfoversion versioninfotextversion appcopyright defaultgroupname apppublisher outputdir solidcompression apppublisherurl appsupporturl minversion licensefile setupiconfile appvername defaultdirname disableprogramgrouppage'.split())
    if set(setup) - set(expected) - metadata or any(setup.get(k) != v for k, v in expected.items()):
        raise ValueError('Unreviewed Inno setup directives')
    effects = []
    for section in ('files', 'dirs', 'installdelete', 'ini', 'registry', 'run', 'icons', 'uninstallrun'):
        for index, line in enumerate(sections.get(section, [])):
            fields = _inventory_fields(line)
            check = fields.get('check', '')
            flags = fields.get('flags', '').lower().split()
            classic = check in _CLASSIC_INVENTORY_CHECKS
            name = fields.get('name', '')
            if section == 'installdelete' and name in _LEGACY_STARTUP_LINKS:
                if fields != dict(name=name, type='files'):
                    raise ValueError('Uncovered Inno Startup cleanup effect')
                effects.append(dict(section='startupdelete', mode='both', destination=name, operation='files'))
                continue
            if section == 'icons' and name in _STARTUP_ICONS and not classic:
                if fields != dict(_STARTUP_ICONS[name], name=name):
                    raise ValueError('Uncovered Inno Startup icon effect')
                effects.append(dict(section='icons', mode='both', subject=name, tasks=fields.get('tasks', '')))
                continue
            if section in ('ini', 'registry', 'run', 'icons', 'uninstallrun'):
                tray = (section == 'run' and fields.get('filename') == r'{app}\wapttray.exe'
                        and 'skipifsilent' in flags)
                if not (classic or tray or section == 'uninstallrun'):
                    raise ValueError('Uncovered Inno Windows effect')
                # Do not export machine-specific INI values or command arguments.
                effects.append(dict(section=section, mode='uninstall' if section == 'uninstallrun'
                                    else 'classic', condition=check, tasks=fields.get('tasks', ''),
                                    subject=fields.get('valuename') or fields.get('key') or
                                    fields.get('statusmsg') or fields.get('name', '')))
                continue
            if section == 'files':
                if check == 'TransitionMode()' and 'external' in flags:
                    route = (fields.get('source'), fields.get('destdir'), fields.get('destname'))
                    if (route not in (('{param:verify_cert}', '{app}', 'padit-transition-https.cabundle'),
                                      ('{param:CopyPackagesTrustedCA}', '{param:TRANSITION_PACKAGES_DIR}',
                                       'padit-transition-packages.pem')) or
                            set(fields) != set(('source', 'destdir', 'destname', 'flags', 'check')) or
                            sorted(flags) != ['external', 'ignoreversion']):
                        raise ValueError('Uncovered Inno transition trust file')
                    # The restore plan binds both sources to the authenticated payload.
                    continue
                allowed_fields = set('source destdir destname flags excludes tasks check beforeinstall'.split())
                allowed_flags = set('createallsubdirs recursesubdirs ignoreversion skipifsourcedoesntexist restartreplace external dontcopy'.split())
                if (set(fields) - allowed_fields or set(flags) - allowed_flags or
                        (check and not classic and check != 'TransitionMode()') or
                        fields.get('beforeinstall', '') not in ('', "killtask('wapttray.exe')",
                            "killtask('waptself.exe')", "killtask('waptmessage.exe')", 'RequirePrivateVc9Removed') or
                        (('restartreplace' in flags or 'external' in flags) and not classic)):
                    raise ValueError('Uncovered Inno file effect')
                if 'dontcopy' in flags:
                    if (flags != ['dontcopy'] or set(fields) != set(('source', 'flags')) or
                            '*' in fields['source'] or '?' in fields['source']):
                        raise ValueError('Uncovered Inno temporary file effect')
                    temporary_source = os.path.join(recipe_dir, fields['source'])
                    if not os.path.isfile(temporary_source):
                        raise ValueError('Required Inno temporary source is missing')
                    if lock_input is not None:
                        lock_input(temporary_source)
                    continue
                dest = _inventory_destination(fields['destdir'].rstrip('\\'))
                if fields.get('beforeinstall') == 'RequirePrivateVc9Removed' and (
                        dest.lower() != r'{app}' or os.path.basename(fields['source']).lower() != 'waptpython.exe'
                        or set(fields) != set(('source', 'destdir', 'beforeinstall'))):
                    raise ValueError('Uncovered Inno VC9 cleanup guard')
                pattern = os.path.basename(fields['source'])
                rename = fields.get('destname', '')
                for name in (pattern, rename):
                    if name and ('\\' in name or '/' in name or name in ('.', '..')):
                        raise ValueError('Unsupported Inno source pattern or rename')
                if 'external' in flags:
                    if fields['source'] not in ('{param:CopyPackagesTrustedCA}', '{param:CopyServersTrustedCA}'):
                        raise ValueError('Uncovered Inno external source')
                    pattern = fields['source']
                excludes = fields.get('excludes', '').split(',') if fields.get('excludes') else []
                effect = dict(section=section, mode='classic' if classic else
                              'transition' if check else 'both', condition=check,
                              destination=dest, pattern=pattern, rename=rename, excludes=excludes,
                              flags=flags, tasks=fields.get('tasks', ''))
                if 'external' not in flags:
                    files, directories = _inventory_matches(fields['source'], excludes, flags, recipe_dir)
                    if rename and ('*' in pattern or '?' in pattern or len(files) > 1):
                        raise ValueError('Unsupported wildcard rename')
                    if not files and 'skipifsourcedoesntexist' not in flags:
                        raise ValueError('Required Inno source is missing')
                    effect['absent'] = not files and not directories
                    effect['files'] = [_inventory_destination(os.path.join(dest, rename or path)) for path in files]
                    effect['directories'] = [_inventory_destination(os.path.join(dest, path)) for path in directories]
                    effective_flags = [flag for flag in flags if flag not in
                                       ('recursesubdirs', 'createallsubdirs', 'skipifsourcedoesntexist')]
                    common = dict((key, fields[key]) for key in ('check', 'tasks', 'beforeinstall')
                                  if fields.get(key))
                    explicit = []
                    source_root = os.path.dirname(os.path.join(recipe_dir, fields['source']))
                    effect['sha256'] = []
                    for relative, target in zip(files, effect['files']):
                        source = os.path.join(source_root, relative)
                        if lock_input is not None:
                            lock_input(source)
                        effect['sha256'].append(sha256_for_file(source))
                        key = target.lower()
                        mode = effect['mode']
                        basename = os.path.basename(relative).lower()
                        for previous, previous_mode, previous_source in destinations.get(key, []):
                            disjoint = set((mode, previous_mode)) == set(('classic', 'transition'))
                            # The recipe installs explicit Python launchers then the Scripts tree.
                            shim = (target == previous and mode == previous_mode == 'both' and
                                    key in (r'{app}\scripts\python.exe', r'{app}\scripts\pythonw.exe') and
                                    previous_source == 'wapt' + basename)
                            if target != previous or not (disjoint or shim):
                                raise ValueError('Conflicting Inno file destinations')
                        destinations.setdefault(key, []).append((target, mode, basename))
                        entry = dict(common, source=os.path.join(source_root, relative), destdir=os.path.dirname(target))
                        if rename:
                            entry['destname'] = rename
                        if effective_flags:
                            entry['flags'] = ' '.join(effective_flags)
                        if mode == 'both' and 'ignoreversion' not in effective_flags:
                            classic_entry = dict(entry, check='ClassicInstall()')
                            explicit.append(_explicit_inno_entry(classic_entry))
                            entry['check'] = 'TransitionMode()'
                        if mode != 'classic' and 'ignoreversion' not in effective_flags:
                            entry['flags'] = ' '.join(effective_flags + ['ignoreversion'])
                        explicit.append(_explicit_inno_entry(entry))
                    for directory in effect['directories']:
                        entry = dict((key, common[key]) for key in ('check', 'tasks') if key in common)
                        entry['check'] = 'ClassicInstall()' if not check else check
                        if check == 'TransitionMode()':
                            raise ValueError('Uncovered transition-only automatic directory')
                        directory_entries.append(_explicit_inno_entry(dict(entry, name=directory)))
                    if effect['mode'] != 'classic' and 'ignoreversion' not in flags:
                        effect['flags'] = flags + ['ignoreversion']
                    replacements[file_lines[index]] = explicit
                effects.append(effect)
            else:
                if section == 'dirs':
                    covered = set(fields) <= set(('name', 'permissions', 'check')) and (
                        not check or check == 'ClassicInstall()') and (
                        'permissions' not in fields or classic)
                else:
                    covered = set(fields) == set(('name', 'type', 'check')) and (
                        (check == 'CleanAgentRuntime()' or (classic and
                         fields['name'].lower() == r'{app}\lib\site-packages')) and
                        fields['type'] in ('files', 'filesandordirs'))
                if not covered:
                    raise ValueError('Uncovered Inno directory or cleanup effect')
                effects.append(dict(section=section, mode='classic' if classic else 'both',
                                    destination=_inventory_destination(fields['name']), condition=check,
                                    operation=fields.get('type', fields.get('permissions', ''))))
                if section == 'dirs' and not classic:
                    replacements[dir_lines[index]] = [_explicit_inno_entry(dict(fields, check='ClassicInstall()'))]
    if not all(any(effect['section'] == section for effect in effects)
               for section in ('files', 'dirs', 'installdelete')):
        raise ValueError('Incomplete Inno agent inventory')
    if frozen is not None:
        files_seen = set(destinations)
        for effect in effects:
            candidates = effect.get('directories', [])
            if effect['section'] == 'dirs':
                candidates = [effect['destination']]
            for path in candidates:
                if path.lower() in files_seen:
                    raise ValueError('Conflicting Inno file and directory destinations')
        for path in files_seen:
            parent = os.path.dirname(path)
            while parent:
                if parent in files_seen:
                    raise ValueError('Inno file destination is an ancestor of another file')
                parent = os.path.dirname(parent)
        for index, line in enumerate(source_lines):
            frozen.extend(replacements.get(index, [line]))
        if directory_entries:
            frozen.extend(['[Dirs]'] + directory_entries)
    _check_vc9_payload(effects)
    return dict(schema_version=3, effects=effects, dynamic=list(_INVENTORY_DYNAMIC_EFFECTS))


def _inventory_paths(agent):
    return agent + '.inventory.json', agent + '.inventory-pending.json'


def _prepare_agent_inventory(compiler, recipe, frozen, agent, lock_input):
    import subprocess
    sidecar, pending = _inventory_paths(agent)
    for path in (sidecar, pending):
        if os.path.exists(path):
            os.unlink(path)
    text = subprocess.check_output([compiler, '--preprocess', recipe]).decode('utf-8-sig')
    explicit = []
    inventory = _describe_agent_recipe(text, os.path.dirname(recipe), explicit, lock_input)
    marker = _inventory_pe_reference(inventory)
    pre, sep, post = u'\n'.join(explicit).partition('[Setup]')
    if not sep:
        raise ValueError('No Inno setup section')
    with open(frozen, 'wb') as stream:
        stream.write((pre + sep + '\nVersionInfoOriginalFileName=' + marker + '\n' + post).encode('utf-8'))
    return _inventory_json(inventory)


def _compile_agent_inventory(compiler, recipe, frozen, agent):
    import subprocess

    locks = []
    locked = set()

    def pin(path, directory=False):
        path = os.path.abspath(path)
        key = os.path.normcase(path)
        if key in locked:
            return
        parent = os.path.dirname(path)
        if parent != path:
            pin(parent, True)
        context = _lock_transition_input(path, directory=directory)
        context.__enter__()
        locks.append(context)
        locked.add(key)

    _, pending = _inventory_paths(agent)
    try:
        inventory = _prepare_agent_inventory(compiler, recipe, frozen, agent, pin)
        pin(frozen)
        subprocess.check_call([compiler, frozen])
        with open(pending, 'wb') as stream:
            stream.write(inventory)
    except Exception:
        if os.path.isfile(pending):
            os.unlink(pending)
        raise
    finally:
        for context in reversed(locks):
            context.__exit__(None, None, None)


def _agent_inventory_store(digest):
    local = os.environ.get('LOCALAPPDATA')
    if not local or not re.match(r'\A[0-9a-f]{64}\Z', digest):
        raise ValueError('Local console inventory store is unavailable')
    return os.path.join(local, 'PADIT', 'agent-inventories', digest)


def _retain_agent_inventory(digest, raw):
    dest = _agent_inventory_store(digest)
    parent = os.path.dirname(dest)
    mkdirs(parent)
    if os.path.isdir(dest):
        with open(os.path.join(dest, 'waptagent.exe.inventory.json'), 'rb') as stream:
            if stream.read(_INVENTORY_LIMIT + 1) != raw:
                raise ValueError('Locally retained agent inventory conflicts with this generation')
        return
    work = tempfile.mkdtemp(prefix='.agent-', dir=parent)
    try:
        with open(os.path.join(work, 'waptagent.exe.inventory.json'), 'wb') as stream:
            stream.write(raw)
        os.rename(work, dest)
    finally:
        if os.path.isdir(work):
            shutil.rmtree(work)


def _finish_agent_inventory(agent):
    sidecar, pending = _inventory_paths(agent)
    with _lock_transition_input(agent):
        properties = get_file_properties(agent)
        with open(pending, 'rb') as stream:
            inventory = json.load(stream)
        if properties.get('OriginalFilename') != _inventory_pe_reference(inventory):
            raise ValueError('Compiled agent does not match its inventory')
        envelope = dict(schema_version=1, agent_sha256=sha256_for_file(agent),
                        agent_version=properties['FileVersion'], inventory=inventory)
        raw = _inventory_json(envelope)
        if len(raw) > _INVENTORY_LIMIT:
            raise ValueError('Agent inventory exceeds the staging limit')
        _retain_agent_inventory(envelope['agent_sha256'], raw)
        with open(pending, 'wb') as stream:
            stream.write(raw)
        os.rename(pending, sidecar)


def _read_agent_inventory(agent, properties, digest):
    sidecar, _ = _inventory_paths(agent)
    if not os.path.isfile(sidecar):
        sidecar = os.path.join(_agent_inventory_store(digest), 'waptagent.exe.inventory.json')
        if not os.path.isfile(sidecar):
            raise ValueError('Agent inventory is required')
    with open(sidecar, 'rb') as stream:
        raw = stream.read(_INVENTORY_LIMIT + 1)
    if not raw or len(raw) > _INVENTORY_LIMIT:
        raise ValueError('Invalid agent inventory size')
    envelope = json.loads(raw)
    if (not isinstance(envelope, dict) or set(envelope) != set(('schema_version', 'agent_sha256', 'agent_version', 'inventory'))
            or type(envelope['schema_version']) is not int or envelope['schema_version'] != 1
            or envelope['agent_sha256'] != digest or envelope['agent_version'] != properties['FileVersion']):
        raise ValueError('Agent inventory does not match the installer')
    inventory = envelope['inventory']
    if (not isinstance(inventory, dict) or type(inventory.get('schema_version')) is not int or
            inventory['schema_version'] != 3 or not inventory.get('effects') or not inventory.get('dynamic')):
        raise ValueError('Incomplete agent inventory')
    if properties.get('OriginalFilename') != _inventory_pe_reference(inventory) or raw != _inventory_json(envelope):
        raise ValueError('Agent inventory differs from the PE reference')
    _check_vc9_payload(inventory['effects'])
    return raw



def validate_agent_inventory(agent):
    """Require the publishable sidecar alongside its PE."""
    sidecar, _ = _inventory_paths(agent)
    if not os.path.isfile(sidecar):
        raise ValueError('Agent inventory is required for publication')
    with _lock_transition_input(agent), _lock_transition_input(sidecar):
        _read_agent_inventory(agent, get_file_properties(agent), sha256_for_file(agent))
    return True


def create_wapt_setup(wapt,default_public_cert='',default_repo_url='',default_wapt_server='',destination='',company=''):
    r"""Build a customized waptsetup with provided certificate included.
    Returns filename

    >>> from common import Wapt
    >>> wapt = Wapt(config_filename=r'C:\Users\htouvet\AppData\Local\waptconsole\waptconsole.ini')
    >>> create_wapt_setup(wapt,r'C:\private\ht.crt',destination='c:\\tranquilit\\wapt\\waptsetup')
    u'c:\\tranquilit\\wapt\\waptsetup\\waptsetup.exe'
    """
    if not company and sys.platform == 'win32':
        company = registered_organization()
    outputfile = ''
    iss_template = makepath(wapt.wapt_base_dir,'waptsetup','waptsetup.iss')
    custom_iss = makepath(wapt.wapt_base_dir,'waptsetup','custom_waptsetup.iss')
    iss = codecs.open(iss_template,'r',encoding='utf8').read().splitlines()
    new_iss=[]
    for line in iss:
        if line.startswith('#define default_repo_url'):
            new_iss.append('#define default_repo_url "%s"' % (default_repo_url))
        elif line.startswith('#define default_wapt_server'):
            new_iss.append('#define default_wapt_server "%s"' % (default_wapt_server))
        elif line.startswith('#define output_dir'):
            new_iss.append('#define output_dir "%s"' % (destination))
        elif line.startswith('#define Company'):
            new_iss.append('#define Company "%s"' % (company))
        elif line.startswith('#define install_certs'):
            new_iss.append('#define install_certs')
        elif line.startswith('WizardImageFile='):
            pass
        elif not line.startswith('#define signtool'):
            new_iss.append(line)
            if line.startswith('OutputBaseFilename'):
                outputfile = makepath(wapt.wapt_base_dir,'waptsetup','%s.exe' % line.split('=')[1])
    source = os.path.normpath(default_public_cert)
    target = os.path.join(os.path.dirname(iss_template),'..','ssl')
    if not (os.path.normcase(os.path.abspath( os.path.dirname(source))) == os.path.normcase(os.path.abspath(target))):
        filecopyto(source,target)
    codecs.open(custom_iss,'wb',encoding='utf8').write('\n'.join(new_iss))
    #inno_directory = '%s\\Inno Setup 5\\Compil32.exe' % programfiles32
    inno_directory =  makepath(wapt.wapt_base_dir,'waptsetup','innosetup','ISCC.exe')
    if not os.path.isfile(inno_directory):
        raise Exception(u"Innosetup n'est pas disponible (emplacement %s), veuillez l'installer" % inno_directory)
    run('"%s"  %s' % (inno_directory,custom_iss))
    #print('%s compiled successfully' % (outputfile, ))

    # create a sha256 file for waptupgrade package
    result = os.path.abspath(os.path.join(destination,os.path.basename(outputfile)))
    with open(makepath(wapt.wapt_base_dir,'waptupgrade','waptagent.sha256'),'wb') as f:
        f.write("%s %s\n" % (sha256_for_file(result),'waptagent.exe'))
    return result


def upload_wapt_setup(wapt,waptsetup_path, wapt_server_user, wapt_server_passwd,verify_cert=False):
    """Upload waptsetup.exe to wapt repository
    >>> wapt = common.Wapt(config_filename="c:/users/htouvet/AppData/Local/waptconsole/waptconsole.ini")
    >>> upload_wapt_setup(wapt,'c:/tranquilit/wapt/waptsetup/waptsetup.exe', 'admin', 'password')
    '{"status": "OK", "message": "waptsetup.exe uploaded"}'
    """
    auth =  (wapt_server_user, ensure_unicode(wapt_server_passwd).encode('utf8'))
    with open(waptsetup_path,'rb') as afile:
        req = requests.post("%s/upload_waptsetup" % (wapt.waptserver.server_url,),files={'file':afile},proxies=wapt.waptserver.proxies,
            verify=verify_cert,auth=auth,headers=default_http_headers())
        req.raise_for_status()
        res = json.loads(req.content)
    return res

def diff_computer_ad_wapt(wapt,wapt_server_user='admin',wapt_server_passwd=None):
    """Return the list of computers in the Active Directory but not registred in Wapt database

    >>> wapt = common.Wapt(config_filename=r"c:\users\htouvet\AppData\Local\waptconsole\waptconsole.ini")
    >>> diff_computer_ad_wapt(wapt)
    ???
    """
    if os.name != "nt":
        return

    computer_ad =  set([ c['dnshostname'].lower() for c in active_directory.search("objectClass='computer'") if c['dnshostname'] and c.operatingSystem and c.operatingSystem.startswith('Windows')])
    computer_wapt = set( [ c['host_info']['computer_fqdn'].lower() for c in  wapt.waptserver.get('api/v1/hosts?columns=host.computer_fqdn',auth=(wapt_server_user,wapt_server_passwd))['result']])
    diff = list(computer_ad-computer_wapt)
    return diff


def diff_computer_wapt_ad(wapt,wapt_server_user='admin',wapt_server_passwd=None):
    """Return the list of computers registered in Wapt database but not in the Active Directory

    >>> wapt = common.Wapt(config_filename=r"c:\users\htouvet\AppData\Local\waptconsole\waptconsole.ini")
    >>> diff_computer_wapt_ad(wapt)

    ???
    """
    if os.name != "nt":
        return

    computer_ad =  set([ c['dnshostname'].lower() for c in active_directory.search("objectClass='computer'") if c['dnshostname']])
    computer_wapt = set( [ c['computer_fqdn'].lower() for c in  wapt.waptserver.get('api/v1/hosts?columns=computer_fqdn',auth=(wapt_server_user,wapt_server_passwd))['result']])
    result = list(computer_wapt - computer_ad)
    return result


def update_external_repo(config_filename,repo_name='wapt-templates',search_string='',
    myrepo=None, my_prefix='',newer_only=False,newest_only=False,
    package_request=None,
    description_locale=None):
    """Get a list of entries from external templates public repository matching search_string
    >>> firefox = update_tis_repo(r"c:\users\htouvet\AppData\Local\waptconsole\waptconsole.ini","tis-firefox-esr")
    >>> isinstance(firefox,list) and firefox[-1].package == 'tis-firefox-esr'
    True
    """
    repo = WaptRemoteRepo(name=repo_name)
    repo.load_config_from_file(config_filename,section=repo_name)
    try:
        import waptconsole
        progress_hook = waptconsole.UpdateProgress
        private_key_password_callback = waptconsole.GetPrivateKeyPassword
    except ImportError as e:
        def print_progress(show=False,n=0,max=100,msg=''):
            if show:
                print('%s %s/%s\r' % (msg,n,max),end='')
            else:
                if not msg:
                    msg='Done'
                print("%s%s"%(msg,' '*(80-len(msg))))
        def private_key_callback(location,identity):
            raise Exception(u'A password is required for private key %s when accessing %s' % (identity,location))

        progress_hook = print_progress
        private_key_password_callback = private_key_callback

    repo.private_key_password_callback = private_key_password_callback
    packages = repo.search(search_string,newest_only=newest_only,description_locale=description_locale,package_request=package_request)
    if newer_only and myrepo:
        result = []
        for package in packages:
            if '-' in package.package:
                (prefix,name) = package.package.split('-',1)
                if my_prefix:
                    my_package_name = "%s-%s" % (my_prefix,name)
                else:
                    my_package_name = name
            else:
                my_package_name = package.package
            my_package = myrepo.get(my_package_name)
            if my_package and PackageVersion(my_package.version)<PackageVersion(package.version):
                result.append(package.as_dict())
        return result
    else:
        return [p.as_dict() for p in packages]


def change_prefix(package_name,new_prefix):
    """Change prefix of package name to new_prefix
    """
    if '-' in package_name:
        (old_prefix,name) = package_name.split('-',1)
        if old_prefix != new_prefix:
            return '%s-%s' % (new_prefix,name)
        else:
            return package_name
    else:
        return package_name

def get_packages_filenames(packages,with_depends=True,waptconfigfile=None,repo_name='wapt-templates',remoterepo=None,package_request=None,
        privaterepo=None,local_prefix=None):
    """Returns list of package filenames (latest version) and md5 matching comma separated list of packages names and their dependencies
    helps to batch download a list of selected packages using tools like curl or wget

    Args:
        packages (list): list of package entries as dicts or PackageEntry
        with_depends (bool): get recursively the all depends filenames
        waptconfigfile (str): path to wapt ini file
        repo_name : section name in wapt ini file for repo parameters (repo_url, http_proxy, timeout, verify_cert)
        remoterepo (WaptRemoteRepo) : remote repo to query.
                                      Mutually exclusive with waptconfigfile and repo_name
        privaterepo (WaptRemoteRepo) : local private repo where to check if dependencies already exists
    Returns:
        list: list of (wapt file basename,md5)

    >>> get_packages_filenames(r"c:\users\htouvet\AppData\Local\waptconsole\waptconsole.ini","tis-firefox-esr,tis-flash,tis-wapttest")
    [u'tis-firefox-esr_24.4.0-0_all.wapt', u'tis-flash_12.0.0.77-3_all.wapt', u'tis-wapttest.wapt', u'tis-wapttestsub_0.1.0-1_all.wapt', u'tis-7zip_9.2.0-15_all.wapt']
    """
    result = []
    defaults = {
        'repo_url':'',
        'http_proxy':'',
        'verify_cert':'0',
        }

    try:
        import waptconsole
        progress_hook = waptconsole.UpdateProgress
        private_key_password_callback = waptconsole.GetPrivateKeyPassword
    except ImportError as e:
        def print_progress(show=False,n=0,max=100,msg=''):
            if show:
                print('%s %s/%s\r' % (msg,n,max),end='')
            else:
                if not msg:
                    msg='Done'
                print("%s%s"%(msg,' '*(80-len(msg))))
        progress_hook = print_progress
        private_key_password_callback = None

    if remoterepo is None:
        config = RawConfigParser(defaults=defaults)
        config.read(waptconfigfile)

        remoterepo = WaptRemoteRepo(name=repo_name,config=config)
        remoterepo.private_key_password_callback = private_key_password_callback
        remoterepo.update()

    if privaterepo is None and waptconfigfile:
        config = RawConfigParser(defaults=defaults)
        config.read(waptconfigfile)

        privaterepo = WaptRemoteRepo(name='wapt',config=config)
        privaterepo.private_key_password_callback = private_key_password_callback
        privaterepo.update()

    if package_request is not None and isinstance(package_request,dict):
        package_request = PackageRequest(**package_request)

    for pe in packages:
        if not isinstance(pe,PackageEntry):
            pe = PackageEntry(**pe)

        # propagate capa to parent package
        if package_request is None:
            request_filter = PackageRequest()
            if pe.locale != 'all' and pe.locale:
                request_filter.locales = [pe.locale]
            if pe.architecture != 'all' and pe.architecture:
                request_filter.architectures = [pe.architecture]
            if pe.min_os_version:
                request_filter.min_os_version = pe.min_os_version
            if pe.max_os_version:
                request_filter.max_os_version = pe.max_os_version
        else:
            request_filter = package_request

        if pe.filename:
            result.append((pe.filename,pe.md5sum,))
            if with_depends and pe.depends:
                depends_list = []
                for depname in ensure_list(pe.depends):
                    request_filter.request = depname
                    pe_dep = remoterepo.packages_matching(request_filter)

                    if privaterepo and local_prefix:
                        request_filter.request = change_prefix(depname,local_prefix)
                        pe_local = privaterepo.packages_matching(request_filter)
                    else:
                        pe_local = None

                    if pe_dep and not pe_local:
                        depends_list.append(pe_dep[-1])

                for (fn,md5) in get_packages_filenames(depends_list,remoterepo = remoterepo):
                    if not (fn,md5) in result:
                        result.append((fn,md5,))
    return result

def duplicate_from_file(package_filename,new_prefix='test',target_directory=None,authorized_certs=None,set_maturity=None):
    r"""Duplicate a downloaded package to match prefix defined in waptconfigfile
    renames all dependencies

    Returns:
        str: source directory

    >>> from common import Wapt
    >>> wapt = Wapt(config_filename = r'C:\Users\htouvet\AppData\Local\waptconsole\waptconsole.ini')
    >>> sources = duplicate_from_external_repo(wapt.config_filename,r'C:\tranquilit\wapt\tests\packages\tis-wapttest.wapt')
    >>> res = wapt.build_upload(sources,wapt_server_user='admin',wapt_server_passwd='password')
    >>> res[0]['package'].depends
    u'test-wapttestsub,test-7zip'
    """
    def rename_package(oldname,prefix):
        sp = oldname.split('-',1)
        if len(sp) == 2:
            return "%s-%s" % (prefix,sp[-1])
        else:
            return oldname

    source_package = PackageEntry(waptfile = package_filename)
    # authorized_certs is a directoyr instead a list of certificates.
    if authorized_certs is not None and authorized_certs != '' and not isinstance(authorized_certs,list):
        bundle = SSLCABundle()
        bundle.add_pems(makepath(authorized_certs,'*.crt'),trust_first=True)
        bundle.add_pems(makepath(authorized_certs,'*.cer'),trust_first=True)
        bundle.add_pems(makepath(authorized_certs,'*.pem'),trust_all=True)
    else:
        bundle = authorized_certs or None

    source_package.unzip_package(target_dir=target_directory,cabundle=bundle)
    source_package.invalidate_signature()

    package = PackageEntry(waptfile = source_package.sourcespath)
    oldname = source_package.package
    package.package = rename_package(oldname,new_prefix)
    package.inc_build()
    if set_maturity is not None:
        package.maturity = set_maturity

    result = package['sourcespath']

    # renames dependencies
    if package.depends:
        newdepends = []
        depends = ensure_list(package.depends)
        for dependname in depends:
            newname = rename_package(dependname,new_prefix)
            newdepends.append(newname)

        package.depends = ','.join(newdepends)

    # renames conflicts
    if package.conflicts:
        newconflicts = []
        conflicts = ensure_list(package.conflicts)
        for dependname in conflicts:
            newname = rename_package(dependname,new_prefix)
            newconflicts.append(newname)

        package.conflicts = ','.join(newconflicts)

    package.save_control_to_wapt()
    return result


def _check_upgrade_payload(sources, agent_proof=None):
    """Check the exact installer selected by waptupgrade/setup.py, including fallback."""
    with open(os.path.join(sources, 'waptagent.sha256'), 'rb') as stream:
        first = stream.readline(257)
    fields = first.split()
    if len(first) > 256 or not fields or not re.match(r'\A[0-9a-f]{64}\Z', fields[0]):
        raise ValueError('Invalid waptagent.sha256')
    expected = fields[0]
    agents = {}
    for directory, _, filenames in os.walk(sources):
        for name in filenames:
            if name.lower() in _PRIVATE_VC9_FILES:
                raise ValueError('Private VC9 file in upgrade sources: %s' % name)
            if name.lower() == 'waptagent.exe':
                path = os.path.join(directory, name)
                agents[os.path.relpath(path, sources).replace('\\', '/').lower()] = path

    # A deferred agent stays outside the package. Its local reference PE binds
    # the inventory to the requested digest, independently of Authenticode.
    deferred = 'waptagent.exe' not in agents
    if deferred:
        if not agent_proof or not os.path.isfile(agent_proof):
            raise ValueError('Deferred upgrade requires a local reference agent and inventory')
        agents['waptagent.exe'] = agent_proof
    checked = {}
    for member, agent in agents.items():
        with _lock_transition_input(agent):
            digest = sha256_for_file(agent)
            if member == 'waptagent.exe' and digest != expected:
                raise ValueError('waptagent.sha256 does not match the reference installer')
            _read_agent_inventory(agent, get_file_properties(agent), digest)
            checked[member] = digest
    if deferred:
        del checked['waptagent.exe']
    return first, checked


def _check_packaged_upgrade(path, first, checked):
    """Check the actual archive before WAPT signing and publication."""
    from zipfile import ZipFile
    found = {}
    lines = []
    with ZipFile(path) as package:
        for item in package.infolist():
            name = item.filename.replace('\\', '/').lower()
            leaf = name.rsplit('/', 1)[-1]
            if leaf in _PRIVATE_VC9_FILES:
                raise ValueError('Private VC9 file in upgrade package: %s' % name)
            if name == 'waptagent.sha256':
                with package.open(item) as stream:
                    lines.append(stream.readline(257))
            if leaf == 'waptagent.exe':
                if name in found:
                    raise ValueError('Duplicate packaged agent')
                digest = hashlib.sha256()
                with package.open(item) as stream:
                    for block in iter(lambda: stream.read(1024 * 1024), ''):
                        digest.update(block)
                found[name] = digest.hexdigest()
    if lines != [first] or found != checked:
        raise ValueError('Packaged upgrade differs from the checked agent or SHA256')


def build_waptupgrade_package(wapt,mainrepo,sources_directory=None, target_directory=None,
        wapt_server_user=None,wapt_server_passwd=None,key_password=None,sign_digests=None,priority='critical',
        agent_proof=None):
    """Build a WAPT-signed package. For deferred download pass the local agent
    as agent_proof. The inventory checks consistency, not publisher identity.
    Signing the executable with Authenticode is optional for ordinary upgrades.
    """
    if target_directory is None:
        target_directory = tempfile.gettempdir()

    if not wapt_server_user:
        wapt_server_user = raw_input('WAPT Server user :')
    if not wapt_server_passwd:
        wapt_server_passwd = getpass.getpass('WAPT Server password :').encode('ascii')
    else:
        wapt_server_passwd = ensure_unicode(wapt_server_passwd).encode('utf8')

    if sign_digests is None:
        sign_digests = wapt.sign_digests

    if not wapt.personal_certificate_path or not os.path.isfile(wapt.personal_certificate_path):
        raise Exception(u'No personal certificate provided or not found (%s) for signing waptupgrade package' % wapt.personal_certificate_path)

    waptget = get_file_properties('wapt-get.exe')
    if sources_directory is None:
        sources_directory = makepath(wapt.wapt_base_dir,'waptupgrade')
    first, checked = _check_upgrade_payload(sources_directory, agent_proof)
    entry = PackageEntry(waptfile = sources_directory)
    patchs_dir = makepath(entry.sourcespath,'patchs')
    mkdirs(patchs_dir)
    filecopyto(makepath(wapt.wapt_base_dir,'waptdeploy.exe'),makepath(patchs_dir,'waptdeploy.exe'))
    mainrepo.update()
    entry.package = '%s-waptupgrade' % wapt.config.get('global','default_package_prefix')
    existing = mainrepo.packages_matching(PackageRequest(entry.package))
    if existing:
        rev = sorted(existing)[-1].version.split('-')[1]
    else:
        rev = entry.version.split('-')[1]
    entry.version = '%s-%s' % (waptget['FileVersion'],rev)
    entry.inc_build()
    entry.priority = priority
    entry.save_control_to_wapt()
    entry.build_package(target_directory=target_directory)
    _check_packaged_upgrade(entry.localpath, first, checked)
    certs = wapt.personal_certificate()
    key = wapt.private_key(private_key_password=key_password)
    if not certs[0].is_code_signing:
        raise Exception(u'%s is not a code signing certificate' % wapt.personal_certificate_path)
    entry.sign_package(private_key=key,certificate = certs,private_key_password=key_password,mds = ensure_list(sign_digests))

    wapt.http_upload_package(entry.localpath,wapt_server_user=wapt_server_user,wapt_server_passwd=wapt_server_passwd,progress_hook=wapt.progress_hook)
    mainrepo.update()
    return entry.as_dict()


def _transition_temp_directory(prefix):
    import ctypes
    from setuphelpers import user_local_appdata

    for directory in (tempfile.gettempdir(), user_local_appdata()):
        if isinstance(directory, str):
            directory = directory.decode('mbcs')
        drive, _ = os.path.splitdrive(os.path.abspath(directory))
        if (drive.endswith(':') and ctypes.windll.kernel32.GetDriveTypeW(drive + u'\\') == 3
                and os.path.isdir(directory)):
            return tempfile.mkdtemp(prefix=prefix, dir=directory)
    raise IOError('A local temporary directory is required to build the transition package')


def _export_transition_archive(source, destination, progress):
    with open(source, 'rb') as archive:
        descriptor = os.open(destination, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_BINARY)
        try:
            with os.fdopen(descriptor, 'wb') as output:
                for block in iter(lambda: archive.read(1024 * 1024), ''):
                    output.write(block)
                    if progress:
                        progress(99)
        except:
            os.remove(destination)
            raise


@contextmanager
def _lock_transition_input(path, directory=False):
    import ctypes
    from ctypes import wintypes

    kernel = ctypes.windll.kernel32
    create = kernel.CreateFileW
    create.argtypes = [wintypes.LPCWSTR, wintypes.DWORD, wintypes.DWORD, ctypes.c_void_p,
                       wintypes.DWORD, wintypes.DWORD, wintypes.HANDLE]
    create.restype = wintypes.HANDLE
    info = kernel.GetFileInformationByHandleEx
    info.argtypes = [wintypes.HANDLE, ctypes.c_int, ctypes.c_void_p, wintypes.DWORD]
    info.restype = wintypes.BOOL
    close = kernel.CloseHandle
    close.argtypes = [wintypes.HANDLE]
    close.restype = wintypes.BOOL
    access = 0x80 if directory else 0x80000000  # FILE_READ_ATTRIBUTES or GENERIC_READ
    flags = 0x02200000 if directory else 0x00200000  # BACKUP_SEMANTICS | OPEN_REPARSE_POINT
    handle = create(ensure_unicode(path), access, 3 if directory else 1, None, 3, flags, None)
    if handle in (None, ctypes.c_void_p(-1).value):
        raise RuntimeError('Cannot lock the staged transition input')
    try:
        # FILE_ATTRIBUTE_TAG_INFO returns the file attributes and reparse tag.
        attributes = (wintypes.DWORD * 2)()
        if (not info(handle, 9, attributes, ctypes.sizeof(attributes)) or attributes[0] & 0x400 or
                bool(attributes[0] & 0x10) != directory):
            raise RuntimeError('Unexpected transition input type or reparse point')
        yield
    finally:
        close(handle)


def _verify_transition_executable(path):
    """Check the staged release PE with the Windows Authenticode trust policy."""
    import ctypes
    import subprocess

    system = ctypes.create_unicode_buffer(32768)
    count = ctypes.windll.kernel32.GetSystemDirectoryW(system, len(system))
    if not 0 < count < len(system):
        raise RuntimeError('Cannot locate the Windows system directory for release verification')
    powershell = os.path.join(system.value, 'WindowsPowerShell', 'v1.0', 'powershell.exe')
    unicode_path = path.decode('mbcs') if isinstance(path, str) else path
    literal_path = re.sub(u"['\u2018\u2019\u201a\u201b]", lambda quote: quote.group() * 2, unicode_path)
    command = (u"$ErrorActionPreference='Stop'; "
               u"$s=Get-AuthenticodeSignature -LiteralPath '%s'; "
               "if ($s.Status -ne 'Valid' -or -not $s.SignerCertificate) { exit 1 }; "
               "[BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash("
               "$s.SignerCertificate.RawData)).Replace('-','').ToLowerInvariant()" % literal_path)
    encoded_command = base64.b64encode(command.encode('utf-16le'))
    with _lock_transition_input(path):
        try:
            pin = subprocess.check_output([powershell, '-NoProfile', '-NonInteractive',
                                           '-EncodedCommand', encoded_command],
                                          creationflags=0x08000000).strip()
        except (OSError, subprocess.CalledProcessError):
            raise RuntimeError('A valid Authenticode signature is required for %s' % os.path.basename(path))
        if len(pin) != 64 or any(char not in '0123456789abcdef' for char in pin):
            raise RuntimeError('Cannot identify the Authenticode signer')
        return sha256_for_file(path), pin


def _verify_isolated_transition_installer(engine, installer, certificate, installer_hash, signer_pin):
    import subprocess

    paths = []
    for path in (engine, installer, certificate):
        # Python 2 subprocess on Windows uses the ANSI process interface.
        # A lossy conversion must not select a different executable or input.
        original = ensure_unicode(path)
        encoded = original.encode('mbcs')
        if encoded.decode('mbcs') != original:
            raise ValueError('Isolated Authenticode requires paths representable in the Windows code page')
        paths.append(encoded)
    try:
        output = subprocess.check_output([paths[0], '--verify-isolated-installer',
            paths[1], paths[2], installer_hash, signer_pin], creationflags=0x08000000,
            stderr=subprocess.STDOUT)
    except OSError as error:
        if getattr(error, 'winerror', None) == 740:
            raise RuntimeError('The installed transition verifier requires an elevated console (Windows error 740)')
        raise
    except subprocess.CalledProcessError as error:
        detail = ensure_unicode((error.output or '').strip())
        raise RuntimeError(u'Isolated Authenticode verifier refused the installer (exit %s)%s' %
                           (error.returncode, u': ' + detail if detail else u''))
    if output.strip() != 'PASS isolated Authenticode':
        raise RuntimeError('Unexpected isolated Authenticode verifier response')


def _transition_urls(source_server_url, target_server_url, target_repo_url):
    from ipaddress import IPv6Address
    from urlparse import urlsplit

    urls = {}
    for field, value, schemes in (('source_server_url', source_server_url, 'https?'),
                                  ('target_server_url', target_server_url, 'https'),
                                  ('target_repo_url', target_repo_url, 'https')):
        pattern = (r'\A%s://(?:[a-zA-Z0-9.-]+|\[[a-fA-F0-9:.]+\])'
                   r'(?::([0-9]+))?(?:/[a-zA-Z0-9._~/-]*)?\Z') % schemes
        match = re.match(pattern, value) if isinstance(value, basestring) else None
        if not match:
            raise ValueError('%s must be a valid server URL without credentials, query or fragment' % field)
        try:
            url = urlsplit(value)
            if url.netloc.startswith('['):
                IPv6Address(ensure_unicode(url.hostname))
            elif not re.match(r'\A[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?'
                              r'(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?)*\.?\Z', url.hostname):
                raise ValueError('Invalid host')
            port = match.group(1)
            if port is not None and not 0 < int(port) < 65536:
                raise ValueError('Invalid port')
        except ValueError:
            raise ValueError('%s has an invalid host or port' % field)
        urls[field] = value
    return urls


def build_transition_package_from_repository(wapt, mainrepo, source_server_url,
        target_server_url, target_repo_url, target_directory, key_password=None,
        native_https_root=None, user_https_certificates=None):
    """Export a transition using the signed agent and configured trust of this console."""
    from ssl import PEM_cert_to_DER_cert
    from waptutils import wget

    urls = _transition_urls(source_server_url, target_server_url, target_repo_url)
    server = wapt.waptserver
    if (target_server_url.rstrip('/') != server.server_url.rstrip('/') or
            target_repo_url.rstrip('/') != mainrepo.repo_url.rstrip('/')):
        raise ValueError(u'Les URL cibles doivent correspondre au serveur et au dépôt de la console.')

    def progress(step):
        if wapt.progress_hook and wapt.progress_hook(None, step, 100, None):
            raise common.EWaptCancelled(u'Génération du paquet de transition interrompue.')

    native_https_root = native_https_root or requests.certs.where()

    def effective_verification(profile_value):
        if profile_value in (False, '0', ''):
            return False
        if profile_value in (None, True, '1'):
            return native_https_root
        return profile_value

    def save_certificates(path, certificates, purpose):
        if not certificates:
            raise ValueError(u'Aucun certificat de confiance %s disponible dans la configuration de la console.' % purpose)
        with open(path, 'wb') as stream:
            for certificate in certificates:
                stream.write(certificate.as_pem())

    missing_agent = u'Aucun agent PADIT cible valide. Générez préalablement un agent PADIT depuis la console cible.'
    progress(1)
    authorized_certificates = wapt.authorized_certificates()
    configured_signers = wapt.personal_certificate()
    if (not configured_signers or not configured_signers[0].is_code_signing or
            not any(cert.fingerprint == configured_signers[0].fingerprint
                    for cert in authorized_certificates)):
        raise ValueError('The configured signing certificate must be authorized in WAPT for code signing')
    approved_der = PEM_cert_to_DER_cert(configured_signers[0].as_pem())
    installer_pin = hashlib.sha256(approved_der).hexdigest()
    engine = makepath(wapt.wapt_base_dir, 'wapttransition.exe')
    work = _transition_temp_directory('padit-transition-inputs-')
    previous_repo_verify = mainrepo.verify_cert
    repo_verify = effective_verification(previous_repo_verify)
    try:
        installer_certificate = os.path.join(work, 'authenticode-installer.der')
        with open(installer_certificate, 'wb') as stream:
            stream.write(approved_der)
        # The download and the native index refresh use the same policy.
        mainrepo.verify_cert = repo_verify
        agent = os.path.join(work, 'waptagent.exe')
        inventory, _ = _inventory_paths(agent)
        server_verify = effective_verification(server.verify_cert)
        try:
            with mainrepo.get_requests_session() as session:
                def download(path, start, span, resource=None):
                    def update(received, total, speed, url):
                        progress(start + min(span, int(span * received / max(1, total))))
                    wget(target_repo_url.rstrip('/') + '/' + (resource or os.path.basename(path)), path,
                         printhook=update, connect_timeout=mainrepo.timeout, requests_session=session)

                pinned_digest = None
                try:
                    download(inventory, 2, 7)
                except requests.HTTPError as error:
                    if error.response is None or error.response.status_code != 404:
                        raise
                    # Older repositories can use the existing digest-indexed console cache.
                if os.path.isfile(inventory):
                    with open(inventory, 'rb') as stream:
                        envelope = json.loads(stream.read(_INVENTORY_LIMIT + 1))
                    if not isinstance(envelope, dict):
                        raise ValueError('Invalid agent inventory')
                    pinned_digest = envelope.get('agent_sha256')
                    if not isinstance(pinned_digest, basestring) or not re.match(r'\A[0-9a-f]{64}\Z', pinned_digest):
                        raise ValueError('Invalid agent inventory SHA256')
                    try:
                        download(agent, 9, 46, 'agent-generations/%s/waptagent.exe' % pinned_digest)
                    except requests.HTTPError as error:
                        if error.response is None or error.response.status_code != 404:
                            raise
                        # Legacy server. The downloaded EXE must still match the pinned digest.
                        download(agent, 9, 46)
                else:
                    download(agent, 9, 46)
            progress(56)
            with _lock_transition_input(engine), _lock_transition_input(agent), _lock_transition_input(installer_certificate):
                agent_digest = sha256_for_file(agent)
                if pinned_digest is not None and agent_digest != pinned_digest:
                    raise ValueError('Downloaded agent does not match the selected inventory generation')
                properties = get_file_properties(agent)
                if not re.match(r'\A1\.8\.3\.[0-9]+\Z', properties.get('FileVersion') or ''):
                    raise ValueError('Invalid PADIT agent version')
                verified_engine = _verify_transition_executable(engine)
                _verify_isolated_transition_installer(engine, agent, installer_certificate,
                    agent_digest, installer_pin)
            raw_inventory = _read_agent_inventory(agent, properties, agent_digest)
            if json.loads(raw_inventory)['inventory']['dynamic'] != _INVENTORY_DYNAMIC_EFFECTS:
                raise ValueError('Agent inventory is incompatible with this transition engine')
        except requests.HTTPError as error:
            if error.response is None or error.response.status_code != 404:
                raise
            raise ValueError(missing_agent)
        except requests.RequestException:
            raise
        except (IOError, ValueError, RuntimeError) as error:
            raise ValueError(u'%s\n%s' % (missing_agent, ensure_unicode(error)))

        progress(58)

        tls = SSLCABundle()
        for path in sorted(set((repo_verify or native_https_root, server_verify or native_https_root))):
            tls.add_pems(path)
        # Transport policy 0 does not supply a trust anchor for the migrated agent.
        if not repo_verify or not server_verify:
            tls.add_pems(os.path.join(wapt.wapt_base_dir, 'ssl', 'server'))
            if user_https_certificates:
                tls.add_pems(user_https_certificates)
        https_certificate = os.path.join(work, 'https.pem')
        package_certificate = os.path.join(work, 'packages.pem')
        save_certificates(https_certificate, tls.certificates(), u'HTTPS')
        for endpoint, session, timeout in (
                (urls['target_server_url'] + '/ping',
                 server.get_requests_session(use_ssl_auth=False), server.timeout),
                (urls['target_repo_url'] + '/Packages',
                 mainrepo.get_requests_session(), mainrepo.timeout)):
            try:
                with session:
                    response = session.head(endpoint, verify=https_certificate,
                                            timeout=timeout, allow_redirects=False)
                    try:
                        if response.status_code != 200:
                            raise ValueError('HTTP %s' % response.status_code)
                    finally:
                        response.close()
            except (requests.RequestException, IOError, ValueError) as error:
                raise ValueError(u'Le certificat HTTPS du paquet ne permet pas de joindre %s. '
                                 u'Verifiez le certificat configure dans WAPT. %s' %
                                 (endpoint, ensure_unicode(error)))
        save_certificates(package_certificate, authorized_certificates, u'des paquets')
        return build_transition_package(wapt=wapt, mainrepo=mainrepo, agent_path=agent,
            https_certificate_path=https_certificate, package_certificate_path=package_certificate,
            target_directory=target_directory, key_password=key_password, progress=progress,
            installer_trust='isolated', approved_installer_der_path=installer_certificate,
            verified_engine=verified_engine, **urls)
    finally:
        mainrepo.verify_cert = previous_repo_verify
        shutil.rmtree(work)


def export_transition_package_from_console(**kwargs):
    # Keep Unicode diagnostics intact when crossing the Python4Delphi variant bridge.
    try:
        result = build_transition_package_from_repository(**kwargs)
    except common.EWaptCancelled:
        return dict(status='cancelled')
    except Exception as error:
        return dict(status='error', message=ensure_unicode(error))
    return dict(status='ok', localpath=result['localpath'])


def build_transition_package(wapt, mainrepo, agent_path, source_server_url, target_server_url,
        target_repo_url, https_certificate_path, package_certificate_path,
        target_directory=None, key_password=None, publish=False,
        installer_trust='windows', approved_installer_der_path=None, progress=None, verified_engine=None):
    """Build a signed PADIT transition package for the next Windows boot.

    The installer must already exist. The certificate inputs are PEM bundles
    (or single DER certificates) for HTTPS and package trust, respectively.
    URLs must be configuration values without credentials, queries or fragments.
    The source server may use HTTP or HTTPS. Target URLs require HTTPS.
    The caller owns the returned localpath. In isolated mode the caller must
    provide the independently approved public DER certificate for the installer.
    The engine signer is recorded after Windows Authenticode validation.
    """
    import hashlib
    import re
    from zipfile import ZipFile

    if publish:
        raise RuntimeError('Export the transition package for import on the historical server')
    transition = {'schema_version': 2, 'deployable': True}

    if installer_trust not in ('windows', 'isolated'):
        raise ValueError('Unknown installer Authenticode policy')
    if installer_trust == 'windows' and approved_installer_der_path is not None:
        raise ValueError('An approved DER certificate is only accepted in isolated mode')
    approved_der = None
    if installer_trust == 'isolated':
        if not approved_installer_der_path or not os.path.isfile(approved_installer_der_path):
            raise ValueError('Isolated Authenticode requires an independently approved public DER certificate')
        with open(approved_installer_der_path, 'rb') as stream:
            approved_der = stream.read(65537)
        if not 0 < len(approved_der) <= 65536:
            raise ValueError('Invalid size for the approved installer DER certificate')
    if not agent_path or not os.path.isfile(agent_path):
        raise ValueError('An existing PADIT agent installer is required')
    prefix = (wapt.config.get('global', 'default_package_prefix')
              if wapt.config.has_option('global', 'default_package_prefix') else None)
    if not prefix or not re.match(r'\A[a-zA-Z0-9][a-zA-Z0-9_-]*\Z', prefix):
        raise ValueError('A valid console package prefix is required')
    if not wapt.personal_certificate_path or not os.path.isfile(wapt.personal_certificate_path):
        raise ValueError('A personal signing certificate is required')

    transition.update(_transition_urls(source_server_url, target_server_url, target_repo_url))
    if progress:
        progress(62)

    engine_path = makepath(wapt.wapt_base_dir, 'wapttransition.exe')
    if not os.path.isfile(engine_path):
        raise ValueError('wapttransition.exe is required in the console directory')
    certs = wapt.personal_certificate()
    if not certs or not certs[0].is_code_signing:
        raise ValueError('The personal certificate must allow code signing')
    key = wapt.private_key(private_key_password=key_password)
    target_directory = os.path.abspath(target_directory or tempfile.gettempdir())
    build_directory = _transition_temp_directory('padit-transition-')
    try:
        sources = os.path.join(build_directory, 'sources')
        os.makedirs(os.path.join(sources, 'patchs'))
        os.mkdir(os.path.join(sources, 'certificates'))
        agent_copy = os.path.join(sources, 'waptagent.exe')
        shutil.copyfile(agent_path, agent_copy)
        engine_copy = os.path.join(sources, 'patchs', 'wapttransition.exe')
        shutil.copyfile(engine_path, engine_copy)
        with _lock_transition_input(agent_copy), _lock_transition_input(engine_copy):
            agent_properties = get_file_properties(agent_copy)
            agent_version = agent_properties.get('FileVersion')
            if not agent_version or not re.match(r'\A1\.8\.3\.[0-9]+\Z', agent_version):
                raise ValueError('The installer must have a PADIT 1.8.3 file version')
            trust_components = {}
            if installer_trust == 'windows':
                agent_sha256, installer_pin = _verify_transition_executable(agent_copy)
                engine_sha256, engine_pin = _verify_transition_executable(engine_copy)
                policy = dict(engine_sha256=engine_pin, installer_sha256=installer_pin)
            else:
                cert_name = 'certificates/authenticode-installer.der'
                cert_copy = os.path.join(sources, *cert_name.split('/'))
                with open(cert_copy, 'wb') as output:
                    output.write(approved_der)
                installer_pin = hashlib.sha256(approved_der).hexdigest()
                engine_sha256, engine_pin = _verify_transition_executable(engine_copy)
                if verified_engine is not None and (engine_sha256, engine_pin) != verified_engine:
                    raise RuntimeError('Transition engine changed after repository verification')
                with _lock_transition_input(cert_copy):
                    agent_sha256 = sha256_for_file(agent_copy)
                    _verify_isolated_transition_installer(engine_copy, agent_copy, cert_copy,
                        agent_sha256, installer_pin)
                policy = dict(schema_version=2, installer_trust='isolated-self-signed',
                              engine_trust='wapt-pinned-signer',
                              engine_sha256=engine_pin, installer_sha256=installer_pin,
                              installer_certificate=cert_name)
                trust_components[cert_name] = installer_pin
            with open(os.path.join(sources, 'signer-policy.json'), 'w') as output:
                json.dump(policy, output, sort_keys=True)
            with open(os.path.join(sources, 'waptagent.sha256'), 'wb') as output:
                output.write('%s  waptagent.exe\n' % agent_sha256)
            inventory = _read_agent_inventory(agent_path, agent_properties, agent_sha256)
            if _UPGRADE_INSTALLER_CONTRACT not in json.loads(inventory)['inventory'].get('dynamic', []):
                raise ValueError('The selected agent installer does not support the simplified PADIT upgrade')
            with open(os.path.join(sources, _AGENT_INVENTORY), 'wb') as output:
                output.write(inventory)
            transition.update(agent_version=agent_version, agent_sha256=agent_sha256)

            for field, path, filename in (
                    ('https_certificate', https_certificate_path, 'certificates/https.pem'),
                    ('package_certificate', package_certificate_path, 'certificates/packages.pem')):
                if not path or not os.path.isfile(path):
                    raise ValueError('%s is required' % field)
                with open(path, 'rb') as certificate_file:
                    certificate_data = certificate_file.read()
                bundle = SSLCABundle().add_certificates_from_pem(pem_data=certificate_data)
                if not bundle:
                    bundle = [SSLCertificate(crt_string=certificate_data)]
                    # Parse before opening the output file, including for empty inputs.
                    if not certificate_data:
                        raise ValueError('%s must contain a public certificate' % field)
                with open(os.path.join(sources, filename), 'wb') as output:
                    for cert in bundle:
                        output.write(cert.as_pem())
                transition[field] = filename


            shutil.copyfile(os.path.join(os.path.dirname(__file__), 'templates',
                'padit_transition_setup.py'), os.path.join(sources, 'setup.py'))
            transition['components_sha256'] = dict((name, sha256_for_file(os.path.join(sources, *name.split('/'))))
                for name in ('waptagent.exe', 'patchs/wapttransition.exe',
                             'certificates/https.pem', 'certificates/packages.pem', 'waptagent.sha256', 'signer-policy.json', 'setup.py', _AGENT_INVENTORY))
            for name, expected in trust_components.items():
                actual = sha256_for_file(os.path.join(sources, *name.split('/')))
                if actual != expected:
                    raise RuntimeError('Approved installer certificate changed during package assembly')
                transition['components_sha256'][name] = actual
            if (transition['components_sha256']['waptagent.exe'] != agent_sha256 or
                    transition['components_sha256']['patchs/wapttransition.exe'] != engine_sha256):
                raise RuntimeError('An Authenticode-verified executable changed during package assembly')

            with open(os.path.join(sources, 'transition.json'), 'w') as output:
                json.dump(transition, output, indent=2, sort_keys=True)
                output.write('\n')

            entry = PackageEntry(package='%s-padit-transition' % prefix,
                                 architecture='all', section='base', target_os='windows',
                                 min_wapt_version='1.8.2', impacted_process='waptconsole,waptself',
                                 description='PADIT transition package - Prepared migration at the next Windows boot')
            entry.sourcespath = sources
            if progress:
                progress(72)
            mainrepo.update()
            existing = mainrepo.packages_matching(PackageRequest(entry.package))
            revision = sorted(existing)[-1].version.split('-')[-1] if existing else '0'
            entry.version = '%s-%s' % (agent_version, revision)
            entry.inc_build()
            entry.save_control_to_wapt()
            if progress:
                progress(78)
            wapt.sign_package(sources, certificate=certs, private_key=key,
                              private_key_password=key_password)
            if progress:
                progress(87)
            package_path = wapt.build_package(sources, target_directory=build_directory)
            entry = PackageEntry(waptfile=package_path)
            if progress:
                progress(94)
            packaged_sha256 = hashlib.sha256()
            with ZipFile(entry.localpath) as package:
                if package.read(_AGENT_INVENTORY) != inventory:
                    raise RuntimeError('Packaged inventory differs from the verified agent inventory')
                with package.open('waptagent.exe') as packaged_installer:
                    for block in iter(lambda: packaged_installer.read(1024 * 1024), ''):
                        packaged_sha256.update(block)
            if packaged_sha256.hexdigest() != agent_sha256:
                raise RuntimeError('Packaged installer differs from the Authenticode-verified image')

        destination = os.path.join(target_directory, entry.filename)
        if os.path.exists(destination):
            raise IOError('The target transition package already exists: %s' % destination)
        if progress:
            progress(99)
        _export_transition_archive(entry.localpath, destination, progress)
        entry.localpath = destination
        entry.sourcespath = None
        result = entry.as_dict()
        result['deployable'] = transition['deployable']
        return result
    finally:
        shutil.rmtree(build_directory)


def check_uac():
    res = uac_enabled()
    if res:
        messagebox('UAC Warning',"""The UAC (user account control) is activated on this computer.
        For Wapt package development and debugging, it is recommended to disable UAC.

        If you modify the UAC setting, you must reboot your system to take changes in account.
        """)
        shell_launch('UserAccountControlSettings.exe')

def add_to_csv_list(csv_list,new_items):
    """Add items to csv_list"""
    items = ensure_list(csv_list)
    for item in new_items:
        if not item in items:
            items.append(item)
    return ','.join(items)

def remove_from_csv_list(csv_list,new_items):
    """Remove items from csv_list"""
    items = ensure_list(csv_list)
    for item in new_items:
        if item in items:
            items.remove(item)
    return ','.join(items)

def edit_hosts_depends(waptconfigfile,hosts_list,
        append_depends=[],
        remove_depends=[],
        append_conflicts=[],
        remove_conflicts=[],
        sign_certs=None,
        sign_key=None,
        key_password=None,
        wapt_server_user=None,wapt_server_passwd=None,
        cabundle = None,
        ):
    """Add or remove packages from host packages

    Args:

    Returns:
        dict: { updated: of uuid of machines actually updated
                unchanged : list of uuid skipped because of no change needed
                discarded : list of uuid discarded due to errors}

    >>> edit_hosts_depends('c:/wapt/wapt-get.ini','htlaptop.tranquilit.local','toto','tis-7zip','admin','password')
    """
    if sign_certs is None:
        sign_bundle_fn = inifile_readstring(waptconfigfile,u'global',u'personal_certificate_path')
        sign_bundle = SSLCABundle(sign_bundle_fn)
        sign_certs = sign_bundle.certificates()
        # we assume a unique signer.
        if cabundle is None:
            cabundle = sign_bundle

    if not sign_certs:
        raise Exception(u'No personal signer certificate found in %s' % sign_bundle_fn)

    try:
        import waptconsole
        progress_hook = waptconsole.UpdateProgress
        private_key_password_callback = waptconsole.GetPrivateKeyPassword
    except ImportError as e:
        def print_progress(show=False,n=0,max=100,msg=''):
            if show:
                print('%s %s/%s\r' % (msg,n,max),end='')
            else:
                if not msg:
                    msg='Done'
                print("%s%s"%(msg,' '*(80-len(msg))))
        progress_hook = print_progress
        private_key_password_callback = None

    if sign_key is None:
        sign_key = sign_certs[0].matching_key_in_dirs(private_key_password=key_password,password_callback=private_key_password_callback)

    progress_hook(True,0,len(hosts_list),'Loading %s hosts packages' % len(hosts_list))

    host_repo = WaptHostRepo(name='wapt-host',host_id=[h['uuid'] for h in hosts_list],cabundle = cabundle)
    host_repo.private_key_password_callback = private_key_password_callback
    host_repo.load_config_from_file(waptconfigfile)
    total_hosts = len(host_repo.packages())
    discarded_uuids = [p.package for p in host_repo.discarded]

    append_depends = ensure_list(append_depends)
    remove_depends = ensure_list(remove_depends)
    append_conflicts = ensure_list(append_conflicts)
    remove_conflicts = ensure_list(remove_conflicts)

    packages = []
    discarded = []
    unchanged = []

    progress_hook(True,0,len(hosts_list),'Editing %s hosts' % len(hosts_list))
    i = 0
    try:
        for hostrec in hosts_list:
            host_id = hostrec['uuid']
            i+=1
            # don't change discarded packages.
            if host_id in discarded_uuids:
                discarded.append(host_id)
            else:
                host = host_repo.get(host_id)
                if host is None:
                    host = PackageEntry(package=host_id,section='host')

                if progress_hook(True,i,len(hosts_list),'Editing %s' % host.package):
                    break

                logger.debug(u'Edit host %s : +%s -%s'%(
                    host.package,
                    append_depends,
                    remove_depends))


                depends = host.depends
                conflicts = host.conflicts

                conflicts = add_to_csv_list(conflicts,append_conflicts)
                conflicts = remove_from_csv_list(conflicts,remove_conflicts)
                depends = remove_from_csv_list(depends,ensure_list(conflicts))

                depends = add_to_csv_list(depends,append_depends)
                depends = remove_from_csv_list(depends,remove_depends)
                conflicts = remove_from_csv_list(conflicts,ensure_list(depends))

                if depends != host.depends or conflicts != host.conflicts:
                    host.depends = depends
                    host.conflicts = conflicts
                    host.inc_build()
                    host_file = host.build_management_package()
                    host.sign_package(sign_certs,sign_key)
                    packages.append(host)
                else:
                    unchanged.append(host.package)

        # upload all in one step...
        progress_hook(True,3,3,'Upload %s host packages' % len(packages))
        server = WaptServer().load_config_from_file(waptconfigfile)
        server.private_key_password_callback = private_key_password_callback
        wapt_server_passwd = ensure_unicode(wapt_server_passwd).encode('utf8')
        server.upload_packages(packages,auth=(wapt_server_user,wapt_server_passwd),progress_hook=progress_hook)

        return dict(updated = [p.package for p in packages],
                    discarded = discarded,
                    unchanged = unchanged)

    finally:
        logger.debug('Cleanup')
        try:
            i = 0
            for s in packages:
                i+=1
                progress_hook(True,i,len(packages),'Cleanup')
                if os.path.isfile(s.localpath):
                    os.remove(s.localpath)
            progress_hook(False)
        except WindowsError as e:
            logger.critical('Unable to remove temporary directory %s: %s'% (s,repr(e)))
            progress_hook(False)


def get_computer_groups(computername):
    """Try to finc the computer in the Active Directory
    and return the list of groups
    """
    if os.name != "nt":
        return

    groups = []
    computer = active_directory.find_computer(computername)
    if computer:
        computer_groups = computer.memberOf
        if computer_groups:
            if not isinstance(computer_groups,(tuple,list)):
                computer_groups = [computer_groups]
            for group in computer_groups:
                # extract first component of group's DN
                cn = group.split(',')[0].split('=')[1]
                groups.append(cn)
    return groups

def add_ads_groups(waptconfigfile,
        hostdicts_list,
        sign_certs=None,
        sign_key=None,
        key_password=None,
        wapt_server_user=None,wapt_server_passwd=None,
        cabundle = None):

    if sign_certs is None:
        sign_bundle_fn = inifile_readstring(waptconfigfile,u'global',u'personal_certificate_path')
        sign_bundle = SSLCABundle(sign_bundle_fn)
        sign_certs = sign_bundle.certificates()
        # we assume a unique signer.
        if cabundle is None:
            cabundle = sign_bundle

    if not sign_certs:
        raise Exception(u'No personal signer certificate found in %s' % sign_bundle_fn)

    if sign_key is None:
        sign_key = sign_certs[0].matching_key_in_dirs(private_key_password=key_password)


    try:
        import waptconsole
        progress_hook = waptconsole.UpdateProgress
        private_key_password_callback = waptconsole.GetPrivateKeyPassword
    except ImportError as e:
        def print_progress(show=False,n=0,max=100,msg=''):
            if show:
                print('%s %s/%s\r' % (msg,n,max),end='')
            else:
                if not msg:
                    msg='Done'
                print("%s%s"%(msg,' '*(80-len(msg))))
        progress_hook = print_progress
        private_key_password_callback = None


    main_repo = WaptRemoteRepo(name='wapt',cabundle = cabundle)
    main_repo.load_config_from_file(waptconfigfile)
    main_repo.private_key_password_callback = private_key_password_callback

    host_repo = WaptHostRepo(name='wapt-host',host_id=[h['uuid'] for h in hostdicts_list],cabundle = cabundle)
    host_repo.load_config_from_file(waptconfigfile)
    host_repo.private_key_password_callback = private_key_password_callback

    total_hosts = len(host_repo.packages())
    discarded_uuids = [p.package for p in host_repo.discarded]

    packages = []
    discarded = []
    unchanged = []

    try:
        progress_hook(True,0,len(hostdicts_list),'Editing %s hosts' % len(hostdicts_list))
        i = 0
        for h in hostdicts_list:
            try:
                host_package = None
                host_id = h['uuid']
                hostname = h['computer_name']
                groups = get_computer_groups(hostname)
                host_package = host_repo.get(host_id,PackageEntry(package=host_id,section='host'))
                if progress_hook(True,i,len(hostdicts_list),'Checking %s' % host_package.package):
                    break

                wapt_groups = ensure_list(host_package['depends'])
                additional = [group for group in groups if not group in wapt_groups and (main_repo.get(group,None) is not None)]
                if additional:
                    logger.info(u'Adding %s to %s' % (','.join(additional),host_package.package))
                    if progress_hook(True,i,len(hostdicts_list),'Editing %s' % host_package.package):
                        break
                    wapt_groups.extend(additional)
                    host_package.depends = ','.join(wapt_groups)
                    host_package.build_management_package()
                    host_package.inc_build()
                    host_file = host_package.build_management_package()
                    host_package.sign_package(sign_certs,sign_key)
                    packages.append(host_package)
                else:
                    unchanged.append(host_package.package)
            except Exception as e:
                if host_package:
                    discarded.append(host_package.package)
                logger.critical(u'Discarding because %s' % ensure_unicode(e))

        # upload all in one step...
        progress_hook(True,3,3,'Upload %s host packages' % len(packages))
        server = WaptServer().load_config_from_file(waptconfigfile)
        server.private_key_password_callback = private_key_password_callback
        wapt_server_passwd = ensure_unicode(wapt_server_passwd).encode('utf8')
        server.upload_packages(packages,auth=(wapt_server_user,wapt_server_passwd),progress_hook=progress_hook)
        return dict(updated = packages,
                    discarded = discarded,
                    unchanged = unchanged)

    finally:
        logger.debug('Cleanup')
        try:
            i = 0
            for s in packages:
                i+=1
                progress_hook(True,i,len(packages),'Cleanup')
                if os.path.isfile(s.localpath):
                    os.remove(s.localpath)
            progress_hook(False)
        except WindowsError as e:
            logger.critical('Unable to remove temporary directory %s: %s'% (s,repr(e)))
            progress_hook(False)

def create_waptwua_package(waptconfigfile,wuagroup='default',wapt_server_user=None,wapt_server_passwd=None,key_password=None):
    """Create/update - upload a package to enable waptwua and set windows_updates_rules
    based on the content of database.
    """

    try:
        import waptconsole
        progress_hook = waptconsole.UpdateProgress
        private_key_password_callback = waptconsole.GetPrivateKeyPassword
    except ImportError as e:
        def print_progress(show=False,n=0,max=100,msg=''):
            if show:
                print('%s %s/%s\r' % (msg,n,max),end='')
            else:
                if not msg:
                    msg='Done'
                print("%s%s"%(msg,' '*(80-len(msg))))
        progress_hook = print_progress
        private_key_password_callback = None


    wapt = common.Wapt(config_filename=waptconfigfile,disable_update_server_status=True)
    wapt.dbpath = r':memory:'
    wapt.use_hostpackages = False
    wapt.filter_on_host_cap = False
    # be sure to be up to date
    wapt.update(register=False)
    wapt.private_key_password_callback = private_key_password_callback

    packagename = '{}-waptwua-{}'.format(wapt.config.get('global','default_package_prefix'),wuagroup)
    """
    packages = wapt.is_available(packagename)
    if not packages:
        # creates a new package based on waptwua template
        res = wapt.make_group_template(packagename,directoryname = mkdtemp('wapt'),section='waptwua')
    else:
        res = wapt.edit_package(packagename,target_directory = mkdtemp('wapt'),use_local_sources = False)
    """
    group_entry = wapt.make_group_template(packagename,directoryname = mkdtemp('wapt'),section='waptwua')
    wapt_server_passwd = ensure_unicode(wapt_server_passwd).encode('utf8')
    build_res = wapt.build_upload(group_entry.sourcespath,
        private_key_passwd = key_password,
        wapt_server_user=wapt_server_user,
        wapt_server_passwd=wapt_server_passwd,
        inc_package_release=True)
    group_entry.delete_localsources()
    packagefilename = group_entry.localpath
    if isfile(packagefilename):
        remove_file(packagefilename)
    return build_res

def sign_actions(actions,sign_certs=None,sign_key=None,key_password=None):
    """Sign a list of claims with private key defined in waptconfigfile

    Args:
        waptconfigfile :
        actions (list of dict): actions to sign

    Returns:
        str : python json representation of signed actions

    >>> actions = [dict(action='install',package='tis-7zip'),dict(action='install',package='tis-firefox')]
    >>> sign_actions(r"C:\Users\htouvet\AppData\Local\waptconsole\waptconsole.ini",actions,'test')
        [{'action': 'install',
          'package': 'tis-7zip',
          'signature': 'm/m/0kQFXq406MmTCjJdJ+C5zTgNvBX0+BzSnFmDJOVzmYD3HOcuROI60mr34qbUhDqG2ZOfmUbSLHCp5L8VnSm6h3uvc5xjXUWkbB8GRMS+q4yizMOQxwYHcw+X9bm4+9sW7m2IQXsXw66lYmaqPAWxk0C7ZOgyosJml2bGFTqp38a9hKSFIPJy0KxeshSlxne248MO1MoJB8iQrq823rm9SfoQNbpvAHfPrqHYw90nusvuzygH8UIqraquw2qg/ogQF8UN6kmhi+Vwyg4bCm7uV1499MntRS+wmV847Za/dwZKebN5aaBsoZRFe+PZjozrEaIvNKTvM1pr89BdSA==',
          'signature_date': '2017-06-06T17:16:10.648000',
          'signed_attributes': ['action', 'package'],
          'signer': 'Moi-autre',
          'signer_fingerprint': '195DEFCC322C945018E917BF217CD1323FC4C79F'},
         {'action': 'install',
          'package': 'tis-firefox',
          'signature': 'lkh6YdFqfYtYwTJDyJgb9XkR7ioTL0tWKrbqJFNU/ty74c9vDlBqS2Kh2c8eW2k6BHx2hBsohTLhLlWrUZ/JbqV0DAo66oyq9WDrsMx6xOj9DNhJDPgZRLDZ0+d2h7vW1kRZ31f0MZpGaVXxHyshG2ts+8EYlcCzfg9kTVJjLtUGXKllEemVUIylhgP9+LMIBkg+K1JRo2cscvpJYBJxGnMMp84uw1xsO+japXguzF48Vpu1W6tjiEpDDxDKWe6/8UwU4kZ+UZgv/eoDZOE8y2eEP+9ich3YgMx9rE7T4ra5ad6kuAbfEiEkfNLCvMlIDc3p92Q60c/f6VilA63dmA==',
          'signature_date': '2017-06-06T17:16:10.653000',
          'signed_attributes': ['action', 'package'],
          'signer': 'Moi-autre',
          'signer_fingerprint': '195DEFCC322C945018E917BF217CD1323FC4C79F'}]
    >>>
    """
    if not sign_certs:
        raise Exception(u'No personal signer certificates chain provided to sign actions')

    if sign_key is None:
        sign_key = sign_certs[0].matching_key_in_dirs(private_key_password=key_password)

    if isinstance(actions,(str,unicode)):
        actions = json.loads(actions)
    assert(isinstance(actions,list))

    result = []
    for action in actions:
        result.append(sign_key.sign_claim(action,signer_certificate_chain=sign_certs))
    return json.dumps(result)

def change_key_password(private_key_path,old_password=None,new_password=None):
    """Re-encrypt the PEM formated private RSA key with new_password
    One must have file create rights  on the directory of private_key.

    Args:
        private_key_path (str): FilePath to the PEM encoded RSA Key to (re)encrypt
        old_password (str): Old password to decrypt the key
        new_password (str): New password to encrypt the key

    Returns:
        str: private key path
    """
    if not os.path.isfile(private_key_path):
        raise Exception(u'The private key %s does not exists' % private_key_path)
    key = SSLPrivateKey(filename = private_key_path,password=old_password)
    if os.path.isfile(private_key_path+'.backup'):
        raise Exception(u'Backup file %s already exists, previous password change has failed.' % private_key_path+'.backup')
    shutil.copyfile(private_key_path,private_key_path+'.backup')
    try:
        key.save_as_pem(filename = private_key_path,password = new_password)
        os.unlink(private_key_path+'.backup')
        return private_key_path
    except Exception as e:
        logger.critical(u'Unable to change key password: %s' % e)
        shutil.copyfile(private_key_path+'.backup',private_key_path)
        os.unlink(private_key_path+'.backup')
        raise

def render_jinja2_template(template_str,json_data):
    """Small helper to render a Jinja2 template string with provided JSon data

    Args:
        template_str (str): Jinja2 template as a string
        json_data (str) : data (in json format) to be pushed into the template

    Returns:
        str: result.

    """
    try:
        jinja_env = jinja2.Environment()
        template = jinja_env.from_string(template_str)
        template_data = json.loads(json_data)
        return template.render(template_data)
    except:
        return json_data

if __name__ == '__main__':
    if len(sys.argv) == 6 and sys.argv[1] == '--compile-agent-inventory':
        _compile_agent_inventory(*sys.argv[2:])
        sys.exit(0)
    if len(sys.argv) == 3 and sys.argv[1] == '--finish-agent-inventory':
        _finish_agent_inventory(sys.argv[2])
        sys.exit(0)
    import doctest
    import sys
    reload(sys)
    sys.setdefaultencoding("UTF-8")
    import doctest
    doctest.ELLIPSIS_MARKER = '???'
    doctest.testmod(optionflags=doctest.ELLIPSIS)
    sys.exit(0)
