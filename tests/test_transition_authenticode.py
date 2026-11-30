"""N5C4 isolated Authenticode integration with disposable synthetic certificates.

Run with Python 2.7 and the existing cryptography, OpenSSL and SDK SignTool.
The verifier takes only public DER. No certificate is installed for these tests.
"""
from __future__ import print_function

import datetime
import hashlib
import os
import shutil
import struct
import subprocess
import sys
import tempfile

from cryptography import x509
from cryptography.hazmat.backends import default_backend
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.x509.oid import ExtensionOID, ExtendedKeyUsageOID

BACKEND = default_backend()


def load(path):
    with open(path, 'rb') as stream:
        return stream.read()


def save(path, value):
    with open(path, 'wb') as stream:
        stream.write(value)


def sha(value):
    return hashlib.sha256(value).hexdigest()


def chunks(data, start, end):
    """Read DER child boundaries of data written by SignTool in this fixture."""
    while start < end:
        tag = ord(data[start])
        length = ord(data[start + 1])
        head = start + 2
        if length & 128:
            count = length & 127
            length = int(data[head:head + count].encode('hex'), 16)
            head += count
        stop = head + length
        if stop > end:
            raise ValueError('Invalid fixture DER size')
        yield (tag, head, stop)
        start = stop


def signed_data(image):
    pe = struct.unpack_from('<I', image, 60)[0]
    # Only the Win32 fixture emitted by FPC is expected.
    if struct.unpack_from('<H', image, pe + 24)[0] != 0x10b:
        raise ValueError('Expected PE32 fixture')
    location, size = struct.unpack_from('<II', image, pe + 24 + 96 + 8 * 4)
    cms = list(chunks(image, location + 8, location + 8 +
                      der_length(image, location + 8)))
    top = list(chunks(image, cms[0][1], cms[0][2]))
    body = list(chunks(image, top[1][1], top[1][2]))[0]
    return pe, list(chunks(image, body[1], body[2]))


def der_length(data, start):
    length = ord(data[start + 1])
    if length < 128:
        return 2 + length
    count = length & 127
    return 2 + count + int(data[start + 2:start + 2 + count].encode('hex'), 16)


def flip(data, offset):
    return data[:offset] + chr(ord(data[offset]) ^ 1) + data[offset + 1:]


def variant(original, key, kind):
    builder = (x509.CertificateBuilder().subject_name(original.subject).issuer_name(original.issuer)
               .public_key(key.public_key()).serial_number(original.serial_number))
    now = datetime.datetime.utcnow()
    if kind == 'expired':
        builder = builder.not_valid_before(now - datetime.timedelta(days=5))
        builder = builder.not_valid_after(now - datetime.timedelta(days=2))
    else:
        builder = builder.not_valid_before(original.not_valid_before)
        builder = builder.not_valid_after(original.not_valid_after)
    for ext in original.extensions:
        value = ext.value
        if kind == 'wrong-eku' and ext.oid == ExtensionOID.EXTENDED_KEY_USAGE:
            value = x509.ExtendedKeyUsage([ExtendedKeyUsageOID.SERVER_AUTH])
        if kind == 'wrong-key-usage' and ext.oid == ExtensionOID.KEY_USAGE:
            value = x509.KeyUsage(False, False, True, False, False, False, False, False, False)
        builder = builder.add_extension(value, ext.critical)
    return builder.sign(key, hashes.SHA256(), BACKEND).public_bytes(serialization.Encoding.DER)


