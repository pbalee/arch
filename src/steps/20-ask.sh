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

# ---- Érvényesség-ellenőrzés beíráskor (interaktívan újrakérdez, felügyelet nélkül hibával leáll) ----
valid_hostname() { [[ $1 =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]] || { echo "A gépnév csak ASCII betűt, számot és kötőjelet tartalmazhat (nem kezdődhet/végződhet kötőjellel)."; return 1; }; }
fix_hostname()   { ascii_lower "$1" | tr -c 'a-z0-9-\n' '-' | sed 's/^-*//; s/-*$//'; }
valid_username() {
  [[ $1 =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] || { echo "A felhasználónév csak kisbetűt (ékezet nélkül), számot, _ és - jelet tartalmazhat, betűvel kezdődjön (legfeljebb 32 jel)."; return 1; }
  [[ $1 != root ]] || { echo "A felhasználó neve nem lehet root."; return 1; }
}
fix_username()   { ascii_lower "$1" | tr -cd 'a-z0-9_-'; }
valid_locale()   { [[ $1 =~ ^[a-z]{2,3}_[A-Z]{2}\.UTF-8$ ]] || { echo "Érvénytelen locale (pl. hu_HU.UTF-8)."; return 1; }; }
valid_keymap()   { [[ $1 =~ ^[A-Za-z0-9._-]+$ ]] || { echo "Érvénytelen billentyűkiosztás (pl. hu)."; return 1; }; }
valid_timezone() {
  [[ $1 =~ ^[A-Za-z0-9_+/-]+$ ]] || { echo "Érvénytelen időzóna (pl. Europe/Budapest)."; return 1; }
  if [[ -d /usr/share/zoneinfo && ! -e /usr/share/zoneinfo/$1 ]]; then echo "Ismeretlen időzóna: $1"; return 1; fi
}
ascii_lower() {   # magyar ékezetek lecserélése, kisbetűsítés
  LC_ALL=C.UTF-8 sed 'y/áéíóöőúüűÁÉÍÓÖŐÚÜŰ/aeiooouuuaeiooouuu/' <<<"$1" | tr 'A-Z' 'a-z'
}

# ui_input_v KULCS "Cím" "Kérdés" alapérték ellenőrző_függvény: addig kérdez, amíg az érték érvényes.
# Ha van <ellenőrző>-hez illő fix_* függvény (pl. fix_username), a hibás beírás javított változatát kínálja fel.
ui_input_v() {
  local key=$1 title=$2 q=$3 def=$4 vfn=$5 err fixed fix_fn=fix_${5#valid_}
  while :; do
    ui_input "$key" "$title" "$q" "$def"
    if err=$("$vfn" "${CFG[$key]}"); then return 0; fi
    (( BL_UNATTENDED )) && die "$err (${key}=${CFG[$key]})"
    if declare -F "$fix_fn" >/dev/null && fixed=$("$fix_fn" "${CFG[$key]}") && [[ -n $fixed ]]; then
      err+=$'\n\nJavaslat: '"$fixed"; def=$fixed
    else
      def=${CFG[$key]}
    fi
    d --title "Érvénytelen érték" --msgbox "$err" 0 0
    unset 'CFG[$key]'
  done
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
  ui_input_v HOSTNAME "Gép neve" "Mi legyen a gép neve (hostname)?" "bluelight" valid_hostname
  ui_input_v USERNAME "Felhasználó" "Felhasználónév (kisbetű, ékezet nélkül, szám, _ és -):" "user" valid_username
  ui_password PASSWORD_HASH "Jelszó a(z) ${CFG[USERNAME]} felhasználónak (sudo is ezt használja):"
  ui_input_v TIMEZONE "Időzóna" "Időzóna (pl. Europe/Budapest):" "Europe/Budapest" valid_timezone
  ui_input_v LOCALE "Nyelv" "Rendszernyelv (locale):" "hu_HU.UTF-8" valid_locale
  ui_input_v KEYMAP "Billentyűzet" "Konzol billentyűkiosztás:" "hu" valid_keymap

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
  local e v
  for v in "HOSTNAME:valid_hostname" "USERNAME:valid_username" "LOCALE:valid_locale" "KEYMAP:valid_keymap" "TIMEZONE:valid_timezone"; do
    e=$("${v#*:}" "${CFG[${v%%:*}]}") || die "$e (${v%%:*}=${CFG[${v%%:*}]})"
  done
  [[ ${CFG[PASSWORD_HASH]:-} == \$6\$* ]] || die "Hiányzó vagy hibás jelszó-hash."
  case ${CFG[DE]} in kde|gnome|xfce|none) ;; *) die "Ismeretlen asztali környezet: ${CFG[DE]}" ;; esac
  case ${CFG[GPU]} in nvidia|amd|intel|other) ;; *) die "Ismeretlen videókártya-típus: ${CFG[GPU]}" ;; esac
  case ${CFG[ROOT_FS]} in ext4|btrfs|xfs) ;; *) die "Ismeretlen fájlrendszer: ${CFG[ROOT_FS]}" ;; esac
  for e in ${CFG[EXTRAS]:-}; do
    [[ -f $BL_SRC/data/packages/extras/$e.list ]] || die "Ismeretlen extra: $e"
  done
  ok "A beállítások rendben."
}
