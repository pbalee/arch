# shellcheck shell=bash
# Témák telepítése gyökérként: sok téma-telepítő a $HOME-ba (a chrootban: /root) tesz, ahol a felhasználó nem látja.
# Ezért ideiglenes HOME-mal futtatjuk, majd a végeredményt a rendszerszintű mappákba másoljuk.
kde_theme_install() {   # kde_theme_install <repo-url> [telepítő-argumentumok...]
  local url=$1 tmp hm; shift
  tmp=$(mktemp -d); hm=$tmp/home; mkdir -p "$hm"
  if git clone --depth 1 "$url" "$tmp/src" >/dev/null 2>&1 \
     && (cd "$tmp/src" && HOME=$hm XDG_DATA_HOME=$hm/.local/share ./install.sh "$@" >/dev/null 2>&1); then
    [[ -d $hm/.local/share ]] && cp -a "$hm/.local/share/." /usr/share/ 2>/dev/null
    [[ -d $hm/.config/Kvantum ]] && { mkdir -p /usr/share/Kvantum; cp -a "$hm/.config/Kvantum/." /usr/share/Kvantum/; }
    [[ -d $hm/.icons ]] && cp -a "$hm/.icons/." /usr/share/icons/ 2>/dev/null
    SRC_DIR_LAST=$tmp/src
    cp -a "$tmp/src" "${tmp}.src" 2>/dev/null; SRC_DIR_LAST=${tmp}.src
    rm -rf "$tmp"; return 0
  fi
  rm -rf "$tmp"; return 1
}

# KDE külső: Endless (Windows11-Endless) globális téma + Win11 ikonok + Afterglow kurzor + SDDM-téma
install_kde_look() {
  case ${I_KDELOOK:-modern} in modern) install_kde_modern; return 0 ;; none) return 0 ;; esac
  local tmp h="/home/$I_USER" f g k v line mark="/home/$I_USER/.config/.bluelight-endless"
  tmp=$(mktemp -d)
  say "KDE: Endless téma"
  if kde_theme_install https://github.com/yeyushengfan258/Endless-kde.git; then
    mkdir -p /usr/share/sddm/themes /etc/sddm.conf.d
    cp -r "${SRC_DIR_LAST}/sddm/6.0/Windows11-Endless" /usr/share/sddm/themes/ 2>/dev/null \
      && printf '[Theme]\nCurrent=Windows11-Endless\n' > /etc/sddm.conf.d/10-theme.conf
    rm -rf "${SRC_DIR_LAST:-/nonexistent}"
    [[ -d /usr/share/plasma/look-and-feel/com.github.yeyushengfan258.Windows11-Endless ]] \
      || warn "Az Endless téma fájljai nem kerültek a /usr/share/plasma alá."
  else
    warn "Az Endless KDE-téma telepítése nem sikerült."; rm -rf "$tmp"; return 0
  fi
  kde_theme_install https://github.com/yeyushengfan258/Win11-icon-theme.git -d /usr/share/icons || warn "A Win11 ikontéma telepítése nem sikerült."
  rm -rf "${SRC_DIR_LAST:-/nonexistent}"
  kde_theme_install https://github.com/yeyushengfan258/Afterglow-cursors.git || warn "Az Afterglow kurzortéma telepítése nem sikerült."
  rm -rf "${SRC_DIR_LAST:-/nonexistent}"
  # A téma saját alapbeállításai a felhasználónak (új home-nál, vagy ha még nem történt meg)
  if [[ $I_HOME_NEW == 1 || ! -e $mark ]]; then
    mkdir -p "$h/.config/Kvantum"
    printf '[General]\ntheme=Windows11-Endless\n' > "$h/.config/Kvantum/kvantum.kvconfig"
    f=$(ls /usr/share/plasma/look-and-feel/com.github.yeyushengfan258.Windows11-Endless/contents/defaults 2>/dev/null)
    {
      echo "kdeglobals|KDE|LookAndFeelPackage|com.github.yeyushengfan258.Windows11-Endless"
      [[ -n $f ]] && sed -nE 's/^\[([^]]+)\]\[([^]]+)\]$/@\1|\2/p;s/^([A-Za-z0-9_]+)=(.*)$/=\1|\2/p' "$f" \
        | awk -F'|' '/^@/{file=substr($1,2);grp=$2;next}/^=/{print file"|"grp"|"substr($1,2)"|"$2}'
    } > "$tmp/kde.keys"
    while IFS='|' read -r f g k v; do
      [[ -n $f && -n $k ]] || continue
      runuser -l "$I_USER" -c "kwriteconfig6 --file '$f' --group '$g' --key '$k' '$v'" 2>/dev/null
    done < "$tmp/kde.keys"
    : > "$mark"; chown "$I_USER:$I_USER" "$mark" "$h/.config/Kvantum" "$h/.config/Kvantum/kvantum.kvconfig" 2>/dev/null
  fi
  rm -rf "$tmp"
}

