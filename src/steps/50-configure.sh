# shellcheck shell=bash
# Napló a célrendszerre: olvasható (vezérlőkódok és folyamatjelzők nélküli) változat + a nyers napló tömörítve
save_logs() {
  mkdir -p /mnt/var/log
  clean_log "$LOG_FILE" /mnt/var/log/arch-install.log
  gzip -c "$LOG_FILE" > /mnt/var/log/arch-install.raw.log.gz 2>/dev/null || true
}

configure_system() {
  write_chroot_script
  step "Chroot fázis 1"
  pbar 46 "Chroot fázis 1: alapbeállítások, GRUB"
  must mkdir -p /mnt/udev-host
  mount --bind /run/udev /mnt/udev-host 2>/dev/null || true
  run_logged env PROG_BASE=46 PROG_RANGE=14 PROG_K=6 PROG_ROWS=${PROG_ROWS:-} PROG_COLS=${PROG_COLS:-} arch-chroot /mnt /root/bluelight-chroot/main.sh phase1 || P1_FAIL=1
  umount /mnt/udev-host 2>/dev/null || true
  rmdir /mnt/udev-host 2>/dev/null || true

  if [[ ${P1_FAIL:-0} == 1 ]]; then
    warn "A fázis 1 hibával állt le (lásd fent / $LOG_FILE) – GRUB vagy alapbeállítás hiányos lehet."
    prog_end
    yn "Hiba" "A rendszerkonfiguráció hibát jelzett.\n\nMégis folytassam (felhasználó, jelszó, AUR)?" || { save_logs; die "Megszakítva. Napló: $LOG_FILE"; }
  fi

  step "Jelszavak beállítása"
  printf '%s:%s\n' root "$ROOTPW"        | arch-chroot /mnt chpasswd
  printf '%s:%s\n' "$USERNAME_" "$USERPW" | arch-chroot /mnt chpasswd
  # Samba: a hálózati belépés ugyanazzal a felhasználónévvel/jelszóval (Windows-ról: \\gépnév\Nyilvános)
  if has samba; then
    printf '%s\n%s\n' "$USERPW" "$USERPW" | arch-chroot /mnt smbpasswd -a -s "$USERNAME_" >/dev/null 2>&1 \
      && ok "Samba-jelszó beállítva ($USERNAME_)." || warn "A Samba-jelszó beállítása nem sikerült – utólag: sudo smbpasswd -a $USERNAME_"
  fi

  step "Chroot fázis 2 (AUR, profilok, Képek)"
  pbar 62 "Chroot fázis 2: AUR, témák, profilok"
  run_logged env PROG_BASE=62 PROG_RANGE=36 PROG_K=16 PROG_ROWS=${PROG_ROWS:-} PROG_COLS=${PROG_COLS:-} arch-chroot /mnt /root/bluelight-chroot/main.sh phase2 || warn "A fázis 2 figyelmeztetéssel zárult (AUR/profil), lásd $LOG_FILE"

  rm -rf /mnt/root/install.env /mnt/root/bluelight-chroot
  save_logs
  [[ -s $WARN_FILE ]] && cat "$WARN_FILE" >> /mnt/var/log/arch-install-warnings.txt
  return 0
}
