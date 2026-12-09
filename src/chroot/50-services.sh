# shellcheck shell=bash
enable_svc() { systemctl enable "$@" >/dev/null 2>&1 || warn "A(z) $* szolgáltatás engedélyezése nem sikerült."; }

cs_services() {
  step "Szolgáltatások"
  enable_svc NetworkManager.service systemd-timesyncd.service bluetooth.service fstrim.timer paccache.timer
  [[ -f /usr/lib/systemd/system/ufw.service ]] && enable_svc ufw.service
  case ${CFG[DE]} in
    kde)   enable_svc sddm.service ;;
    gnome) enable_svc gdm.service ;;
    xfce)
      if [[ -f /etc/lightdm/lightdm.conf ]]; then
        sed -i 's/^#\?greeter-session=.*/greeter-session=lightdm-gtk-greeter/' /etc/lightdm/lightdm.conf
      fi
      enable_svc lightdm.service ;;
    none)  : ;;
  esac
}
