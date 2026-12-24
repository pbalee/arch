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

# Xbox One / Series vezérlő Bluetooth-on: a Bluetooth ERTM funkcióját ki kell kapcsolni, különben a párosítás megakad
# (a vezérlő csatlakozik-bontja a kapcsolatot). A beállítás újraindítás nélkül is érvénybe lép, ha a modul már be van töltve.
install_gamepad() {
  say "Xbox vezérlő: Bluetooth-beállítás (ERTM kikapcsolva)"
  mkdir -p /etc/modprobe.d
  printf '%s\n' '# Bluelight: Xbox One / Series vezérlő Bluetooth-os párosításához' 'options bluetooth disable_ertm=1' > /etc/modprobe.d/xbox-bluetooth.conf
  if [[ -w /sys/module/bluetooth/parameters/disable_ertm ]]; then echo 1 > /sys/module/bluetooth/parameters/disable_ertm; fi
  systemctl enable bluetooth >/dev/null 2>&1 || true
}

# Eszterga CNC Editor: a saját GitHub-kiadás („legujabb”) kész Arch-csomagja, pacman -U-val (nem kell hozzá építés).
# A csomag nincs aláírva (a saját GitHub Actions fordítja), ezért előbb letöltjük, megnézzük, hogy tényleg ez a csomag-e, és helyi fájlként telepítjük.
install_eszterga() {
  local url="https://github.com/${I_GH_USER}/Eszterga/releases/download/legujabb/Eszterga-CNC-Editor-Arch.pacman" tmp f
  say "Eszterga CNC Editor (GitHub-kiadás)"
  tmp=$(mktemp -d) || { warn "Az Eszterga CNC Editor telepítése nem sikerült (nincs ideiglenes mappa)."; return 0; }
  f="$tmp/eszterga.pacman"
  if curl -fL --retry 3 --retry-delay 5 --connect-timeout 20 --max-time 900 -o "$f" "$url" \
     && (( $(stat -c %s "$f") > 1000000 )) \
     && [[ $(pacman -Qp "$f" 2>/dev/null | awk '{print $1}') == eszterga-cnc-editor ]]; then
    pacman -U --noconfirm "$f" || warn "Az Eszterga CNC Editor telepítése nem sikerült."
  else
    warn "Az Eszterga CNC Editor letöltése nem sikerült (vagy nem a várt csomag): $url"
  fi
  rm -rf "$tmp"
}

# GLava: saját PKGBUILD (files/pkgbuilds/glava), a forrás egy rögzített commit – az AUR-ból nem települ
install_glava() {
  local d=/var/tmp/builder/glava
  say "GLava (saját PKGBUILD, rögzített forrás)"
  builder_up
  rm -rf "$d"; mkdir -p "$d"
  put_file pkgbuilds/glava/PKGBUILD "$d/PKGBUILD"
  chown -R builder:builder "$d"
  runuser -l builder -c "export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=60; cd $d && timeout 1800 makepkg -si --noconfirm --needed" \
    || warn "A GLava telepítése nem sikerült."
  # Az AUR-ban is van „glava”: a yay-frissítés ne írja felül a saját (rögzített forrású) változatot
  if pacman -Qq glava >/dev/null 2>&1 && ! grep -qE '^IgnorePkg[[:space:]]*=.*\bglava\b' /etc/pacman.conf; then
    sed -i '/^\[options\]/a IgnorePkg = glava' /etc/pacman.conf
  fi
  rm -rf "$d"
  builder_down
}

# NVIDIA + Wayland: a Clapper lejátszáskor összeomlik („gstglcolorconvert.c … code should not be reached”), a GST_GL_PLATFORM=glx pedig
# „Failed to create GL context” hibát ad. Működő megoldás: a GTK OpenGL-jét kikapcsoljuk (GDK_DISABLE=gl, szoftveres rajzolás).
# Csak a Clapper indítását érinti (/usr/local/bin/clapper előbb van a PATH-ban), a Hanabit és más programokat nem.
# A szkript futáskor nézi meg, hogy NVIDIA-driver fut-e (hordozható rendszeren csak NVIDIA-s gépen kell).
clapper_nvidia_fix() {
  command -v clapper >/dev/null 2>&1 || return 0
  [[ ${I_GPU:-} == nvidia || ${I_GPU:-} == portable ]] || lsmod 2>/dev/null | grep -q '^nvidia ' || return 0
  mkdir -p /usr/local/bin
  printf '%s\n' '#!/bin/sh' '# Bluelight: NVIDIA + Wayland alatt a Clapper csak GTK-OpenGL nélkül játszik le' \
    '[ -e /proc/driver/nvidia/version ] && export GDK_DISABLE="${GDK_DISABLE:+$GDK_DISABLE,}gl"' 'exec /usr/bin/clapper "$@"' > /usr/local/bin/clapper
  chmod 755 /usr/local/bin/clapper
  say "Clapper: NVIDIA-hoz igazított indítás (GDK_DISABLE=gl, csak ha NVIDIA-driver fut)"
}

