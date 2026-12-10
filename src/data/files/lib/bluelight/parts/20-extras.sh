# shellcheck shell=bash
# wxscreensaver: a saját GitHub-tárolóból, makepkg-gal (PKGBUILD)
install_wxscreensaver() {
  local AURENV='export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=60;'
  say "wxscreensaver (GitHub, makepkg)"
  # GNOME-on kívül a swayidle kell az inaktivitás-figyeléshez
  pacman -Q gnome-shell >/dev/null 2>&1 || pacman -S --needed --noconfirm swayidle >/dev/null 2>&1
  builder_up
  runuser -l builder -c "$AURENV rm -rf /tmp/wxscreensaver && cd /tmp && timeout 180 git clone --depth 1 https://github.com/${I_GH_USER}/wxscreensaver.git && cd wxscreensaver && makepkg -si --noconfirm" \
    || warn "A wxscreensaver telepítése nem sikerült."
  builder_down
}

# Flip óra: lapozós óra képernyőkímélő hack (wxscreensaver / xscreensaver) és önálló program – a saját GitHub-tárolóból, makepkg-gal
install_flipclock() {
  local AURENV='export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=60;'
  say "Flip óra (GitHub, makepkg)"
  builder_up
  runuser -l builder -c "$AURENV rm -rf /tmp/flipclock-hack && cd /tmp && timeout 180 git clone --depth 1 https://github.com/${I_GH_USER}/flipclock-hack.git && cd flipclock-hack && makepkg -si --noconfirm" \
    || warn "A Flip óra telepítése nem sikerült."
  builder_down
}

# Godot Android-exporthoz: SDK-csomagok (platform, build-tools, NDK, CMake), licencek, debug keystore, szerkesztő-beállítások
godot_android_setup() {
  local h="/home/$I_USER" jdk=/usr/lib/jvm/java-17-openjdk sdk=/opt/android-sdk sm v f ks
  sm=$sdk/cmdline-tools/latest/bin/sdkmanager
  has devtools || has androidsdk || return 0
  say "Godot: Android SDK / Java beállítás"
  printf 'export ANDROID_HOME=%s\nexport ANDROID_SDK_ROOT=%s\n' "$sdk" "$sdk" > /etc/profile.d/android-sdk.sh
  if [[ -x $sm ]]; then
    yes | JAVA_HOME=$jdk timeout 300 "$sm" --sdk_root="$sdk" --licenses >/dev/null 2>&1
    echo "  (Android SDK-csomagok letöltése – az NDK nagy, percekig tarthat)"
    JAVA_HOME=$jdk timeout 3600 "$sm" --sdk_root="$sdk" "platforms;android-35" "build-tools;35.0.1" "build-tools;34.0.0" \
        "cmake;3.10.2.4988404" "ndk;28.1.13356709" "platform-tools" 2>&1 | tr '\r' '\n' | awk '!/^\[=/ || NR%20==0'
    (( PIPESTATUS[0] == 0 )) || warn "Az Android SDK-csomagok egy része nem települt (sdkmanager)."
  else
    warn "Az sdkmanager nem található – az Android SDK-csomagokat kézzel kell telepíteni."
  fi
  if getent group sdkusers >/dev/null; then
    chgrp -R sdkusers "$sdk" 2>/dev/null; chmod -R g+w "$sdk" 2>/dev/null
    usermod -aG sdkusers "$I_USER" 2>/dev/null
  fi
  ks="$h/.local/share/godot/keystores/debug.keystore"
  if [[ ! -e $ks ]]; then
    mkdir -p "$(dirname "$ks")"
    if "$jdk/bin/keytool" -keyalg RSA -genkeypair -alias androiddebugkey -keypass android -keystore "$ks" \
         -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999 -deststoretype pkcs12 \
         >>/var/log/arch-install-godot.log 2>&1; then
      chown -R "$I_USER:$I_USER" "$h/.local/share/godot" 2>/dev/null
    else
      warn "A Godot debug keystore létrehozása nem sikerült (részletek: /var/log/arch-install-godot.log)."
    fi
  fi
  mkdir -p "$h/.config/godot"
  for v in 4 4.3 4.4 4.5 4.6; do
    f="$h/.config/godot/editor_settings-$v.tres"
    [[ -e $f ]] && continue
    cat > "$f" <<GEOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$jdk"
export/android/android_sdk_path = "$sdk"
export/android/debug_keystore = "$ks"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
GEOF
  done
  chown -R "$I_USER:$I_USER" "$h/.config/godot" "$h/.local/share/godot" 2>/dev/null
  return 0
}

