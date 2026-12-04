# -*- coding: utf-8 -*-
"""Host identity normalization for inventory writers."""

import hashlib
import re
import struct


GUID = re.compile(r'\A[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\Z', re.I)
DNS = re.compile(r'\A[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+\.?\Z', re.I)


def identity_key(uuid):
    if not isinstance(uuid, basestring):
        uuid = unicode(uuid)
    candidate = uuid[1:-1] if uuid.startswith('{') and uuid.endswith('}') else uuid
    if GUID.match(candidate):
        return 'guid', candidate.lower()
    if DNS.match(uuid):
        return 'dns', uuid.rstrip('.').lower()
    return 'opaque', uuid


def advisory_key(uuid):
    kind, key = identity_key(uuid)
    return struct.unpack('!q', hashlib.sha256((kind + ':' + key).encode('utf-8')).digest()[:8])[0]


def transition_id(value):
    if isinstance(value, basestring) and value.startswith('{') and value.endswith('}'):
        value = value[1:-1]
    if not isinstance(value, basestring) or not GUID.match(value):
        raise ValueError('Invalid transition identifier')
    return value.lower()
