#!/bin/bash
# Copyright (C) 2026 Evert Daniel Romero Garrido <tlaniapbx@gmail.com>
#
# SPDX-FileCopyrightText: 2026 Evert Daniel Romero Garrido <tlaniapbx@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
# shellcheck disable=SC2016,SC2034  # check() evalúa el texto de su condición más tarde, con eval (ahí se leen las variables)
# .deb construido de tlania-geoip: campos de control, contenido, modos y
# scripts de mantenedor leídos con dpkg-deb desde el propio paquete (sin analizar el spec), más las
# verificaciones estáticas de las unidades y scripts distribuidos.
# Paquetes: $TLANIA_DEB_DIR (exportado por .github/ci/deb13.sh). Falla, nunca omite, cuando no está definido.
# Requiere: dpkg-dev, shellcheck, binutils (objdump/readelf), python3.
set -u
top=$(cd "$(dirname "$0")/.." && pwd)
pass=0; fail=0
ok()  { pass=$((pass + 1)); echo "PASS: $*"; }
bad() { fail=$((fail + 1)); echo "FAIL: $*"; }
check() { if eval "$2" >/dev/null 2>&1; then ok "$1"; else bad "$1"; fi; }
finish() { echo "tests: pass=$pass fail=$fail"; [ "$fail" -eq 0 ]; exit $?; }

UNITS=$top/setup/usr/lib/systemd/system
SERVICE=$UNITS/tlania-geoip-update.service
TIMER=$UNITS/tlania-geoip-update.timer
LIBEXEC=$top/setup/usr/libexec/tlania-geoip

# --- unidades y scripts distribuidos (árbol de fuentes) ---
check "service: Type=oneshot" 'grep -qx "Type=oneshot" "$SERVICE"'
check "service: runs the libexec updater" 'grep -qx "ExecStart=/usr/libexec/tlania-geoip/geoip-update" "$SERVICE"'
check "service: PrivateTmp" 'grep -qx "PrivateTmp=yes" "$SERVICE"'
check "service: ProtectSystem=strict" 'grep -qx "ProtectSystem=strict" "$SERVICE"'
check "service: writes only /usr/share/GeoIP (and acl.db)" 'grep -qx "ReadWritePaths=/usr/share/GeoIP -/var/www/db" "$SERVICE"'
check "service: NoNewPrivileges" 'grep -qx "NoNewPrivileges=yes" "$SERVICE"'
check "service: after network-online" 'grep -qx "After=network-online.target" "$SERVICE"'
check "service: not enabled by itself (timer driven)" '! grep -q "^\[Install\]" "$SERVICE"'
check "timer: daily" 'grep -qx "OnCalendar=daily" "$TIMER"'
check "timer: RandomizedDelaySec" 'grep -Eq "^RandomizedDelaySec=[0-9]+" "$TIMER"'
check "timer: Persistent" 'grep -qx "Persistent=true" "$TIMER"'
check "timer: first run after activation" 'grep -Eq "^OnActiveSec=" "$TIMER"'
check "timer: WantedBy timers.target" 'grep -qx "WantedBy=timers.target" "$TIMER"'
check "no systemd preset shipped (R8)" '[ ! -e "$top/setup/usr/lib/systemd/system-preset" ]'
check "geoip-update: bash -n" 'bash -n "$LIBEXEC/geoip-update"'
check "geoip-update: #!/bin/bash" '[ "$(head -n1 "$LIBEXEC/geoip-update")" = "#!/bin/bash" ]'
check "geoip-convert: isolated python3" '[ "$(head -n1 "$LIBEXEC/geoip-convert")" = "#!/usr/bin/python3 -I" ]'
check "converter source uses the system GeoIP.h" 'grep -qx "#include <GeoIP.h>" "$top/setup/src/geoip-csv-to-dat.cpp"'

