# shellcheck shell=bash
# GRUB telepítése UEFI módban; 0 = legalább egy módon sikerült
grub_install_uefi() {
  local ok_grub=0
  # USB-s cél: CSAK a fallback útvonal, NVRAM nélkül. A --bootloader-id=GRUB bejegyzés írása törölné az alaplapból a
  # gép belső rendszerének azonos nevű "GRUB" bejegyzését, és a gép alapból az USB-s meghajtót keresné.
  if [[ ${I_USB_TARGET:-0} == 1 ]]; then
    local fb="$I_ESP/EFI/BOOT/BOOTX64.EFI"
    say "USB-s meghajtó: a GRUB csak erre kerül, az alaplap boot-bejegyzései nem változnak"
    # Megtartott EFI partíción lehet már indítófájl: másolat készül róla
    [[ -f $fb && ! -f $fb.bak ]] && { cp "$fb" "$fb.bak" || warn "A korábbi BOOTX64.EFI mentése nem sikerült."; }
    grub-install --target=x86_64-efi --efi-directory="$I_ESP" --removable --no-nvram --recheck && return 0
    warn "grub-install (USB-s meghajtó) nem sikerült."
    return 1
  fi
  # 1) rendes NVRAM-bejegyzéssel
  if grub-install --target=x86_64-efi --efi-directory="$I_ESP" --bootloader-id=GRUB --recheck; then ok_grub=1
  else warn "grub-install (NVRAM-bejegyzéssel) nem sikerült."; fi
  # 2) fallback útvonal (EFI/BOOT/BOOTX64.EFI): új ESP-nél, vagy ha az 1) elhasalt.
  #    Meglévő (pl. Windows-os) ESP-n NEM írjuk felül a közös fallback fájlt.
  #    (Egyes régi gépek – pl. Dell Latitude E-sorozat – elfelejtik az NVRAM-bejegyzést; a fallback útvonalat így is megtalálják.)
  if [[ $I_ESP_FORMATTED == 1 || $ok_grub == 0 ]]; then
    grub-install --target=x86_64-efi --efi-directory="$I_ESP" --bootloader-id=GRUB --removable --recheck && ok_grub=1 \
      || warn "grub-install --removable sem sikerült."
  fi
  (( ok_grub ))
}

# Hordozható rendszer: az initramfs ne a telepítő gép hardveréhez igazodjon (autodetect), hanem minden tárolóvezérlő- és
# videómeghajtót tartalmazzon – így más gépen (SATA / NVMe / USB, más GPU) is elindul. Nagyobb lesz, de megéri.
mkinitcpio_portable() {   # [mkinitcpio.conf útvonal]
  local f=${1:-/etc/mkinitcpio.conf}
  sed -i -E '/^HOOKS=/ s/ autodetect//' "$f"
  say "Hordozható rendszer: az initramfs hardver-felismerés nélkül készül (bármely gépen induljon)"
}

