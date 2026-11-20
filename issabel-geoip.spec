%define modname geoip
Name: issabel-geoip
Version: 1.6.12
Release: 6
Summary: Issabel GeoIP country data updater

Group: System Environment/Base
License: GPLv2
Url: http://www.issabel.org

Source0: issabel-%{modname}-%{version}.tar.gz

# The GeoIP C library, geoiplookup and the frozen GeoLite legacy data come
# from the distribution packages (Remi: GeoIP, GeoIP-devel,
# GeoIP-GeoLite-data); this package only refreshes the country data, so it
# neither provides nor obsoletes GeoIP. The el8 devel subpackage (which
# provided GeoIP-devel) is retired.
Obsoletes: issabel-geoip-devel < %{version}-%{release}

# geoip-csv-to-dat (legacy GeoIP.dat writer) links against libGeoIP.
BuildRequires: gcc-c++
BuildRequires: GeoIP-devel
BuildRequires: systemd-rpm-macros

# geoiplookup and libGeoIP; GeoIP.dat is what they read.
Requires: GeoIP
# geoip-update: downloads (https), zip and gzip archives, runuser
Requires: curl
Requires: unzip
Requires: gzip
Requires: coreutils
Requires: util-linux
# geoip-convert
Requires: python3
%{?systemd_requires}
# Failure notifications on the dashboard (issabel-notification); optional.
Recommends: issabel-framework

%description
Keeps the GeoIP country data of Issabel up to date through a systemd timer:
the GeoLite2-Country-CSV files used by the firewall country rules
(/usr/share/GeoIP/GeoLite2-Country-CSV) and the legacy GeoIP.dat read by
geoiplookup and php-pecl-geoip. Data comes from MaxMind GeoLite2 when a
license key is stored in /etc/geoip_key.conf, otherwise from the keyless
DB-IP country lite database.

%prep
%setup -q -n %{name}-%{version}
# The converter includes the bundled header; build it against GeoIP-devel.
# GCC >= 13 no longer pulls <cstdint> in through other headers.
sed -e 's|#include "./libGeoIP/GeoIP.h"|#include <GeoIP.h>|' \
    -e 's|^#include <algorithm>$|#include <algorithm>\n#include <cstdint>|' \
    build/4.0/files/geoip-csv-to-dat.cpp > geoip-csv-to-dat.cpp

%build
g++ %{build_cxxflags} %{build_ldflags} -o geoip-csv-to-dat geoip-csv-to-dat.cpp -lGeoIP

%install
rm -rf %{buildroot}
install -d -m 0755 %{buildroot}%{_datadir}/GeoIP
install -D -m 0755 setup/usr/libexec/issabel-geoip/geoip-update \
    %{buildroot}%{_libexecdir}/issabel-geoip/geoip-update
install -D -m 0755 setup/usr/libexec/issabel-geoip/geoip-convert \
    %{buildroot}%{_libexecdir}/issabel-geoip/geoip-convert
install -D -m 0755 geoip-csv-to-dat \
    %{buildroot}%{_libexecdir}/issabel-geoip/geoip-csv-to-dat
install -D -m 0644 setup/usr/lib/systemd/system/issabel-geoip-update.service \
    %{buildroot}%{_unitdir}/issabel-geoip-update.service
install -D -m 0644 setup/usr/lib/systemd/system/issabel-geoip-update.timer \
    %{buildroot}%{_unitdir}/issabel-geoip-update.timer
install -D -m 0644 setup/usr/lib/systemd/system-preset/90-issabel-geoip.preset \
    %{buildroot}%{_presetdir}/90-issabel-geoip.preset

%post
%systemd_post issabel-geoip-update.timer
# Nothing is downloaded here: the timer runs the first update within about
# 4 hours of starting (RandomizedDelaySec also delays OnActiveSec); it starts
# now when systemd is running, otherwise at the next boot.
# (%%systemd_post enables the timer through 90-issabel-geoip.preset)
if [ $1 -eq 1 ] ; then
    if [ -d /run/systemd/system ] ; then
        systemctl start issabel-geoip-update.timer >/dev/null 2>&1 || :
    fi
fi

%preun
%systemd_preun issabel-geoip-update.timer issabel-geoip-update.service

%postun
%systemd_postun_with_restart issabel-geoip-update.timer
%systemd_postun issabel-geoip-update.service

%files
%defattr(-, root, root, -)
%doc README.md
# Shared with GeoIP-GeoLite-data. The data files written by the timer
# (GeoLite2-Country-CSV/, GeoIP.dat) are not owned by any package.
%dir %{_datadir}/GeoIP
%dir %{_libexecdir}/issabel-geoip
%{_libexecdir}/issabel-geoip/geoip-update
%{_libexecdir}/issabel-geoip/geoip-convert
%{_libexecdir}/issabel-geoip/geoip-csv-to-dat
%{_unitdir}/issabel-geoip-update.service
%{_unitdir}/issabel-geoip-update.timer
%{_presetdir}/90-issabel-geoip.preset

%changelog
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
