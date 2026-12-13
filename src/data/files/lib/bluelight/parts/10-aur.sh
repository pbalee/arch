# shellcheck shell=bash
# Ideiglenes építő felhasználó az AUR-hoz (home-ja nem a /home alatt van, a meglévő /home védelme miatt)
builder_up() {
  BUILDER_PRE=0
  if id builder >/dev/null 2>&1; then
    # Meglévő építő: ha a sudo-szabálya megvan, békén hagyjuk; ha csak maradványa (megmaradt felhasználó), újra felvesszük a szabályt
    [[ -f /etc/sudoers.d/99-builder ]] && { BUILDER_PRE=1; return 0; }
  else
    useradd -m -d /var/tmp/builder -s /bin/bash builder
  fi
  echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/99-builder
  chmod 440 /etc/sudoers.d/99-builder
  # Nincs -debug csomag és forrásmásolás a hibakereséshez (felesleges, és nagy csomagoknál percekig tart)
  printf 'OPTIONS=("${OPTIONS[@]/#debug/!debug}")\n' > /var/tmp/builder/.makepkg.conf
  chown builder:builder /var/tmp/builder/.makepkg.conf
}

builder_down() {
  [[ ${BUILDER_PRE:-0} == 1 ]] && return 0
  # A gpg-agent/dirmngr (PGP-kulcs importálás után) a builder nevében fut tovább, és megakadályozná a userdel-t
  runuser -u builder -- gpgconf --kill all >/dev/null 2>&1
  pkill -u builder >/dev/null 2>&1; sleep 1; pkill -9 -u builder >/dev/null 2>&1
  userdel -rf builder >/dev/null 2>&1 || true
  rm -f /etc/sudoers.d/99-builder
}

# aur_install <csomag...>: ideiglenes építő felhasználóval AUR-csomagok fordítása és telepítése
aur_install() {
  (( $# )) || return 0
  local pkg AURENV='export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=60;'
  say "AUR csomagok: $*"
  say "Figyelem: az AUR közösségi (nem hivatalos) forrás, a csomagok építése alatt az ideiglenes építő felhasználó teljes sudót kap."
  builder_up
  # yay: az AUR-függőségeket (pl. a ProtonUp-Qt python-moduljait) is automatikusan feloldja
  if ! command -v yay >/dev/null 2>&1; then
    runuser -l builder -c "$AURENV rm -rf /tmp/yay-bin && cd /tmp && timeout 180 git clone https://aur.archlinux.org/yay-bin.git && cd yay-bin && makepkg -si --noconfirm" \
      || warn "A yay telepítése nem sikerült."
  fi
  for pkg in "$@"; do
    say "AUR: $pkg"
    if [[ ${I_AUR_REVIEW:-0} == 1 ]] && command -v yay >/dev/null 2>&1; then
      # Átnézéses mód: a yay maga mutatja a PKGBUILD-et / különbséget (a függőségeknél is), és kérdez. Nincs --noconfirm, nincs újrapróbálás.
      echo "  PKGBUILD-átnézés: $pkg  (a yay menüjében: 'N' = nem kérek különbséget, szám = megnézem; q = kilép a nézegetőből)"
      runuser -l builder -c "$AURENV export PAGER=less; timeout 5400 yay -S --needed --diffmenu=true --editmenu=false --cleanmenu=false --removemake $pkg" \
        || pacman -Q "$pkg" >/dev/null 2>&1 || warn "AUR-csomag nem települt (kihagyva vagy hiba): $pkg"
      continue
    fi
    if command -v yay >/dev/null 2>&1; then
      # Átmeneti hálózati/GitHub (503) hibáknál többször, szünettel próbálkozunk; a figyelmeztetés csak akkor jön, ha a csomag végül sincs fent
      local try ok=0
      for try in 1 2 3; do
        runuser -l builder -c "$AURENV timeout 5400 yay -S --noconfirm --needed --answerdiff None --answerclean None --answeredit None --answerupgrade None --removemake $pkg" && { ok=1; break; }
        pacman -Q "$pkg" >/dev/null 2>&1 && { ok=1; break; }
        (( try < 3 )) && { echo "  (újrapróbálom 20 mp múlva: $pkg, $try/3)"; sleep 20; }
      done
      (( ok )) || pacman -Q "$pkg" >/dev/null 2>&1 || warn "AUR-csomag nem települt: $pkg"
    else
      runuser -l builder -c "$AURENV rm -rf /tmp/$pkg && cd /tmp && timeout 180 git clone https://aur.archlinux.org/$pkg.git && cd $pkg && makepkg -si --noconfirm" || warn "AUR-csomag nem települt: $pkg"
    fi
  done
  builder_down
}
