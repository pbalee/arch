# shellcheck shell=bash
ask_disk() {
  MODE=$(menu "Lemezkezelés" "Hogyan állítsuk össze a partíciókat?" \
      new      "ÚJ partíciós tábla egy lemezen (TELJES törlés, mindent újra)" \
      keephome "A lemezen lévő /home MEGTARTÁSA, a többi (EFI, root, swap) újra" \
      existing "MEGLÉVŐ partíciók kézi kiválasztása (több lemez, saját elrendezés)") || cancel

  USE_HOME=0; USE_SWAP=0; FORMAT_HOME=1; FORMAT_ESP=1
  ROOT_FS=ext4; HOME_FS=ext4; SWAP_GIB=0; ROOT_GIB=0
  ESP_PART=""; ROOT_PART=""; HOME_PART=""; SWAP_PART=""; TARGET=""
  USED_PARTS=(); DEL_PARTS=(); HOME_UUID=""
  ESP_NUM=1; ROOT_NUM=2; SWAP_NUM=3

  case $MODE in
    new)      ask_disk_new ;;
    keephome) ask_disk_keephome ;;
    *)        ask_disk_existing ;;
  esac

  # BIOS-os GRUB: erre a lemezre kerül (új / keephome: a céllemez; meglévő partícióknál a boot partíció lemeze)
  if [[ -n $TARGET ]]; then GRUB_DISK=$TARGET
  else GRUB_DISK=/dev/$(lsblk -no PKNAME "$ESP_PART" 2>/dev/null | head -n1); fi

  # USB-s cél: a rendszerindító csak magára a meghajtóra kerül, az alaplap UEFI-bejegyzései (NVRAM) nem változnak
  USB_TARGET=0
  if is_usb_disk "$GRUB_DISK"; then
    USB_TARGET=1
    msg "USB-s meghajtó" "A rendszerindító erre az USB-s meghajtóra kerül: $GRUB_DISK

Mit jelent ez?
 - A GRUB csak az USB-s meghajtóra települ (UEFI: EFI/BOOT/BOOTX64.EFI).
 - Az alaplap rendszerindító bejegyzéseihez a telepítő NEM nyúl:
   a gép alapból ugyanazt indítja, mint eddig.
 - Az USB-s rendszert a gép boot menüjéből indíthatod
   (bekapcsoláskor F8 / F11 / F12 / Esc, géptől függ)."
    if [[ ${GPU:-} != portable ]] && yn "Hordozható rendszer" "Az USB-s rendszert más gépen is használni szeretnéd?

IGEN = HORDOZHATÓ mód: Intel + AMD + NVIDIA illesztők egyszerre, mindkét processzor-mikrokód, és az initramfs nem a mostani gép hardveréhez igazodik. Nagyobb lesz, de bármely gépen indulhat. (Az NVIDIA-illesztő csak RTX 20xx / GTX 16xx és újabb kártyát ismer.)
NEM = a mostani gép videókártyájához igazított rendszer (kisebb, de más gépen elakadhat)."; then
      GPU=portable
    fi
  fi
}

