#!/usr/bin/env bash
# Az extras.conf épsége: mezőszám, egyedi azonosítók, érvényes függvénynevek, tagok, alapértékek; a csomaglista a katalógusból áll össze.
cd "$(dirname "${BASH_SOURCE[0]}")/.."; source tests/lib.sh
conf=src/data/files/extras.conf
bad=$(awk -F'|' '!/^#/ && NF && NF!=11 {print $1}' $conf); assert_eq "$bad" "" "minden sor 11 mezős"
dup=$(awk -F'|' '!/^#/ && NF {print $1}' $conf | sort | uniq -d); assert_eq "$dup" "" "az azonosítók egyediek"
source src/data/files/lib/bluelight/parts/05-catalog.sh; catalog_load $conf
for id in "${CAT_IDS[@]}"; do
  [[ ${C_DEF[$id]} == on || ${C_DEF[$id]} == off ]] || t_fail "$id: az 'alap' on/off kell legyen"
  cat_flag "$id" host || cat_flag "$id" apps || t_fail "$id: se host, se apps jelző"
  for fn in ${C_POST[$id]} ${C_UNPOST[$id]}; do
    grep -qhE "^$fn\(\)" src/data/files/lib/bluelight/lib.sh src/data/files/lib/bluelight/parts/*.sh src/data/files/bin/bluelight-apps || t_fail "$id: hiányzó függvény: $fn"
  done
  for m in $(cat_members "$id"); do [[ -n ${C_TITLE[$m]:-} ]] || t_fail "$id: ismeretlen tag: $m"; done
done
t_ok "tételek ellenőrizve: ${#CAT_IDS[@]}"
# a bluelight-apps minden tétele értelmezhető (def)
eval "$(sed -n '/^def() {/,/^}/p' src/data/files/bin/bluelight-apps)"
pacman() { return 1; }
for id in "${CAT_IDS[@]}"; do cat_flag "$id" apps || continue; def "$id" && [[ -n $CHECK && -n $LABEL ]] && t_ok "apps: $id" || t_fail "apps def: $id"; done
# csomagok: a katalógusból jönnek (minta)
warn() { :; }; source src/steps/45-packages.sh
DE=xfce GPU=nvidia DARKTHEME=none KDELOOK=none EXTRAS=$'libreoffice\nollama\ndevtools'; has() { grep -qx "$1" <<<"$EXTRAS"; }
build_package_list; p=" ${PKGS[*]} "
for x in libreoffice-fresh ollama ollama-cuda godot jdk17-openjdk android-tools; do [[ $p == *" $x "* ]] && t_ok "csomag: $x" || t_fail "hiányzik: $x"; done
[[ $p != *" steam "* ]] && t_ok "nem kijelölt tétel nem települ" || t_fail "steam is bekerült"
t_done
