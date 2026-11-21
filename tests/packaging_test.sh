#!/bin/bash
# Comprobaciones estáticas de empaquetado de tlania-geoip en EL10 (AlmaLinux 10, GeoIP de Remi).
# Uso: bash tests/packaging_test.sh   (termina con 1 ante cualquier FAIL)
#        SPEC=/path/to/other.spec bash tests/packaging_test.sh   (ejecución RED)
set -u

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SPEC=${SPEC:-$REPO/tlania-geoip.spec}
UNITS=$REPO/setup/usr/lib/systemd/system
SERVICE=$UNITS/tlania-geoip-update.service
TIMER=$UNITS/tlania-geoip-update.timer
LIBEXEC=$REPO/setup/usr/libexec/tlania-geoip

fails=0
pass() { echo "PASS: $*"; }
fail() { echo "FAIL: $*"; fails=$((fails + 1)); }
check() { local d=$1; shift; if "$@" >/dev/null 2>&1; then pass "$d"; else fail "$d"; fi; }
refute() { local d=$1; shift; if "$@" >/dev/null 2>&1; then fail "$d"; else pass "$d"; fi; }

BODY=$(sed '/^%changelog/,$d' "$SPEC")
SCRIPTS=$(sed -n '/^%\(pre\|post\|preun\|postun\|posttrans\)\b/,/^%files/p' "$SPEC")
FILES=$(sed -n '/^%files/,/^%changelog/p' "$SPEC" | grep -v '^#')
INSTALL=$(sed -n '/^%install/,/^%\(post\|files\)/p' "$SPEC")

# --- spec: libGeoIP incluida, solo enlazada estáticamente en el conversor ---
# AlmaLinux 10 y EPEL 10 no traen GeoIP/libGeoIP: el conversor no puede depender de ellos.
refute "spec: does not run autotools on the bundled C library (bootstrap/%configure)" \
    grep -Eq '^[^#]*(\./bootstrap|%configure)' <<<"$BODY"
check "spec: compiles the bundled libGeoIP sources into a static archive" \
    grep -Eq '^[^#]*ar rcs libGeoIP\.a' <<<"$BODY"
check "spec: links geoip-csv-to-dat against the static archive" \
    grep -Eq '^g\+\+ .*geoip-csv-to-dat\.cpp libGeoIP\.a$' <<<"$BODY"
refute "spec: no BuildRequires GeoIP-devel" grep -Eq '^BuildRequires:[[:space:]]*GeoIP-devel' <<<"$BODY"
refute "spec: no Requires GeoIP (absent from AlmaLinux 10 and EPEL 10)" grep -Eq '^Requires:[[:space:]]*GeoIP([[:space:]]|$)' <<<"$BODY"
check "spec: Recommends GeoIP (geoiplookup/php-pecl-geoip from Remi read GeoIP.dat)" \
    grep -Eq '^Recommends:[[:space:]]*GeoIP[[:space:]]*$' <<<"$BODY"
refute "spec: compiles without eval (the defines go in a bash array)" grep -Eq '^[^#]*\beval[[:space:]]' <<<"$BODY"
check "spec: gcc gets the defines as an array" grep -Eq '^[[:space:]]*gcc .*"\$\{D\[@\]\}"' <<<"$BODY"
refute "spec: installs no shared libGeoIP" grep -Eq '^[^#]*%\{_libdir\}' <<<"$BODY"
refute "spec: no autotools/libtool BuildRequires" grep -Eiq '^BuildRequires:.*(autoconf|automake|libtool|zlib-devel)' <<<"$BODY"
refute "spec: does not Provide GeoIP" grep -Eq '^Provides:[[:space:]]*GeoIP([[:space:]]|-devel|$)' <<<"$BODY"
refute "spec: does not Obsolete GeoIP" grep -Eq '^Obsoletes:[[:space:]]*GeoIP([[:space:]]|-devel|$)' <<<"$BODY"
refute "spec: no devel subpackage" grep -Eq '^%package[[:space:]]+devel' <<<"$BODY"
check "spec: retires issabel-geoip-devel" grep -Eq '^Obsoletes:[[:space:]]*issabel-geoip-devel' <<<"$BODY"
# D5: ruta de actualización desde el paquete con el nombre anterior
check "spec: Obsoletes issabel-geoip < %{version}-%{release}" grep -Eqx 'Obsoletes:[[:space:]]*issabel-geoip < %\{version\}-%\{release\}' <<<"$BODY"
check "spec: Provides issabel-geoip = %{version}-%{release}" grep -Eqx 'Provides:[[:space:]]*issabel-geoip = %\{version\}-%\{release\}' <<<"$BODY"
check "spec: Release 8" grep -Eqx 'Release:[[:space:]]*8' "$SPEC"
check "spec: changelog entry 1.6.12-8 (rename)" grep -A1 -E '^\* Sat Nov 21 2026 .* - 1\.6\.12-8$' "$SPEC"
check "spec: rename entry text" grep -Eqx -- '- Renamed from [a-z]+-geoip; part of Tlania 0\.1\.0 alpha\.' "$SPEC"

