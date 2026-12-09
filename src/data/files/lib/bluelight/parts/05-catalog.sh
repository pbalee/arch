# shellcheck shell=bash
# Az extrák katalógusa (extras.conf) beolvasása – ugyanezt használja a telepítő és a bluelight-apps.
# Betöltés után: CAT_IDS (fájl szerinti sorrend) és a C_<mező>[id] asszociatív tömbök.
declare -ag CAT_IDS=()
declare -Ag C_TITLE=() C_HELP=() C_DEF=() C_PAC=() C_AUR=() C_CHECK=() C_LABEL=() C_POST=() C_UNPOST=() C_FLAGS=()

catalog_load() {   # catalog_load <extras.conf>
  local id title help def pac aur check label post unpost flags
  CAT_IDS=()
  while IFS='|' read -r id title help def pac aur check label post unpost flags; do
    [[ -z $id || $id == \#* ]] && continue
    CAT_IDS+=("$id")
    C_TITLE[$id]=$title; C_HELP[$id]=$help; C_DEF[$id]=$def; C_PAC[$id]=$pac; C_AUR[$id]=$aur
    C_CHECK[$id]=$check; C_LABEL[$id]=${label:-$title}; C_POST[$id]=$post; C_UNPOST[$id]=$unpost; C_FLAGS[$id]=$flags
  done < "$1"
}

cat_flag() { [[ ,${C_FLAGS[$1]:-}, == *",$2,"* ]]; }                 # cat_flag <id> <jelző>
cat_members() {                                                       # cat_members <id>: az összevont tétel tagjai (vagy maga az id)
  local m; m=$(grep -o 'm=[^,]*' <<<"${C_FLAGS[$1]:-}" | head -1); m=${m#m=}
  if [[ -n $m ]]; then tr '+' ' ' <<<"$m"; else echo "$1"; fi
}
cat_pac() { local x; for x in $(cat_members "$1"); do printf '%s ' "${C_PAC[$x]:-}"; done; }   # pacman-csomagok (tagokkal együtt)
cat_aur() { local x; for x in $(cat_members "$1"); do printf '%s ' "${C_AUR[$x]:-}"; done; }   # AUR-csomagok (tagokkal együtt)
