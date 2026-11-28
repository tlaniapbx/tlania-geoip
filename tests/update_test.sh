#!/bin/bash
# Copyright (C) 2026 Evert Daniel Romero Garrido <tlaniapbx@gmail.com>
#
# SPDX-FileCopyrightText: 2026 Evert Daniel Romero Garrido <tlaniapbx@gmail.com>
# SPDX-License-Identifier: GPL-3.0-or-later
# Pruebas funcionales de /usr/libexec/tlania-geoip/geoip-update con un curl simulado
# que sirve fixtures, un geoip-csv-to-dat simulado y un runuser/notification simulados.
# Verifica el diseño de la salida frente a lo que lee fwconfig de security.
# Uso: bash tests/update_test.sh   (termina con 1 ante cualquier FAIL; necesita python3, gzip)
set -u

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
UPDATE=$REPO/setup/usr/libexec/tlania-geoip/geoip-update
CONVERT=$REPO/setup/usr/libexec/tlania-geoip/geoip-convert
FWCONFIG=${FWCONFIG:-$REPO/../tlania-security/setup/usr/share/tlania/privileged/fwconfig}
KEY=abcdEFGH1234567890_key

fails=0
pass() { echo "PASS: $*"; }
fail() { echo "FAIL: $*"; fails=$((fails + 1)); }
check() { local d=$1; shift; if "$@" >/dev/null 2>&1; then pass "$d"; else fail "$d"; fi; }
refute() { local d=$1; shift; if "$@" >/dev/null 2>&1; then fail "$d"; else pass "$d"; fi; }

T=$(mktemp -d)
trap 'rm -rf -- "$T"' EXIT
FIX=$T/fixtures
mkdir -p "$FIX" "$T/bin" "$T/libexec"

# --- fixtures ---------------------------------------------------------------
cat >"$FIX/dbip.csv" <<'EOF'
1.0.0.0,1.0.0.255,AU
1.0.1.0,1.0.3.255,CN
2.0.0.0,2.0.0.10,FR
5.0.0.0,5.0.0.255,XK
10.0.0.0,10.255.255.255,ZZ
::,::ffff,ZZ
2001:200::,2001:200:ffff:ffff:ffff:ffff:ffff:ffff,JP
EOF
gzip -c "$FIX/dbip.csv" >"$FIX/dbip.csv.gz"

ci_line() { # code name continent geonameid
    printf '%s\tXXX\t000\tXX\t%s\tCapital\t1\t1\t%s\t.xx\tXXX\tCur\t1\t\tfmt\tre\t%s\tlang\t\t\n' "$1" "$2" "$3" "$4"
}
{
    echo '# GeoNames countryInfo.txt fixture'
    echo '#ISO	ISO3	ISO-Numeric	fips	Country	Capital	Area	Population	Continent	tld	CurrencyCode	CurrencyName	Phone	Postal	Regex	Languages	geonameid	neighbours	EquivalentFipsCode'
    ci_line AU Australia OC 2077456
    ci_line CN China AS 1814991
    ci_line FR France EU 3017382
    ci_line JP Japan AS 1861060
    ci_line XK Kosovo EU 831053
    ci_line BQ 'Bonaire, Saint Eustatius and Saba' NA 7626844
} >"$FIX/countryInfo.txt"

python3 -I - "$FIX/geolite2.zip" <<'EOF'
import sys, zipfile
d = 'GeoLite2-Country-CSV_20261110/'
with zipfile.ZipFile(sys.argv[1], 'w') as z:
    z.writestr(d + 'GeoLite2-Country-Locations-en.csv',
        'geoname_id,locale_code,continent_code,continent_name,country_iso_code,country_name,is_in_european_union\n'
        '6252001,en,NA,"North America",US,"United States",0\n')
    z.writestr(d + 'GeoLite2-Country-Blocks-IPv4.csv',
        'network,geoname_id,registered_country_geoname_id,represented_country_geoname_id,is_anonymous_proxy,is_satellite_provider,is_anycast\n'
        '3.0.0.0/15,6252001,6252001,,0,0,\n')
    z.writestr(d + 'GeoLite2-Country-Blocks-IPv6.csv',
        'network,geoname_id,registered_country_geoname_id,represented_country_geoname_id,is_anonymous_proxy,is_satellite_provider,is_anycast\n'
        '2600::/12,6252001,6252001,,0,0,\n')
    z.writestr(d + 'COPYRIGHT.txt', 'x\n')
    z.writestr('../evil.csv', 'x\n')
