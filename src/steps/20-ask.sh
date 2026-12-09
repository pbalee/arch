# shellcheck shell=bash
# 2. lépés: alapkérdések (név, felhasználó, nyelv, asztal, videókártya, extrák). Minden válasz a CFG-be kerül.

detect_gpu() {
  local info
  info=$(lspci 2>/dev/null | grep -Ei 'vga|3d|display' || true)
  case ${info,,} in
    *nvidia*)            echo nvidia ;;
    *amd*|*ati\ *|*radeon*) echo amd ;;
    *intel*)             echo intel ;;
    *)                   echo other ;;
  esac
}

# A data/packages/extras/*.list fejlécéből épített lista: azonosító|felirat|súgó|alapérték
extras_items() {
  local f id
  for f in "$BL_SRC"/data/packages/extras/*.list; do
    id=$(basename "$f" .list)
    printf '%s|%s|%s|%s\n' "$id" "$(extra_meta "$f" title)" "$(extra_meta "$f" help)" "$(extra_meta "$f" default)"
  done
}

step_ask() {
  step "Alapbeállítások"
  ui_input HOSTNAME "Gép neve" "Mi legyen a gép neve (hostname)?" "bluelight"
  ui_input USERNAME "Felhasználó" "Felhasználónév (kisbetű, szám, _ és -):" "user"
  ui_password PASSWORD_HASH "Jelszó a(z) ${CFG[USERNAME]} felhasználónak (sudo is ezt használja):"
  ui_input TIMEZONE "Időzóna" "Időzóna (pl. Europe/Budapest):" "Europe/Budapest"
  ui_input LOCALE   "Nyelv" "Rendszernyelv (locale):" "hu_HU.UTF-8"
  ui_input KEYMAP   "Billentyűzet" "Konzol billentyűkiosztás:" "hu"

  ui_menu DE "Asztali környezet" "Melyik asztali környezetet telepítsük?" kde \
    kde   "KDE Plasma" \
    gnome "GNOME" \
    xfce  "XFCE" \
    none  "Nincs (csak parancssor)"

  ui_menu GPU "Videókártya" "Melyik videókártya-meghajtót telepítsük?" "$(detect_gpu)" \
    nvidia "NVIDIA (nvidia-open, RTX 20xx / GTX 16xx és újabb)" \
    amd    "AMD (mesa + vulkan-radeon)" \
    intel  "Intel (mesa + vulkan-intel + media driver)" \
    other  "Egyéb / alap (nincs extra driver)"

  ui_menu ROOT_FS "Fájlrendszer" "Melyik fájlrendszert használjuk a rendszerlemezen?" ext4 \
    ext4  "Ext4  - megbízható, alapértelmezett" \
    btrfs "Btrfs - pillanatképek, tömörítés" \
    xfs   "XFS   - nagy fájlokhoz, gyors"

  local -a items
  mapfile -t items < <(extras_items)
  ui_checklist EXTRAS "Extra csomagok és szolgáltatások" \
    "Szóköz = kijelölés/törlés, Enter = tovább.\nA lista alján látod, mit tartalmaz a kijelölt tétel." "${items[@]}"
}

# Az összes beállítás ellenőrzése – interaktív és konfigfájlos módban is (hibás érték ne jusson tovább a lemezkezelésig)
step_validate() {
  step "Beállítások ellenőrzése"
  [[ ${CFG[HOSTNAME]} =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]] || die "Érvénytelen gépnév: ${CFG[HOSTNAME]}"
  [[ ${CFG[USERNAME]} =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || die "Érvénytelen felhasználónév: ${CFG[USERNAME]}"
  [[ ${CFG[USERNAME]} != root ]] || die "A felhasználó neve nem lehet root."
  [[ ${CFG[PASSWORD_HASH]:-} == \$6\$* ]] || die "Hiányzó vagy hibás jelszó-hash."
  [[ ${CFG[LOCALE]} =~ ^[a-z]{2,3}_[A-Z]{2}\.UTF-8$ ]] || die "Érvénytelen locale: ${CFG[LOCALE]} (pl. hu_HU.UTF-8)"
  [[ ${CFG[KEYMAP]} =~ ^[A-Za-z0-9._-]+$ ]] || die "Érvénytelen billentyűkiosztás: ${CFG[KEYMAP]}"
  [[ ${CFG[TIMEZONE]} =~ ^[A-Za-z0-9_+/-]+$ ]] || die "Érvénytelen időzóna: ${CFG[TIMEZONE]}"
  if [[ -d /usr/share/zoneinfo && ! -e /usr/share/zoneinfo/${CFG[TIMEZONE]} ]]; then die "Ismeretlen időzóna: ${CFG[TIMEZONE]}"; fi
  case ${CFG[DE]} in kde|gnome|xfce|none) ;; *) die "Ismeretlen asztali környezet: ${CFG[DE]}" ;; esac
  case ${CFG[GPU]} in nvidia|amd|intel|other) ;; *) die "Ismeretlen videókártya-típus: ${CFG[GPU]}" ;; esac
  case ${CFG[ROOT_FS]} in ext4|btrfs|xfs) ;; *) die "Ismeretlen fájlrendszer: ${CFG[ROOT_FS]}" ;; esac
  local e
  for e in ${CFG[EXTRAS]:-}; do
    [[ -f $BL_SRC/data/packages/extras/$e.list ]] || die "Ismeretlen extra: $e"
  done
  ok "A beállítások rendben."
}