# --- spec: dependencias ---
for dep in curl unzip gzip python3 util-linux; do
    check "spec: requires $dep" grep -Eq "^Requires:[[:space:]]*$dep([[:space:]]|\$)" <<<"$BODY"
done
refute "spec: no wget" grep -Eq '^Requires.*wget' <<<"$BODY"
refute "spec: no file requires on /bin or /sbin" grep -Eq '^Requires(\([a-z,]+\))?:[[:space:]]*/(s?bin)/' <<<"$BODY"
check "spec: systemd scriptlet requires" grep -q '^%{?systemd_requires}' <<<"$BODY"
check "spec: BuildRequires systemd-rpm-macros" grep -Eq '^BuildRequires:[[:space:]]*systemd-rpm-macros' <<<"$BODY"

# --- spec: scriptlets ---
refute "spec: no /tmp paths" grep -q '/tmp' <<<"$BODY"
refute "spec: no cron job" grep -q 'cron' <<<"$BODY"
refute "spec: no download or update run in scriptlets" \
    grep -Eq '^[^#]*(curl|wget|geoip_update\.sh|/tlania-geoip/geoip-update|systemctl[[:space:]]+start[[:space:]]+[^ ]*\.service)' <<<"$SCRIPTS"
refute "spec: no service started in scriptlets (only the timer)" grep -Eq 'systemctl[[:space:]]+(start|restart)[[:space:]]+[^ ]*\.service' <<<"$SCRIPTS"
check "spec: %systemd_post on the timer" grep -q '^%systemd_post tlania-geoip-update.timer' <<<"$SCRIPTS"
check "spec: %systemd_preun on timer and service" grep -q '^%systemd_preun tlania-geoip-update.timer tlania-geoip-update.service' <<<"$SCRIPTS"
check "spec: %systemd_postun_with_restart on the timer" grep -q '^%systemd_postun_with_restart tlania-geoip-update.timer' <<<"$SCRIPTS"
check "spec: timer started only when systemd runs" grep -q 'if \[ -d /run/systemd/system \]' <<<"$SCRIPTS"
refute "spec: no unescaped rpm query tags in scriptlets" grep -Eq '%\{(VERSION|RELEASE|NAME)\}' <<<"$SCRIPTS"

# --- spec: %install / %files ---
check "%install: units in %{_unitdir}" grep -q '%{buildroot}%{_unitdir}/tlania-geoip-update.timer' <<<"$INSTALL"
check "%files: service unit" grep -qx '%{_unitdir}/tlania-geoip-update.service' <<<"$FILES"
check "%files: timer unit" grep -qx '%{_unitdir}/tlania-geoip-update.timer' <<<"$FILES"
check "%files: updater in libexec" grep -qx '%{_libexecdir}/tlania-geoip/geoip-update' <<<"$FILES"
check "%files: converter in libexec" grep -qx '%{_libexecdir}/tlania-geoip/geoip-convert' <<<"$FILES"
check "%files: geoip-csv-to-dat in libexec" grep -qx '%{_libexecdir}/tlania-geoip/geoip-csv-to-dat' <<<"$FILES"
refute "%files: no GeoIP library, headers or geoiplookup" grep -Eq 'libGeoIP|GeoIP\.h|geoiplookup|_includedir' <<<"$FILES"
refute "%files: does not own the updated data (GeoIP.dat, GeoLite2 CSV)" grep -Eq 'GeoIP(v6)?\.dat|GeoIP-initial|GeoLite2' <<<"$FILES"
refute "%files: no /etc/cron.daily" grep -q 'cron' <<<"$FILES"

