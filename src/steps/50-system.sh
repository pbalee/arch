# shellcheck shell=bash
# 5. lépés: az új rendszer beállítása chroot-ban. A chroot-szkriptek a src/chroot/ alatt VALÓDI fájlok;
# ide csak bemásoljuk őket és átadjuk a beállításokat (printf %q – biztonságosan idézett).

CHROOT_DIR=/root/bluelight-chroot

write_chroot_env() {   # write_chroot_env <cél fájl>
  local out=$1 k
  {
    echo 'declare -gA CFG=()'
    for k in $(printf '%s\n' "${!CFG[@]}" | sort); do
      [[ $k =~ ^[A-Z][A-Z0-9_]*$ ]] || continue
      printf 'CFG[%s]=%q\n' "$k" "${CFG[$k]}"
    done
  } >"$out"
  chmod 600 "$out"
}

step_system() {
  step "Rendszerbeállítás (chroot)"
  local dest="/mnt$CHROOT_DIR"
  if (( BL_DRY )); then
    echo "DRY: másolás $dest alá: lib/ chroot/ data/files/; env-fájl; arch-chroot /mnt bash $CHROOT_DIR/main.sh"
    return 0
  fi
  mkdir -p "$dest/lib" "$dest/chroot" "$dest/data"
  cp "$BL_SRC"/lib/00-core.sh "$BL_SRC"/lib/10-config.sh "$dest/lib/"
  cp "$BL_SRC"/chroot/*.sh "$dest/chroot/"
  cp -r "$BL_SRC"/data/files "$dest/data/"
  write_chroot_env "$dest/env.sh"

  # az os-prober/lsblk-nak kell a udev-adatbázis a chroot-ban
  mkdir -p /mnt/udev-host
  mountpoint -q /mnt/udev-host || mount --bind /run/udev /mnt/udev-host

  local rc=0
  arch-chroot /mnt env BL_LOG=/var/log/bluelight-chroot.log BL_WARN=/var/log/bluelight-warnings.txt \
      bash "$CHROOT_DIR/chroot/main.sh" || rc=$?
  umount /mnt/udev-host 2>/dev/null || true
  rmdir /mnt/udev-host 2>/dev/null || true
  rm -f "$dest/env.sh"          # a jelszó-hash ne maradjon a lemezen
  (( rc == 0 )) || die "A rendszerbeállítás (chroot) hibával állt le (kód: $rc). Napló: /mnt/var/log/bluelight-chroot.log"
  rm -rf "/mnt$CHROOT_DIR"
}
