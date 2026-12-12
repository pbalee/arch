#!/usr/bin/env bash
# Hardverfelismerés: kernelparaméterek, videókártya, Broadcom wifi, GRUB-felbontás, BIOS boot rés (tiszta függvények)
cd "$(dirname "${BASH_SOURCE[0]}")/.."; source tests/lib.sh
source src/config.sh
source src/steps/15-hardware.sh

# --- kernelparaméterek a live parancssorból ---
assert_eq "$(kparams_from_cmdline 'BOOT_IMAGE=/arch/boot/x86_64/vmlinuz-linux archisobasedir=arch archisosearchuuid=2026-12-01 cow_spacesize=10G acpi=noirq nomodeset i915.enable_psr=0 quiet')" \
          "acpi=noirq nomodeset i915.enable_psr=0" "cmdline: csak a gépspecifikus paraméterek"
assert_eq "$(kparams_from_cmdline 'initrd=\arch\boot\x86_64\initramfs-linux.img archisolabel=ARCH_202612')" "" "cmdline: semmi gépspecifikus"
assert_eq "$(kparams_from_cmdline 'acpi_backlight=vendor pci=noacpi intel_iommu=off processor.ignore_ppc=1')" \
          "acpi_backlight=vendor pci=noacpi intel_iommu=off processor.ignore_ppc=1" "cmdline: acpi_*/pci/iommu/processor"

# --- összefésülés ---
assert_eq "$(kparams_merge 'acpi=noirq' 'nomodeset acpi=noirq')" "acpi=noirq" "ismert gépnél a nomodeset kimarad, nincs ismétlés"
assert_eq "$(kparams_merge '' 'nomodeset')" "nomodeset" "ismeretlen gépnél a nomodeset megmarad"
assert_eq "$(kparams_merge '' '')" "" "üres + üres = üres"
assert_eq "${KPARAM_QUIRKS[Latitude E5410]}" "acpi=noirq" "quirk-tábla: Latitude E5410"

# --- érvényesség ---
kparams_valid "acpi=noirq i915.enable_psr=0" && t_ok "érvényes paraméterek" || t_fail "érvényes paraméterek"
kparams_valid "" && t_ok "üres is érvényes" || t_fail "üres is érvényes"
kparams_valid 'acpi=off"; rm -rf /' && t_fail "veszélyes karakterek átmentek" || t_ok "idézőjel/pontosvessző elutasítva"
kparams_valid 'a|b' && t_fail "| átment" || t_ok "| elutasítva"

# --- videókártya ---
E5410='00:02.0 VGA compatible controller [0300]: Intel Corporation Core Processor Integrated Graphics Controller [8086:0046] (rev 02)
02:00.0 Network controller [0280]: Broadcom Inc. and subsidiaries BCM43224 802.11a/b/g/n [14e4:4353] (rev 01)'
assert_eq "$(gpu_from_lspci "$E5410")" "intel" "E5410: Intel"
HYB='00:02.0 VGA compatible controller [0300]: Intel Corporation UHD Graphics 630 [8086:3e92]
01:00.0 VGA compatible controller [0300]: NVIDIA Corporation TU106 [GeForce RTX 2060] [10de:1f08] (rev a1)'
assert_eq "$(gpu_from_lspci "$HYB")" "nvidia" "Intel + NVIDIA: nvidia"
assert_eq "$(gpu_from_lspci '06:00.0 VGA compatible controller [0300]: Advanced Micro Devices, Inc. [AMD/ATI] Navi 23 [1002:73ff]')" "amd" "AMD"
assert_eq "$(gpu_from_lspci '00:01.0 VGA compatible controller [0300]: Red Hat, Inc. Virtio GPU [1af4:1050]')" "other" "VM: other"
assert_eq "$(gpu_from_lspci '')" "other" "lspci nélkül: other"

# --- Broadcom wifi ---
bcm_wl_needed "$E5410" && t_ok "E5410 BCM43224: broadcom-wl kell" || t_fail "E5410 BCM43224: broadcom-wl kell"
bcm_wl_needed '03:00.0 Network controller [0280]: Intel Corporation Wi-Fi 6 AX200 [8086:2723]' && t_fail "Intel wifi: wl nem kell" || t_ok "Intel wifi: wl nem kell"
bcm_wl_needed '02:00.0 Ethernet controller [0200]: Broadcom Inc. NetXtreme BCM5761 [14e4:1680]' && t_fail "Broadcom ethernet: wl nem kell" || t_ok "Broadcom ethernet: wl nem kell"

# --- GRUB-felbontás ---
assert_eq "$(gfxmode_for '1280,800')"  "1280x800,auto"  "1280x800-as laptop: natív"
assert_eq "$(gfxmode_for '1920,1080')" "1920x1080,auto" "Full HD: marad 1920x1080"
assert_eq "$(gfxmode_for '2560,1440')" "1920x1080,auto" "nagyobb kijelző: 1920x1080 (a témák miatt)"
assert_eq "$(gfxmode_for '800,600')"   "auto"           "800x600 (nomodeset/VGA): auto"
assert_eq "$(gfxmode_for '')"          "auto"           "ismeretlen: auto"

# --- BIOS boot rés ---
assert_eq "$(bios_gap_range 34 2048 512)" "34 2047" "512 B szektor, első partíció 1 MiB-on"
assert_eq "$(bios_gap_range 6 256 4096)" "6 255"    "4K szektor, első partíció 1 MiB-on"
bios_gap_range 34 63 512 >/dev/null && t_fail "63-as kezdetnél nincs hely" || t_ok "63-as kezdetnél nincs hely (régi MBR-szerű)"
assert_eq "$(bios_gap_range 34 4096 512)" "34 2047" "később kezdődő partíciónál is csak az első 1 MiB"
t_done