# Hanabi: élő (videó) háttérkép GNOME-ra – nincs az extensions.gnome.org-on, forrásból épül (meson + node), rendszerszinten települ.
# GNOME 50-től a 'main' ág (TypeScript, csak Wayland), régebbinél a 'javascript' ág. Telepítve lesz, de NINCS bekapcsolva.
# A kiterjesztés metadata-ja a shell-verziók között csak a hivatalosan támogatottat engedi; a gép verzióját hozzáírjuk.
install_hanabi() {
  command -v gnome-shell >/dev/null 2>&1 || return 0   # csak GNOME-on (telepítéskor és a bluelight-apps-ból is)
  local uuid=hanabi-extension@jeffshee.github.io ver branch="main" tmp built=() p
  ver=$(gnome-shell --version 2>/dev/null | grep -oE '[0-9]+' | head -1)
  [[ -n $ver ]] || { warn "A Hanabi kimarad: a GNOME Shell verziója nem állapítható meg."; return 0; }
  (( ver < 50 )) && branch="javascript"
  say "Hanabi élő háttérkép (GNOME $ver, $branch ág)"
  for p in meson nodejs npm; do pacman -Qq "$p" >/dev/null 2>&1 || built+=("$p"); done
  pacman -S --needed --noconfirm clapper meson git >/dev/null 2>&1 || { warn "A Hanabi függőségeinek telepítése nem sikerült."; return 0; }
  clapper_nvidia_fix
  [[ $branch == main ]] && { pacman -S --needed --noconfirm nodejs npm >/dev/null 2>&1 || { warn "A Hanabi-hoz kell a nodejs/npm, nem sikerült."; return 0; }; }
  tmp=$(mktemp -d)
  if timeout 180 git clone --depth 1 -b "$branch" https://github.com/jeffshee/gnome-ext-hanabi.git "$tmp/src" >/dev/null 2>&1; then
    # GNOME 51-től nincs Shell.GLSLEffect (a lekerekített sarkokhoz kellett): tartalék-javítás, nélküle a kiterjesztés nem töltődik be
    if [[ $branch == main ]]; then
      git -C "$tmp/src" apply --whitespace=nowarn "$BL_FILES/patches/hanabi-no-glsl.patch" 2>/dev/null \
        || warn "A Hanabi GNOME 51-es javítása nem alkalmazható (a forrás megváltozott) – lehet, hogy nem tölt be."
    fi
    # a használt GNOME-verzió hozzáírása a metadata-hoz (különben a shell „nem kompatibilis"-nak veszi)
    find "$tmp/src" -name 'metadata.json*' -not -path '*/node_modules/*' -exec sed -i "s/\"shell-version\": *\[/\"shell-version\": [\"$ver\", /" {} +
    ( cd "$tmp/src" || exit 1
      if [[ $branch == main ]]; then
        export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=60
        timeout 600 npm install --no-audit --no-fund && npm run build || exit 1
      fi
      meson setup .build --prefix=/usr && ninja -C .build install ) >"$tmp/build.log" 2>&1 \
      && [[ -d /usr/share/gnome-shell/extensions/$uuid ]] \
      && say "Hanabi telepítve (nincs bekapcsolva): $uuid" \
      || { warn "A Hanabi telepítése nem sikerült."; echo "--- Hanabi építési napló (utolsó 60 sor) ---"; tail -n 60 "$tmp/build.log"; }
  else
    warn "A Hanabi letöltése nem sikerült."
  fi
  rm -rf "$tmp"
  # az építéshez kellett nodejs/npm/meson eltávolítása, ha nem voltak ott előtte (nem baj, ha mást is használ: akkor marad)
  (( ${#built[@]} )) && pacman -Rns --noconfirm "${built[@]}" >/dev/null 2>&1
  glib-compile-schemas /usr/share/glib-2.0/schemas >/dev/null 2>&1 || true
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

# Dombjáró (korábban Terep2; Godot, Linux): a Google Drive-ról -> /opt/terep2. A pálya és az autó a játékba van építve.
install_terep2() {
  local gid=11q6sYZ39WIHwkniY0DPoelaIKVqbR13L tmp bin
  say "Dombjáró"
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
      local runner=''; [[ $bin == *.sh ]] && runner='bash '
      cat > /usr/share/applications/terep2.desktop <<TEOF
[Desktop Entry]
Type=Application
Name=Dombjáró
Comment=Terepjáró
Exec=sh -c 'cd /opt/terep2 && exec $runner"$bin"'
Icon=applications-games
Terminal=false
Categories=Game;
TEOF
      say "Dombjáró (Godot, Linux) telepítve"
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
    warn "A SolidCraft ellenőrzőösszeg-fájlja nem érhető el, ellenőrzés nélkül nem telepítem."; rm -f "$app" "$sums"; return 0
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
