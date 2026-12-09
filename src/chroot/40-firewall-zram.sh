# shellcheck shell=bash
# ufw: bejövő tiltva, kimenő engedve; a szabályokat közvetlenül a user.rules-ba írjuk (chrootban nincs futó ufw)
ufw_rule() {   # ufw_rule "-A ufw-user-input ..."
  sed -i "/^### END RULES ###/i $1" /etc/ufw/user.rules
}

cs_firewall_zram() {
  step "Tűzfal és zram"
  if [[ -f /etc/ufw/ufw.conf && -f /etc/ufw/user.rules ]]; then
    sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf
    if has samba; then
      ufw_rule '-A ufw-user-input -p tcp -m multiport --dports 139,445 -j ACCEPT'
      ufw_rule '-A ufw-user-input -p udp -m multiport --dports 137,138 -j ACCEPT'
    fi
    if has kvm; then   # a virbr0 hálózat (DHCP/DNS a gépeknek, továbbítás) ne legyen letiltva
      ufw_rule '-A ufw-user-input -i virbr0 -j ACCEPT'
      ufw_rule '-A ufw-user-forward -i virbr0 -j ACCEPT'
      ufw_rule '-A ufw-user-forward -o virbr0 -j ACCEPT'
    fi
  else
    warn "Az ufw nincs telepítve, a tűzfal kimarad."
  fi
  printf '[zram0]\nzram-size = min(ram / 2, 8192)\ncompression-algorithm = zstd\nswap-priority = 100\n' >/etc/systemd/zram-generator.conf
}