EOF

# --- fakes ------------------------------------------------------------------
# curl: registra argv (una línea por llamada) y un stdin --config -, sirve fixtures.
cat >"$T/bin/curl" <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >>"$FAKE/curl.argv"
out='' url='' cfg=0
while [[ $# -gt 0 ]]; do
    case $1 in
        --output) out=$2; shift ;;
        --config) [[ $2 == - ]] && cfg=1; shift ;;
        --) url=$2; shift ;;
    esac
    shift
done
if [[ $cfg == 1 ]]; then
    conf=$(cat); printf '%s\n' "$conf" >>"$FAKE/curl.stdin"
    [[ $conf =~ url\ =\ \"([^\"]*)\" ]] && url=${BASH_REMATCH[1]}
fi
printf '%s\n' "$url" >>"$FAKE/curl.urls"
[[ -n ${FAKE_CURL_FAIL:-} && $url == *$FAKE_CURL_FAIL* ]] && { echo "curl: (22) 404" >&2; exit 22; }
case $url in
    https://download.db-ip.com/free/dbip-country-lite-*.csv.gz) cp "$FIX/dbip.csv.gz" "$out" ;;
    https://download.geonames.org/export/dump/countryInfo.txt) cp "$FIX/countryInfo.txt" "$out" ;;
    https://download.maxmind.com/*license_key=$GOOD_KEY) cp "$FIX/geolite2.zip" "$out" ;;
    *) echo "curl: (22) 401 for $url" >&2; exit 22 ;;
esac
EOF
cat >"$T/bin/runuser" <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >>"$FAKE/notify.log"
EOF
printf '#!/bin/bash\nexit 0\n' >"$T/bin/tlania-notification"
cat >"$T/libexec/geoip-csv-to-dat" <<'EOF'
#!/bin/bash
[[ $1 == -o ]] || exit 64
cp "$3" "$FAKE/legacy-v4.csv"
head -c 4096 /dev/zero >"$2"
EOF
ln -s "$CONVERT" "$T/libexec/geoip-convert"
chmod 755 "$T/bin/"* "$T/libexec/geoip-csv-to-dat"

# run NAME [VAR=value...]: directorio de estado nuevo $T/NAME, directorio de datos $T/NAME/GeoIP; stdout+stderr en out.
run() {
    local name=$1; shift
    R=$T/$name
    mkdir -p "$R/GeoIP" "$R/state" "$R/tmp"
    : >"$R/curl.argv"; : >"$R/curl.urls"
    env FAKE="$R" FIX="$FIX" GOOD_KEY="$KEY" TMPDIR="$R/tmp" \
        TLANIA_GEOIP_DATADIR="$R/GeoIP" TLANIA_GEOIP_KEY_CONF="${KEYCONF:-$R/nokey.conf}" \
        TLANIA_GEOIP_LIBEXEC="$T/libexec" TLANIA_GEOIP_STATE_DIR="$R/state" \
        TLANIA_GEOIP_CURL="$T/bin/curl" TLANIA_GEOIP_RUNUSER="$T/bin/runuser" \
        TLANIA_GEOIP_NOTIFY="$T/bin/tlania-notification" TLANIA_GEOIP_MIN_V4=1 \
        "$@" bash "$UPDATE" >"$R/out" 2>&1
    RC=$?
}

CSV=GeoLite2-Country-CSV
LOC_HDR='geoname_id,locale_code,continent_code,continent_name,country_iso_code,country_name,is_in_european_union'
BLK_HDR='network,geoname_id,registered_country_geoname_id,represented_country_geoname_id,is_anonymous_proxy,is_satellite_provider,is_anycast'

# --- 1. DB-IP (sin clave): diseño leído por fwconfig --------------------------------
run dbip
D=$R/GeoIP/$CSV
# El symlink GeoIP-GeoLite-data del paquete: reemplazado, su destino intacto.
check "dbip: exit 0" test "$RC" -eq 0
check "dbip: three CSV files exactly" test "$(ls "$D" | sort | tr '\n' ' ')" = \
    "GeoLite2-Country-Blocks-IPv4.csv GeoLite2-Country-Blocks-IPv6.csv GeoLite2-Country-Locations-en.csv "
check "dbip: Locations-en header" test "$(head -n1 "$D/GeoLite2-Country-Locations-en.csv")" = "$LOC_HDR"
check "dbip: Blocks-IPv4 header" test "$(head -n1 "$D/GeoLite2-Country-Blocks-IPv4.csv")" = "$BLK_HDR"
check "dbip: Blocks-IPv6 header" test "$(head -n1 "$D/GeoLite2-Country-Blocks-IPv6.csv")" = "$BLK_HDR"
check "dbip: Australia location row" grep -qx '2077456,en,OC,Oceania,AU,Australia,0' "$D/GeoLite2-Country-Locations-en.csv"
check "dbip: France is in the EU" grep -qx '3017382,en,EU,Europe,FR,France,1' "$D/GeoLite2-Country-Locations-en.csv"
check "dbip: names with commas are quoted" grep -qx '7626844,en,NA,North America,BQ,"Bonaire, Saint Eustatius and Saba",0' "$D/GeoLite2-Country-Locations-en.csv"
check "dbip: range to CIDR (AU /24)" grep -qx '1.0.0.0/24,2077456,2077456,,0,0,0' "$D/GeoLite2-Country-Blocks-IPv4.csv"
check "dbip: range to CIDR (CN /24 + /23)" bash -c "grep -qx '1.0.1.0/24,1814991,1814991,,0,0,0' '$D/GeoLite2-Country-Blocks-IPv4.csv' && grep -qx '1.0.2.0/23,1814991,1814991,,0,0,0' '$D/GeoLite2-Country-Blocks-IPv4.csv'"
check "dbip: unaligned range (FR 2.0.0.0-2.0.0.10 -> /29 /31 /32)" bash -c "grep -c ',3017382,' '$D/GeoLite2-Country-Blocks-IPv4.csv' | grep -qx 3"
refute "dbip: ZZ (reserved) ranges dropped" grep -q '^10\.0\.0\.0/' "$D/GeoLite2-Country-Blocks-IPv4.csv"
check "dbip: IPv6 network" grep -qx '2001:200::/32,1861060,1861060,,0,0,0' "$D/GeoLite2-Country-Blocks-IPv6.csv"
refute "dbip: no IPv6 row in the IPv4 file" grep -q ':' "$D/GeoLite2-Country-Blocks-IPv4.csv"
check "dbip: directory 0755" test "$(stat -c %a "$D")" = 755
check "dbip: files 0644" test "$(stat -c %a "$D"/*.csv | sort -u)" = 644
check "dbip: GeoIP.dat installed (regular file, 0644)" bash -c "[[ -f '$R/GeoIP/GeoIP.dat' && ! -L '$R/GeoIP/GeoIP.dat' && \$(stat -c %a '$R/GeoIP/GeoIP.dat') == 644 ]]"
check "dbip: legacy CSV row format" grep -qx '"1.0.0.0","1.0.0.255","16777216","16777471","AU","Australia"' "$R/legacy-v4.csv"
refute "dbip: legacy CSV has no code unknown to libGeoIP (XK)" grep -q '"XK"' "$R/legacy-v4.csv"
check "dbip: XK kept in the GeoLite2 layout (fwconfig)" grep -q ',831053,' "$D/GeoLite2-Country-Blocks-IPv4.csv"
check "dbip: no work directory left" test -z "$(find "$R/GeoIP" -mindepth 1 -maxdepth 1 ! -name "$CSV" ! -name GeoIP.dat)"
check "dbip: nothing written to TMPDIR" test -z "$(ls -A "$R/tmp")"
refute "dbip: every download is https" grep -qv '^https://' "$R/curl.urls"
check "dbip: curl gets timeouts and https-only redirects" grep -q -- '--max-time .*--proto =https --proto-redir =https\|--proto =https --proto-redir =https.*--max-time' "$R/curl.argv"
refute "dbip: no notification on success" test -s "$R/notify.log"

if command -v php >/dev/null 2>&1 && [[ -f $FWCONFIG ]]; then
    out=$(php -r '
        $GLOBALS["TLANIA_PRIV_PATHS"] = array("geoip_dir" => $argv[2]);
        $_SERVER["SCRIPT_FILENAME"] = "/nonexistent";
        require $argv[1];
        $f = fw_geoip_files();
        if (!$f || !$f["v6"]) { echo "nofiles"; exit(1); }
        $loc = fw_geoip_locations($f["loc"]);
        $n = fw_geoip_networks($f, $loc, array("AU", "CN", "JP"));
        echo count($n["AU"][4]), " ", count($n["CN"][4]), " ", count($n["JP"][6]), " ", $loc["2077456"][1];
    ' "$FWCONFIG" "$D" 2>&1)
    check "fwconfig: reads the DB-IP output (AU 1 v4, CN 2 v4, JP 1 v6, AU continent OC) [$out]" test "$out" = "1 2 1 OC"
else
    echo "SKIP: fwconfig contract (php or ../tlania-security missing)"
fi

# --- 2. reemplazo atómico de datos existentes --------------------------------------
R=$T/replace
mkdir -p "$R/GeoIP/$CSV"
echo old >"$R/GeoIP/$CSV/stale.csv"
echo frozen >"$R/GeoIP/GeoLiteCountry.dat"
ln -s GeoLiteCountry.dat "$R/GeoIP/GeoIP.dat"
ino=$(stat -c %i "$R/GeoIP/$CSV")
run replace
check "replace: exit 0" test "$RC" -eq 0
refute "replace: stale file gone (directory swapped, not merged)" test -e "$R/GeoIP/$CSV/stale.csv"
check "replace: new directory inode" test "$(stat -c %i "$R/GeoIP/$CSV")" != "$ino"
check "replace: GeoIP.dat symlink replaced by a file" bash -c "[[ -f '$R/GeoIP/GeoIP.dat' && ! -L '$R/GeoIP/GeoIP.dat' ]]"
check "replace: symlink target (GeoIP-GeoLite-data) untouched" test "$(cat "$R/GeoIP/GeoLiteCountry.dat")" = frozen

# Lo mismo con un mv de coreutils sin --exchange (alternativa de dos renombrados).
mkdir -p "$T/oldmv"
printf '#!/bin/bash\nfor a; do [[ $a == --exchange ]] && { echo "mv: unrecognized option" >&2; exit 1; }; done\nexec %s "$@"\n' \
    "$(command -v mv)" >"$T/oldmv/mv"
chmod 755 "$T/oldmv/mv"
R=$T/replace2
mkdir -p "$R/GeoIP/$CSV"
echo old >"$R/GeoIP/$CSV/stale.csv"
run replace2 PATH="$T/oldmv:$PATH"
check "replace (no mv --exchange): exit 0" test "$RC" -eq 0
refute "replace (no mv --exchange): stale file gone" test -e "$R/GeoIP/$CSV/stale.csv"
check "replace (no mv --exchange): new data in place" grep -q '^1.0.0.0/24,' "$R/GeoIP/$CSV/GeoLite2-Country-Blocks-IPv4.csv"
check "replace (no mv --exchange): no work directory left" test -z "$(find "$R/GeoIP" -mindepth 1 -maxdepth 1 ! -name "$CSV" ! -name GeoIP.dat)"

# --- 3. un fallo de descarga conserva los datos y notifica una vez --------------------
R=$T/fail
mkdir -p "$R/GeoIP/$CSV"
echo keep >"$R/GeoIP/$CSV/GeoLite2-Country-Locations-en.csv"
run fail FAKE_CURL_FAIL=db-ip.com
check "fail: exit 1" test "$RC" -eq 1
check "fail: existing data untouched" test "$(cat "$R/GeoIP/$CSV/GeoLite2-Country-Locations-en.csv")" = keep
check "fail: notification as asterisk" grep -q '^-u asterisk -- .*tlania-notification --level=error --message=GeoIP problem. Unable to download DB-IP database.$' "$R/notify.log"
check "fail: no work directory left" test "$(ls -A "$R/GeoIP")" = "$CSV"
env FAKE="$R" FIX="$FIX" GOOD_KEY="$KEY" FAKE_CURL_FAIL=db-ip.com \
    TLANIA_GEOIP_DATADIR="$R/GeoIP" TLANIA_GEOIP_KEY_CONF="$R/nokey.conf" \
    TLANIA_GEOIP_LIBEXEC="$T/libexec" TLANIA_GEOIP_STATE_DIR="$R/state" \
    TLANIA_GEOIP_CURL="$T/bin/curl" TLANIA_GEOIP_RUNUSER="$T/bin/runuser" \
    TLANIA_GEOIP_NOTIFY="$T/bin/tlania-notification" bash "$UPDATE" >/dev/null 2>&1
check "fail: same error notified only once" test "$(wc -l <"$R/notify.log")" -eq 1

# Muy pocas redes (descarga truncada): no se instala nada.
R=$T/short
mkdir -p "$R/GeoIP/$CSV"
echo keep >"$R/GeoIP/$CSV/GeoLite2-Country-Locations-en.csv"
run short TLANIA_GEOIP_MIN_V4=100000
check "short: exit 1" test "$RC" -eq 1
check "short: existing data untouched" test "$(cat "$R/GeoIP/$CSV/GeoLite2-Country-Locations-en.csv")" = keep
check "short: reported" grep -q 'Downloaded country data is incomplete' "$R/out"

# --- 4. el archivo DB-IP de este mes aún no publicado: el mes pasado ---------------
this=$(date -u +%Y-%m)
run month FAKE_CURL_FAIL="lite-$this"
check "month: exit 0" test "$RC" -eq 0
check "month: previous month requested" grep -q "dbip-country-lite-$(date -u -d "$(date -u +%Y-%m-15) -1 month" +%Y-%m).csv.gz" "$R/curl.urls"

# --- 5. clave de MaxMind: zip de GeoLite2, la clave nunca en argv ni en la salida ----------------
R=$T/maxmind; mkdir -p "$R"
printf 'LICENSE_KEY=%s\n' "$KEY" >"$R/key.conf"
KEYCONF=$R/key.conf run maxmind
D=$R/GeoIP/$CSV
check "maxmind: exit 0" test "$RC" -eq 0
check "maxmind: GeoLite2 Locations installed" grep -q '^6252001,en,NA,"North America",US,"United States",0$' "$D/GeoLite2-Country-Locations-en.csv"
check "maxmind: three CSV files exactly" test "$(ls "$D" | wc -l)" -eq 3
refute "maxmind: zip member outside the folder not extracted" test -e "$R/evil.csv" -o -e "$R/GeoIP/evil.csv"
refute "maxmind: key not in curl argv" grep -q "$KEY" "$R/curl.argv"
check "maxmind: key passed in curl config on stdin" grep -q "license_key=$KEY\"" "$R/curl.stdin"
refute "maxmind: key not in the updater output" grep -q "$KEY" "$R/out"
refute "maxmind: DB-IP not downloaded" grep -q db-ip.com "$R/curl.urls"
check "maxmind: legacy CSV from GeoLite2" grep -qx '"3.0.0.0","3.1.255.255","50331648","50462719","US","United States"' "$R/legacy-v4.csv"

# --- 6. MaxMind rechaza la clave: alternativa DB-IP, fallo informado -------------
R=$T/badkey; mkdir -p "$R"
printf 'LICENSE_KEY=%s\n' "WRONGwrong1234567890" >"$R/key.conf"
KEYCONF=$R/key.conf run badkey
check "badkey: exit 1 (reported)" test "$RC" -eq 1
check "badkey: DB-IP data installed" grep -q '^1.0.0.0/24,' "$R/GeoIP/$CSV/GeoLite2-Country-Blocks-IPv4.csv"
check "badkey: notified" grep -q 'Unable to download the MaxMind database' "$R/notify.log"
refute "badkey: key not in the updater output" grep -q WRONGwrong1234567890 "$R/out"

# --- 7. static ---------------------------------------------------------------
check "static: bash -n" bash -n "$UPDATE"
check "static: set -euo pipefail" grep -qx 'set -euo pipefail' "$UPDATE"
refute "static: no /tmp paths" grep -q '/tmp' "$UPDATE"
check "static: private mktemp -d work directory" grep -q 'mktemp -d "$DATADIR/' "$UPDATE"
refute "static: key file never sourced" grep -Eq '^[^#]*(source|\.)[[:space:]]+"?\$?\{?KEY_CONF' "$UPDATE"
refute "static: no xt_geoip build" grep -q 'xt_geoip\|20_build_xtables' "$UPDATE"
refute "static: no sqlite3 SQL" grep -q 'sqlite3' "$UPDATE"
refute "static: no wget / plain http" grep -Eq 'wget|http://' "$UPDATE" "$CONVERT"
check "static: converter parses" python3 -I -c 'import ast,sys; ast.parse(open(sys.argv[1]).read())' "$CONVERT"

echo
if [[ $fails -gt 0 ]]; then echo "$fails check(s) FAILED"; exit 1; fi
echo "all checks passed"
