# shellcheck shell=bash
# <xfce4-panel.xml> <ikon-útvonal>: a Whisker menü gomb ikonja (xfconf-ban van, nem rc-fájlban)
set_whisker_icon() {
  local x=$1 icon=$2 tmp
  [[ -f $x ]] || return 0
  tmp=$(mktemp)
  if awk -v icon="$icon" '
       /<property name="plugin-[0-9]+" type="string" value="whiskermenu"/ { inw=1; print; next }
       inw && /<property name="plugin-[0-9]+"/ { inw=0 }
       inw && /name="button-icon"/ { sub(/value="[^"]*"/, "value=\"" icon "\""); seen=1 }
       { print }
       END { exit seen ? 0 : 3 }' "$x" > "$tmp"; then
    cat "$tmp" > "$x"
  else
    # nincs még button-icon: beszúrjuk (önzáró és gyerekes plugin-bejegyzés is lehet)
    if grep -qE '<property name="plugin-[0-9]+" type="string" value="whiskermenu"/>' "$x"; then
      sed -i -E 's|(<property name="plugin-[0-9]+" type="string" value="whiskermenu")/>|\1>\n      <property name="button-icon" type="string" value="'"$icon"'"/>\n    </property>|' "$x"
    else
      sed -i -E '/<property name="plugin-[0-9]+" type="string" value="whiskermenu">/a\      <property name="button-icon" type="string" value="'"$icon"'"/>' "$x"
    fi
  fi
  rm -f "$tmp"
}

# <xml> <csatorna> <szülő-property> <kulcs> <érték>: string típusú xfconf-beállítás fájlban
set_xfconf_string() {
  local x=$1 ch=$2 parent=$3 key=$4 val=$5
  if [[ ! -f $x ]]; then
    printf '<?xml version="1.0" encoding="UTF-8"?>\n\n<channel name="%s" version="1.0">\n  <property name="%s" type="empty">\n    <property name="%s" type="string" value="%s"/>\n  </property>\n</channel>\n' \
      "$ch" "$parent" "$key" "$val" > "$x"
  elif grep -q "name=\"$key\" type=\"string\"" "$x"; then
    sed -i -E "s#(name=\"$key\" type=\"string\" value=\")[^\"]*\"#\1$val\"#" "$x"
  elif grep -q "<property name=\"$parent\" type=\"empty\">" "$x"; then
    sed -i -E "/<property name=\"$parent\" type=\"empty\">/a\\    <property name=\"$key\" type=\"string\" value=\"$val\"/>" "$x"
  else
    sed -i "s#</channel>#  <property name=\"$parent\" type=\"empty\">\n    <property name=\"$key\" type=\"string\" value=\"$val\"/>\n  </property>\n</channel>#" "$x"
  fi
}

# <xfce4-desktop.xml> <kép>: minden monitor / munkaterület háttere erre a képre
set_wallpaper_xml() {
  local x=$1 img=$2
  [[ -f $x ]] || return 1
  sed -i -E 's#(name="(last-image|image-path)" type="string" value=")[^"]*"#\1'"$img"'"#g' "$x"
}

# <thunar.xml>: a rejtett fájlok alapból ne látszódjanak
thunar_hidden_off() {
  local x=$1
  [[ -f $x ]] || return 0
  if grep -q 'name="last-show-hidden"' "$x"; then
    sed -i -E 's#(name="last-show-hidden" type="bool" value=")true"#\1false"#' "$x"
  else
    sed -i 's#</channel>#  <property name="last-show-hidden" type="bool" value="false"/>\n</channel>#' "$x"
  fi
}

