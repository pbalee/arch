# shellcheck shell=bash
aur_build() {
  local pkgs=() _x=()
  # Az AUR-csomagok az extras.conf-ból (a sorrend a fájl szerinti); a kivételek külön
  local xid
  for xid in "${CAT_IDS[@]}"; do
    cat_flag "$xid" host && has "$xid" && read -ra _x <<<"$(cat_aur "$xid")" && pkgs+=("${_x[@]}")
  done
  has glava && [[ $I_DE == xfce ]] && pkgs+=(ksuperkey)
  # Samba: jobb klikkes mappamegosztás a fájlkezelőben (KDE-n a kdenetwork-filesharing a hivatalos tárolóból jön)
  has samba && [[ $I_DE == xfce ]] && pkgs+=(thunar-shares-plugin)
  has samba && [[ $I_DE == gnome ]] && pkgs+=(nautilus-share)
  # GNOME: Rewaita (téma-színezés) + modern ikontéma
  [[ $I_DE == gnome ]] && pkgs+=(rewaita)
  aur_install "${pkgs[@]}"
  has glava && install_glava
  # A RustDesk a hivatalos (extra) tárolóból jön; a szolgáltatást csak akkor engedélyezzük, ha a csomag hozott ilyet
  if has rustdesk && pacman -Q rustdesk >/dev/null 2>&1 && systemctl cat rustdesk.service >/dev/null 2>&1; then
    systemctl enable rustdesk || warn "A rustdesk szolgáltatás engedélyezése nem sikerült."
  fi
}

# Felesleges alkalmazások: gnome-tour (Bemutató), GTK Icon Browser (gtk3/gtk4-demos). Ami más csomag függősége, marad, de eltűnik a menüből.
remove_unneeded() {
  local p f
  for p in gnome-tour gtk3-demos gtk4-demos; do
    pacman -Qq "$p" >/dev/null 2>&1 && { pacman -Rns --noconfirm "$p" >/dev/null 2>&1 || warn_quiet "$p más csomag függősége, megtartva (elrejtve)"; }
  done
  mkdir -p /usr/local/share/applications
  for f in org.gtk.IconBrowser3 org.gtk.IconBrowser4 org.gnome.Tour; do
    [[ -e /usr/share/applications/$f.desktop ]] || continue
    printf '[Desktop Entry]\nType=Application\nName=%s\nNoDisplay=true\n' "$f" > "/usr/local/share/applications/$f.desktop"
  done
}

warn_quiet() { printf '%s\n' "$*" >> /var/log/arch-install.extra.log; }
