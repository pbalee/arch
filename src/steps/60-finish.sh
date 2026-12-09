# shellcheck shell=bash
# 6. lépés: naplók mentése, lemezek leválasztása, újraindítás.

step_finish() {
  local el=$(( SECONDS - ${BL_START:-$SECONDS} )) dur usb_txt
  dur=$(printf '%d perc %02d mp' $(( el / 60 )) $(( el % 60 )))
  prog_end
  printf 'A telepítés időtartama: %s\n' "$dur" >>"$BL_LOG"
  if (( ! BL_DRY )); then
    cp "$BL_LOG" /mnt/var/log/bluelight-install.log 2>/dev/null || true
    cp "$BL_WARN" /mnt/root/bluelight-warnings.txt 2>/dev/null || true
    [[ -s /mnt/var/log/bluelight-warnings.txt ]] && cat /mnt/var/log/bluelight-warnings.txt >>/mnt/root/bluelight-warnings.txt 2>/dev/null
    sync
    umount -R /mnt 2>/dev/null || true
    swapoff -a 2>/dev/null || true
  fi
  printf '%s=== A telepítés elkészült!  (időtartam: %s) ===%s\n  Napló:      /var/log/bluelight-install.log\n  Hibák:      /root/bluelight-warnings.txt\n' "$GRN" "$dur" "$RST"
  [[ -s $BL_WARN ]] && { printf '%s  Figyelmeztetések:%s\n' "$YEL" "$RST"; sed 's/^/   - /' "$BL_WARN"; }

  (( BL_UNATTENDED )) && return 0
  printf '\a'
  usb_txt="\Z1\ZbHÚZD KI A TELEPÍTŐ PENDRIVE-OT,\Zn majd indítsd újra a gépet."
  [[ ${CFG[USB_ASKED]:-no} == yes ]] && usb_txt="A pendrive-ot már kihúztad.\n\nIndítsuk újra a gépet most?"
  if d --colors --title "KÉSZ" --yes-label "Újraindítás" --no-label "Kilépés" \
       --yesno "\Z2\ZbA telepítés elkészült!\Zn  (időtartam: $dur)\n\n$usb_txt" 12 66; then
    reboot
  fi
}
