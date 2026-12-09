# shellcheck shell=bash
# Az extrák csomagon túli teendői (csoportok, szolgáltatások). Az AUR-os és összetett extrák: docs/PORTING.md
cs_extras() {
  step "Extrák beállítása"
  local u=${CFG[USERNAME]}
  if has kvm; then
    getent group libvirt >/dev/null && usermod -aG libvirt "$u"
    enable_svc libvirtd.service
  fi
  if has vbox; then
    getent group vboxusers >/dev/null && usermod -aG vboxusers "$u"
  fi
  if has samba; then
    getent group sambashare >/dev/null && usermod -aG sambashare "$u"
  fi
  if has gaming; then
    getent group gamemode >/dev/null && usermod -aG gamemode "$u"
  fi
  return 0
}