# ini_set <fájl> <[szakasz]> <kulcs> <érték>
ini_set() {
  local f=$1 sec=$2 key=$3 val=$4 tmp
  mkdir -p "$(dirname "$f")"; [[ -f $f ]] || : > "$f"
  tmp=$(mktemp)
  awk -v sec="$sec" -v key="$key" -v val="$val" '
    BEGIN { insec=0; done=0 }
    /^\[/ { if (insec && !done) { print key "=" val; done=1 } insec = ($0 == "[" sec "]"); print; next }
    insec && index($0, key "=") == 1 { print key "=" val; done=1; next }
    { print }
    END { if (!done) { if (!insec) print "[" sec "]"; print key "=" val } }' "$f" > "$tmp" && cat "$tmp" > "$f"
  rm -f "$tmp"
}

xfce_user_setup() {
  local pic_dir=$1 h="/home/$I_USER" rc xml="/home/$I_USER/.config/xfce4/xfconf/xfce-perchannel-xml"
  mkdir -p "$h/.config/autostart" "$xml" "$h/.local/bin"

  # autostart <név> <stdin: .desktop tartalom> – új home-nál felülírjuk (a profilból származó régit is),
  # meglévő home-nál a felhasználó fájlját nem bántjuk
  autostart() {
    local f="$h/.config/autostart/$1.desktop"
    if [[ -e $f && $I_HOME_NEW != 1 ]]; then cat >/dev/null; else cat > "$f"; fi
  }

  if [[ $I_HOME_NEW == 1 ]]; then
    # Profil nélkül az alap panel "Alkalmazások" menüje helyett Whisker menü kerül a panelre
    if [[ ! -f $xml/xfce4-panel.xml && -f /etc/xdg/xfce4/panel/default.xml ]]; then
      sed 's/value="applicationsmenu"/value="whiskermenu"/' /etc/xdg/xfce4/panel/default.xml > "$xml/xfce4-panel.xml"
    fi
    # A Whisker menü gombjának ikonja: ~/Képek/menu.png (a panel-beállításban)
    [[ -f $pic_dir/menu.png ]] && set_whisker_icon "$xml/xfce4-panel.xml" "$pic_dir/menu.png"
    # Thunar: rejtett fájlok alapból rejtve
    thunar_hidden_off "$xml/thunar.xml"

    # Háttérkép: a profil (régi gépről származó) beállítását átírjuk, és első belépéskor
    # még egyszer, a tényleges monitorokra is beállítjuk (a chrootban nincs D-Bus / xfconf).
    if [[ -f $pic_dir/Wallpaper.jpg ]]; then
      set_wallpaper_xml "$xml/xfce4-desktop.xml" "$pic_dir/Wallpaper.jpg" || true
      put_file bin/set-wallpaper-once "$h/.local/bin/set-wallpaper-once"
      chmod +x "$h/.local/bin/set-wallpaper-once"
      autostart set-wallpaper-once <<EOF
[Desktop Entry]
Type=Application
Name=Háttérkép beállítása (egyszeri)
Exec=$h/.local/bin/set-wallpaper-once "$pic_dir/Wallpaper.jpg"
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
EOF
    fi
  fi

  # Gyorsbillentyűk (mint GNOME alatt): Super+T terminál, Super+E saját mappa, Super+D asztal – első belépéskor, xfconf-fal
  put_file bin/open-terminal /usr/local/bin/open-terminal
  chmod +x /usr/local/bin/open-terminal
  put_file bin/xfce-shortcuts-once "$h/.local/bin/xfce-shortcuts-once"
  chmod +x "$h/.local/bin/xfce-shortcuts-once"
  autostart xfce-shortcuts-once <<EOF
[Desktop Entry]
Type=Application
Name=Gyorsbillentyűk beállítása (egyszeri)
Exec=$h/.local/bin/xfce-shortcuts-once
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
EOF

  # Sötét téma: GTK + ablakkeret + ikonok + Qt/Kvantum (új home-nál a profil régi beállítását is felülírja)
  if [[ -n $GTK_THEME ]]; then
    if [[ $I_HOME_NEW == 1 || ! -e $xml/xsettings.xml ]]; then
      set_xfconf_string "$xml/xsettings.xml" xsettings Net ThemeName "$GTK_THEME"
      set_xfconf_string "$xml/xsettings.xml" xsettings Net IconThemeName "$ICON_THEME"
    fi
    if [[ $I_HOME_NEW == 1 || ! -e $xml/xfwm4.xml ]]; then
      set_xfconf_string "$xml/xfwm4.xml" xfwm4 general theme "$WM_THEME"
    fi
    mkdir -p "$h/.config/gtk-3.0" "$h/.config/gtk-4.0" "$h/.config/Kvantum"
    if [[ $I_HOME_NEW == 1 || ! -e $h/.config/gtk-3.0/settings.ini ]]; then
      printf '[Settings]\ngtk-theme-name=%s\ngtk-icon-theme-name=%s\ngtk-application-prefer-dark-theme=1\n' "$GTK_THEME" "$ICON_THEME" > "$h/.config/gtk-3.0/settings.ini"
    fi
    if [[ $I_HOME_NEW == 1 || ! -e $h/.config/gtk-4.0/settings.ini ]]; then
      printf '[Settings]\ngtk-application-prefer-dark-theme=1\n' > "$h/.config/gtk-4.0/settings.ini"
    fi
    if [[ -n $KV_THEME && ( $I_HOME_NEW == 1 || ! -e $h/.config/Kvantum/kvantum.kvconfig ) ]]; then
      printf '[General]\ntheme=%s\n' "$KV_THEME" > "$h/.config/Kvantum/kvantum.kvconfig"
    fi
    # KDE/KF6 programok (Okular) ikontémája
    if [[ $I_HOME_NEW == 1 || ! -e $h/.config/kdeglobals ]]; then
      printf '[Icons]\nTheme=%s\n' "$ICON_THEME" > "$h/.config/kdeglobals"
    fi
  fi

  if has screensaver && command -v xscreensaver >/dev/null 2>&1; then
    autostart xscreensaver <<EOF
[Desktop Entry]
Type=Application
Name=XScreenSaver
Exec=xscreensaver -no-splash
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
EOF
    # Képernyővédő: GL Matrix, 10 perc után indul, a zárolás (jelszó) a képernyővédő indulása után 30 perccel
    if [[ $I_HOME_NEW == 1 || ! -e $h/.xscreensaver ]]; then
      put_file xfce/xscreensaver "$h/.xscreensaver"
    fi
    # XFCE energiakezelő: minden automatikus kikapcsolás / alvás TILTVA
    rc="$xml/xfce4-power-manager.xml"
    if [[ $I_HOME_NEW == 1 || ! -e $rc ]]; then
      put_file xfce/panel-menu.xml "$rc"
    fi
  fi
}
