# shellcheck shell=bash
# ------------------------------------------------------- lemez-listák -------
live_disk_name() {
  local src
  src=$(findmnt -no SOURCE /run/archiso/bootmnt 2>/dev/null || true)
  [[ -n $src ]] && lsblk -no PKNAME "$src" 2>/dev/null | head -n1
  return 0
}

# Használatban van-e (csatolva vagy swapként aktív) a lemez vagy bármelyik partíciója? Ez a live-lemez felismerésétől
# FÜGGETLEN védelem: ha az ISO-t pl. Ventoy-ról / másolva indítottad, a hordozó csatolva van, így sosem lehet cél.
dev_in_use() { lsblk -nro MOUNTPOINTS "$1" 2>/dev/null | grep -q '[^[:space:]]'; }

# Egy lsblk-oszlop lekérése eval nélkül (a címke/modell lehet bármi)
lsf() { lsblk -dnpo "$1" "$2" 2>/dev/null | head -n1 | sed 's/[[:space:]]*$//'; }

# USB-s meghajtó-e? (külső SSD, pendrive) Az lsblk TRAN oszlopa, tartalékként a sysfs-útvonal dönt.
is_usb_disk() {
  [[ -n ${1:-} ]] || return 1
  [[ $(lsf TRAN "$1") == usb ]] && return 0
  [[ $(readlink -f "/sys/class/block/${1##*/}" 2>/dev/null) =~ /usb[0-9]+/ ]]
}
usb_tag() { is_usb_disk "$1" && printf '[USB]  '; return 0; }

list_disks() {
  local live dev
  live=$(live_disk_name)
  while read -r dev; do
    [[ -n $live && ${dev##*/} == "$live" ]] && continue
    dev_in_use "$dev" && continue
    printf '%s\n%s\n' "$dev" "$(usb_tag "$dev")$(lsf SIZE "$dev")  $(lsf MODEL "$dev")"
  done < <(lsblk -dpnro NAME,TYPE | awk '$2=="disk" && $1 !~ /zram|\/loop|\/sr[0-9]/ {print $1}')
}

USED_PARTS=()
list_parts() {
  local live dev parent
  live=$(live_disk_name)
  while read -r dev; do
    parent=$(lsf PKNAME "$dev")
    [[ -n $live && ${parent##*/} == "$live" ]] && continue
    [[ " ${USED_PARTS[*]-} " == *" $dev "* ]] && continue
    dev_in_use "$dev" && continue
    printf '%s\n%s\n' "$dev" "$(usb_tag "$parent")$(lsf SIZE "$dev")  $(lsf FSTYPE "$dev")  $(lsf LABEL "$dev")"
  done < <(lsblk -pnro NAME,TYPE | awk '$2=="part"{print $1}')
}

pick_part() {
  local -a items
  mapfile -t items < <(list_parts)
  (( ${#items[@]} > 0 )) || { msg "Hiba" "Nem találtam szabad partíciót."; return 1; }
  menu "$1" "$2" "${items[@]}"
}

part_path() {
  if [[ $1 =~ [0-9]$ ]]; then printf '%sp%s' "$1" "$2"; else printf '%s%s' "$1" "$2"; fi
}

pick_fs() {
  menu "$1" "Melyik fájlrendszert használjuk?" \
    ext4  "Ext4  - megbízható, alapértelmezett" \
    btrfs "Btrfs - pillanatképek, tömörítés" \
    xfs   "XFS   - nagy fájlokhoz, gyors"
}
