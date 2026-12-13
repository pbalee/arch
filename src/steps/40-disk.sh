# shellcheck shell=bash
# ----------------------------------------------------- lemezműveletek -------
mkfs_any() {
  case $1 in
    ext4)  must mkfs.ext4 -q -F -L "$3" "$2" ;;
    btrfs) must mkfs.btrfs -q -f -L "$3" "$2" ;;
    xfs)   must mkfs.xfs -q -f -L "$3" "$2" ;;
  esac
}

# Utolsó védelem a pusztító lépések előtt: a cél létezik, blokkeszköz, és semmije nincs használatban (csatolva / swap).
# Ez akkor is megfog, ha a live-lemez felismerése valamiért nem működött (pl. más módon indított ISO).
assert_targets_safe() {
  local dev
  case $MODE in
    new|keephome)
      [[ -b $TARGET ]] || die "A célmeghajtó ($TARGET) nem blokkeszköz."
      dev_in_use "$TARGET" && die "A(z) $TARGET lemez vagy valamelyik partíciója használatban van (csatolva / aktív swap), nem törlöm.\nHa swap: kapcsold ki (swapoff) és indítsd újra a telepítőt." ;;
    *)
      for dev in "$ESP_PART" "$ROOT_PART" ${HOME_PART:+"$HOME_PART"} ${SWAP_PART:+"$SWAP_PART"}; do
        [[ -b $dev ]] || die "A(z) $dev nem blokkeszköz."
        dev_in_use "$dev" && die "A(z) $dev használatban van (csatolva), nem formázom."
      done ;;
  esac
  return 0
}

# A telepítő SAJÁT korábbi (megszakadt) futásának maradványai: /mnt csatolások és az általa bekapcsolt swap.
# Szándékosan NEM `swapoff -a`: egy a live rendszer által (pl. gpt-auto) aktivált, idegen swap így látszik a védelemnek.
OWN_SWAP_FILE=/run/bluelight-swap
release_own_mounts() {
  local d
  umount -R /mnt 2>/dev/null || true
  if [[ -f $OWN_SWAP_FILE ]]; then
    while read -r d; do [[ -n $d ]] && swapoff "$d" 2>/dev/null; done < "$OWN_SWAP_FILE"
    rm -f "$OWN_SWAP_FILE"
  fi
  return 0
}

prepare_disks() {
  step "Előző csatolások és saját swap leválasztása"
  release_own_mounts
  assert_targets_safe

  if [[ $MODE == new ]]; then
    step "Particionálás: $TARGET"
    must wipefs -af "$TARGET"
    must sgdisk --zap-all "$TARGET"
    must sgdisk -n "1:0:+${ESP_SIZE_GIB}G" -t 1:ef00 -c 1:EFI "$TARGET"
    if (( USE_HOME )); then
      must sgdisk -n "2:0:+${ROOT_GIB}G" -t 2:8300 -c 2:root "$TARGET"
      if (( USE_SWAP )); then
        must sgdisk -n "3:0:-${SWAP_GIB}G" -t 3:8300 -c 3:home "$TARGET"
        must sgdisk -n "4:0:0" -t 4:8200 -c 4:swap "$TARGET"
      else
        must sgdisk -n "3:0:0" -t 3:8300 -c 3:home "$TARGET"
      fi
    else
      if (( USE_SWAP )); then
        must sgdisk -n "2:0:-${SWAP_GIB}G" -t 2:8300 -c 2:root "$TARGET"
        must sgdisk -n "3:0:0" -t 3:8200 -c 3:swap "$TARGET"
      else
        must sgdisk -n "2:0:0" -t 2:8300 -c 2:root "$TARGET"
      fi
    fi
    partprobe "$TARGET" 2>/dev/null || true
    udevadm settle
    sleep 2
  elif [[ $MODE == keephome ]]; then
    step "Partíciók újraépítése: $TARGET  (a /home érintetlen marad)"
    local dev num
    for dev in "${DEL_PARTS[@]}"; do
      num=$(<"/sys/class/block/${dev##*/}/partition")
      must sgdisk -d "$num" "$TARGET"
    done
    must sgdisk -n "${ESP_NUM}:${ESP_S}:${ESP_E}"   -t "${ESP_NUM}:ef00"  -c "${ESP_NUM}:EFI"  "$TARGET"
    must sgdisk -n "${ROOT_NUM}:${ROOT_S}:${ROOT_E}" -t "${ROOT_NUM}:8300" -c "${ROOT_NUM}:root" "$TARGET"
    (( USE_SWAP )) && must sgdisk -n "${SWAP_NUM}:${SWAP_S}:${SWAP_E}" -t "${SWAP_NUM}:8200" -c "${SWAP_NUM}:swap" "$TARGET"
    partprobe "$TARGET" 2>/dev/null || true
    udevadm settle
    sleep 2
    [[ $(blkid -s UUID -o value "$HOME_PART" 2>/dev/null) == "$HOME_UUID" ]] \
      || die "A /home partíció azonosítója megváltozott – leállok, hogy ne sérüljön az adat."
    for dev in "$ESP_PART" "$ROOT_PART" ${SWAP_PART:+"$SWAP_PART"}; do wipefs -af "$dev" >/dev/null 2>&1 || true; done
  fi

  # BIOS (legacy) mód: GPT lemezen a GRUB-nak BIOS boot partíció kell (a lemez eleji résbe, semmit nem mozgat)
  if [[ $BOOTMODE == bios ]]; then
    step "BIOS boot partíció ellenőrzése: $GRUB_DISK"
    ensure_bios_boot "$GRUB_DISK"
  fi

  step "Formázás"
  (( FORMAT_ESP )) && must mkfs.fat -F32 -n EFI "$ESP_PART"
  mkfs_any "$ROOT_FS" "$ROOT_PART" root
  if (( USE_HOME && FORMAT_HOME )); then mkfs_any "$HOME_FS" "$HOME_PART" home; fi
  if (( USE_SWAP )); then must mkswap -L swap "$SWAP_PART"; must swapon "$SWAP_PART"; echo "$SWAP_PART" >> "$OWN_SWAP_FILE"; fi

  step "Csatolás"
  must mount -o noatime "$ROOT_PART" /mnt
  must mkdir -p "/mnt$ESP_MOUNT"
  must mount "$ESP_PART" "/mnt$ESP_MOUNT"
  if (( USE_HOME )); then
    must mkdir -p /mnt/home
    must mount -o noatime "$HOME_PART" /mnt/home
  fi
  ok "Lemezek előkészítve."
}