# --- spec: release ---
release=$(sed -n 's/^Release:[[:space:]]*\([0-9]*\).*/\1/p' "$SPEC")
check "spec: Release bumped past el8 4 ($release)" test "${release:-0}" -gt 4
check "spec: %changelog entry for this release" \
    bash -c "sed -n '/^%changelog/{n;p;q}' '$SPEC' | grep -q -- '- [0-9.]*-$release\$'"

# --- units ---
check "service: Type=oneshot" grep -qx 'Type=oneshot' "$SERVICE"
check "service: runs the libexec updater" grep -qx 'ExecStart=/usr/libexec/tlania-geoip/geoip-update' "$SERVICE"
check "service: PrivateTmp" grep -qx 'PrivateTmp=yes' "$SERVICE"
check "service: ProtectSystem=strict" grep -qx 'ProtectSystem=strict' "$SERVICE"
check "service: writes only /usr/share/GeoIP (and acl.db)" grep -qx 'ReadWritePaths=/usr/share/GeoIP -/var/www/db' "$SERVICE"
check "service: NoNewPrivileges" grep -qx 'NoNewPrivileges=yes' "$SERVICE"
check "service: after network-online" grep -qx 'After=network-online.target' "$SERVICE"
check "spec: timer enabled through a preset" grep -q '%{_presetdir}/90-tlania-geoip.preset' "$SPEC"
refute "spec: no explicit systemctl enable (preset policy)" bash -c "sed '/^%changelog/,\$d' '$SPEC' | grep -q 'systemctl enable'"
refute "service: not enabled by itself (timer driven)" grep -q '^\[Install\]' "$SERVICE"
check "timer: daily" grep -qx 'OnCalendar=daily' "$TIMER"
check "timer: RandomizedDelaySec" grep -Eq '^RandomizedDelaySec=[0-9]+' "$TIMER"
check "timer: Persistent" grep -qx 'Persistent=true' "$TIMER"
check "timer: first run after activation" grep -Eq '^OnActiveSec=' "$TIMER"
check "timer: WantedBy timers.target" grep -qx 'WantedBy=timers.target' "$TIMER"
if command -v systemd-analyze >/dev/null 2>&1 && [[ -f $SERVICE && -f $TIMER ]]; then
    V=$(mktemp -d)
    sed "s|^ExecStart=/usr/libexec/tlania-geoip/|ExecStart=$LIBEXEC/|" "$SERVICE" >"$V/tlania-geoip-update.service"
    cp "$TIMER" "$V/"
    check "units: systemd-analyze verify" systemd-analyze verify --man=no \
        "$V/tlania-geoip-update.service" "$V/tlania-geoip-update.timer"
    rm -rf -- "$V"
else
    echo "SKIP: systemd-analyze verify"
fi

# --- scripts ---
check "geoip-update: executable" test -x "$LIBEXEC/geoip-update"
check "geoip-convert: executable" test -x "$LIBEXEC/geoip-convert"
check "geoip-update: bash -n" bash -n "$LIBEXEC/geoip-update"
check "geoip-update: #!/bin/bash" grep -qx '#!/bin/bash' <(head -n1 "$LIBEXEC/geoip-update")
check "geoip-convert: isolated python3" grep -qx '#!/usr/bin/python3 -I' <(head -n1 "$LIBEXEC/geoip-convert")

echo
if [[ $fails -gt 0 ]]; then echo "$fails check(s) FAILED"; exit 1; fi
echo "all checks passed"
