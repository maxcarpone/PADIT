"""Apply the qualified VC90 activation resource to staged PyWin32 228 only.

The Windows product builder calls this after copying the runtime and excluding
private Microsoft MFC files. Without a manifest, dde and win32uiole cannot
resolve the system MFC assembly even when win32ui is already loaded. Reuse
win32ui's activation resource on the output copies only. Never edit the wheel.
Retire this step when replacement extensions resolve MFC from WinSxS without
it and the PythonWin, OLE and DDE checks pass without private DLLs.
"""
import hashlib
import os
import shutil
import sys
import tempfile

import win32api

UI = '05a0527b97da864950da9b6a815b76f2169e331170dc2e7a24f30bf8ffaa786c'
MANIFEST = '2997b002c00b1865b5b0345619219d5be41eecbaa1edd06939c10f9aef49b077'
TARGETS = (
    ('win32uiole.pyd',
     '861fa8f0d5353708d9704dcf1aa067d6ba9e4bc046092fb24739069e74f1991c',
     '869877582d37df1f67b652e3426ad37567683fb83c583aa4b5f09b548eb4afdf'),
    ('dde.pyd',
     'a3f77a07570ae7e2be8d7928bbac4cac0e1ac01a894ec3ed2a601e11d411907b',
     '363dd386318973595a16221771e3c23f83ceefec65a68706e420be88f685c7f9'),
)


def digest(path):
    with open(path, 'rb') as stream:
        return hashlib.sha256(stream.read()).hexdigest()


def manifest(path):
    handle = win32api.LoadLibraryEx(path, 0, 2)  # LOAD_LIBRARY_AS_DATAFILE
    try:
        data = win32api.LoadResource(handle, 24, 2, 1033)
        if hashlib.sha256(data).hexdigest() != MANIFEST:
            raise ValueError('Unexpected PythonWin activation manifest in ' + path)
        return data
    finally:
        win32api.FreeLibrary(handle)


def prepare(directory):
    source = os.path.join(directory, 'win32ui.pyd')
    if digest(source) != UI:
        raise ValueError('Unexpected PyWin32 228 source: ' + source)
    data = manifest(source)
    pending = []
    for name, original, final in TARGETS:
        path = os.path.join(directory, name)
        current = digest(path)
        if current == original:
            pending.append((path, final))
        elif current != final:
            raise ValueError('Unexpected PyWin32 228 input: ' + path)
        else:
            manifest(path)

    for path, final in pending:
        fd, temp = tempfile.mkstemp(dir=directory)
        os.close(fd)
        try:
            shutil.copyfile(path, temp)
            update = win32api.BeginUpdateResource(temp, False)
            try:
                win32api.UpdateResource(update, 24, 2, data, 1033)
            except Exception:
                win32api.EndUpdateResource(update, True)
                raise
            win32api.EndUpdateResource(update, False)
            # The pinned full PE includes every original section and resource.
            if digest(temp) != final or manifest(temp) != data:
                raise ValueError('Unexpected PythonWin resource update: ' + path)
            win32api.MoveFileEx(temp, path, 1)  # MOVEFILE_REPLACE_EXISTING
        finally:
            if os.path.exists(temp):
                os.unlink(temp)
    for name, _, final in TARGETS:
        path = os.path.join(directory, name)
        if digest(path) != final or manifest(path) != data:
            raise ValueError('Invalid staged PythonWin extension: ' + path)
        print('%s  %s' % (final, name))


if __name__ == '__main__':
    prepare(os.path.abspath(sys.argv[1]))
