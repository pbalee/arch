# shellcheck shell=bash
# ------------------------------------------------- hardver felismerése ------
# Rendszerindítás módja (UEFI / BIOS), videókártya, Broadcom wifi, gépspecifikus kernelparaméterek,
# GRUB-felbontás. A *_from / *_for / *_merge függvények tiszták (bemenet -> kimenet), a tesztek közvetlenül hívják őket.

# A broadcom-wl (wl) driverrel működő Broadcom wifi chipek PCI-azonosítói (14e4:xxxx)
WL_IDS="4311 4312 4315 4727 4328 4329 432a 432b 432c 432d 4331 4353 4357 4358 4359 4365 43a0 43b1"

# A live rendszer kernel-parancssorából csak a gépspecifikus paramétereket vesszük át (archiso*, initrd stb. nem kell)
kparams_from_cmdline() {   # <cmdline>
  local -a all out=(); local p
  read -ra all <<<"$1"
  for p in "${all[@]}"; do
    case $p in
      acpi=*|acpi_*=*|pci=*|noapic|nolapic|nomodeset|i915.*|intel_iommu=*|iommu=*|processor.*|intel_idle.*|video=*) out+=("$p") ;;
    esac
  done
  printf '%s' "${out[*]}"
}

# Gépspecifikus javítás + átvett paraméterek, ismétlés nélkül. A nomodeset is marad, ha a live rendszert azzal indítottad
# (az új kernellel nem biztos, hogy a gépspecifikus javítás egymagában elég) – a kérdésnél törölhető.
kparams_merge() {   # <gépspecifikus> <átvett>
  local -a a b out=(); local p
  local -A seen=()
  read -ra a <<<"$1"; read -ra b <<<"$2"
  for p in "${a[@]}" "${b[@]}"; do
    [[ -n ${seen[$p]:-} ]] && continue
    seen[$p]=1; out+=("$p")
  done
  printf '%s' "${out[*]}"
}

# Csak biztonságos karakterek (az /etc/default/grub idézőjelei közé és sed-be kerül)
kparams_valid() { [[ $1 =~ ^[A-Za-z0-9_.,=:/+-]*([[:space:]]+[A-Za-z0-9_.,=:/+-]+)*[[:space:]]*$ ]]; }

# lspci -nn kimenetéből a videókártya gyártója: nvidia > amd > intel > other
gpu_from_lspci() {   # <lspci -nn kimenet>
  local l best=other
  while read -r l; do
    [[ $l =~ \[(0300|0302|0380)\] ]] || continue
    [[ $l =~ \[([0-9a-f]{4}):[0-9a-f]{4}\] ]] || continue
    case ${BASH_REMATCH[1]} in
      10de) best=nvidia ;;
      1002) [[ $best == nvidia ]] || best=amd ;;
      8086) [[ $best == other ]] && best=intel ;;
    esac
  done <<<"$1"
  printf '%s' "$best"
}

# Kell-e a broadcom-wl-dkms (a gépben lévő Broadcom wifi chip a wl driverrel megy)
bcm_wl_needed() {   # <lspci -nn kimenet>
  local l
  while read -r l; do
    [[ $l =~ \[0280\] ]] || continue
    [[ $l =~ \[14e4:([0-9a-f]{4})\] ]] || continue
    [[ " $WL_IDS " == *" ${BASH_REMATCH[1]} "* ]] && return 0
  done <<<"$1"
  return 1
}

