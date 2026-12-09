# shellcheck shell=bash
grub_setvar() {   # grub_setvar KULCS ÉRTÉK
  if grep -q "^#\?$1=" /etc/default/grub; then sed -i "s|^#\?$1=.*|$1=$2|" /etc/default/grub
  else echo "$1=$2" >>/etc/default/grub; fi
}

cs_boot() {
  step "GRUB (UEFI)"
  grub_setvar GRUB_DISABLE_OS_PROBER false
  grub_setvar GRUB_TIMEOUT 5
  if [[ ${CFG[GPU]} == nvidia ]] && ! grep -q 'nvidia-drm.modeset' /etc/default/grub; then
    sed -i 's|^\(GRUB_CMDLINE_LINUX_DEFAULT="[^"]*\)"|\1 nvidia-drm.modeset=1 nvidia-drm.fbdev=1"|' /etc/default/grub
  fi

  mkdir -p /run/udev
  [[ -d /udev-host ]] && mount --bind /udev-host /run/udev
  # 1) rendes NVRAM-bejegyzéssel; 2) ha a firmware nem engedi, "removable" (fallback) útvonallal
  if ! grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=GRUB --recheck; then
    warn "A grub-install (NVRAM-bejegyzéssel) nem sikerült, megpróbálom removable módban."
    grub-install --target=x86_64-efi --efi-directory=/boot/efi --removable --recheck \
      || die "A GRUB telepítése nem sikerült."
  fi
  grub-mkconfig -o /boot/grub/grub.cfg || die "A grub-mkconfig nem sikerült."
  [[ -s /boot/grub/grub.cfg ]] || die "Üres grub.cfg."
  mountpoint -q /run/udev && umount /run/udev 2>/dev/null || true
}
