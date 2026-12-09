# shellcheck shell=bash
# 1. lépés: a környezet ellenőrzése és előkészítése (root, UEFI, internet, tükrök, kulcsok)

tune_pacman() {   # tune_pacman <pacman.conf>
  local f=$1
  sed -i 's/^#Color$/Color/' "$f"
  grep -q '^ILoveCandy' "$f" || sed -i '/^Color$/a ILoveCandy' "$f"
  sed -i 's/^#VerbosePkgLists/VerbosePkgLists/' "$f"
  sed -i 's/^#\?ParallelDownloads.*/ParallelDownloads = 9/' "$f"
  sed -i '/^#\[multilib\]$/,/^#Include/ s/^#//' "$f"
  grep -q '^\[multilib\]' "$f" || printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >>"$f"
}

set_console() {   # a betűméret a képernyő felbontásához igazodik
  local w font=${CONSOLE_FONT:-ter-120b}
  w=$(cut -d, -f1 /sys/class/graphics/fb0/virtual_size 2>/dev/null || true)
  if [[ $w =~ ^[0-9]+$ ]]; then
    if   (( w >= 3000 )); then font=ter-132b
    elif (( w >= 1900 )); then font=ter-128b
    elif (( w >= 1500 )); then font=ter-124b
    fi
  fi
  setfont "$font" 2>/dev/null || setfont lat2-16 2>/dev/null || true
  loadkeys "${CFG[KEYMAP]:-hu}" 2>/dev/null || true
}

step_preflight() {
  step "Előellenőrzés"
  if (( ! BL_DRY )); then
    [[ $EUID -eq 0 ]]          || die "Rootként futtasd!"
    [[ -d /sys/firmware/efi ]] || die "A gép nem UEFI módban indult (a telepítő csak UEFI-t támogat)."
    command -v pacstrap >/dev/null || die "Ez a telepítő az Arch Linux telepítő ISO-ról fut."
  fi

  say "Hálózat ellenőrzése"
  if (( ! BL_DRY )); then
    retry 3 3 curl -fsS --max-time 10 -o /dev/null https://archlinux.org || die "Nincs internet."
    timedatectl set-ntp true 2>/dev/null || true
  fi
  ok "Van internet."

  if (( ! BL_DRY )) && command -v reflector >/dev/null; then
    say "Gyors tükörszerverek kiválasztása (reflector)"
    if timeout 120 reflector --country "$(cfg_get MIRROR_COUNTRIES 'Hungary,Austria,Slovakia,Germany')" --protocol https \
         --age 24 --latest 15 --sort rate --save /etc/pacman.d/mirrorlist.new >>"$BL_LOG" 2>&1 \
       && grep -q '^Server' /etc/pacman.d/mirrorlist.new; then
      mv /etc/pacman.d/mirrorlist.new /etc/pacman.d/mirrorlist
      ok "Tükörlista frissítve."
    else
      rm -f /etc/pacman.d/mirrorlist.new
      warn "A reflector nem sikerült, marad az alap tükörlista."
    fi
  fi

  say "A live rendszer pacman-jának beállítása"
  if (( ! BL_DRY )); then
    tune_pacman /etc/pacman.conf
    # Csak a legszükségesebb apró csomagok (az ISO többi csomagját NEM frissítjük: a részleges frissítés
    # – pl. openssl – függőségi ütközést okoz az élő rendszeren). Az openssl az ISO-n már megvan.
    retry 3 5 pacman -Sy --noconfirm
    retry 3 5 pacman -S --noconfirm --needed archlinux-keyring dialog gptfdisk terminus-font
    set_console
  fi
  ok "Kész."
}
