<!--
SPDX-FileCopyrightText: 2026 Evert Daniel Romero Garrido <tlaniapbx@gmail.com>
SPDX-License-Identifier: GPL-3.0-or-later
-->
# Provenance - tlania-geoip

Not legal advice. Unknown values are `NOASSERTION`; none is guessed.

| Item | Value |
|---|---|
| Tlania repository | https://github.com/tlaniapbx/tlania-geoip (git remote `official`) |
| Upstream project | https://github.com/IssabelFoundation/geoip (naming convention and `tlania-distro/docs/legal/PROVENANCE.md`; no upstream remote is configured here, so it is not verifiable from the local remotes) |
| Upstream branch | NOASSERTION (not derivable offline; no `upstream/*` refs) |
| Fork-point commit | NOASSERTION (git history was rewritten once with filter-repo; not derivable offline) |
| Original license (by evidence) | setup/src/geoip-csv-to-dat.cpp carries an ISC header. No other tracked file carries a GPL header, although README and NOTICE say GPL-2.0-or-later. Per-file original license of header-less files: NOASSERTION. |
| Current branch | `chore/license-compliance` (from `debian13`) |

## Tlania changes

GeoIP updater and converter wrapper for Debian 13 (setup/usr/libexec/tlania-geoip, systemd service and timer), tests, Debian packaging, CI and documentation, committed by Evert Daniel Romero Garrido; the converter source itself has no Tlania modification (git: tlania_modifying_commits=0 in third-party-inventory.csv).

## Notes

The upstream chain is Elastix (PaloSanto Solutions S.A.) to Issabel to Tlania PBX. The incident for this
repository is UL-006 in `tlania-distro/reports/license-audit/unresolved-licenses.csv`.
