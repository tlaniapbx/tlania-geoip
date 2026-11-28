<!--
SPDX-FileCopyrightText: 2026 Evert Daniel Romero Garrido <tlaniapbx@gmail.com>
SPDX-License-Identifier: GPL-3.0-or-later
-->
# Copyright - tlania-geoip

Not legal advice and not a legal certification of compliance. Facts below come from file headers,
`NOTICE`, `THIRD_PARTY.md` and git history; unknown values are `NOASSERTION`.

Tlania PBX is an independent open source project based on Issabel 5. Original copyright notices
are kept verbatim in every file (see `docs/legal/PROVENANCE.md` for the origin of this repository).
The Tlania credit holder is Evert Daniel Romero Garrido <tlaniapbx@gmail.com>; it is recorded only for
verified own modifications or original files, never for upstream code.

## Holders per component

| Component | Holders | Original or modified | License |
|---|---|---|---|
| setup/src/geoip-csv-to-dat.cpp | 2009 Kalle Olavi Niemitalo; 2011 Patrick Matthaei; 2014 Andrew Moise | Third-party, unmodified | ISC (file header) |
| setup/usr/libexec/tlania-geoip/, systemd units, tests/ (files tagged with SPDX) | 2026 Evert Daniel Romero Garrido | Original Tlania | GPL-3.0-or-later (SPDX tag) |
| other files (inherited packaging, debian/, CI, docs) | Issabel Foundation and contributors; PaloSanto Solutions S.A. (collective names from NOTICE) | Inherited or Tlania packaging | No header: license not determined |

## Original and Tlania work

- Original: setup/src/geoip-csv-to-dat.cpp carries an ISC header. No other tracked file carries a GPL header, although README and NOTICE say GPL-2.0-or-later. Per-file original license of header-less files: NOASSERTION.
- Tlania modifications: GeoIP updater and converter wrapper for Debian 13 (setup/usr/libexec/tlania-geoip, systemd service and timer), tests, Debian packaging, CI and documentation, committed by Evert Daniel Romero Garrido; the converter source itself has no Tlania modification (git: tlania_modifying_commits=0 in third-party-inventory.csv).

## Pending

- Files without a license header are mapped in `REUSE.toml` to `LicenseRef-Tlania-Unresolved` (license not
  determined, no license granted by the placeholder). Incident register: `tlania-distro/reports/license-audit/unresolved-licenses.csv` (UL-006).
- Logo and art under `docs/images/` have no documented license or author (media incident MED-01).
