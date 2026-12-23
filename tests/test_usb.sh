#!/usr/bin/env bash
# USB-s cél: felismerés, jelölés, és hogy a GRUB ilyenkor nem ír az NVRAM-ba (lsblk / grub-install stubbal)
cd "$(dirname "${BASH_SOURCE[0]}")/.."; source tests/lib.sh
source src/steps/20-disk-lib.sh
source src/steps/35-ask-disk.sh
source src/chroot/10-phase1.sh

lsblk() {
  case "$*" in
    *TRAN*sdx) echo usb ;; *TRAN*) echo sata ;;
    *PKNAME*sdx1) echo sdx ;; *PKNAME*) echo sdy ;;
    *SIZE*) echo 500G ;; *MODEL*) echo Modell ;;
    *NAME,TYPE*) printf '/dev/sdx disk\n/dev/sdy disk\n' ;;
  esac
}
findmnt() { :; }
is_usb_disk /dev/sdx && t_ok "USB felismerve" || t_fail "USB felismerve"
is_usb_disk /dev/sdy && t_fail "SATA nem USB" || t_ok "SATA nem USB"
is_usb_disk "" && t_fail "üres nem USB" || t_ok "üres nem USB"
assert_eq "$(list_disks)" $'/dev/sdx\n[USB]  500G  Modell\n/dev/sdy\n500G  Modell' "lemezlista jelölése"

# ask_disk: a boot partíció lemeze dönt
MSGS=0; msg() { MSGS=$((MSGS+1)); }; cancel() { exit 1; }; menu() { echo "$M"; }; yn() { return 1; }
ask_disk_new() { TARGET=$T; }; ask_disk_existing() { ESP_PART=$E; }
M=new T=/dev/sdx; ask_disk; assert_eq "$USB_TARGET/$MSGS" "1/1" "új lemez, USB: jelző és magyarázat"
M=new T=/dev/sdy; ask_disk; assert_eq "$USB_TARGET/$MSGS" "0/1" "új lemez, belső"
# hordozható mód felajánlása: igen -> GPU=portable, nem -> marad; belső lemeznél nem kérdez
Q=0; yn() { Q=$((Q+1)); return "$ANS"; }
GPU=nvidia ANS=0 Q=0; M=new T=/dev/sdx; ask_disk; assert_eq "$GPU/$Q" "portable/1" "USB + igen: hordozható mód"
GPU=nvidia ANS=1 Q=0; M=new T=/dev/sdx; ask_disk; assert_eq "$GPU/$Q" "nvidia/1" "USB + nem: marad a GPU"
GPU=portable ANS=0 Q=0; M=new T=/dev/sdx; ask_disk; assert_eq "$GPU/$Q" "portable/0" "már hordozható: nem kérdez újra"
GPU=nvidia ANS=0 Q=0; M=new T=/dev/sdy; ask_disk; assert_eq "$GPU/$Q" "nvidia/0" "belső lemez: nem kérdez"
yn() { return 1; }
M=existing E=/dev/sdx1; ask_disk; assert_eq "$USB_TARGET" "1" "meglévő: EFI az USB-n"
M=existing E=/dev/sdy1; ask_disk; assert_eq "$USB_TARGET" "0" "meglévő: EFI belső lemezen"

# GRUB
D=$(mktemp -d); trap 'rm -rf "$D"' EXIT
CALLS=(); RC=0; grub-install() { CALLS+=("$*"); return $RC; }; say() { :; }; warn() { :; }
I_ESP=$D
I_USB_TARGET=1 I_ESP_FORMATTED=1; grub_install_uefi; assert_eq "$?/${#CALLS[@]}" "0/1" "USB: egyetlen grub-install"
[[ ${CALLS[0]} == *--removable*--no-nvram* && ${CALLS[0]} != *bootloader-id* ]] && t_ok "USB: nincs NVRAM-írás" || t_fail "USB: NVRAM-írás"
mkdir -p "$D/EFI/BOOT"; echo regi > "$D/EFI/BOOT/BOOTX64.EFI"; grub_install_uefi
assert_eq "$(cat "$D/EFI/BOOT/BOOTX64.EFI.bak")" "regi" "USB: korábbi indítófájl mentve"
RC=1; grub_install_uefi && t_fail "USB: hiba jelezve" || t_ok "USB: hiba jelezve"
RC=0 CALLS=() I_USB_TARGET=0; grub_install_uefi; assert_eq "$?/${#CALLS[@]}" "0/2" "belső: NVRAM + fallback, mint eddig"
[[ ${CALLS[0]} == *--bootloader-id=GRUB* && ${CALLS[0]} != *no-nvram* ]] && t_ok "belső: NVRAM-bejegyzés marad" || t_fail "belső: NVRAM-bejegyzés"
CALLS=() I_ESP_FORMATTED=0; grub_install_uefi; assert_eq "$?/${#CALLS[@]}" "0/1" "belső, megtartott EFI: fallback nem íródik felül"
t_done
