# shellcheck shell=bash
# ------------------------------------------------------- pacman.conf --------
tune_pacman() {
  local f=$1
  sed -i 's/^#Color$/Color/' "$f"
  grep -q '^ILoveCandy' "$f" || sed -i '/^Color$/a ILoveCandy' "$f"
  sed -i 's/^#VerbosePkgLists/VerbosePkgLists/' "$f"
  sed -i 's/^#\?ParallelDownloads.*/ParallelDownloads = 9/' "$f"
  sed -i '/^#\[multilib\]$/,/^#Include/ s/^#//' "$f"
  if ! grep -q '^\[multilib\]' "$f"; then
    printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> "$f"
  fi
}

# ------------------------------------------------------- előkészítés --------
preflight() {
  [[ $EUID -eq 0 ]] || die "Rootként futtasd!"
  command -v pacstrap >/dev/null || die "Ez a szkript az Arch Linux telepítő ISO-ról fut."
  # Egy korábbi, megszakadt futás maradványa (/mnt alatti csatolások) ne akadályozza a lemezlistát
  swapoff -a 2>/dev/null || true
  umount -R /mnt 2>/dev/null || true

  step "Hálózat ellenőrzése"
  curl -fsS --max-time 10 -o /dev/null https://archlinux.org || die "Nincs internet."
  ok "Van internet."
  timedatectl set-ntp true 2>/dev/null || true

  step "Gyors tükörszerverek kiválasztása (reflector)"
  if command -v reflector >/dev/null; then
    if timeout 120 reflector --country "$MIRROR_COUNTRIES" --protocol https --age 24 --latest 15 --sort rate \
         --save /etc/pacman.d/mirrorlist.new >>"$LOG_FILE" 2>&1 && grep -q '^Server' /etc/pacman.d/mirrorlist.new; then
      mv /etc/pacman.d/mirrorlist.new /etc/pacman.d/mirrorlist
      ok "Tükörlista frissítve."
    else
      rm -f /etc/pacman.d/mirrorlist.new
      warn "A reflector nem sikerült, marad az alap tükörlista."
    fi
  fi

  step "Live rendszer pacman beállítása"
  tune_pacman /etc/pacman.conf
  must pacman -Sy --noconfirm
  must pacman -S --noconfirm --needed archlinux-keyring dialog gptfdisk terminus-font
  set_console
  ok "Kész."
}

set_console() {
  # A betűméret a képernyő felbontásához igazodik (a framebuffer méretéből), hogy a felület kitöltse a képernyőt
  local w
  w=$(cut -d, -f1 /sys/class/graphics/fb0/virtual_size 2>/dev/null)
  if [[ $w =~ ^[0-9]+$ ]]; then
    if   (( w >= 3000 )); then CONSOLE_FONT=ter-132b
    elif (( w >= 1900 )); then CONSOLE_FONT=ter-128b
    elif (( w >= 1500 )); then CONSOLE_FONT=ter-124b
    elif (( w < 1024 ));  then CONSOLE_FONT=ter-116b   # kis felbontás (pl. 800x600): a párbeszédablakok férjenek ki
    fi
  else
    # Nincs grafikus framebuffer (BIOS mód + nomodeset: 80x25-ös szöveges VGA) – a 22 pontos betű 18 sorra zsugorítaná a képernyőt
    CONSOLE_FONT=ter-116b
  fi
  setfont "$CONSOLE_FONT" 2>/dev/null || setfont lat2-16 2>/dev/null || true
  loadkeys "$KEYMAP" 2>/dev/null || true
}