# KDE: modern sötét kinézet, GNOME-szerű elrendezéssel (felső sáv + alul lebegő dokk)
install_kde_modern() {
  local h="/home/$I_USER" mark="/home/$I_USER/.config/.bluelight-kde-modern" wall=/usr/share/backgrounds/kde-wallpaper.jpg
  say "KDE: modern sötét kinézet (felső sáv + dokk)"
  [[ $I_HOME_NEW == 1 || ! -e $mark ]] || return 0
  kw() { runuser -l "$I_USER" -c "kwriteconfig6 --file '$1' --group '$2' --key '$3' '$4'" 2>/dev/null; }
  # SDDM: sddm-astronaut-theme (modern, animált bejelentkező)
  if git clone --depth 1 https://github.com/keyitdev/sddm-astronaut-theme.git /usr/share/sddm/themes/sddm-astronaut-theme >/dev/null 2>&1; then
    cp -r /usr/share/sddm/themes/sddm-astronaut-theme/Fonts/* /usr/share/fonts/ 2>/dev/null; fc-cache -f >/dev/null 2>&1
    [[ -e /usr/share/sddm/themes/sddm-astronaut-theme/Themes/black_hole.conf ]] \
      && sed -i 's|^ConfigFile=.*|ConfigFile=Themes/black_hole.conf|' /usr/share/sddm/themes/sddm-astronaut-theme/metadata.desktop
    mkdir -p /etc/sddm.conf.d
    printf '[Theme]\nCurrent=sddm-astronaut-theme\n' > /etc/sddm.conf.d/10-theme.conf
    printf '[General]\nInputMethod=qtvirtualkeyboard\n' > /etc/sddm.conf.d/virtualkbd.conf
  else
    warn "Az SDDM Astronaut téma letöltése nem sikerült, marad az alap bejelentkező."
  fi
  kw kdeglobals KDE LookAndFeelPackage org.kde.breezedark.desktop
  kw kdeglobals General ColorScheme BreezeDark
  [[ -d /usr/share/icons/Papirus-Dark ]] && kw kdeglobals Icons Theme Papirus-Dark
  # háttérkép: a saját repóból (assets/kde-wallpaper.jpg), ha fel van töltve
  mkdir -p /usr/share/backgrounds
  curl -fsSL --max-time 60 -o "$wall" https://raw.githubusercontent.com/pbalee/arch-install/main/assets/kde-wallpaper.jpg 2>/dev/null || rm -f "$wall"
  # a panelek (felső sáv + lebegő dokk) az első bejelentkezéskor készülnek el, mert ehhez futó Plasma kell
  put_file bin/bluelight-kde-layout /usr/local/bin/bluelight-kde-layout
  chmod 755 /usr/local/bin/bluelight-kde-layout
  mkdir -p "$h/.config/autostart"
  printf '[Desktop Entry]\nType=Application\nName=Bluelight KDE layout\nExec=/usr/local/bin/bluelight-kde-layout\nX-KDE-autostart-after=panel\n' > "$h/.config/autostart/bluelight-kde-layout.desktop"
  : > "$mark"
  chown -R "$I_USER:$I_USER" "$h/.config/autostart" "$mark" 2>/dev/null
}

# Tela ikontéma (modern): csak a standard színváltozat, közvetlenül GitHubról (az AUR-csomag mind a 15 színt építi, nagyon lassú)
install_tela() {
  local tmp; tmp=$(mktemp -d)
  [[ -d /usr/share/icons/Tela-dark ]] && return 0
  say "Tela ikontéma"
  if git clone --depth 1 https://github.com/vinceliuice/Tela-icon-theme.git "$tmp/t" >/dev/null 2>&1 \
     && (cd "$tmp/t" && ./install.sh -d /usr/share/icons standard >/dev/null 2>&1); then
    gtk-update-icon-cache -f /usr/share/icons/Tela-dark >/dev/null 2>&1 || true
  else
    warn "A Tela ikontéma telepítése nem sikerült, marad a Papirus."
  fi
  rm -rf "$tmp"
}
