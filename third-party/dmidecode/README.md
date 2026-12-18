# dmidecode 3.7 C9 — PADIT Community

Modified Windows x86 port distributed with PADIT Community 1.8.3.7812.

## Upstream

- Project: https://github.com/glpi-project/dmidecode
- Revision: 547034108c8f7bd3935b860d8939282c04735a5a
- License: GNU GPL version 2

## PADIT modifications

- Legacy inventory label compatibility.
- Processor information and flags.
- UUID casing compatibility.
- SMBIOS 3.x dump fixes.

## Building

See [BUILD.txt](BUILD.txt) for toolchain details.
The modified source archive has already been extracted into sources/.

    cd sources
    make dmidecode.exe

## Qualified binary SHA256

    2dab3ce4f121f041737e578f71e645ebf2671488311e6decfb84dd068a13e0d5

Original copyright and licensing notices are preserved.
