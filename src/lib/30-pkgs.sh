# shellcheck shell=bash
# Csomaglisták: data/packages/*.list – soronként egy csomag, '#' után megjegyzés.

# pkg_read <fájl...>: a csomagnevek kiírása soronként
pkg_read() {
  local f
  for f in "$@"; do
    [[ -r $f ]] || die "Hiányzó csomaglista: $f"
    sed -E 's/#.*$//; s/^[[:space:]]+//; s/[[:space:]]+$//' "$f" | grep -v '^$' || true
  done
}

# pkg_filter: a stdin-i csomagnevekből csak a ténylegesen létezőket adja (duplikáció nélkül);
# ami nem található (átnevezés, kivezetés), azt figyelmeztetéssel kihagyja – ne bukjon el miatta a telepítés.
pkg_filter() {
  local -A have=() seen=()
  local p skipped=()
  if (( BL_DRY )) && ! command -v pacman >/dev/null 2>&1; then
    awk '!s[$0]++'; return 0
  fi
  while read -r p; do have["$p"]=1; done < <(pacman -Slq; pacman -Sgq)
  while read -r p; do
    [[ -n ${seen[$p]:-} ]] && continue
    seen["$p"]=1
    if [[ -n ${have[$p]:-} ]]; then printf '%s\n' "$p"; else skipped+=("$p"); fi
  done
  (( ${#skipped[@]} == 0 )) || warn "Nem található csomagok (kihagyva): ${skipped[*]}"
}

# extra_meta <fájl> <kulcs>: az extra-lista fejlécéből ('# kulcs: érték') olvas
extra_meta() { sed -nE "s/^#[[:space:]]*$2:[[:space:]]*(.*)$/\1/p" "$1" | head -n1; }
