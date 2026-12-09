# A csomaglisták és az extrák szerkezete
source "$(dirname "$0")/lib.sh"; cd "$(dirname "$0")/.."
load_src
for f in src/data/packages/*.list src/data/packages/*/*.list; do
  if grep -nE '^[[:space:]]*[^#[:space:]][^#]*[[:space:]][^#[:space:]]' "$f" | grep -v '^\s*$' | grep -qE '[a-z0-9] +[a-z0-9]'; then
    t_fail "$f: egy sorban több csomagnév"
  fi
done
t_ok "csomaglista-sorok ellenőrizve"
for f in src/data/packages/extras/*.list; do
  id=$(basename "$f" .list)
  [[ -n $(extra_meta "$f" title) ]]   || t_fail "$id: hiányzó '# title:'"
  [[ -n $(extra_meta "$f" help) ]]    || t_fail "$id: hiányzó '# help:'"
  [[ $(extra_meta "$f" default) =~ ^(on|off)$ ]] || t_fail "$id: a '# default:' csak on/off lehet"
  [[ $id =~ ^[a-z0-9]+$ ]]            || t_fail "$id: az azonosító csak kisbetű/szám lehet"
done
t_ok "extrák fejlécei ellenőrizve"
out=$(pkg_read src/data/packages/base.list)
assert_contains "$out" "grub" "a base.list tartalmazza a grub-ot"
assert_not_contains "$out" "#" "a megjegyzések kimaradnak"
# duplikáció a base-ben
dups=$(pkg_read src/data/packages/base.list | sort | uniq -d | tr '\n' ' ')
assert_eq "$dups" "" "nincs duplikált csomag a base.list-ben"
# az élő ISO-n csak ezek a kis csomagok települhetnek (a nagy könyvtárak frissítése tönkreteszi az élő rendszert)
live=$(grep -E 'pacman -S .*--needed' src/steps/10-preflight.sh | head -1)
for bad in openssl glibc curl pacman systemd; do
  [[ " ${live#*--needed} " == *" $bad "* ]] && t_fail "a preflight nem telepíthet az élő rendszerre: $bad"
done
t_ok "az élő rendszerre telepített csomagok biztonságosak"
t_done
