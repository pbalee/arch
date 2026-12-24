# shellcheck shell=bash
phase2() {
  say "Csomagadatbázis frissítése"
  pacman -Sy --noconfirm

  runuser -l "$I_USER" -c "LANG=$I_LOCALE xdg-user-dirs-update" 2>/dev/null

  say "GitHub képek letöltése a lokalizált felhasználói mappába"
  local pic_dir
  pic_dir=$(runuser -l "$I_USER" -c "xdg-user-dir PICTURES" 2>/dev/null)
  [[ -n $pic_dir ]] || pic_dir="/home/$I_USER/Képek"
  mkdir -p "$pic_dir"; chown "$I_USER:$I_USER" "$pic_dir"
  dl_pic "$pic_dir" Avatar.png
  dl_pic "$pic_dir" Wallpaper.jpg
  dl_pic "$pic_dir" menu.png

  PROFILE_RESTORED=0
  if has profile && [[ $I_DE == xfce && $I_HOME_NEW == 1 ]]; then
    say "XFCE profil visszatöltése"
    if curl -fsSL -o /tmp/xfce-backup.tar.gz "$I_XFCE_URL" && tar -xzf /tmp/xfce-backup.tar.gz -C "/home/$I_USER"; then
      PROFILE_RESTORED=1
    else
      warn "Az XFCE profil letöltése/kicsomagolása nem sikerült."
    fi
    rm -f /tmp/xfce-backup.tar.gz
  fi

  set_avatar "$pic_dir/Avatar.png"

  if has flatpak; then
    flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo || true
  fi

  need_aur && aur_build
  [[ $I_DE == gnome ]] && install_gnome_look
  [[ $I_DE == kde   ]] && install_kde_look
  [[ $I_DE == gnome ]] && gnome_setup "$pic_dir"
  remove_unneeded
  [[ $I_DE == xfce ]] && xfce_user_setup "$pic_dir"
  [[ $I_DE != none ]] && glava_setup
  audacious_skin
  firefox_addons
  qbittorrent_setup
  godot_android_setup
  has terep2 && install_terep2
  has solidcraft && install_solidcraft
  has wxscreensaver && install_wxscreensaver
  has flipclock && install_flipclock
  has eszterga && install_eszterga
  has gamepad && install_gamepad
  has hanabi && install_hanabi
  has autoupdate && setup_autoupdate
  fix_home_owner
}
