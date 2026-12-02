<!--
SPDX-FileCopyrightText: 2026 Evert Daniel Romero Garrido <tlaniapbx@gmail.com>
SPDX-License-Identifier: GPL-3.0-or-later
-->
# Copyright - tlania-geoip

Este documento no constituye asesoría legal ni una certificación de cumplimiento legal. Los datos
provienen de las cabeceras de los archivos, de `NOTICE`, de `THIRD_PARTY.md` y del historial de git;
los valores desconocidos se escriben `NOASSERTION`.

Tlania PBX es un proyecto independiente de código abierto basado en Issabel 5. Los avisos de
copyright originales se conservan sin cambios en cada archivo (el origen de este repositorio está
descrito en `docs/legal/PROVENANCE.md`). El titular del crédito de Tlania es Evert Daniel Romero
Garrido <tlaniapbx@gmail.com>; se registra solo para modificaciones propias verificadas o para
archivos originales, nunca para código de origen externo (*upstream*).

## Titulares por componente

| Componente | Titulares | Original o modificado | Licencia |
|---|---|---|---|
| setup/src/geoip-csv-to-dat.cpp | 2009 Kalle Olavi Niemitalo; 2011 Patrick Matthaei; 2014 Andrew Moise | De terceros, sin modificar | ISC (cabecera del archivo) |
| setup/usr/libexec/tlania-geoip/, unidades de systemd, tests/ (archivos con etiqueta SPDX) | 2026 Evert Daniel Romero Garrido | Original de Tlania | GPL-3.0-or-later (etiqueta SPDX) |
| otros archivos (empaquetado heredado, debian/, CI, documentación) | Issabel Foundation and contributors; PaloSanto Solutions S.A. (nombres colectivos de `NOTICE`) | Heredados o empaquetado de Tlania | Sin cabecera: licencia no determinada |

## Original y trabajo de Tlania

- **Original:** setup/src/geoip-csv-to-dat.cpp lleva una cabecera ISC. Ningún otro archivo rastreado lleva una cabecera GPL, aunque el README y `NOTICE` dicen GPL-2.0-or-later. Licencia original por archivo de los archivos sin cabecera: NOASSERTION.
- **Modificaciones de Tlania:** actualizador de GeoIP y envoltorio del convertidor para Debian 13 (setup/usr/libexec/tlania-geoip, servicio y temporizador de systemd), pruebas, empaquetado de Debian, CI y documentación, confirmados por Evert Daniel Romero Garrido; el código fuente del convertidor no tiene modificaciones de Tlania (git: tlania_modifying_commits=0 en third-party-inventory.csv).
- Los avisos de copyright, los autores, los titulares y los avisos de licencia originales se conservan sin cambios; no se quitó ni se reemplazó ninguno.
- El crédito de Tlania se añade solo para modificaciones verificadas o archivos originales, nunca para código heredado.
- El texto de la cabecera de cada archivo determina su licencia; las etiquetas de `LICENSE`, `NOTICE`, `README.md` y `debian/copyright` no la sustituyen.
- Los componentes de terceros conservan sus propios titulares y licencias (ver `THIRD_PARTY.md`).

## Archivos sin licencia determinada

Los archivos sin cabecera de licencia se asignan en `REUSE.toml` a `LicenseRef-Tlania-Unresolved`:
la licencia no está determinada y ese marcador no concede ninguna licencia. El registro de casos
pendientes está en `reports/license-audit/unresolved-licenses.csv`, en el repositorio
[tlania-distro](https://github.com/tlaniapbx/tlania-distro).

El logotipo y el arte de `docs/images/` no tienen licencia ni autor documentados: el titular
declarado es Evert Daniel Romero Garrido y la licencia no está determinada.

La distribución Tlania deriva de Issabel (Issabel Foundation and contributors), que a su vez deriva
de Elastix (PaloSanto Solutions S.A.); issabelPBX deriva de FreePBX 2.x. El linaje se conserva en
`NOTICE`. El nombre y el logotipo de Tlania, como marca, no están licenciados por la concesión de
derechos de autor.