phase1() {
  say "Idő, nyelv, billentyűzet, konzol betűtípus ($I_FONT), gépnév"
  ln -sf "/usr/share/zoneinfo/$I_TZ" /etc/localtime
  hwclock --systohc
  sed -i -e 's/^#\(hu_HU.UTF-8 UTF-8\)/\1/' -e 's/^#\(en_US.UTF-8 UTF-8\)/\1/' /etc/locale.gen
  locale-gen
  echo "LANG=$I_LOCALE" > /etc/locale.conf
  
  cat > /etc/vconsole.conf <<EOF
KEYMAP=$I_KEYMAP
FONT=$I_FONT
EOF

  if [[ $I_GPU == nvidia ]] && ! grep -q 'nvidia_drm' /etc/mkinitcpio.conf; then
    sed -i -E 's/^MODULES=\((.*)\)/MODULES=(\1 nvidia nvidia_modeset nvidia_uvm nvidia_drm)/' /etc/mkinitcpio.conf
  fi
  [[ $I_GPU == portable ]] && mkinitcpio_portable
  say "initramfs újragenerálása (billentyűzetkiosztás, betűtípus)"
  mkinitcpio -P || warn "mkinitcpio figyelmeztetés."

  echo "$I_HOST" > /etc/hostname
  cat > /etc/hosts <<EOF
127.0.0.1   localhost
::1         localhost
127.0.1.1   $I_HOST.localdomain $I_HOST
EOF

  mkdir -p /etc/X11/xorg.conf.d
  cat > /etc/X11/xorg.conf.d/00-keyboard.conf <<EOF
Section "InputClass"
    Identifier "system-keyboard"
    MatchIsKeyboard "on"
    Option "XkbLayout" "$I_KEYMAP"
EndSection
EOF

  if [[ $I_DE == xfce ]] && has screensaver; then
    put_file x11/10-no-blanking.conf /etc/X11/xorg.conf.d/10-no-blanking.conf
  fi

  say "USB dirty bytes és udisks2 mount opciók"
  mkdir -p /etc/sysctl.d /etc/udisks2
  put_file sysctl/99-usb-dirty-bytes.conf /etc/sysctl.d/99-usb-dirty-bytes.conf

  put_file udisks2/mount_options.conf /etc/udisks2/mount_options.conf

  # (A korábbi udev RUN+=udisksctl szabály kimaradt: rootként csatolta volna a
  #  pendrive-okat uid=0-val. A "flush" opció így is benne van az udisks2 beállításban.)

  say "Samba (WORKGROUP) konfigurálása"
  if has samba; then
    mkdir -p /etc/samba
    put_file samba/smb.conf /etc/samba/smb.conf
    # Alapmegosztás: a felhasználó Nyilvános mappája (csak a saját felhasználónevével/jelszavával érhető el);
    # a mappa a felhasználó létrehozása után készül el (lent)
    printf '\n[Nyilvános]\n   comment = %s nyilvános mappája\n   path = /home/%s/Nyilvános\n   valid users = %s\n   read only = no\n   browseable = yes\n' \
      "$I_USER" "$I_USER" "$I_USER" >> /etc/samba/smb.conf
    # Jobb klikkes megosztás (usershare): sambashare csoport + mappa
    getent group sambashare >/dev/null || groupadd -r sambashare
    mkdir -p /var/lib/samba/usershares
    chgrp sambashare /var/lib/samba/usershares && chmod 1770 /var/lib/samba/usershares
  fi

  say "Takarítószkript és aliasok"
  put_file bin/arch-clean /usr/local/bin/arch-clean
  chmod +x /usr/local/bin/arch-clean
  put_file bin/arch-update /usr/local/bin/arch-update
  chmod +x /usr/local/bin/arch-update
  add_aliases /etc/skel/.bashrc
  mkdir -p /etc/skel/.config/fastfetch
  put_file fastfetch/config.jsonc /etc/skel/.config/fastfetch/config.jsonc
  add_aliases /root/.bashrc

  say "Felhasználó és sudo"
  echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/10-wheel
  chmod 440 /etc/sudoers.d/10-wheel
  local groups="" g
  for g in wheel storage power input video audio optical libvirt vboxusers uucp lp scanner sambashare; do
    getent group "$g" >/dev/null && groups+="${groups:+,}$g"
  done
  # Meglévő /home esetén a régi tulajdonos UID/GID-jét használjuk, hogy a fájlok "sajátok" maradjanak
  local uid_opt=() ouid
  if [[ -d /home/$I_USER ]]; then
    ouid=$(stat -c %u "/home/$I_USER")
    if [[ $ouid =~ ^[0-9]+$ ]] && (( ouid >= 1000 )) && ! getent passwd "$ouid" >/dev/null && ! getent group "$ouid" >/dev/null; then
      groupadd -g "$ouid" "$I_USER" && uid_opt=(-u "$ouid" -g "$I_USER")
    fi
  fi
  useradd -m "${uid_opt[@]}" -G "$groups" -s /bin/bash "$I_USER" || warn "Useradd figyelmeztetés."
  cp -rn /etc/skel/. "/home/$I_USER/" 2>/dev/null
  add_aliases "/home/$I_USER/.bashrc"
  if has samba; then
    mkdir -p "/home/$I_USER/Nyilvános"
    chown "$I_USER:" "/home/$I_USER/Nyilvános"
  fi
  fix_home_owner

  say "Szolgáltatások engedélyezése"
  mkdir -p /etc/xdg/reflector
  cat > /etc/xdg/reflector/reflector.conf <<EOF
--save /etc/pacman.d/mirrorlist
--protocol https
--country $I_MIRRORS
--age 24
--latest 15
--sort rate
EOF
  systemctl enable NetworkManager bluetooth fstrim.timer paccache.timer systemd-timesyncd reflector.timer
  has samba && { systemctl enable smb nmb; systemctl enable wsdd 2>/dev/null || warn "A wsdd (Windows-felfedezés) nem engedélyezhető."; }
  has kvm && setup_kvm
  has printer && setup_printer
  # Tűzfal (ufw): bejövő tiltva, kimenő engedve. A szabályok "ufw allow"-val kerülnek be (így a "ufw status" is mutatja őket);
  # ez MÉG a bekapcsolás (ENABLED=yes) előtt fut: kikapcsolt ufw-nél csak a szabályfájlokat írja, a chrootban is működik.
  if [[ -f /etc/ufw/ufw.conf ]] && command -v ufw >/dev/null; then
    local r net
    # qBittorrent: bárhonnan (a torrent-partnerek az internetről jönnek)
    for r in 45682/tcp 45682/udp; do
      ufw allow "$r" >/dev/null 2>&1 || warn "Tűzfalszabály nem vehető fel: $r"
    done
    # Samba + wsdd: CSAK a helyi hálózatokból (otthoni/céges magáncímek + helyi IPv6) – az internet felől zárva marad
    if has samba; then
      for net in "${LAN_NETS[@]}"; do
        for r in "139,445 tcp" "137:138 udp" "3702 udp" "5357 tcp"; do
          ufw allow from "$net" to any port "${r% *}" proto "${r#* }" >/dev/null 2>&1 \
            || warn "Tűzfalszabály nem vehető fel: $net ${r% *}/${r#* }"
        done
      done
    fi
    sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf
    systemctl enable ufw || warn "Az ufw tűzfal engedélyezése nem sikerült."
  fi
  # zram: tömörített swap a memóriában (a lemezes swap mellett, magasabb prioritással)
  printf '[zram0]\nzram-size = min(ram / 2, 8192)\ncompression-algorithm = zstd\nswap-priority = 100\n' > /etc/systemd/zram-generator.conf
  printf 'vm.swappiness = 150\nvm.page-cluster = 0\n' > /etc/sysctl.d/99-zram.conf
  # NVIDIA + Wayland: altatás/ébresztés szolgáltatások (nvidia-utils adja)
  [[ $I_GPU == nvidia ]] && { systemctl enable nvidia-suspend nvidia-resume nvidia-hibernate 2>/dev/null || warn "nvidia-suspend szolgáltatások nem engedélyezhetők."; }
  
  case $I_DE in
    xfce)
      systemctl enable lightdm
      sed -i 's/^#\?greeter-session=.*/greeter-session=lightdm-gtk-greeter/' /etc/lightdm/lightdm.conf
      sed -i 's/^#\?display-setup-script=.*/display-setup-script=numlockx on/' /etc/lightdm/lightdm.conf
      # LightDM X11 kényszerítés (Wayland tiltása)
      if grep -q "^#\?user-session=" /etc/lightdm/lightdm.conf; then
        sed -i 's/^#\?user-session=.*/user-session=xfce/' /etc/lightdm/lightdm.conf
      else
        sed -i '/\[Seat:\*\]/a user-session=xfce' /etc/lightdm/lightdm.conf
      fi
      if [[ -n $GTK_THEME && -f /etc/lightdm/lightdm-gtk-greeter.conf ]]; then
        ini_set /etc/lightdm/lightdm-gtk-greeter.conf greeter theme-name "$GTK_THEME"
        ini_set /etc/lightdm/lightdm-gtk-greeter.conf greeter icon-theme-name "$ICON_THEME"
      fi
      if [[ -n $KV_THEME ]]; then
        # Qt-programok (KeePassXC, qBittorrent, Okular...) sötét témája: Kvantum stílus + GTK-s ikon/betű
        grep -q '^QT_STYLE_OVERRIDE=' /etc/environment 2>/dev/null || printf 'QT_STYLE_OVERRIDE=kvantum\nQT_QPA_PLATFORMTHEME=gtk3\n' >> /etc/environment
      fi
      ;;
    gnome)
      systemctl enable gdm
      # Wayland ne legyen letiltva (régi/kézi custom.conf felülírhatja)
      [[ -f /etc/gdm/custom.conf ]] && sed -i 's/^WaylandEnable=false/#WaylandEnable=false/' /etc/gdm/custom.conf
      ;;
    kde)   systemctl enable sddm ;;
  esac

  say "GRUB beállítások (os-prober, időtúllépés)"
  local grub_dir="/boot/grub"
  setvar() {
    if grep -q "^#\?$1=" /etc/default/grub; then sed -i "s|^#\?$1=.*|$1=$2|" /etc/default/grub
    else echo "$1=$2" >> /etc/default/grub; fi
  }
  setvar GRUB_DISABLE_OS_PROBER false
  setvar GRUB_TIMEOUT 5
  if [[ $I_GPU == nvidia || $I_GPU == portable ]] && ! grep -q 'nvidia-drm.modeset' /etc/default/grub; then
    sed -i 's|^\(GRUB_CMDLINE_LINUX_DEFAULT="[^"]*\)"|\1 nvidia-drm.modeset=1 nvidia-drm.fbdev=1"|' /etc/default/grub
  fi
  # Gépspecifikus kernelparaméterek (pl. régi Dell Latitude E5410: acpi=noirq) – amelyik még nincs benne
  if [[ -n ${I_KPARAMS:-} ]]; then
    local -a kps; local kp cur
    read -ra kps <<<"$I_KPARAMS"
    for kp in "${kps[@]}"; do
      cur=$(sed -n 's/^GRUB_CMDLINE_LINUX_DEFAULT="\(.*\)"$/\1/p' /etc/default/grub)
      [[ " $cur " == *" $kp "* ]] && continue
      sed -i "s|^\(GRUB_CMDLINE_LINUX_DEFAULT=\"[^\"]*\)\"|\1 $kp\"|" /etc/default/grub
    done
    say "Kernelparaméterek: $(sed -n 's/^GRUB_CMDLINE_LINUX_DEFAULT=//p' /etc/default/grub)"
  fi
  # nomodeset mellett a kernel a GRUB által beállított képernyőmódot használja tovább: legyen az a natív felbontás
  if [[ " ${I_KPARAMS:-} " == *" nomodeset "* ]]; then
    setvar GRUB_GFXMODE "\"${I_GFXMODE:-auto}\""
    setvar GRUB_GFXPAYLOAD_LINUX keep
  fi

  mkdir -p "$grub_dir/themes"
  grub_theme_on() {   # <téma-mappa neve>
    setvar GRUB_THEME "\"$grub_dir/themes/$1/theme.txt\""
    setvar GRUB_GFXMODE "\"${I_GFXMODE:-1920x1080,auto}\""   # a kijelzőhöz igazítva (Full HD felett 1920x1080)
    setvar GRUB_GFXPAYLOAD_LINUX keep
    sed -i -E 's|^(GRUB_TERMINAL(_OUTPUT)?=.*console.*)|#\1|' /etc/default/grub
  }
  case $I_GRUBTHEME in
    blackice|bunnyram)
      local gt=$I_GRUBTHEME
      say "GRUB téma ($gt) telepítése GitHubról"
      if curl -fsSL -o /tmp/repo.tar.gz "https://github.com/${I_GH_USER}/${I_GH_REPO}/archive/refs/heads/${I_GH_BRANCH}.tar.gz" \
         && tar -xzf /tmp/repo.tar.gz -C /tmp; then
        local extracted_dir="/tmp/${I_GH_REPO}-${I_GH_BRANCH}"
        if [[ -f "$extracted_dir/$gt/theme.txt" ]]; then
          rm -rf "$grub_dir/themes/$gt"
          cp -r "$extracted_dir/$gt" "$grub_dir/themes/$gt"
          grub_theme_on "$gt"
        else
          warn "A repóban nincs $gt/theme.txt, téma nélkül folytatom."
        fi
      else
        warn "A GRUB téma letöltése nem sikerült, téma nélkül folytatom."
      fi
      rm -rf /tmp/repo.tar.gz "/tmp/${I_GH_REPO}-${I_GH_BRANCH}" 2>/dev/null || true
      ;;
    *) say "GRUB téma nélkül" ;;
  esac

  mkdir -p /run/udev
  [[ -d /udev-host ]] && mount --bind /udev-host /run/udev
  local ok_grub=0
  if [[ ${I_BOOTMODE:-uefi} == bios ]]; then
    say "GRUB telepítése (BIOS / legacy): $I_GRUB_DISK"
    if grub-install --target=i386-pc --recheck "$I_GRUB_DISK"; then ok_grub=1
    else warn "grub-install (BIOS) nem sikerült a(z) $I_GRUB_DISK lemezre."; fi
    # Tartalék: új EFI partíciónál UEFI-ből is induljon (fallback útvonal, NVRAM nélkül) – ha a gépet később átállítod
    if [[ $I_ESP_FORMATTED == 1 ]]; then
      grub-install --target=x86_64-efi --efi-directory="$I_ESP" --removable --no-nvram --recheck \
        || warn "Az UEFI-s tartalék GRUB nem települt (BIOS módban ez nem gond)."
    fi
  else
    say "GRUB telepítése (UEFI)"
    grub_install_uefi && ok_grub=1
  fi
  grub-mkconfig -o "$grub_dir/grub.cfg"
  mountpoint -q /run/udev && umount /run/udev
  if (( ok_grub == 0 )) || [[ ! -s "$grub_dir/grub.cfg" ]]; then
    warn "A GRUB telepítése NEM sikerült!"
    return 1
  fi
  grep -q 'menuentry' "$grub_dir/grub.cfg" || { warn "A grub.cfg-ben nincs menüpont!"; return 1; }
}
