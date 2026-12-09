# shellcheck shell=bash
cs_locale_time() {
  step "Idő, nyelv, gépnév"
  ln -sf "/usr/share/zoneinfo/${CFG[TIMEZONE]}" /etc/localtime
  hwclock --systohc || warn "A hardveróra beállítása nem sikerült."

  local loc=${CFG[LOCALE]}
  sed -i "s/^#\(${loc//./\\.} UTF-8\)/\1/; s/^#\(en_US\.UTF-8 UTF-8\)/\1/" /etc/locale.gen
  grep -q "^${loc//./\\.} UTF-8" /etc/locale.gen || printf '%s UTF-8\n' "$loc" >>/etc/locale.gen
  locale-gen
  printf 'LANG=%s\n' "$loc" >/etc/locale.conf
  printf 'KEYMAP=%s\nFONT=ter-120b\n' "${CFG[KEYMAP]}" >/etc/vconsole.conf

  printf '%s\n' "${CFG[HOSTNAME]}" >/etc/hostname
  printf '127.0.0.1\tlocalhost\n::1\t\tlocalhost\n127.0.1.1\t%s.localdomain\t%s\n' "${CFG[HOSTNAME]}" "${CFG[HOSTNAME]}" >/etc/hosts
  mkinitcpio -P >>"$BL_LOG" 2>&1 || warn "A mkinitcpio hibát jelzett (napló: $BL_LOG)."
}
