# shellcheck shell=bash
# 3. lépés: célmeghajtó kiválasztása, megerősítés, particionálás, formázás, csatolás.
# Jelenleg: a teljes lemez törlése (GPT: 1 GiB EFI + a maradék rendszerlemez). Más módok: docs/PORTING.md

ESP_SIZE_GIB=1
ESP_MOUNT=/boot/efi

live_disk_name() {   # az ISO-t tartalmazó lemez neve (azt soha nem kínáljuk fel)
  local src
  src=$(findmnt -no SOURCE /run/archiso/bootmnt 2>/dev/null || true)
  [[ -n $src ]] && lsblk -no PKNAME "$src" 2>/dev/null | head -n1
  return 0
}

lsf() { lsblk -dnpo "$1" "$2" 2>/dev/null | head -n1 | sed 's/[[:space:]]*$//'; }   # egy lsblk-oszlop, eval nélkül

list_disks() {   # menüelemek: eszköz + leírás
  local live dev
  live=$(live_disk_name)
  while read -r dev; do
    [[ -n $live && ${dev##*/} == "$live" ]] && continue
    printf '%s\n%s\n' "$dev" "$(lsf SIZE "$dev")  $(lsf MODEL "$dev")"
  done < <(lsblk -dpnro NAME,TYPE | awk '$2=="disk" && $1 !~ /zram|\/loop|\/sr[0-9]/ {print $1}')
}

part_path() {   # part_path <lemez> <szám>: nvme0n1 → nvme0n1p1, sda → sda1
  if [[ $1 =~ [0-9]$ ]]; then printf '%sp%s' "$1" "$2"; else printf '%s%s' "$1" "$2"; fi
}

step_ask_disk() {
  step "Célmeghajtó"
  local -a items
  if (( ! BL_UNATTENDED )); then
    mapfile -t items < <(list_disks)
    (( ${#items[@]} )) || die "Nem találtam telepíthető lemezt."
    ui_menu DISK "Célmeghajtó" "Melyik lemezre telepítsünk?\n(A teljes lemez törlődik!)" "${items[0]}" "${items[@]}"
  else
    cfg_require DISK
  fi
  local disk=${CFG[DISK]}
  if (( ! BL_DRY )); then
    [[ -b $disk ]] || die "Nem létező lemez: $disk"
    [[ ${disk##*/} != "$(live_disk_name)" ]] || die "Ez a telepítő pendrive-ja, arra nem telepítek: $disk"
    if lsblk -nro MOUNTPOINTS "$disk" | grep -q '[^[:space:]]'; then
      # Az előző próbálkozásból maradt /mnt-csatolások nem akadály, a többi igen
      if lsblk -nro MOUNTPOINTS "$disk" | grep -v '^/mnt' | grep -q '[^[:space:]]'; then
        die "A(z) $disk lemezen csatolt partíció van használatban; előbb válaszd le."
      fi
    fi
  fi
}

step_confirm() {
  step "Összegzés és megerősítés"
  local disk=${CFG[DISK]} sum
  sum=$(printf 'Gép: %s   Felhasználó: %s\nNyelv: %s   Időzóna: %s   Billentyűzet: %s\nAsztal: %s   Videókártya: %s\nRendszerlemez: %s (%s)\nExtrák: %s\n\nA(Z) %s LEMEZ TELJES TARTALMA TÖRLŐDIK!' \
    "${CFG[HOSTNAME]}" "${CFG[USERNAME]}" "${CFG[LOCALE]}" "${CFG[TIMEZONE]}" "${CFG[KEYMAP]}" \
    "${CFG[DE]}" "${CFG[GPU]}" "$disk" "${CFG[ROOT_FS]}" "${CFG[EXTRAS]:-—}" "$disk")
  if (( BL_UNATTENDED )); then
    [[ ${CFG[WIPE_CONFIRM]:-} == yes ]] || die "Felügyelet nélküli módban a lemez törléséhez kötelező: WIPE_CONFIRM=yes"
    printf '%s\n' "$sum"
    return 0
  fi
  d --title "Összegzés" --defaultno --yes-label "TELEPÍTÉS" --no-label "Mégse" --yesno "$sum" 0 0 || ui_cancel
}

# Ha az élő rendszer a memóriából fut, a pendrive már a telepítés előtt kihúzható (az os-prober így nem veszi fel)
step_usb_notice() {
  CFG[USB_ASKED]=no
  (( BL_UNATTENDED )) && return 0
  [[ -e /run/archiso/copytoram ]] || return 0
  printf '\a'
  d --colors --title "Pendrive" --ok-label "Kihúztam, mehet" \
    --msgbox "Az élő rendszer a memóriából fut, a telepítő pendrive-ra már nincs szükség.\n\n\Z1\ZbHÚZD KI A PENDRIVE-OT MOST,\Zn és utána nyomj Entert.\n\n(Így az os-prober sem teszi fel a GRUB-menübe.)" 12 66
  CFG[USB_ASKED]=yes
}

mkfs_any() {   # mkfs_any <fs> <eszköz> <címke>
  case $1 in
    ext4)  must mkfs.ext4 -q -F -L "$3" "$2" ;;
    btrfs) must mkfs.btrfs -q -f -L "$3" "$2" ;;
    xfs)   must mkfs.xfs -q -f -L "$3" "$2" ;;
    *)     die "Ismeretlen fájlrendszer: $1" ;;
  esac
}

step_disk() {
  local disk=${CFG[DISK]} esp root
  esp=$(part_path "$disk" 1); root=$(part_path "$disk" 2)
  CFG[ESP_PART]=$esp; CFG[ROOT_PART]=$root

  step "Előző csatolások leválasztása"
  run swapoff -a || true
  run umount -R /mnt 2>/dev/null || true

  step "Particionálás: $disk"
  must wipefs -af "$disk"
  must sgdisk --zap-all "$disk"
  must sgdisk -n "1:0:+${ESP_SIZE_GIB}G" -t 1:ef00 -c 1:EFI "$disk"
  must sgdisk -n "2:0:0" -t 2:8300 -c 2:root "$disk"
  run partprobe "$disk" || true
  run udevadm settle
  (( BL_DRY )) || sleep 2
  (( BL_DRY )) || [[ -b $root ]] || die "A(z) $root partíció nem jött létre."

  step "Formázás"
  must mkfs.fat -F32 -n EFI "$esp"
  mkfs_any "${CFG[ROOT_FS]}" "$root" root

  step "Csatolás"
  must mount -o noatime "$root" /mnt
  must mkdir -p "/mnt$ESP_MOUNT"
  must mount "$esp" "/mnt$ESP_MOUNT"
  ok "A lemez előkészítve."
}
