# shellcheck shell=bash
# Firefox: Adblock Plus, uBlock Origin, Dark Reader (szabályzatfájl; az első indításkor települnek, letilthatók)
firefox_addons() {
  local d=/usr/lib/firefox/distribution
  mkdir -p "$d"
  put_file firefox/policies.json "$d/policies.json"
}

# qBittorrent alapbeállítások (új home-nál, vagy ha még nincs konfig): oldalsáv elrejtve, letöltés közben dupla kattintás =
# célkönyvtár megnyitása, a .torrent fájl törlése a hozzáadás után (megszakított hozzáadásnál is)
qbittorrent_setup() {
  local f="/home/$I_USER/.config/qBittorrent/qBittorrent.conf"
  [[ $I_HOME_NEW == 1 || ! -e $f ]] || return 0
  mkdir -p "$(dirname "$f")"
  put_file qbittorrent/qBittorrent.conf "$f"
  chown -R "$I_USER:$I_USER" "/home/$I_USER/.config/qBittorrent" 2>/dev/null
}

# set-max-refresh: a legnagyobb elérhető képfrissítés (pl. 144 Hz) az aktuális felbontáson
install_max_refresh() {
  put_file bin/set-max-refresh /usr/local/bin/set-max-refresh
  chmod +x /usr/local/bin/set-max-refresh
  mkdir -p /etc/xdg/autostart
  put_file xdg/set-max-refresh.desktop /etc/xdg/autostart/set-max-refresh.desktop
}

# Profilkép: ~/.face (Whisker menü, Mugshot) + AccountsService (bejelentkező képernyő)
set_avatar() {
  local img=$1 h="/home/$I_USER"
  [[ -f $img ]] || return 0
  if [[ $I_HOME_NEW == 1 || ! -e $h/.face ]]; then
    cp -f "$img" "$h/.face"
    chown "$I_USER:$I_USER" "$h/.face"; chmod 644 "$h/.face"
  fi
  mkdir -p /var/lib/AccountsService/users /var/lib/AccountsService/icons
  chmod 755 /var/lib/AccountsService /var/lib/AccountsService/icons; chmod 700 /var/lib/AccountsService/users
  cp -f "$img" "/var/lib/AccountsService/icons/$I_USER"; chmod 644 "/var/lib/AccountsService/icons/$I_USER"
  printf '[User]\nIcon=/var/lib/AccountsService/icons/%s\n' "$I_USER" > "/var/lib/AccountsService/users/$I_USER"
  chmod 600 "/var/lib/AccountsService/users/$I_USER"
}

# Audacious Winamp-skin: a repó Skins/*.wsz fájljai -> ~/.local/share/audacious/Skins + [skins] skin=
audacious_skin() {
  local h="/home/$I_USER" src=/tmp/repo-src f skin="" cfg dir
  local -a files=()
  rm -rf "$src"; mkdir -p "$src"
  if ! { curl -fsSL -o /tmp/repo-src.tar.gz "https://github.com/${I_GH_USER}/${I_GH_REPO}/archive/refs/heads/${I_GH_BRANCH}.tar.gz" \
         && tar -xzf /tmp/repo-src.tar.gz -C "$src" --strip-components=1; }; then
    warn "A repó letöltése nem sikerült, az Audacious skin kimarad."; rm -rf "$src" /tmp/repo-src.tar.gz; return 0
  fi
  shopt -s nullglob
  files=("$src/Winamp Skins"/*.wsz "$src/Winamp Skins"/*.zip "$src"/Skins/*.wsz "$src"/Skins/*.zip)
  shopt -u nullglob
  if (( ${#files[@]} == 0 )); then
    say "Nincs "Winamp Skins/*.wsz" a GitHub-repóban, az Audacious skin kimarad."
    rm -rf "$src" /tmp/repo-src.tar.gz; return 0
  fi
  dir="$h/.local/share/audacious/Skins"
  mkdir -p "$dir"
  for f in "${files[@]}"; do cp -f "$f" "$dir/"; [[ ${f##*/} == "$I_AUD_SKIN" ]] && skin=${f##*/}; done
  [[ -n $skin ]] || skin=${files[0]##*/}
  cfg="$h/.config/audacious/config"
  if [[ $I_HOME_NEW == 1 ]] || ! grep -q '^skin=' "$cfg" 2>/dev/null; then
    ini_set "$cfg" skins skin "$dir/$skin"
  fi
  chown -R "$I_USER:$I_USER" "$h/.local/share/audacious" "$h/.config/audacious"
  say "Audacious skin: $skin"
  rm -rf "$src" /tmp/repo-src.tar.gz
}

# GLava (hangvizualizáló): minden asztali környezetben; a ksuperkey csak XFCE-hez kell
glava_setup() {
  local h="/home/$I_USER"
  has glava || return 0
  mkdir -p "$h/.config/autostart" "$h/.local/bin"
  autostart() {
    local f="$h/.config/autostart/$1.desktop"
    if [[ -e $f && $I_HOME_NEW != 1 ]]; then cat >/dev/null; else cat > "$f"; fi
  }
  mkdir -p "$h/.config/glava"
  cp -rn /etc/xdg/glava/. "$h/.config/glava/" 2>/dev/null || true
  # Sötét ("feketés") színek: sima GLSL kifejezés (a GLava @fg: kötése nélkül), csak ha a sor egysoros;
  # az eredeti fájl .orig néven megmarad. A saját módosításodat nem írjuk felül.
  local gd="$h/.config/glava" gf expr
  if [[ $I_HOME_NEW == 1 || ! -e $gd/.bluelight-dark ]]; then
    for gf in bars radial graph; do
      [[ -f $gd/$gf.glsl ]] || continue
      grep -q '^#define COLOR .*[^\\]$' "$gd/$gf.glsl" || continue
      grep -q '^#define GRADIENT' "$gd/$gf.glsl" || continue
      expr='d'; [[ $gf == graph ]] && expr='pos'
      cp --update=none "$gd/$gf.glsl" "$gd/$gf.glsl.orig"
      sed -i -E "s|^#define COLOR .*|#define COLOR mix(#222222, #3c3c3c, clamp($expr / GRADIENT, 0, 1))|" "$gd/$gf.glsl"
    done
    touch "$gd/.bluelight-dark"
  fi
  put_file bin/glava-start "$h/.local/bin/glava-start"
  chmod +x "$h/.local/bin/glava-start"
  autostart glava <<EOF
[Desktop Entry]
Type=Application
Name=GLava
Exec=$h/.local/bin/glava-start
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
EOF
  [[ $I_DE == xfce ]] && command -v ksuperkey >/dev/null 2>&1 && autostart ksuperkey <<EOF
[Desktop Entry]
Type=Application
Name=KSuperKey
Exec=ksuperkey
Hidden=false
NoDisplay=false
X-GNOME-Autostart-enabled=true
EOF
  return 0
}