# GRUB-felbontás a live rendszer képernyőjéből ("szélesség,magasság").
# Full HD vagy nagyobb kijelzőn marad az eddigi 1920x1080 (a GRUB-témák arra készültek), kisebben a natív felbontás.
gfxmode_for() {   # <fb0/virtual_size>
  local w=${1%%,*} h=${1#*,}
  if [[ $w =~ ^[0-9]+$ && $h =~ ^[0-9]+$ ]] && (( w >= 1024 && h >= 600 )); then
    if (( w >= 1920 && h >= 1080 )); then printf '1920x1080,auto'; else printf '%sx%s,auto' "$w" "$h"; fi
  else
    printf 'auto'
  fi
}

# BIOS-os GRUB GPT lemezen: a lemez eleji szabad résbe (a GPT-tábla és az első partíció között) fér a BIOS boot partíció.
# Kimenet: "első utolsó" szektor, vagy 1-es visszatérés, ha nincs elég hely (legalább 256 KiB kell).
bios_gap_range() {   # <első használható szektor> <legkisebb partíció-kezdet> <logikai szektorméret>
  local first=$1 minstart=$2 lss=$3 align end
  align=$(( 1048576 / lss ))
  end=$(( (minstart < align ? minstart : align) - 1 ))
  (( (end - first + 1) * lss >= 262144 )) || return 1
  printf '%s %s' "$first" "$end"
}

detect_hardware() {
  step "Hardver felismerése"
  if [[ -d /sys/firmware/efi ]]; then BOOTMODE=uefi; else BOOTMODE=bios; fi
  local pci="" cmdline=""
  command -v lspci >/dev/null && pci=$(lspci -nn 2>/dev/null)
  GPU_DETECTED=$(gpu_from_lspci "$pci")
  WIFI_WL=0; bcm_wl_needed "$pci" && WIFI_WL=1
  DMI_PRODUCT=$(sed 's/[[:space:]]*$//' /sys/class/dmi/id/product_name 2>/dev/null || true)
  KPARAM_QUIRK=${KPARAM_QUIRKS[${DMI_PRODUCT:-?}]:-}
  cmdline=$(cat /proc/cmdline 2>/dev/null || true)
  KPARAMS=$(kparams_merge "$KPARAM_QUIRK" "$(kparams_from_cmdline "$cmdline")")
  GFXMODE=$(gfxmode_for "$(cat /sys/class/graphics/fb0/virtual_size 2>/dev/null || true)")
  {
    echo "BOOTMODE=$BOOTMODE GPU=$GPU_DETECTED WIFI_WL=$WIFI_WL GFXMODE=$GFXMODE"
    echo "DMI=${DMI_PRODUCT:-?} QUIRK=${KPARAM_QUIRK:-} KPARAMS=${KPARAMS:-}"
  } >> "$LOG_FILE"
  ok "Indítás: $( [[ $BOOTMODE == bios ]] && echo 'BIOS (legacy)' || echo UEFI ),  gép: ${DMI_PRODUCT:-ismeretlen},  videó: $GPU_DETECTED"
  (( WIFI_WL )) && ok "Broadcom wifi: a broadcom-wl-dkms driver is felkerül."
  [[ -n $KPARAM_QUIRK ]] && ok "Ismert gép, kernelparaméter-javítás: $KPARAM_QUIRK"
  return 0
}

# --- BIOS boot partíció (GPT lemezen a BIOS-os GRUB-nak kell) ---
BIOS_BOOT_GUID=21686148-6449-6e6f-744e-656564454649
is_gpt()        { [[ $(lsblk -dno PTTYPE "$1" 2>/dev/null) == gpt ]]; }
has_bios_boot() { lsblk -nro PARTTYPE "$1" 2>/dev/null | grep -qix "$BIOS_BOOT_GUID"; }

# A lemez eleji szabad rés ("első utolsó" logikai szektor), vagy 1-es visszatérés, ha nincs elég hely
disk_bios_gap() {   # <lemez>
  local disk=$1 lss first minstart=-1 s p
  lss=$(blockdev --getss "$disk" 2>/dev/null) || return 1
  first=$(sgdisk -p "$disk" 2>/dev/null | sed -n 's/.*First usable sector is \([0-9]*\).*/\1/p')
  [[ $lss =~ ^[0-9]+$ && $first =~ ^[0-9]+$ ]] || return 1
  while read -r p; do
    s=$(( $(<"/sys/class/block/${p##*/}/start") * 512 / lss ))
    (( minstart < 0 || s < minstart )) && minstart=$s
  done < <(lsblk -pnro NAME,TYPE "$disk" | awk '$2=="part"{print $1}')
  (( minstart < 0 )) && minstart=$(( 1048576 / lss ))
  bios_gap_range "$first" "$minstart" "$lss"
}

# Létrehozza a BIOS boot partíciót a lemez eleji résben (meglévő partíciókhoz nem nyúl). MBR lemeznél nem kell.
ensure_bios_boot() {   # <lemez>
  local disk=$1 range
  is_gpt "$disk" || return 0
  if has_bios_boot "$disk"; then ok "BIOS boot partíció már van a(z) $disk lemezen."; return 0; fi
  if range=$(disk_bios_gap "$disk"); then
    must sgdisk -a 1 -n "0:${range% *}:${range#* }" -t 0:ef02 -c 0:BIOSBOOT "$disk"
    partprobe "$disk" 2>/dev/null || true
    udevadm settle
    ok "BIOS boot partíció létrehozva a(z) $disk elején (szektor ${range% *}-${range#* })."
  else
    warn "A(z) $disk elején nincs hely BIOS boot partíciónak – a BIOS-os GRUB telepítése valószínűleg nem fog sikerülni."
  fi
}
