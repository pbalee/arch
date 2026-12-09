# shellcheck shell=bash
# Nyomtató (HP LaserJet M1005 MFP és más HP-k): CUPS szolgáltatás, csoportok, beállító parancs és első belépéskori kérdés
hplip_state_sync() {   # a plugin-állapot verziója egyezzen a hplip-pel (az AUR-plugin lemaradhat; különben a hp-setup letölteni próbálja és megakad)
  local hv; hv=$(pacman -Q hplip 2>/dev/null | sed -E 's/^hplip ([0-9]+:)?([^-]+)-.*/\2/')
  [[ -n $hv && -f /var/lib/hp/hplip.state ]] &&  sed -i "s/^version *=.*/version = $hv/" /var/lib/hp/hplip.state
}

setup_printer() {
  local p_live=0 g h="/home/$I_USER"
  [[ -d /run/systemd/system ]] && p_live=1
  say "Nyomtató beállítása (CUPS + HPLIP)"
  for g in lp scanner; do getent group "$g" >/dev/null && usermod -aG "$g" "$I_USER" 2>/dev/null; done
  if (( p_live )); then systemctl enable --now cups.service >/dev/null 2>&1 || warn "A CUPS szolgáltatás indítása nem sikerült."
  else systemctl enable cups.service >/dev/null 2>&1 || warn "A CUPS szolgáltatás engedélyezése nem sikerült."; fi
  put_file bin/bluelight-printer /usr/local/bin/bluelight-printer
  hplip_state_sync
  chmod 755 /usr/local/bin/bluelight-printer
  printf '[Desktop Entry]\nType=Application\nName=Nyomtató beállítása (HP)\nExec=/usr/local/bin/bluelight-printer\nIcon=printer\nCategories=Settings;HardwareSettings;\n' > /usr/share/applications/bluelight-printer.desktop
  if (( ! p_live )); then
    mkdir -p "$h/.config/autostart"
    printf '[Desktop Entry]\nType=Application\nName=Nyomtató beállítása (első belépés)\nExec=/usr/local/bin/bluelight-printer\n' > "$h/.config/autostart/bluelight-printer-first.desktop"
    chown -R "$I_USER:$I_USER" "$h/.config/autostart" 2>/dev/null
  fi
}
