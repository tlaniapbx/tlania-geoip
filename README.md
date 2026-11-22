```
  ___               _          _
 |_ _|___ ___  __ _| |__   ___| |
  | |/ __/ __|/ _` | '_ \ / _ \ |
  | |\__ \__ \ (_| | |_) |  __/ |
 |___|___/___/\__,_|_.__/ \___|_|
```

Tlania es una distribución y una interfaz gráfica de código abierto para sistemas de comunicaciones unificadas, basada en [Issabel](https://www.issabel.org/ "Sitio de Issabel").

Usa como núcleo el software de PBX de código abierto [Asterisk©](http://www.asterisk.org/ "Página de Asterisk").

GeoIP
----

Datos de geolocalización por país para Tlania: las reglas por país del firewall (módulo de
seguridad), `geoiplookup` y `php-pecl-geoip` (país de las direcciones bloqueadas por Fail2Ban).
Los datos vienen de MaxMind GeoLite2 cuando hay una licencia en `/etc/geoip_key.conf`, o de la
base gratuita y sin clave de DB-IP ("IP to Country Lite", CC BY 4.0) en caso contrario.

Modernización (rama `modernization`)
----

Este fork porta el paquete a **AlmaLinux 10 + PHP 8.5 (Remi)**, junto con el fork `security`,
que lee los datos que este paquete genera.

- **Empaquetado:** ya no compila la biblioteca C de MaxMind incluida en el repositorio
  (`geoip-api-c-main/`): `GeoIP` 1.6.12, `GeoIP-devel` y `GeoIP-GeoLite-data` vienen de Remi y
  `php-pecl-geoip` de Remi. El paquete deja de proveer o reemplazar `GeoIP`; ahora solo actualiza
  los datos y el subpaquete `-devel` se retira. Solo compila `geoip-csv-to-dat` contra
  `GeoIP-devel` para escribir el `GeoIP.dat` heredado.
- **Actualización:** un temporizador de systemd (`tlania-geoip-update.timer`, diario con retardo
  aleatorio; la primera vez dentro de unas 4 horas después de instalar o arrancar) reemplaza el cron diario.
  El `%post` ya no descarga nada.
- **Datos generados** (cada uno instalado con `rename(2)`, sin estados intermedios):
  - `/usr/share/GeoIP/GeoLite2-Country-CSV/` con `GeoLite2-Country-Locations-en.csv`,
    `GeoLite2-Country-Blocks-IPv4.csv` y `GeoLite2-Country-Blocks-IPv6.csv` en el formato de
    MaxMind; los rangos de DB-IP se convierten a redes CIDR y los países (id de GeoNames,
    nombre, continente) salen de `countryInfo.txt` de GeoNames. Es lo que lee `fwconfig`.
  - `/usr/share/GeoIP/GeoIP.dat` (IPv4, formato heredado) para `geoiplookup` y
    `php-pecl-geoip`. `GeoIP-GeoLite-data` solo crea ese archivo como enlace a sus datos de 2018
    cuando no existe, así que el paquete no pisa archivos de otro RPM. No se genera
    `GeoIPv6.dat` (pertenece a `GeoIP-GeoLite-data-extra` y nada de Tlania lo usa).
  - Se eliminó la generación de datos para `xt_geoip` (xtables-addons no existe en EL10; el
    firewall usa nftables).
- **Seguridad:** el actualizador (`/usr/libexec/tlania-geoip/geoip-update`) usa un directorio
  de trabajo privado creado con `mktemp -d` (nada fijo en `/tmp`), solo descarga por https con
  tiempos límite y la clave de MaxMind nunca aparece en la línea de comandos (va a `curl` por
  stdin). El servicio corre con `ProtectSystem=strict` y solo escribe en `/usr/share/GeoIP`.
  Los errores van al journal y, una sola vez por mensaje, a las notificaciones de Tlania
  (`tlania-notification` como `asterisk`, sin SQL desde el script).

**Pruebas:** `bash tests/update_test.sh` (curl falso con datos de ejemplo; comprueba el formato
contra el `fwconfig` del fork `security` cuando está al lado) y `bash tests/packaging_test.sh`.

Este paquete incluye datos GeoLite creados por MaxMind, disponibles en https://www.maxmind.com/,
y datos de DB-IP (https://db-ip.com) bajo licencia CC BY 4.0.

Paquete Debian (rama `debian13`)
----

En Debian 13 el componente se publica como el paquete `tlania-geoip` (`amd64`, versión
`1.6.12.9`, que continúa la numeración del RPM 1.6.12-8). El directorio `debian/` vive junto al
código (formato `3.0 (native)`).

- **Conversor:** `geoip-csv-to-dat` se enlaza con la libGeoIP de Debian (`libgeoip-dev` existe
  en trixie); la copia de esa biblioteca que incluía el repositorio (`geoip-api-c-main/`) se
  retiró. Su fuente está
  en `setup/src/geoip-csv-to-dat.cpp`. Se compila con las banderas de endurecimiento de
  `dpkg-buildflags` y sin código específico de CPU (base x86-64).
- **Temporizador:** `dh_installsystemd` habilita e inicia `tlania-geoip-update.timer` al
  instalar; el servicio no se inicia desde el paquete. Ya no hay archivo preset.
- **`GeoIP.dat`:** el paquete `geoip-database` es dueño de `/usr/share/GeoIP/GeoIP.dat`; para no
  escribir sobre un archivo de otro paquete, `tlania-geoip` lo desvía a
  `GeoIP.dat.geoip-database` (`dpkg-divert`) y deja una copia hasta la primera actualización.
- **Desinstalación:** `remove` conserva los datos descargados; `purge` borra
  `/usr/share/GeoIP/GeoLite2-Country-CSV`, `GeoIP.dat`, `/var/lib/tlania-geoip` y el desvío.

Construcción e instalación:

    sudo apt-get build-dep ./
    dpkg-buildpackage -us -uc -b
    sudo apt-get install ../tlania-geoip_1.6.12.9_amd64.deb

**Pruebas de empaquetado:** `TLANIA_DEB_DIR=.. bash tests/packaging_test.sh` revisa el `.deb`
construido (campos de control, contenido, enlace y endurecimiento del conversor, scripts del
mantenedor). La CI (`.github/workflows/deb13.yml`) construye, pasa lintian, instala y corre las
pruebas en `debian:13`.

License
----

GPLv2 or Later

>This program is free software; you can redistribute it and/or
>modify it under the terms of the GNU General Public License
>as published by the Free Software Foundation; either version 2
>of the License, or (at your option) any later version.

>This program is distributed in the hope that it will be useful,
>but WITHOUT ANY WARRANTY; without even the implied warranty of
>MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
>GNU General Public License for more details.

>You should have received a copy of the GNU General Public License
>along with this program; if not, write to the Free Software
>Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.

Créditos y licencia
----

Tlania está basada en [Issabel](https://www.issabel.org/) y es software de código abierto. Este repositorio conserva las licencias y los avisos de copyright del software original (ver la etiqueta `License` del paquete y las cabeceras de cada archivo).

La modernización de esta versión (AlmaLinux 10, PHP 8.5, Asterisk 24 y MariaDB 11.8) fue realizada por **Evert Daniel Romero Garrido** ([taniapbx@gmail.com](mailto:taniapbx@gmail.com)).
