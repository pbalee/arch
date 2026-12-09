# shellcheck shell=bash
# KVM/libvirt beállítása (chrootban és élő rendszeren is): csoport, szolgáltatás, NAT hálózat, tűzfal-szabályok, VM-mappa, bluelight-vm szkript
setup_kvm() {
  local live=0 h="/home/$I_USER" vmdir
  [[ -d /run/systemd/system ]] && live=1
  say "KVM/libvirt beállítása"
  getent group libvirt >/dev/null && usermod -aG libvirt "$I_USER" 2>/dev/null || warn "A libvirt csoport hozzáadása nem sikerült."
  systemctl enable libvirtd.service >/dev/null 2>&1 || warn "A libvirtd szolgáltatás engedélyezése nem sikerült."
  mkdir -p /etc/libvirt/qemu/networks/autostart
  [[ -f /etc/libvirt/qemu/networks/default.xml ]] && ln -sf ../default.xml /etc/libvirt/qemu/networks/autostart/default.xml
  mkdir -p "$h/.config/libvirt"
  printf 'uri_default = "qemu:///system"\n' > "$h/.config/libvirt/libvirt.conf"
  chown -R "$I_USER:$I_USER" "$h/.config/libvirt" 2>/dev/null
  # ufw: a virbr0 hálózat (DHCP/DNS a gépeknek, továbbítás az internetre) ne legyen letiltva
  if [[ -f /etc/ufw/user.rules ]] && ! grep -q virbr0 /etc/ufw/user.rules; then
    sed -i '/^### END RULES ###/i -A ufw-user-input -i virbr0 -j ACCEPT\n-A ufw-user-forward -i virbr0 -j ACCEPT\n-A ufw-user-forward -o virbr0 -j ACCEPT' /etc/ufw/user.rules
    (( live )) && ufw reload >/dev/null 2>&1
  fi
  if [[ -d /Games ]]; then vmdir=/Games/Virtual/QEMU; else vmdir="$h/VMs"; fi
  mkdir -p "$vmdir" && chown "$I_USER:$I_USER" "$vmdir" "$(dirname "$vmdir")" 2>/dev/null; chmod 755 "$vmdir"
  put_file bin/bluelight-vm /usr/local/bin/bluelight-vm
  chmod 755 /usr/local/bin/bluelight-vm
}
