# shellcheck shell=bash
# ---------------------------------------------------------- kérdések --------
ask_basics() {
  while true; do
    HOSTNAME_=$(ask "Gépnév" "Add meg a gép nevét (hostname):" "$DEFAULT_HOSTNAME") || cancel
    [[ $HOSTNAME_ =~ ^[a-zA-Z0-9][a-zA-Z0-9-]{0,62}$ ]] && break
    msg "Hibás gépnév" "Csak betű, szám és kötőjel lehet benne."
  done
  while true; do
    USERNAME_=$(ask "Felhasználó" "Add meg a felhasználónevet (kisbetűkkel):" "$DEFAULT_USER") || cancel
    [[ $USERNAME_ =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] && break
    msg "Hibás név" "Kisbetű, szám, _ és - lehet benne, betűvel kezdődjön."
  done
  ROOTPW=$(ask_password "ROOT jelszó") || cancel
  USERPW=$(ask_password "Jelszó a(z) $USERNAME_ felhasználónak") || cancel
}

ask_software() {
  DE=$(menu "Asztali környezet" "Milyen asztali környezetet szeretnél?" \
      xfce  "XFCE   - könnyű, gyors, Whisker menü (alapértelmezett)" \
      gnome "GNOME  - modern, letisztult" \
      kde   "KDE Plasma - testreszabható" \
      none  "Nincs  - csak konzolos rendszer") || cancel

  GPU=$(menu_def "Videókártya" "Milyen grafikus kártya van a gépben?\n(Felismerve: ${GPU_DETECTED:-other} – ez van kijelölve.)" "${GPU_DETECTED:-other}" \
      other  "Egyéb / alap (nincs extra driver)" \
      nvidia "NVIDIA (nvidia-open, RTX 20xx / GTX 16xx és újabb)" \
      amd    "AMD (mesa + vulkan-radeon)" \
      intel  "Intel (mesa + vulkan-intel + media driver)") || cancel

  # Kernelparaméterek: csak akkor kérdezünk, ha van mit felajánlani (ismert gép, vagy a live rendszert is paraméterrel indítottad)
  if [[ -n ${KPARAMS:-} ]]; then
    local kp_txt="A telepített rendszer GRUB-jába kerülnek."
    [[ -n ${KPARAM_QUIRK:-} ]] && kp_txt+="\nIsmert gép: ${DMI_PRODUCT} -> $KPARAM_QUIRK"
    kp_txt+="\nÁtírható, üres = nincs extra paraméter. (nomodeset: biztos kép, gyorsítás nélkül)"
    local kp_new
    while true; do
      # ha az ablak nem nyílik meg (pl. túl kicsi a képernyő), a felajánlott paraméterekkel megyünk tovább
      kp_new=$(ask "Kernelparaméterek" "$kp_txt" "$KPARAMS") || { echo "kparams: dialog hiba, marad: $KPARAMS" >> "$LOG_FILE"; break; }
      KPARAMS=$kp_new
      kparams_valid "$KPARAMS" && break
      msg "Hibás paraméter" "Csak betű, szám, szóköz és a . , = : / + - _ jelek lehetnek benne."
    done
    kparams_valid "$KPARAMS" || KPARAMS=${KPARAM_QUIRK:-}
    local -a kp_arr; read -ra kp_arr <<<"$KPARAMS"; KPARAMS="${kp_arr[*]}"   # szóközök rendbetétele
  fi

  GRUBTHEME=$(menu "GRUB téma" "Melyik GRUB témát használjuk?" \
      blackice    "Blackice (a saját GitHub-repódból)" \
      bunnyram    "Bunnyram (a saját GitHub-repódból, szerverszobás háttér)" \
      none        "Nincs téma (alap GRUB)") || cancel

  KDELOOK=modern
  if [[ $DE == kde ]]; then
    KDELOOK=$(menu "KDE kinézet" "Milyen kinézetet kapjon a KDE Plasma?" \
        modern  "Modern sötét - GNOME-szerű elrendezés: felső sáv + lebegő dokk alul (alapértelmezett)" \
        endless "Endless    - Windows 11-szerű téma" \
        none    "Alap Plasma (Breeze)") || cancel
  fi

  DARKTHEME=none
  if [[ $DE == xfce ]]; then
    DARKTHEME=$(menu "Sötét téma" "Melyik sötét témát használjuk az XFCE-ben?\n(GTK + ablakkeret + Papirus-Dark ikonok + Qt-programok is)" \
        arc     "Arc-Dark      - klasszikus, kékesszürke (alapértelmezett)" \
        materia "Materia-dark  - Material Design, élénkebb kiemelés" \
        none    "Nincs         - alap (világos) téma") || cancel
  fi

  # A tételek az extras.conf-ból jönnek (id | cím | súgó | alapból kijelölt) – egy helyen szerkeszthetők
  XT=(); local xid xtitle xhelp xstate xargs=()
  for xid in "${CAT_IDS[@]}"; do
    cat_flag "$xid" host || continue
    xtitle=${C_TITLE[$xid]}; xhelp=${C_HELP[$xid]}; xstate=${C_DEF[$xid]}
    XT[$xid]=$xtitle
    # XFCE alatt a saját profil és a képernyőkímélő alapból be van kapcsolva (e nélkül az XFCE alapkinézetű)
    [[ $DE == xfce && ( $xid == profile || $xid == screensaver ) ]] && xstate=on
    # XFCE X11-en fut: ott az XScreenSaver kell, a Wayland-os wxscreensaver (swayidle) nem működne
    [[ $DE == xfce && $xid == wxscreensaver ]] && xstate=off
    [[ $DE != xfce && $xid == screensaver ]] && xstate=off
    [[ $DE != gnome && $xid == hanabi ]] && continue   # csak GNOME-hoz való
    xargs+=("$xid" "$xtitle" "$xstate" "$xhelp")
  done
  EXTRAS=$(d --separate-output --no-tags --item-help --title "Extra csomagok és szolgáltatások" \
      --checklist "Szóköz = kijelölés/törlés, Enter = tovább.\nA lista alján látod, mit tartalmaz a kijelölt tétel." 0 0 0 "${xargs[@]}") || cancel
  # XFCE-specifikus tételek: más asztali környezetnél nem települnek (XScreenSaver, XFCE-profil)
  if [[ $DE != xfce ]]; then
    EXTRAS=$(grep -vxE 'screensaver|profile' <<<"$EXTRAS")
  fi

  # AUR-csomagok átnézése: csak akkor kérdezünk, ha a kijelölt extrák között van AUR-os (alapból NEM, a telepítés felügyelet nélkül fut)
  AUR_REVIEW=0
  local aid
  for aid in $EXTRAS; do
    [[ -n ${C_AUR[$aid]:-} ]] || continue
    ynn "AUR-csomagok átnézése" "A kijelölt extrák között AUR-csomagok is vannak (közösségi, nem hivatalos forrás).\n\nÁtnézed a PKGBUILD-eket telepítés előtt?\n\nIGEN = a telepítés minden AUR-csomagnál (és függőségénél) megáll, megmutatja a PKGBUILD-et, és te döntesz. Ez lassabb és végig figyelned kell.\nNEM = felügyelet nélkül települ (alapértelmezett)." && AUR_REVIEW=1
    break
  done
}
declare -A XT=()
has() { grep -qx "$1" <<<"$EXTRAS"; }
need_aur() { return 0; }   # az aur_build üres listánál nem csinál semmit
