# shellcheck shell=bash
# ----------------------------------------------------------- csomagok -------
build_package_list() {
  local _x=()
  local ucode=""
  grep -q GenuineIntel /proc/cpuinfo && ucode=intel-ucode
  grep -q AuthenticAMD /proc/cpuinfo && ucode=amd-ucode
  [[ $GPU == portable ]] && ucode="intel-ucode amd-ucode"   # hordozható rendszer: bármelyik gyártó processzorán induljon

  # ---- KÖZÖS alap (minden asztali környezethez) ----
  PKGS=(base base-devel linux linux-firmware linux-headers $ucode terminus-font
        nano micro git sudo curl wget networkmanager
        grub efibootmgr os-prober dosfstools ntfs-3g exfatprogs e2fsprogs
        bash-completion man-db man-pages pacman-contrib reflector
        htop glances duf inxi lsb-release mc unzip unrar 7zip
        udisks2 gvfs gvfs-afc gvfs-dnssd gvfs-gphoto2 gvfs-mtp gvfs-nfs gvfs-smb gvfs-wsdd
        gnome-disk-utility bluez bluez-utils yad dialog ufw zram-generator
        pipewire pipewire-alsa pipewire-pulse pipewire-jack wireplumber gst-plugin-pipewire pavucontrol
        noto-fonts noto-fonts-emoji ttf-dejavu ttf-liberation
        firefox firefox-i18n-hu keepassxc qbittorrent audacious vlc okular fastfetch accountsservice
        file-roller mousepad adwaita-icon-theme xdg-user-dirs xorg-xrandr
        hunspell-hu aspell-hu mythes-hu)
  # Sötét téma + Qt/Kvantum (XFCE és GNOME alatt)
  [[ $DE == xfce || $DE == gnome ]] && PKGS+=(materia-gtk-theme papirus-icon-theme kvantum kvantum-qt5 kvantum-theme-materia)

  # Lemez- és fájlrendszer-eszközök (minden esetben)
  PKGS+=(gparted dosfstools ntfs-3g exfatprogs btrfs-progs xfsprogs f2fs-tools jfsutils nilfs-utils
         udftools mtools gpart polkit)

  # ---- ASZTALI KÖRNYEZET: itt vannak szétválasztva az XFCE-s és a GNOME-os csomagok ----
  case $DE in
    xfce)  PKGS+=(xorg-server
                  xfce4-session xfce4-settings xfce4-panel xfce4-appfinder xfce4-power-manager
                  xfce4-taskmanager xfce4-terminal xfce4-notifyd xfce4-screenshooter xfce4-pulseaudio-plugin
                  xfce4-whiskermenu-plugin xfconf xfdesktop xfwm4
                  thunar thunar-archive-plugin thunar-media-tags-plugin thunar-volman
                  ristretto parole mugshot galculator
                  lightdm lightdm-gtk-greeter numlockx blueman network-manager-applet) ;;
    gnome) PKGS+=(xorg-server gdm
                  gnome-tweaks extension-manager dconf-editor gnome-browser-connector gnome-shell-extensions sassc ttf-jetbrains-mono ttf-fira-code
                  gnome-shell-extension-appindicator
                  baobab evolution loupe malcontent nautilus papers
                  snapshot sushi tecla yelp
                  gnome-backgrounds gnome-calculator gnome-calendar gnome-characters gnome-clocks
                  gnome-color-manager gnome-console gnome-control-center
                  gnome-font-viewer gnome-keyring gnome-logs gnome-menus
                  gnome-remote-desktop gnome-session gnome-settings-daemon gnome-shell gnome-software
                  gnome-system-monitor gnome-text-editor gnome-user-docs
                  gvfs-goa gvfs-onedrive xdg-desktop-portal-gnome xdg-user-dirs-gtk) ;;
    kde)   PKGS+=(xorg-server plasma-meta sddm konsole dolphin kate ark kvantum git galculator)
           [[ $KDELOOK == modern ]] && PKGS+=(papirus-icon-theme qt6-svg qt6-virtualkeyboard qt6-multimedia-ffmpeg) ;;
  esac

  case $GPU in
    # libva-nvidia-driver szándékosan nincs: a VLC/Clapper VA-API-n át hibázik vele (vaDeriveImage), a hardveres dekódolás VDPAU-n (nvidia-utils) működik
    nvidia) PKGS+=(nvidia-open nvidia-settings nvidia-utils lib32-nvidia-utils opencl-nvidia) ;;
    # libva-mesa-driver már nincs külön: a mesa tartalmazza a VA-API illesztőt
    amd)    PKGS+=(mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon) ;;
    # intel-media-driver: Broadwell és újabb; libva-intel-driver: a régebbi (pl. Arrandale/Sandy Bridge) videógyorsítás
    intel)  PKGS+=(mesa lib32-mesa intel-media-driver libva-intel-driver vulkan-intel lib32-vulkan-intel) ;;
    # Hordozható (USB-s) rendszer: minden illesztő egyszerre. A libglvnd azt a gyártót használja, amelyiknek van kártyája a gépben.
    # Az nvidia-open csak Turing (RTX 20xx / GTX 16xx) és újabb kártyát ismer; régebbin az nvidia-utils kitiltja a nouveau-t, ott szoftveres rajzolás lesz.
    portable) PKGS+=(mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon
                     intel-media-driver libva-intel-driver vulkan-intel lib32-vulkan-intel
                     nvidia-open nvidia-settings nvidia-utils lib32-nvidia-utils opencl-nvidia) ;;
    other)  has gaming && PKGS+=(mesa lib32-mesa vulkan-swrast lib32-vulkan-swrast) ;;
  esac

  # Broadcom wifi, ami a wl driverrel megy (a linux-headers az alapcsomagokban van)
  (( ${WIFI_WL:-0} )) && PKGS+=(broadcom-wl-dkms)

  # ---- Választható csoportok ----
  # Az extrák csomagjai az extras.conf-ból; a környezet-/GPU-függő kivételek alább
  local xid
  for xid in "${CAT_IDS[@]}"; do
    cat_flag "$xid" host && has "$xid" && read -ra _x <<<"$(cat_pac "$xid")" && PKGS+=("${_x[@]}")
  done
  has ollama && [[ $GPU == nvidia ]] && PKGS+=(ollama-cuda)
  has samba && [[ $DE == kde ]] && PKGS+=(kdenetwork-filesharing)
  [[ $DE == xfce ]] && has screensaver && PKGS+=(xscreensaver)
  if [[ $DE == xfce && $DARKTHEME == arc ]]; then
    PKGS+=(arc-gtk-theme)
  fi
}

filter_packages() {
  declare -A HAVE=()
  local p
  while read -r p; do HAVE["$p"]=1; done < <(pacman -Slq; pacman -Sgq)
  declare -A SEEN=()
  FINAL=(); SKIPPED=()
  for p in "${PKGS[@]}"; do
    [[ -n ${SEEN[$p]:-} ]] && continue
    SEEN["$p"]=1
    if [[ -n ${HAVE[$p]:-} ]]; then FINAL+=("$p"); else SKIPPED+=("$p"); fi
  done
  if (( ${#SKIPPED[@]} )); then
    warn "Nem található csomagok (kihagyva): ${SKIPPED[*]}"
    printf 'KIHAGYOTT: %s\n' "${SKIPPED[*]}" >> "$LOG_FILE"
  fi
}
