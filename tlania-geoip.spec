%define modname geoip
Name: tlania-geoip
Version: 1.6.12
Release: 8
Summary: Tlania GeoIP country data updater

Group: System Environment/Base
License: GPL-2.0-or-later AND LGPL-2.1-or-later
Url: https://github.com/tlaniapbx/tlania-distro

Source0: tlania-%{modname}-%{version}.tar.gz

# La biblioteca C GeoIP, geoiplookup y los datos heredados congelados de GeoLite vienen
# de los paquetes de la distribución (Remi: GeoIP, GeoIP-devel,
# GeoIP-GeoLite-data); este paquete solo actualiza los datos de país, por lo que
# no provee ni obsoleta GeoIP. El subpaquete devel el8 (que
# proveía GeoIP-devel) queda retirado.
Obsoletes: issabel-geoip-devel < %{version}-%{release}
# D5: ruta de actualización desde el paquete con el nombre anterior
Obsoletes: issabel-geoip < %{version}-%{release}
Provides: issabel-geoip = %{version}-%{release}

# geoip-csv-to-dat (escritor del GeoIP.dat heredado) se enlaza con libGeoIP.
BuildRequires: gcc-c++
BuildRequires: systemd-rpm-macros

# geoiplookup y php-pecl-geoip (opcionales, de Remi) leen GeoIP.dat; AlmaLinux 10 y
# EPEL 10 no traen GeoIP, así que no se exige: sin ellos solo se pierde el nombre del país.
Recommends: GeoIP
# geoip-update: descargas (https), archivos zip y gzip, runuser
Requires: curl
Requires: unzip
Requires: gzip
Requires: coreutils
Requires: util-linux
# geoip-convert
Requires: python3
%{?systemd_requires}
# Notificaciones de fallo en el dashboard (tlania-notification); opcional.
Recommends: tlania-framework

%description
Keeps the GeoIP country data of Tlania up to date through a systemd timer:
the GeoLite2-Country-CSV files used by the firewall country rules
(/usr/share/GeoIP/GeoLite2-Country-CSV) and the legacy GeoIP.dat read by
geoiplookup and php-pecl-geoip. Data comes from MaxMind GeoLite2 when a
license key is stored in /etc/geoip_key.conf, otherwise from the keyless
DB-IP country lite database.

%prep
%setup -q -n %{name}-%{version}
# El conversor se enlaza estáticamente con la libGeoIP incluida (geoip-api-c-main),
# porque AlmaLinux 10 y EPEL 10 no traen GeoIP-devel. No se instala ninguna biblioteca.
# GCC >= 13 ya no incluye <cstdint> a través de otros headers.
sed -e 's|#include "./libGeoIP/GeoIP.h"|#include "GeoIP.h"|' \
    -e 's|^#include <algorithm>$|#include <algorithm>\n#include <cstdint>|' \
    build/4.0/files/geoip-csv-to-dat.cpp > geoip-csv-to-dat.cpp

%build
L=geoip-api-c-main/libGeoIP
# las macros van en un arreglo (sin eval): cada elemento es un argumento de gcc
D=(-DHAVE_GETTIMEOFDAY -DHAVE_STDINT_H -DHAVE_PREAD -DHAVE_GETHOSTBYNAME_R -DGETHOSTBYNAME_R_RETURNS_INT
   '-DPACKAGE_VERSION="1.6.12"' '-DGEOIPDATADIR="%{_datadir}/GeoIP"')
for f in GeoIP GeoIPCity regionName timeZone GeoIP_deprecated; do
    gcc %{build_cflags} "${D[@]}" -I$L -c $L/$f.c -o $f.o
done
ar rcs libGeoIP.a GeoIP.o GeoIPCity.o regionName.o timeZone.o GeoIP_deprecated.o
g++ %{build_cxxflags} %{build_ldflags} -I$L -o geoip-csv-to-dat geoip-csv-to-dat.cpp libGeoIP.a

%install
rm -rf %{buildroot}
install -d -m 0755 %{buildroot}%{_datadir}/GeoIP
install -D -m 0755 setup/usr/libexec/tlania-geoip/geoip-update \
    %{buildroot}%{_libexecdir}/tlania-geoip/geoip-update
install -D -m 0755 setup/usr/libexec/tlania-geoip/geoip-convert \
    %{buildroot}%{_libexecdir}/tlania-geoip/geoip-convert
