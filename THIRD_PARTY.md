# Componentes de terceros

Código escrito por otros e incluido (vendorizado) en este repositorio. Cada componente conserva su
propia licencia; la autoridad es el archivo de licencia o la cabecera que se nombra aquí. Las
versiones y las licencias se leen de los propios archivos; «not stated» significa que el archivo
incluido no la declara.

| Componente | Versión | Licencia | Path |
|---|---|---|---|
| geoip-csv-to-dat (Kalle Olavi Niemitalo, Patrick Matthäi, Andrew Moise) | not stated | ISC (cabecera del archivo) | `setup/src/geoip-csv-to-dat.cpp` |

Tlania no ha modificado el convertidor (el historial de git no muestra ningún commit de Tlania que lo toque).

La biblioteca C de GeoIP (geoip-api-c, MaxMind, LGPL-2.1-or-later) ya no se incluye: el
convertidor enlaza la libGeoIP del sistema (`libgeoip-dev` de Debian).

## Verificación cruzada

Cada archivo `LICENSE*` y `COPYING*` del repositorio, salvo el `LICENSE` de la raíz, corresponde a una
entrada de arriba: no hay ninguno; la licencia del convertidor es la cabecera de su archivo.
