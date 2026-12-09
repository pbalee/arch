# shellcheck shell=bash
aur_build() {
  local pkgs=()
  has aur      && pkgs+=(yay-bin)
  has chrome   && pkgs+=(google-chrome)
  has printer  && pkgs+=(hplip-plugin)
  has rustdesk && pkgs+=(rustdesk-bin)
  has glava    && pkgs+=(glava)
  has glava && [[ $I_DE == xfce ]] && pkgs+=(ksuperkey)
  has brave    && pkgs+=(brave-bin)
  has video    && pkgs+=(losslesscut-bin)
  # ProtonUp-Qt: előbb a Python-függőségei (AUR), ez a sorrend számít
  has gaming   && pkgs+=(python-inputs protonup-qt)   # a python-steam a protonup-qt függőségeként települ
  # Android SDK: az "android-sdk" az alap, a másik kettő ráépül
  has devtools && pkgs+=(android-sdk android-sdk-platform-tools android-sdk-build-tools android-sdk-cmdline-tools-latest)
  # GNOME: Rewaita (téma-színezés) + modern ikontéma
  [[ $I_DE == gnome ]] && pkgs+=(rewaita)
  aur_install "${pkgs[@]}"
  if has rustdesk && pacman -Q rustdesk-bin >/dev/null 2>&1; then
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