def run(pilot, openssl, signtool, root):
    def execute(*args):
        subprocess.check_call(args, cwd=root)

    def check(name, image, cert, failure=None, image_pin=None, signer_pin=None):
        command = [pilot, os.path.join(root, image), os.path.join(root, cert),
                   image_pin or sha(load(os.path.join(root, image))),
                   signer_pin or sha(load(os.path.join(root, cert)))]
        process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        output = process.communicate()[0].strip()
        if (failure is None and process.returncode == 0 and 'PASS' in output or
                failure is not None and process.returncode == 1 and failure in output):
            print('PASS %s' % name)
        else:
            raise RuntimeError('%s: exit %s, %s' % (name, process.returncode, output))

    for name in ('fixture', 'other'):
        execute(openssl, 'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '3',
                '-subj', '/CN=PADIT-N5C4-' + name, '-addext', 'extendedKeyUsage=codeSigning',
                '-addext', 'keyUsage=digitalSignature', '-keyout', name + '.key',
                '-out', name + '.pem')
        execute(openssl, 'x509', '-in', name + '.pem', '-outform', 'DER', '-out', name + '.der')
    execute(openssl, 'pkcs12', '-export', '-in', 'fixture.pem', '-inkey', 'fixture.key',
            '-out', 'fixture.pfx', '-passout', 'pass:synthetic')
    shutil.copyfile(pilot, os.path.join(root, 'unsigned.exe'))
    shutil.copyfile(pilot, os.path.join(root, 'signed.exe'))
    execute(signtool, 'sign', '/f', 'fixture.pfx', '/p', 'synthetic', '/fd', 'SHA256', 'signed.exe')
    image = load(os.path.join(root, 'signed.exe'))
    der = load(os.path.join(root, 'fixture.der'))
    check('explicit approval of an uninstalled self-signed certificate', 'signed.exe', 'fixture.der')
    check('wrong approved certificate', 'signed.exe', 'other.der', 'not the approved certificate')
    check('wrong signer pin', 'signed.exe', 'fixture.der', 'signer is not authorized', signer_pin='0' * 64)
    check('wrong file SHA256', 'signed.exe', 'fixture.der', 'Installer SHA256 mismatch', image_pin='0' * 64)
    check('unsigned image', 'unsigned.exe', 'fixture.der', 'Exactly one PE certificate entry')

    pe, fields = signed_data(image)
    section_header = pe + 24 + struct.unpack_from('<H', image, pe + 20)[0]
    offset = struct.unpack_from('<I', image, section_header + 20)[0]
    save(os.path.join(root, 'pe-tampered.exe'), flip(image, offset + 16))
    check('modified PE, with recomputed file SHA256', 'pe-tampered.exe', 'fixture.der',
          'Authenticode PE digest verification failed')
    signers = list(chunks(image, fields[-1][1], fields[-1][2]))
    signer_fields = list(chunks(image, signers[0][1], signers[0][2]))
    signature = next(item for item in signer_fields if item[0] == 4)
    save(os.path.join(root, 'cms-tampered.exe'), flip(image, signature[1]))
    check('modified CMS signature, with recomputed file SHA256', 'cms-tampered.exe',
          'fixture.der', 'CMS signature verification failed')

    original = x509.load_der_x509_certificate(der, BACKEND)
    key = serialization.load_pem_private_key(load(os.path.join(root, 'fixture.key')), None, BACKEND)
    for kind, error in (('wrong-eku', 'Code Signing EKU required'),
                        ('wrong-key-usage', 'digitalSignature key usage'),
                        ('expired', 'Certificate is outside its validity period')):
        replacement = variant(original, key, kind)
        # CMS identifies the signer by issuer and serial. Keep the same key
        # and identity so the CMS signature still verifies with either cert.
        if len(replacement) != len(der) or image.count(der) != 1:
            raise ValueError('Unexpected fixture certificate encoding')
        save(os.path.join(root, kind + '.der'), replacement)
        save(os.path.join(root, kind + '.exe'), image.replace(der, replacement, 1))
        check(kind, kind + '.exe', kind + '.der', error)

    shutil.copyfile(os.path.join(root, 'signed.exe'), os.path.join(root, 'nested.exe'))
    execute(signtool, 'sign', '/as', '/f', 'fixture.pfx', '/p', 'synthetic',
            '/fd', 'SHA256', 'nested.exe')
    check('nested or ambiguous signature', 'nested.exe', 'fixture.der', 'nested CMS signature')


if __name__ == '__main__':
    if len(sys.argv) != 4:
        sys.exit('Usage: test_transition_authenticode.py PILOT OPENSSL SIGNTOOL')
    work = tempfile.mkdtemp(prefix='padit-authenticode-fixture-')
    try:
        run(*(list(map(os.path.abspath, sys.argv[1:])) + [work]))
    finally:
        shutil.rmtree(work)
