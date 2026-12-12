# shellcheck shell=bash
# Automatikus rendszerfrissítés hetente (systemd timer) – nem IT-s felhasználók gépére.
# A telepítő (chroot) és a bluelight-apps is ezt hívja.
setup_autoupdate() {
  say "Automatikus frissítés (hetente) beállítása"
  put_file autoupdate/bluelight-autoupdate /usr/local/bin/bluelight-autoupdate
  chmod 755 /usr/local/bin/bluelight-autoupdate
  put_file autoupdate/bluelight-autoupdate.service /etc/systemd/system/bluelight-autoupdate.service
  put_file autoupdate/bluelight-autoupdate.timer /etc/systemd/system/bluelight-autoupdate.timer
  mkdir -p /etc/xdg/autostart   # bejelentkezéskor kiírja az éjszaka lefutott frissítés eredményét
  put_file autoupdate/bluelight-autoupdate-notify.desktop /etc/xdg/autostart/bluelight-autoupdate-notify.desktop
  systemctl daemon-reload 2>/dev/null || true
  systemctl enable bluelight-autoupdate.timer 2>/dev/null || warn "Az automatikus frissítés időzítője nem kapcsolható be."
  systemctl start bluelight-autoupdate.timer 2>/dev/null || true   # a telepítő chrootjában nincs futó systemd – ott elég az enable
}

remove_autoupdate() {
  systemctl disable --now bluelight-autoupdate.timer 2>/dev/null || true
  rm -f /etc/systemd/system/bluelight-autoupdate.timer /etc/systemd/system/bluelight-autoupdate.service /usr/local/bin/bluelight-autoupdate \
        /etc/xdg/autostart/bluelight-autoupdate-notify.desktop
  systemctl daemon-reload 2>/dev/null || true
}
