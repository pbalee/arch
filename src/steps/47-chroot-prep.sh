# shellcheck shell=bash
# A célrendszer előkészítése a chroot-fázisokhoz: install.env, közös könyvtár, szó szerinti fájlok, chroot-modulok.
write_chroot_script() {
  local home_new=1 F=$BL_HOST_FILES
  (( USE_HOME && FORMAT_HOME == 0 )) && home_new=0
  {
    printf 'I_HOST=%q\n'  "$HOSTNAME_"
    printf 'I_USER=%q\n'  "$USERNAME_"
    printf 'I_DE=%q\n'    "$DE"
    printf 'I_GPU=%q\n'   "$GPU"
    printf 'I_EXTRAS=%q\n' "$EXTRAS"
    printf 'I_TZ=%q\n'    "$TIMEZONE"
    printf 'I_LOCALE=%q\n' "$MAIN_LOCALE"
    printf 'I_KEYMAP=%q\n' "$KEYMAP"
    printf 'I_FONT=%q\n'    "$CONSOLE_FONT"
    printf 'I_ESP=%q\n'   "$ESP_MOUNT"
    printf 'I_ESP_FORMATTED=%q\n' "$FORMAT_ESP"
    printf 'I_HOME_NEW=%q\n' "$home_new"
    printf 'I_XFCE_URL=%q\n' "$XFCE_PROFILE_URL"
    printf 'I_MIRRORS=%q\n' "$MIRROR_COUNTRIES"
    printf 'I_GRUBTHEME=%q\n' "$GRUBTHEME"
    printf 'I_BOOTMODE=%q\n' "$BOOTMODE"
    printf 'I_GRUB_DISK=%q\n' "$GRUB_DISK"
    printf 'I_KPARAMS=%q\n' "${KPARAMS:-}"
    printf 'I_GFXMODE=%q\n' "${GFXMODE:-1920x1080,auto}"
    printf 'I_DARK=%q\n' "$DARKTHEME"
    printf 'I_KDELOOK=%q\n' "$KDELOOK"
    printf 'I_AUD_SKIN=%q\n' "$AUDACIOUS_SKIN"
    printf 'I_SC_URL=%q\n' "$SOLIDCRAFT_URL"
    printf 'I_AUR_REVIEW=%q\n' "${AUR_REVIEW:-0}"
    printf 'I_GH_USER=%q\n' "$GH_USER"
    printf 'I_GH_REPO=%q\n' "$GH_REPO"
    printf 'I_GH_BRANCH=%q\n' "$GH_BRANCH"
  } > /mnt/root/install.env
  chmod 600 /mnt/root/install.env

  # Közös függvénykönyvtár, bluelight-apps, szó szerinti fájlok és a chroot-modulok a célrendszerbe
  mkdir -p /mnt/usr/local/lib/bluelight/parts /mnt/usr/local/bin /mnt/usr/share/applications \
           /mnt/usr/local/share/bluelight /mnt/root/bluelight-chroot
  cp "$F/lib/bluelight/lib.sh" /mnt/usr/local/lib/bluelight/lib.sh
  cp "$F"/lib/bluelight/parts/*.sh /mnt/usr/local/lib/bluelight/parts/
  cp "$F/bin/bluelight-apps" /mnt/usr/local/bin/bluelight-apps
  cp "$F"/applications/*.desktop /mnt/usr/share/applications/
  rm -rf /mnt/usr/local/share/bluelight/files
  cp -r "$F" /mnt/usr/local/share/bluelight/files
  cp "$BL_SRC"/chroot/*.sh /mnt/root/bluelight-chroot/
  chmod 755 /mnt/usr/local/bin/bluelight-apps /mnt/root/bluelight-chroot/main.sh
}