# --- el paquete construido ---
P=tlania-geoip
[ -n "${TLANIA_DEB_DIR:-}" ] || { bad "TLANIA_DEB_DIR names the directory of the built packages"; finish; }
ver=$(dpkg-parsechangelog -l "$top/debian/changelog" -S Version 2>/dev/null)
deb=$TLANIA_DEB_DIR/${P}_${ver}_amd64.deb
[ -n "$ver" ] && [ -f "$deb" ] || { bad "built package ${P}_${ver}_amd64.deb in $TLANIA_DEB_DIR"; finish; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
dpkg-deb -c "$deb" | awk '{ print $1, $2, $6 }' | sed 's| \./| /|; s|/$||' > "$T/list"
dpkg-deb -e "$deb" "$T/ctl"
dpkg-deb -x "$deb" "$T/root"
has()   { awk '{ print $3 }' "$T/list" | grep -qx "$1"; }
mode()  { awk -v p="$1" '$3 == p { print $1 }' "$T/list"; }
field() { dpkg-deb -f "$deb" "$1"; }
dep=$(field Depends)
deps() { tr ',' '\n' <<<"$dep" | sed 's/^ *//; s/ .*//'; }
conv=/usr/libexec/tlania-geoip/geoip-csv-to-dat

# campos de control
check "version continues the RPM line (1.6.12-8 -> 1.6.12.9 or later)" 'dpkg --compare-versions "$ver" ge 1.6.12.9'
check "changelog distribution trixie" '[ "$(dpkg-parsechangelog -l "$top/debian/changelog" -S Distribution)" = trixie ]'
check "source format 3.0 (native)" '[ "$(cat "$top/debian/source/format")" = "3.0 (native)" ]'
check "Architecture: amd64" '[ "$(field Architecture)" = amd64 ]'
check "Section: admin" '[ "$(field Section)" = admin ]'
for p in curl unzip python3 libgeoip1t64; do
    check "Depends names $p" 'deps | grep -qx "$p"'
done
check "Recommends tlania-framework and geoip-bin" 'field Recommends | grep -q tlania-framework && field Recommends | grep -q geoip-bin'
check "R3: no Provides/Replaces/Breaks/Conflicts" '[ -z "$(for f in Provides Replaces Breaks Conflicts; do field $f; done)" ]'
check "R3: no relation names issabel or elastix" '! { field Depends; field Recommends; field Suggests; } | grep -qiE "issabel|elastix"'

# contenido
for f in /usr/libexec/tlania-geoip/geoip-update /usr/libexec/tlania-geoip/geoip-convert $conv; do
    check "$f shipped 0755" '[ "$(mode "$f")" = "-rwxr-xr-x" ]'
done
check "units in /usr/lib/systemd/system" 'has /usr/lib/systemd/system/tlania-geoip-update.service && has /usr/lib/systemd/system/tlania-geoip-update.timer'
check "/usr/share/GeoIP directory shipped (ReadWritePaths needs it)" 'has /usr/share/GeoIP'
check "no downloaded data in the package (GeoIP.dat, GeoLite2 CSV)" '! grep -Eq "GeoIP(v6)?\.dat|GeoLite2" "$T/list"'
check "no GeoIP library, header or geoiplookup shipped" '! grep -Eq "libGeoIP|GeoIP\.h|geoiplookup|/usr/include" "$T/list"'
check "no preset, cron or /etc file (R8)" '! grep -Eq "preset|cron|^[^ ]+ [^ ]+ /etc/" "$T/list"'
check "R9: nothing under /usr/local, /tftpboot or /etc/init.d" '! awk "{print \$3}" "$T/list" | grep -qE "^/(usr/local|tftpboot|etc/init\.d)(/|$)"'
check "every file root:root in the archive (R7)" '! awk "\$2 != \"root/root\"" "$T/list" | grep -q .'
check "no world-writable file" '! awk "\$1 ~ /^-.......w/" "$T/list" | grep -q .'

# el conversor: enlazado con la libGeoIP del sistema, reforzado, línea base x86-64
check "converter dynamically linked with libGeoIP.so.1 (no bundled copy)" 'readelf -d "$T/root$conv" | grep -q "NEEDED.*libGeoIP\.so\.1"'
check "converter: no bundled libGeoIP symbols" '! nm -D --defined-only "$T/root$conv" | grep -q " GeoIP_"'
check "converter: PIE" 'readelf -h "$T/root$conv" | grep -q "Type:.*DYN"'
check "converter: full RELRO (BIND_NOW)" 'readelf -d "$T/root$conv" | grep -Eq "BIND_NOW|FLAGS_1.*NOW"'
check "converter: stack protector or fortify (hardening=+all)" 'nm -D "$T/root$conv" | grep -Eq "__stack_chk_fail|_chk@"'
check "build log: no -march=native" '[ ! -f "$TLANIA_DEB_DIR/build.log" ] || ! grep -q -- "-march=native" "$TLANIA_DEB_DIR/build.log"'

# scripts de mantenedor
for s in postinst prerm postrm preinst; do
    [ -f "$T/ctl/$s" ] || continue
    check "$s: shellcheck -s sh clean" 'shellcheck -s sh "$T/ctl/$s"'
    check "$s: set -e" 'grep -qx "set -e" "$T/ctl/$s"'
    check "$s: no download or update run" '! grep -Eq "curl|wget|geoip-update( |$)" "$T/ctl/$s"'
done
check "postinst: timer enabled and started by dh_installsystemd" 'grep -q "tlania-geoip-update.timer" "$T/ctl/postinst" && grep -q "deb-systemd-invoke" "$T/ctl/postinst"'
check "postinst: service itself never started" '! grep -Eq "deb-systemd-invoke [a-z-]+ .*tlania-geoip-update\.service" "$T/ctl/postinst"'
check "postinst: diverts GeoIP.dat of geoip-database (R6)" 'grep -q "dpkg-divert --package tlania-geoip" "$T/ctl/postinst"'
check "postrm: purge removes the downloaded data and the diversion" \
    'sed -n "/^ *purge)/,/;;/p" "$T/ctl/postrm" | grep -q GeoLite2-Country-CSV && sed -n "/^ *purge)/,/;;/p" "$T/ctl/postrm" | grep -q -- "--remove"'
check "postrm: remove keeps the data (D40)" '! sed -n "/remove|upgrade/,/;;/p" "$T/ctl/postrm" | grep -q "rm "'
finish
