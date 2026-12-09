# shellcheck shell=bash
# GNOME külső: Win12X-Fantasy (Dark, Compact) GTK/shell-téma, Reversal ikonok, Oxanium + JetBrains Mono betűk
install_gnome_look() {
  local tmp; tmp=$(mktemp -d)
  say "GNOME: téma, ikonok, betűtípusok"
  if [[ ! -d /usr/share/themes/Win12X-Fantasy-Dark-Compact ]]; then
    git clone --depth 1 https://github.com/yeyushengfan258/Win12X-Fantasy-gtk-theme.git "$tmp/gtk" >/dev/null 2>&1 \
      && (cd "$tmp/gtk" && ./install.sh -d /usr/share/themes -t default -c dark -s compact >/dev/null 2>&1) \
      || warn "A Win12X-Fantasy téma telepítése nem sikerült."
  fi
  if [[ ! -d /usr/share/icons/Reversal-dark ]]; then
    git clone --depth 1 https://github.com/yeyushengfan258/Reversal-icon-theme.git "$tmp/rev" >/dev/null 2>&1 \
      && (cd "$tmp/rev" && ./install.sh -d /usr/share/icons >/dev/null 2>&1) \
      || warn "A Reversal ikontéma telepítése nem sikerült."
  fi
  [[ -d /usr/share/icons/Reversal-dark ]] || install_tela
  # Oxanium (Google Fonts, változtatható súlyú betű)
  mkdir -p /usr/local/share/fonts/oxanium
  curl -fsSL -o "/usr/local/share/fonts/oxanium/Oxanium[wght].ttf" \
      "https://raw.githubusercontent.com/google/fonts/main/ofl/oxanium/Oxanium%5Bwght%5D.ttf" \
    || warn "Az Oxanium betűtípus letöltése nem sikerült."
  fc-cache -f >/dev/null 2>&1
  rm -rf "$tmp"
}

# git_ext <uuid> <git-url> [célmappa]: GNOME-bővítmény telepítése GitHubról (rendszerszinten)
git_ext() {
  local uuid=$1 url=$2 base=${3:-/usr/share/gnome-shell/extensions} tmp
  local dest="$base/$uuid"
  [[ -f $dest/metadata.json ]] && return 0
  tmp=$(mktemp -d)
  if git clone --depth 1 "$url" "$tmp/src" >/dev/null 2>&1 && grep -q "\"uuid\": *\"$uuid\"" "$tmp/src/metadata.json" 2>/dev/null; then
    mkdir -p "$dest"
    cp -r "$tmp/src/." "$dest/"
    rm -rf "$dest/.git" "$dest/.github" "$dest/install.sh" "$dest/zip.sh" "$dest/README.md"
    [[ -d $dest/schemas ]] && glib-compile-schemas "$dest/schemas"
    chmod -R u=rwX,go=rX "$dest"
    say "GNOME-bővítmény: $uuid"
  else
    warn "A GNOME-bővítmény ($uuid) telepítése nem sikerült."
  fi
  rm -rf "$tmp"
}