# Terep2 (Godot, Linux): a Google Drive-ról -> /opt/terep2. Ha a letöltött mappában nincsenek meg az eredeti
# adatfájlok (.PCX), azokat a GitHub-repóból pótolja (a Godot-változat az exe mellől olvassa őket).
install_terep2() {
  local gid=11q6sYZ39WIHwkniY0DPoelaIKVqbR13L tmp bin
  local url="https://github.com/${I_GH_USER}/Terep2/archive/refs/heads/main.tar.gz"
  say "Terep2"
  tmp=$(mktemp -d)
  if pacman -S --needed --noconfirm python-pip >/dev/null 2>&1 \
     && python -m venv "$tmp/venv" && timeout 300 "$tmp/venv/bin/pip" -q install gdown >/dev/null 2>&1 \
     && timeout 900 "$tmp/venv/bin/gdown" --folder "https://drive.google.com/drive/folders/$gid" -O "$tmp/gd" >/dev/null 2>&1; then
    bin=$(find "$tmp/gd" -type f -name '*.x86_64' | sort -V | tail -n1)   # több verzió esetén a legmagasabb verziószámú
    if [[ -n $bin ]]; then
      mkdir -p /opt/terep2
      cp -rf "$(dirname "$bin")/." /opt/terep2/
      bin=/opt/terep2/$(basename "$bin")
      chmod +x "$bin" /opt/terep2/*.sh 2>/dev/null
      local sh; sh=$(find /opt/terep2 -maxdepth 1 -type f -name '*.sh' | sort -V | tail -n1)
      [[ -n $sh ]] && bin=$sh   # a legfrissebb .sh indító, ha van ilyen
      if [[ -z $(find /opt/terep2 -maxdepth 1 -iname '*.pcx' | head -n1) ]] \
         && curl -fsSL -o "$tmp/t.tgz" "$url"; then
        tar -xzf "$tmp/t.tgz" -C /opt/terep2 --strip-components=2 --skip-old-files --wildcards '*/terep2/*' \
          || warn "Az eredeti Terep2 adatfájlok pótlása nem sikerült."
      fi
      local runner=''; [[ $bin == *.sh ]] && runner='bash '
      cat > /usr/share/applications/terep2.desktop <<TEOF
[Desktop Entry]
Type=Application
Name=Terep2
Comment=Terepjáró
Exec=sh -c 'cd /opt/terep2 && exec $runner"$bin"'
Icon=applications-games
Terminal=false
Categories=Game;
TEOF
      say "Terep2 (Godot, Linux) telepítve"
    else
      warn "A Drive-mappában nincs .x86_64 fájl."
    fi
  else
    warn "A Terep2 nem tölthető le a Google Drive-ról (megosztás: 'bárki, akinek megvan a link')."
  fi
  chmod -R a+rX /opt/terep2 2>/dev/null
  rm -rf "$tmp"
}

# SolidCraft: GitHub release AppImage, SHA256 ellenőrzéssel
install_solidcraft() {
  local base=$I_SC_URL app=/opt/solidcraft/solidcraft.AppImage sums=/tmp/solidcraft.sums h
  say "SolidCraft telepítése (AppImage)"
  mkdir -p /opt/solidcraft
  if ! curl -fsSL -o "$app" "$base/solidcraft-linux-x86_64.AppImage"; then
    warn "A SolidCraft letöltése nem sikerült."; rm -f "$app"; return 0
  fi
  if curl -fsSL -o "$sums" "$base/SHA256SUMS.txt"; then
    h=$(sha256sum "$app" | cut -d' ' -f1)
    if ! grep -q "$h" "$sums"; then
      warn "A SolidCraft ellenőrzőösszege NEM egyezik, nem telepítem."; rm -f "$app" "$sums"; return 0
    fi
  else
    warn "Az ellenőrzőösszeg-fájl nem érhető el, ellenőrzés nélkül telepítem."
  fi
  rm -f "$sums"
  chmod 755 "$app"
  ln -sf "$app" /usr/local/bin/solidcraft
  cat > /usr/share/applications/solidcraft.desktop <<EOF
[Desktop Entry]
Type=Application
Name=SolidCraft
Comment=Parametrikus 3D CAD
Exec=$app %F
Icon=applications-engineering
Terminal=false
Categories=Graphics;Engineering;
EOF
}
