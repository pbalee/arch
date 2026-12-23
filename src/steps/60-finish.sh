# shellcheck shell=bash
finish() {
  local el=$(( SECONDS - ${INSTALL_START:-$SECONDS} )) dur
  dur=$(printf '%d perc %02d mp' $(( el / 60 )) $(( el % 60 )))
  prog_end
  printf 'A telepítés időtartama: %s\n' "$dur" >> "$LOG_FILE"
  printf 'A telepítés időtartama: %s\n' "$dur" >> /mnt/var/log/arch-install.log 2>/dev/null
  if [[ -s /mnt/var/log/arch-install-warnings.txt ]]; then
    dialog --backtitle "$BACKTITLE" --title "Figyelmeztetések a telepítés közben" --exit-label "Tovább" \
      --textbox /mnt/var/log/arch-install-warnings.txt 0 0
    cp /mnt/var/log/arch-install-warnings.txt /root/arch-install-warnings.txt 2>/dev/null || true
  fi
  sync
  umount -R /mnt 2>/dev/null || true
  swapoff -a 2>/dev/null || true
  clear
  printf '%s=== A telepítés elkészült!  (időtartam: %s) ===%s\n  Teljes napló:        /var/log/arch-install.log (nyers: arch-install.raw.log.gz)\n  Hibák, kihagyások:   /var/log/arch-install-warnings.txt\n\n' "$GRN" "$dur" "$RST"
  printf '\a'
  local usb_txt="\Z1\ZbHÚZD KI A TELEPÍTŐ PENDRIVE-OT,\Zn majd indítsd újra a gépet."
  (( ${USB_ASKED:-0} )) && usb_txt="A pendrive-ot már kihúztad.\n\nIndítsuk újra a gépet most?"
  (( ${USB_ASKED:-0} )) || usb_txt+="\n\n(Ha a pendrive bent volt a telepítés alatt, a GRUB-menüben megjelenhet egy felesleges bejegyzés róla;\n a pendrive nélkül futtatott \Zbsudo grub-mkconfig -o /boot/grub/grub.cfg\Zn eltünteti.)"
  (( ${USB_TARGET:-0} )) && usb_txt+="\n\nAz új rendszer az USB-s meghajtón van: a gép boot menüjéből indítsd (F8 / F11 / F12 / Esc). Az alapértelmezett indítás nem változott."
  if dialog --colors --backtitle "$BACKTITLE" --title "KÉSZ" --yes-label "Újraindítás" --no-label "Kilépés" \
       --yesno "\Z2\ZbA telepítés elkészült!\Zn  (időtartam: $dur)\n\n$usb_txt" $(( ${USB_TARGET:-0} ? 19 : 14 )) 70; then
    reboot
  fi
}

# A pendrive a memóriába töltött élő rendszernél már a telepítés ELŐTT kihúzható (az os-prober így nem veszi fel a menübe)
usb_notice() {
  USB_ASKED=0
  [[ -e /run/archiso/copytoram ]] || return 0
  printf '\a'
  dialog --colors --backtitle "$BACKTITLE" --title "Pendrive" --ok-label "Kihúztam, mehet" \
    --msgbox "Az élő rendszer a memóriából fut, a telepítő pendrive-ra már nincs szükség.\n\n\Z1\ZbHÚZD KI A PENDRIVE-OT MOST,\Zn és utána nyomj Entert.\n\n(Így az os-prober sem teszi fel a GRUB-menübe.)" 12 66
  USB_ASKED=1
}
