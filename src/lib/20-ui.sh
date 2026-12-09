# shellcheck shell=bash
# Felület: dialog-burkolók. Minden kérdés egy CFG-kulcshoz kötött:
#  - ha a kulcs már ki van töltve (konfigfájlból) és felügyelet nélküli a mód, nem kérdez;
#  - felügyelet nélkül, kitöltetlen kulcsnál az alapértéket használja, vagy hibával leáll.
# Így ugyanaz a kód fut interaktívan és automatikusan (tesztelhető).

BL_BACKTITLE="Arch Linux telepítő  |  Bluelight"
d() { dialog --backtitle "$BL_BACKTITLE" --cr-wrap --no-collapse "$@" 3>&1 1>&2 2>&3; }

ui_cancel() { prog_end 2>/dev/null || true; clear 2>/dev/null || true; printf '%sA telepítés megszakítva.%s\n' "$YEL" "$RST"; exit 1; }

# ui_skip KULCS [alapérték]: igaz, ha nem kell kérdezni (a kulcs értéke már megvan / alapértékre állt)
ui_skip() {
  local key=$1 def=${2-__none__}
  cfg_has "$key" && (( BL_UNATTENDED )) && return 0
  if (( BL_UNATTENDED )); then
    [[ $def == __none__ ]] && die "Felügyelet nélküli módban kötelező beállítás hiányzik: $key"
    cfg_set "$key" "$def"; return 0
  fi
  return 1
}

ui_input() {   # ui_input KULCS "Cím" "Kérdés" [alapérték]
  local key=$1 title=$2 q=$3 def=${4:-} v
  ui_skip "$key" "${4-__none__}" && return 0
  v=$(d --title "$title" --inputbox "$q" 0 70 "${CFG[$key]:-$def}") || ui_cancel
  cfg_set "$key" "$v"
}

ui_menu() {    # ui_menu KULCS "Cím" "Kérdés" [alapérték] címke leírás ...
  local key=$1 title=$2 q=$3 def=$4 v; shift 4
  ui_skip "$key" "$def" && return 0
  v=$(d --title "$title" --default-item "${CFG[$key]:-$def}" --menu "$q" 0 0 0 "$@") || ui_cancel
  cfg_set "$key" "$v"
}

ui_yesno() {   # ui_yesno KULCS "Cím" "Kérdés" [alapérték: yes|no]
  local key=$1 title=$2 q=$3 def=${4:-yes} v flag=()
  ui_skip "$key" "$def" && return 0
  [[ $def == no ]] && flag=(--defaultno)
  if d --title "$title" "${flag[@]}" --yesno "$q" 0 0; then v=yes; else v=no; fi
  cfg_set "$key" "$v"
}

ui_password() {   # ui_password KULCS_HASH "Kérdés" – a jelszóból SHA-512 hash lesz, a nyers jelszó nem marad meg
  local key=$1 q=$2 p1 p2
  if (( BL_UNATTENDED )); then
    if [[ -n ${BL_PASSWORD:-} ]]; then cfg_set "$key" "$(printf '%s' "$BL_PASSWORD" | openssl passwd -6 -stdin)"; return 0; fi
    cfg_has "$key" || die "Felügyelet nélküli módban add meg a jelszót: BL_PASSWORD (vagy $key a konfigban)."
    return 0
  fi
  while :; do
    p1=$(d --title "Jelszó" --insecure --passwordbox "$q" 0 50) || ui_cancel
    p2=$(d --title "Jelszó" --insecure --passwordbox "Jelszó újra:" 0 50) || ui_cancel
    [[ -n $p1 && $p1 == "$p2" ]] && break
    d --title "Hiba" --msgbox "A két jelszó nem egyezik, vagy üres." 0 0
  done
  cfg_set "$key" "$(printf '%s' "$p1" | openssl passwd -6 -stdin)"
  unset p1 p2
}

# ui_checklist KULCS "Cím" "Kérdés" azonosító|felirat|súgó|on/off ...  → a kijelölt azonosítók szóközzel a CFG[KULCS]-ban
ui_checklist() {
  local key=$1 title=$2 q=$3 item id lab help st args=() out; shift 3
  if (( BL_UNATTENDED )); then
    if ! cfg_has "$key"; then   # nincs megadva: az alapértelmezetten bekapcsoltak
      out=()
      for item in "$@"; do IFS='|' read -r id lab help st <<<"$item"; [[ $st == on ]] && out+=("$id"); done
      cfg_set "$key" "${out[*]:-}"
    fi
    return 0
  fi
  for item in "$@"; do
    IFS='|' read -r id lab help st <<<"$item"
    args+=("$id" "$lab" "$st" "$help")
  done
  out=$(d --title "$title" --no-tags --item-help --separate-output --checklist "$q" 0 0 0 "${args[@]}") || ui_cancel
  cfg_set "$key" "$(tr '\n' ' ' <<<"$out" | sed 's/ *$//')"
}

# has_extra <azonosító>: be van-e jelölve az extra
has() { [[ " ${CFG[EXTRAS]:-} " == *" $1 "* ]]; }