# build_ext <uuid> <git-url>: GNOME-bővítmény GitHubról, forrásból építve (make zip) és rendszerszinten telepítve
build_ext() {
  local uuid=$1 url=$2 dest=/usr/share/gnome-shell/extensions/$1 tmp z
  [[ -f $dest/metadata.json ]] && return 0
  pacman -S --needed --noconfirm make zip unzip gettext glib2-devel >/dev/null 2>&1 \
    || pacman -S --needed --noconfirm make zip unzip gettext >/dev/null 2>&1
  tmp=$(mktemp -d)
  if git clone --depth 1 "$url" "$tmp/src" >/dev/null 2>&1 \
     && (cd "$tmp/src" && make zip >/dev/null 2>&1) \
     && z=$(ls "$tmp"/src/*.zip 2>/dev/null | head -n1) && [[ -n $z ]]; then
    mkdir -p "$dest"
    unzip -qo "$z" -d "$dest"
    [[ -d $dest/schemas && ! -f $dest/schemas/gschemas.compiled ]] && glib-compile-schemas "$dest/schemas"
    chmod -R u=rwX,go=rX "$dest"
    say "GNOME-bővítmény (forrásból építve): $uuid"
  else
    warn "A GNOME-bővítmény ($uuid) építése nem sikerült."
  fi
  rm -rf "$tmp"
}

# GNOME: bővítmények, alapértelmezett beállítások (dconf), billentyűparancsok, GDM numlock
gnome_setup() {
  local pic_dir=${1:-/home/$I_USER/Képek}
  local ed=/usr/share/gnome-shell/extensions miss=()

  say "GNOME-bővítmények"
  # Compiz-bővítmények: GitHubról (a metadata szerint GNOME 51-ig támogatottak)
  git_ext compiz-windows-effect@hermes83.github.com https://github.com/hermes83/compiz-windows-effect.git
  git_ext compiz-alike-magic-lamp-effect@hermes83.github.com https://github.com/hermes83/compiz-alike-magic-lamp-effect.git
  build_ext desktop-cube@schneegans.github.com https://github.com/Schneegans/Desktop-Cube.git
  # A többi a pacstrap-pel jött; ami nem érhető el a hivatalos tárolóban, azt AUR-ból pótoljuk
  [[ -d $ed/appindicatorsupport@rgcjonas.gmail.com ]] || miss+=(gnome-shell-extension-appindicator)
  [[ -d $ed/dash-to-dock@micxgx.gmail.com ]]          || miss+=(gnome-shell-extension-dash-to-dock)
  [[ -d $ed/blur-my-shell@aunetx ]]                   || miss+=(gnome-shell-extension-blur-my-shell)
  aur_install "${miss[@]}"

  say "GNOME alapbeállítások (dconf) és billentyűparancsok"
  put_file bin/open-terminal /usr/local/bin/open-terminal
  chmod +x /usr/local/bin/open-terminal

  mkdir -p /etc/dconf/profile /etc/dconf/db/local.d /etc/dconf/db/gdm.d
  # Rendszerszintű ALAPÉRTÉKEK: a felhasználó saját módosításai (és egy megtartott /home beállításai) felülírják
  printf 'user-db:user\nsystem-db:local\n' > /etc/dconf/profile/user
  put_file gnome/00-bluelight.dconf /etc/dconf/db/local.d/00-bluelight
  # Háttérkép (a letöltött Wallpaper.jpg; világos és sötét módhoz is)
  if [[ -f $pic_dir/Wallpaper.jpg ]]; then
    cat >> /etc/dconf/db/local.d/00-bluelight <<WPCONF

[org/gnome/desktop/background]
picture-options='zoom'
picture-uri='file://$pic_dir/Wallpaper.jpg'
picture-uri-dark='file://$pic_dir/Wallpaper.jpg'
WPCONF
  fi

  # GDM bejelentkező képernyő: numlock alapból BE
  put_file gnome/gdm-profile /etc/dconf/profile/gdm
  put_file gnome/gdm-01-numlock /etc/dconf/db/gdm.d/01-numlock
  install_max_refresh
  # Külső: ikon (Reversal-dark > Tela-dark > Papirus-Dark), GTK/shell-téma, betűtípusok
  local ui_sz=10 doc_sz=10 mono_sz=10   # betűméretek (pt) – itt állítható
  GN_ICON=Papirus-Dark
  [[ -d /usr/share/icons/Tela-dark    ]] && GN_ICON=Tela-dark
  [[ -d /usr/share/icons/Reversal-dark ]] && GN_ICON=Reversal-dark
  {
    echo "[org/gnome/desktop/interface]"
    echo "icon-theme='$GN_ICON'"
    if [[ -d /usr/share/themes/Win12X-Fantasy-Dark-Compact ]]; then
      echo "gtk-theme='Win12X-Fantasy-Dark-Compact'"
    fi
    fc-list 2>/dev/null | grep -qi oxanium && echo "font-name='Oxanium @wght=400 $ui_sz'"
    fc-list 2>/dev/null | grep -qi 'JetBrains Mono' && echo "document-font-name='JetBrains Mono Light @wght=300 $doc_sz'"
    fc-list 2>/dev/null | grep -qi 'Fira Code' && echo "monospace-font-name='Fira Code $mono_sz'"
    if [[ -d /usr/share/themes/Win12X-Fantasy-Dark-Compact ]]; then
      printf "\n[org/gnome/shell/extensions/user-theme]\nname='Win12X-Fantasy-Dark-Compact'\n"
    fi
  } > /etc/dconf/db/local.d/10-look
  dconf update || warn "dconf update nem sikerült – a GNOME alapbeállítások nem lépnek életbe."

  # Qt-programok (KeePassXC, qBittorrent, Okular, Kdenlive...) sötét témája: Kvantum MateriaDark
  local h="/home/$I_USER"
  grep -q '^QT_STYLE_OVERRIDE=' /etc/environment 2>/dev/null || printf 'QT_STYLE_OVERRIDE=kvantum\nQT_QPA_PLATFORMTHEME=gtk3\n' >> /etc/environment
  mkdir -p "$h/.config/Kvantum"
  [[ $I_HOME_NEW == 1 || ! -e $h/.config/Kvantum/kvantum.kvconfig ]] && printf '[General]\ntheme=MateriaDark\n' > "$h/.config/Kvantum/kvantum.kvconfig"
  [[ $I_HOME_NEW == 1 || ! -e $h/.config/kdeglobals ]] && printf '[Icons]\nTheme=%s\n' "$GN_ICON" > "$h/.config/kdeglobals"
  return 0
}
