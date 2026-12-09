# shellcheck shell=bash
cs_users() {
  step "Felhasználó és sudo"
  local u=${CFG[USERNAME]} g groups=wheel
  for g in audio video storage optical network lp scanner uucp input; do
    getent group "$g" >/dev/null && groups+=",$g"
  done
  if id "$u" >/dev/null 2>&1; then
    usermod -aG "$groups" "$u"
  else
    useradd -m -G "$groups" -s /bin/bash -p "${CFG[PASSWORD_HASH]}" "$u"
  fi
  usermod -p "${CFG[PASSWORD_HASH]}" "$u"
  passwd -l root >/dev/null          # root zárolva: adminisztráció a sudo-n át
  printf '%%wheel ALL=(ALL:ALL) ALL\n' >/etc/sudoers.d/10-wheel
  chmod 440 /etc/sudoers.d/10-wheel
  visudo -cf /etc/sudoers.d/10-wheel >/dev/null || die "A sudoers-szabály hibás."
  runuser -u "$u" -- xdg-user-dirs-update 2>/dev/null || true
}
