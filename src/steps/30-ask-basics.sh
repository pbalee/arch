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

  GPU=$(menu "Videókártya" "Milyen grafikus kártya van a gépben?" \
      other  "Egyéb / alap (nincs extra driver)" \
      nvidia "NVIDIA (nvidia-open, RTX 20xx / GTX 16xx és újabb)" \
      amd    "AMD (mesa + vulkan-radeon)" \
      intel  "Intel (mesa + vulkan-intel + media driver)") || cancel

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

  # id | rövid név | mit tartalmaz (a lista alján látszik a kijelölt tételnél) | alapból kijelölt
  XI=(
    "office|Irodai csomag: LibreOffice|LibreOffice (szövegszerkesztő, táblázat, bemutató) + magyar nyelvi csomagok|on"
    "gaming|Játékok: Steam, Lutris, Wine|Steam, Lutris, Wine (+Mono/Gecko), GameMode, Gamescope, MangoHud, ProtonUp-Qt|on"
    "printer|Nyomtató: HP LaserJet M1005 MFP|CUPS + HPLIP (+plugin), SANE, Simple Scan; a nyomtató beállítása (hp-setup) az első belépéskor|on"
    "kvm|Virtuális gépek: QEMU/KVM|QEMU/KVM + virt-manager + libvirt + bluelight-vm parancs (kész Arch tesztgép)|off"
    "vbox|Virtuális gépek: VirtualBox|VirtualBox + DKMS modulok (a QEMU/KVM helyett vagy mellett)|on"
    "aur|AUR segéd: yay|yay (AUR csomagok kezelése parancssorból)|on"
    "rustdesk|Távoli asztal: RustDesk|RustDesk (AUR) + rendszerszolgáltatás; Plasma/Wayland alatt instabil lehet|on"
    "glava|Hangvizualizáló: GLava|GLava az asztalon (AUR); XFCE-nél ksuperkey-jel|on"
    "screensaver|Képernyőkímélő: XScreenSaver (XFCE)|XScreenSaver GL Matrix, 10 perc után indul, energiagazdálkodás kikapcsolva|off"
    "flatpak|Flatpak + Flathub|Flatpak támogatás és a Flathub tároló|on"
    "samba|Fájlmegosztás: Samba|Samba (WORKGROUP) + tűzfalnyitás a 137-139, 445 portokon|on"
    "media|Média eszközök|yt-dlp, ffmpeg, GStreamer kodekek, Drawing|on"
    "video|Videó: Kdenlive, Shotcut, OBS|Kdenlive, Shotcut, OBS Studio, LosslessCut, Screenkey|on"
    "freecad|CAD: FreeCAD|FreeCAD|off"
    "devtools|Fejlesztés: Godot + Android SDK|Godot (+Mono), JDK 17, Android SDK/NDK, adb (exporthoz)|off"
    "ollama|Helyi AI: Ollama|Ollama (NVIDIA-nál CUDA-val) – nagy letöltés|off"
    "chrome|Böngésző: Google Chrome|Google Chrome (AUR)|on"
    "brave|Böngésző: Brave|Brave (AUR)|off"
    "solidcraft|CAD: SolidCraft|SolidCraft (GitHub-os AppImage)|off"
    "profile|XFCE profil visszatöltése|A saját XFCE beállításaid letöltése a GitHub-repódból (csak XFCE)|off"
    "wxscreensaver|Képernyőkímélő: wxscreensaver|Saját Wayland képernyőkímélő a GitHub-repódból|on"
    "terep2|Játék: Terep2|Terep2 (Godot, Linux) – Google Drive-ról|on"
    "drives|Extra meghajtók (/Games, /Download)|A /Games (ext4) és /Download (NTFS) meghajtók felvétele az fstab-ba|on"
  )
  XT=(); local xi xargs=()
  for xi in "${XI[@]}"; do
    IFS='|' read -r xid xtitle xhelp xstate <<<"$xi"
    XT[$xid]=$xtitle
    # XFCE alatt a saját profil és a képernyőkímélő alapból be van kapcsolva (e nélkül az XFCE alapkinézetű)
    [[ $DE == xfce && ( $xid == profile || $xid == screensaver ) ]] && xstate=on
    # XFCE X11-en fut: ott az XScreenSaver kell, a Wayland-os wxscreensaver (swayidle) nem működne
    [[ $DE == xfce && $xid == wxscreensaver ]] && xstate=off
    [[ $DE != xfce && $xid == screensaver ]] && xstate=off
    xargs+=("$xid" "$xtitle" "$xstate" "$xhelp")
  done
  EXTRAS=$(d --separate-output --no-tags --item-help --title "Extra csomagok és szolgáltatások" \
      --checklist "Szóköz = kijelölés/törlés, Enter = tovább.\nA lista alján látod, mit tartalmaz a kijelölt tétel." 0 0 0 "${xargs[@]}") || cancel
  # XFCE-specifikus tételek: más asztali környezetnél nem települnek (XScreenSaver, XFCE-profil)
  if [[ $DE != xfce ]]; then
    EXTRAS=$(grep -vxE 'screensaver|profile' <<<"$EXTRAS")
  fi
}
declare -A XT=()
has() { grep -qx "$1" <<<"$EXTRAS"; }
need_aur() { return 0; }   # az aur_build üres listánál nem csinál semmit
