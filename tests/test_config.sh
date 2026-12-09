# A konfig betöltése/mentése: körbefordulás, idézés, biztonság
source "$(dirname "$0")/lib.sh"; cd "$(dirname "$0")/.."
load_src
tmp=$(mktemp)
printf '# megjegyzés\n\nHOSTNAME=gep1\nEXTRAS="office gaming"\nUSERNAME=pbalee\nDISK=/dev/sda\n' >"$tmp"
cfg_load "$tmp"
assert_eq "$(cfg_get HOSTNAME)" "gep1" "egyszerű érték"
assert_eq "$(cfg_get EXTRAS)" "office gaming" "idézett érték"
cfg_set PASSWORD_HASH '$6$titok'
cfg_save "$tmp.out"
assert_not_contains "$(cat "$tmp.out")" "PASSWORD_HASH" "a jelszó-hash nem kerül mentésre"
assert_contains "$(cat "$tmp.out")" "HOSTNAME=gep1" "a mentett fájl tartalmazza a beállításokat"
# kódvégrehajtás elleni védelem: ez NEM futhat le
printf 'HOSTNAME=$(touch /tmp/PWNED_BL)\n' >"$tmp"
cfg_load "$tmp"
[[ -e /tmp/PWNED_BL ]] && { t_fail "a konfigérték parancsot hajtott végre!"; rm -f /tmp/PWNED_BL; } || t_ok "a konfig nem hajt végre kódot"
# hibás sor
printf 'ez nem kulcs=érték\n' >"$tmp"
if ( cfg_load "$tmp" ) >/dev/null 2>&1; then t_fail "hibás sor átment"; else t_ok "hibás sor elutasítva"; fi
t_done