install -D -m 0755 geoip-csv-to-dat \
    %{buildroot}%{_libexecdir}/tlania-geoip/geoip-csv-to-dat
install -D -m 0644 setup/usr/lib/systemd/system/tlania-geoip-update.service \
    %{buildroot}%{_unitdir}/tlania-geoip-update.service
install -D -m 0644 setup/usr/lib/systemd/system/tlania-geoip-update.timer \
    %{buildroot}%{_unitdir}/tlania-geoip-update.timer
install -D -m 0644 setup/usr/lib/systemd/system-preset/90-tlania-geoip.preset \
    %{buildroot}%{_presetdir}/90-tlania-geoip.preset

%post
%systemd_post tlania-geoip-update.timer
# Aquí no se descarga nada: el timer ejecuta la primera actualización dentro de unas
# 4 horas tras iniciarse (RandomizedDelaySec también retrasa OnActiveSec); se inicia
# ya cuando systemd está en ejecución, si no en el siguiente arranque.
# (%%systemd_post habilita el timer mediante 90-tlania-geoip.preset)
if [ $1 -eq 1 ] ; then
    if [ -d /run/systemd/system ] ; then
        systemctl start tlania-geoip-update.timer >/dev/null 2>&1 || :
    fi
fi

%preun
%systemd_preun tlania-geoip-update.timer tlania-geoip-update.service

%postun
%systemd_postun_with_restart tlania-geoip-update.timer
%systemd_postun tlania-geoip-update.service

%files
%defattr(-, root, root, -)
%doc README.md
# Compartido con GeoIP-GeoLite-data. Los archivos de datos escritos por el timer
# (GeoLite2-Country-CSV/, GeoIP.dat) no pertenecen a ningún paquete.
%dir %{_datadir}/GeoIP
%dir %{_libexecdir}/tlania-geoip
%{_libexecdir}/tlania-geoip/geoip-update
%{_libexecdir}/tlania-geoip/geoip-convert
%{_libexecdir}/tlania-geoip/geoip-csv-to-dat
%{_unitdir}/tlania-geoip-update.service
%{_unitdir}/tlania-geoip-update.timer
%{_presetdir}/90-tlania-geoip.preset

%changelog
* Sat Nov 21 2026 Evert Daniel Romero Garrido <taniapbx@gmail.com> - 1.6.12-8
- Renamed from issabel-geoip; part of Tlania 0.1.0 alpha.

* Sat Nov 21 2026 Evert Daniel Romero Garrido <taniapbx@gmail.com> - 1.6.12-7
- geoip-csv-to-dat is linked statically with the bundled libGeoIP 1.6.12
  (geoip-api-c-main): AlmaLinux 10 and EPEL 10 have no GeoIP/GeoIP-devel, so
  the package no longer Requires GeoIP (now Recommends; only geoiplookup and
  php-pecl-geoip from Remi read GeoIP.dat). No library is installed.
- Url points to the Tlania project instead of issabel.org.
- License tag in SPDX form (GPL-2.0-or-later AND LGPL-2.1-or-later), matching the license texts and source headers (license text file added).
- %%build passes the libGeoIP defines to gcc as a bash array instead of
  eval (same compiler arguments, same objects).

* Mon Nov 16 2026 Evert Daniel Romero Garrido <taniapbx@gmail.com> - 1.6.12-6
- Timer enabled through a systemd preset and %%systemd_post instead of an
  explicit systemctl enable.

* Mon Nov 16 2026 Evert Daniel Romero Garrido <taniapbx@gmail.com> - 1.6.12-5
- Port to AlmaLinux 10: the bundled GeoIP C library is no longer built
  (GeoIP, GeoIP-devel and GeoIP-GeoLite-data come from Remi); no
  Provides/Obsoletes of GeoIP; the devel subpackage is retired.
- Daily systemd timer (issabel-geoip-update.timer) instead of cron.daily;
  no download in %%post.
- New updater (/usr/libexec/issabel-geoip/geoip-update): private mktemp
  work directory, https only with timeouts, atomic install, MaxMind key
  never on the command line; DB-IP data converted to the
  GeoLite2-Country-CSV layout read by the security firewall; xt_geoip
  (xtables-addons) build removed.