ask_disk_new() {
  local -a dm
  mapfile -t dm < <(list_disks)
  (( ${#dm[@]} > 0 )) || die "Nem találtam telepíthető lemezt."
  TARGET=$(menu "Célmeghajtó" "Melyik lemezre telepítsünk?\n(A lemez TELJES tartalma törlődni fog!)" "${dm[@]}") || cancel
  DISK_GIB=$(( $(blockdev --getsize64 "$TARGET") / 1073741824 ))
  (( DISK_GIB >= 20 )) || die "A lemez túl kicsi ($DISK_GIB GiB), legalább 20 GiB kell."

  local ram_kb ram_gib swap_def
  ram_kb=$(awk '/^MemTotal/ {print $2}' /proc/meminfo)
  ram_gib=$(( (ram_kb + 1048575) / 1048576 ))
  swap_def=$(( (ram_gib + 1) / 2 ))
  (( swap_def < 1 )) && swap_def=1
  SWAP_GIB=$(ask_int "Swap" "Swap mérete GiB-ben. Ajánlott: ${swap_def} GiB.\n0 = NINCS swap." "$swap_def" 0 64) || cancel
  (( SWAP_GIB > 0 )) && USE_SWAP=1

  if yn "Külön /home" "Legyen külön /home partíció?"; then
    USE_HOME=1
    local root_def=$DEFAULT_ROOT_GIB root_max
    root_max=$(( DISK_GIB - ESP_SIZE_GIB - SWAP_GIB - 5 ))   # legalább 5 GiB maradjon a /home-nak
    (( root_def > root_max )) && root_def=$root_max
    (( DISK_GIB < 150 && root_def > DISK_GIB / 2 )) && root_def=$(( DISK_GIB / 2 ))
    (( root_def < 15 )) && root_def=15
    (( root_max >= 15 )) || die "Nincs elég hely külön /home-hoz ($DISK_GIB GiB lemez)."
    ROOT_GIB=$(ask_int "Root mérete" "A root (/) partíció mérete GiB-ben (15 - ${root_max}).\nA /home a maradék helyet kapja." "$root_def" 15 "$root_max") || cancel
    HOME_FS=$(pick_fs "/home fájlrendszere") || cancel
  fi
  ROOT_FS=$(pick_fs "Root (/) fájlrendszere") || cancel

  ESP_PART=$(part_path "$TARGET" 1)
  ROOT_PART=$(part_path "$TARGET" 2)
  local n=3
  (( USE_HOME )) && { HOME_PART=$(part_path "$TARGET" $n); n=$((n+1)); }
  (( USE_SWAP )) && SWAP_PART=$(part_path "$TARGET" $n)
  ESP_MOUNT=/boot
}

# A /home MARAD: a mellette lévő területet számoljuk át (tiszta aritmetika, külön tesztelhető)
#   bemenet: logikai szektorméret, home start/méret (512-es egységben), lemezméret bájtban
keephome_math() {
  local lss=$1 hs512=$2 hl512=$3 disk_bytes=$4
  local gib=$(( 1073741824 / lss )) align=$(( 1048576 / lss ))
  local h_start=$(( hs512 * 512 / lss )) h_len=$(( hl512 * 512 / lss ))
  local h_end=$(( h_start + h_len - 1 )) disk_ls=$(( disk_bytes / lss ))
  ESP_S=$align
  ESP_E=$(( ESP_S + ESP_SIZE_GIB * gib - 1 ))
  ROOT_S=$(( ESP_E + 1 ))
  ROOT_E=$(( h_start - 1 ))
  ROOT_GIB=$(( (ROOT_E - ROOT_S + 1) / gib ))
  TAIL_S=$(( (h_end + 1 + align - 1) / align * align ))
  TAIL_GIB=$(( (disk_ls - 34 - TAIL_S) / gib ))
  (( TAIL_GIB < 0 )) && TAIL_GIB=0
  GIB_SECT=$gib
  return 0
}

ask_disk_keephome() {
  local -a dm items=()
  mapfile -t dm < <(list_disks)
  (( ${#dm[@]} > 0 )) || die "Nem találtam lemezt."
  TARGET=$(menu "Célmeghajtó" "Melyik lemezen van a megtartandó /home partíció?\n\nA /home MARAD; a lemez TÖBBI partíciója (EFI, root, swap...)\nTÖRLŐDIK, és újra létrejön." "${dm[@]}") || cancel
  [[ $(lsblk -dno PTTYPE "$TARGET" 2>/dev/null) == gpt ]] || die "A $TARGET lemez nem GPT táblás, ez a mód csak GPT-vel működik."

  local dev
  while read -r dev; do
    items+=("$dev" "$(lsf SIZE "$dev")  $(lsf FSTYPE "$dev")  $(lsf LABEL "$dev")")
  done < <(lsblk -pnro NAME,TYPE "$TARGET" | awk '$2=="part"{print $1}')
  (( ${#items[@]} > 0 )) || die "A $TARGET lemezen nincs partíció."
  HOME_PART=$(menu "/home partíció" "Melyik partíció a megtartandó /home?" "${items[@]}") || cancel
  HOME_FS=$(blkid -s TYPE -o value "$HOME_PART" 2>/dev/null || true)
  case $HOME_FS in ext4|btrfs|xfs) ;; *) die "A $HOME_PART fájlrendszere ('${HOME_FS:-ismeretlen}') nem használható /home-nak (ext4/btrfs/xfs kell)." ;; esac
  HOME_UUID=$(blkid -s UUID -o value "$HOME_PART")
  USE_HOME=1; FORMAT_HOME=0; FORMAT_ESP=1

  local sys=/sys/class/block/${HOME_PART##*/} lss
  lss=$(blockdev --getss "$TARGET")
  keephome_math "$lss" "$(<"$sys/start")" "$(<"$sys/size")" "$(blockdev --getsize64 "$TARGET")"
  (( ROOT_GIB >= 15 )) || die "A /home előtt csak ${ROOT_GIB} GiB hely van (EFI + root), legalább 16 GiB kell.\nEnnél a /home-nál ez a mód nem használható."

  # Swap: a /home MÖGÖTTI szabad helyből
  local ram_kb ram_gib swap_def
  ram_kb=$(awk '/^MemTotal/ {print $2}' /proc/meminfo)
  ram_gib=$(( (ram_kb + 1048575) / 1048576 ))
  swap_def=$(( (ram_gib + 1) / 2 )); (( swap_def < 1 )) && swap_def=1
  (( swap_def > TAIL_GIB )) && swap_def=$TAIL_GIB
  if (( TAIL_GIB >= 1 )); then
    SWAP_GIB=$(ask_int "Swap" "A /home mögött ${TAIL_GIB} GiB szabad hely van.\nSwap mérete GiB-ben. Ajánlott: ${swap_def} GiB.\n0 = NINCS swap." "$swap_def" 0 "$TAIL_GIB") || cancel
  else
    msg "Swap" "A /home mögött nincs elég szabad hely, swap partíció nélkül telepítek."
    SWAP_GIB=0
  fi
  if (( SWAP_GIB > 0 )); then
    USE_SWAP=1
    SWAP_S=$TAIL_S
    SWAP_E=$(( SWAP_S + SWAP_GIB * GIB_SECT - 1 ))
  fi

  # Partíciószámok: a /home száma kimarad
  local hnum nums=() cand=1
  hnum=$(<"$sys/partition")
  while (( ${#nums[@]} < 3 )); do (( cand == hnum )) || nums+=("$cand"); cand=$((cand+1)); done
  ESP_NUM=${nums[0]}; ROOT_NUM=${nums[1]}; SWAP_NUM=${nums[2]}

  # Mi törlődik?
  local list=""
  while read -r dev; do
    [[ $dev == "$HOME_PART" ]] && continue
    DEL_PARTS+=("$dev")
    list+="  $dev   $(lsf SIZE "$dev")  $(lsf FSTYPE "$dev")  $(lsf LABEL "$dev")\n"
  done < <(lsblk -pnro NAME,TYPE "$TARGET" | awk '$2=="part"{print $1}')
  ynn "Törlendő partíciók" "A(z) $HOME_PART ($HOME_FS) /home MEGMARAD.\n\nEzek a partíciók TÖRLŐDNEK, majd újra létrejönnek:\n${list}\nA root ${ROOT_GIB} GiB lesz (a /home előtti teljes hely).\n\nBiztosan ezt akarod?" || cancel

  ROOT_FS=$(pick_fs "Root (/) fájlrendszere") || cancel
  ESP_PART=$(part_path "$TARGET" "$ESP_NUM")
  ROOT_PART=$(part_path "$TARGET" "$ROOT_NUM")
  (( USE_SWAP )) && SWAP_PART=$(part_path "$TARGET" "$SWAP_NUM")
  ESP_MOUNT=/boot
}

ask_disk_existing() {
  msg "Meglévő partíciók" "Válaszd ki a partíciókat. A meglévő /home adatait is itt döntheted el."
  if [[ $BOOTMODE == bios ]]; then
    ESP_PART=$(pick_part "Boot partíció" "BIOS (legacy) mód: melyik legyen a /boot partíció (FAT32)?\n(Ha később UEFI-ből is indítanád, ugyanez lesz az EFI partíció.)") || cancel
  else
    ESP_PART=$(pick_part "EFI (boot) partíció" "Melyik az EFI System Partition (FAT32)?") || cancel
  fi
  USED_PARTS+=("$ESP_PART")
  local esp_fs; esp_fs=$(blkid -s TYPE -o value "$ESP_PART" 2>/dev/null || true)
  if [[ $esp_fs == vfat ]]; then
    ynn "EFI formázása" "Formázzam az EFI partíciót?\n\nNEM ajánlott, ha Windows is használja!" && FORMAT_ESP=1 || FORMAT_ESP=0
  else
    FORMAT_ESP=1
  fi

  ROOT_PART=$(pick_part "Root (/) partíció" "Melyik partícióra kerüljön a rendszer?") || cancel
  USED_PARTS+=("$ROOT_PART")
  ROOT_FS=$(pick_fs "Root (/) fájlrendszere") || cancel

  if yn "Külön /home" "Van külön /home partíció?"; then
    USE_HOME=1
    HOME_PART=$(pick_part "/home partíció" "Melyik partíció legyen a /home?") || cancel
    USED_PARTS+=("$HOME_PART")
    if ynn "/home formázása" "Formázzam a /home partíciót?\n\nIGEN = Minden adat törlődik tiszta lappal.\nNEM = A meglévő fájlok és beállítások MEGMARADNAK."; then
      FORMAT_HOME=1
      HOME_FS=$(pick_fs "/home fájlrendszere") || cancel
    else
      FORMAT_HOME=0
      HOME_FS=$(blkid -s TYPE -o value "$HOME_PART" 2>/dev/null || true)
      [[ -n $HOME_FS ]] || die "A $HOME_PART partíción nem ismerhető fel fájlrendszer."
    fi
  fi

  if yn "Swap" "Használjunk swap partíciót?"; then
    SWAP_PART=$(pick_part "Swap partíció" "Melyik partíció legyen a swap?") || cancel
    USED_PARTS+=("$SWAP_PART"); USE_SWAP=1
  fi

  # BIOS mód GPT lemezen: kell hely a BIOS boot partíciónak (a lemez eleji résben)
  if [[ $BOOTMODE == bios ]]; then
    local bdisk; bdisk=/dev/$(lsblk -no PKNAME "$ESP_PART" 2>/dev/null | head -n1)
    if is_gpt "$bdisk" && ! has_bios_boot "$bdisk" && ! disk_bios_gap "$bdisk" >/dev/null; then
      ynn "BIOS boot" "A(z) $bdisk GPT lemez, és nincs az elején hely BIOS boot partíciónak.\nA BIOS-os GRUB telepítése így valószínűleg NEM fog sikerülni.\n\nMegoldás: indítsd a telepítőt UEFI módban, vagy válaszd az ÚJ partíciós tábla módot.\n\nMégis folytatod?" || cancel
    fi
  fi

  local esp_mb; esp_mb=$(( $(blockdev --getsize64 "$ESP_PART") / 1048576 ))
  if (( FORMAT_ESP == 1 && esp_mb >= 500 )); then ESP_MOUNT=/boot; else ESP_MOUNT=/boot/efi; fi
}

# méret zárójelben: meglévő partíciónál a valós méret, új partíciónál a tervezett (GiB)
sz_dev()  { local b; b=$(blockdev --getsize64 "$1" 2>/dev/null) && [[ $b =~ ^[0-9]+$ ]] \
              && awk -v b="$b" 'BEGIN{printf "(%.1f GiB)", b/1073741824}'; }
sz_plan() { printf '(kb. %s GiB)' "$1"; }

confirm_all() {
  local s="" esp_sz root_sz home_sz swap_sz dsk
  dsk=$(blockdev --getsize64 "$TARGET" 2>/dev/null) && DISK_GIB=$(( dsk / 1073741824 ))
  case $MODE in
    new)
      esp_sz=$(sz_plan "$ESP_SIZE_GIB")
      if (( USE_HOME )); then
        root_sz=$(sz_plan "$ROOT_GIB")
        home_sz=$(sz_plan $(( DISK_GIB - ESP_SIZE_GIB - ROOT_GIB - SWAP_GIB )))
      else
        root_sz=$(sz_plan $(( DISK_GIB - ESP_SIZE_GIB - SWAP_GIB )))
      fi
      swap_sz=$(sz_plan "$SWAP_GIB") ;;
    keephome)
      esp_sz=$(sz_plan "$ESP_SIZE_GIB"); root_sz=$(sz_plan "$ROOT_GIB")
      home_sz=$(sz_dev "$HOME_PART"); swap_sz=$(sz_plan "$SWAP_GIB") ;;
    *)
      esp_sz=$(sz_dev "$ESP_PART"); root_sz=$(sz_dev "$ROOT_PART")
      home_sz=$(sz_dev "$HOME_PART"); swap_sz=$(sz_dev "$SWAP_PART") ;;
  esac
  s+="Gépnév:         $HOSTNAME_\n"
  s+="Felhasználó:    $USERNAME_\n"
  s+="Asztali:        $DE     Videókártya: $GPU\n"
  s+="Rendszerindító téma (GRUB): $GRUBTHEME\n"
  if [[ $BOOTMODE == bios ]]; then
    s+="Rendszerindítás: BIOS (legacy), GRUB a(z) $GRUB_DISK lemezre$( ((FORMAT_ESP)) && echo ' + UEFI tartalék' )\n"
  else
    s+="Rendszerindítás: UEFI\n"
  fi
  (( ${USB_TARGET:-0} )) && s+="USB-s meghajtó: igen – az alaplap boot-bejegyzései NEM változnak, indítás a boot menüből\n"
  [[ -n ${KPARAMS:-} ]] && s+="Kernelparaméterek: $KPARAMS\n"
  (( ${WIFI_WL:-0} )) && s+="Wifi: Broadcom (broadcom-wl-dkms driver)\n"
  [[ $DE == kde ]] && s+="KDE kinézet:    $KDELOOK\n"
  s+="\nTELEPÍTENDŐ EXTRÁK:\n"
  if [[ -n $EXTRAS ]]; then
    local x; while read -r x; do [[ -n $x ]] && s+="   [x] ${XT[$x]:-$x}\n"; done <<<"$EXTRAS"
  else
    s+="   (nincs kijelölve extra)\n"
  fi
  s+="\n"
  case $MODE in
    new)      s+="LEMEZ:  $(usb_tag "$TARGET")$TARGET  ($DISK_GIB GiB)  --  a TELJES tartalma TÖRLŐDIK!\n"
              s+="        $(lsf MODEL "$TARGET")  [sorozatszám: $(lsf SERIAL "$TARGET")]\n" ;;
    keephome) s+="LEMEZ:  $(usb_tag "$TARGET")$TARGET  ($DISK_GIB GiB)  --  a /home MARAD, törlődik: ${DEL_PARTS[*]}\n" ;;
    *)        s+="LEMEZ:  meglévő partíciók használata\n" ;;
  esac
  s+="  EFI   $ESP_PART  ->  $ESP_MOUNT   $( ((FORMAT_ESP)) && echo '[FORMÁZÁS]' || echo '[megmarad]' )  $esp_sz\n"
  s+="  root  $ROOT_PART  ($ROOT_FS)   [FORMÁZÁS]  $root_sz\n"
  if (( USE_HOME )); then
    s+="  home  $HOME_PART  ($HOME_FS)   $( ((FORMAT_HOME)) && echo '[FORMÁZÁS]' || echo '[ADATOK MEGMARADNAK]' )  $home_sz\n"
  else
    s+="  home  (nincs külön partíció – a root kapja a helyet)\n"
  fi
  if (( USE_SWAP )); then s+="  swap  $SWAP_PART  $swap_sz\n"; else s+="  swap  (nincs)\n"; fi
  s+="\nElindítsuk a telepítést?"
  dialog --backtitle "$BACKTITLE" --cr-wrap --no-collapse --defaultno \
         --title "Összegzés" --yesno "$s" 0 0 || cancel
}
