#!/usr/bin/env bash
# Hordozható (USB-s) mód: csomaglista (minden GPU-illesztő, mindkét mikrokód), initramfs autodetect nélkül, felajánlás az USB-s dialógusban
cd "$(dirname "${BASH_SOURCE[0]}")/.."; source tests/lib.sh
warn() { :; }; say() { :; }
source src/steps/20-disk-lib.sh; source src/steps/35-ask-disk.sh; source src/steps/45-packages.sh; source src/chroot/10-phase1.sh
source src/data/files/lib/bluelight/parts/05-catalog.sh; catalog_load src/data/files/extras.conf

# csomaglista
DE=xfce GPU=portable DARKTHEME=none KDELOOK=none EXTRAS=""; has() { grep -qx "$1" <<<"$EXTRAS"; }
build_package_list; p=" ${PKGS[*]} "
for x in mesa vulkan-radeon vulkan-intel intel-media-driver nvidia-open nvidia-utils lib32-nvidia-utils intel-ucode amd-ucode; do
  [[ $p == *" $x "* ]] && t_ok "portable: $x" || t_fail "portable: hiányzik $x"
done
[[ $p != *" libva-nvidia-driver "* ]] && t_ok "portable: nincs libva-nvidia-driver" || t_fail "portable: libva-nvidia-driver bekerült"
GPU=amd; build_package_list; p=" ${PKGS[*]} "
[[ $p != *" nvidia-open "* ]] && t_ok "amd: nincs NVIDIA" || t_fail "amd: NVIDIA bekerült"

# initramfs: az autodetect kikerül, a többi hook marad
f=$(mktemp); trap 'rm -f "$f"' EXIT
echo 'HOOKS=(base udev autodetect microcode modconf kms keyboard keymap consolefont block filesystems fsck)' > "$f"
mkinitcpio_portable "$f"
assert_eq "$(cat "$f")" 'HOOKS=(base udev microcode modconf kms keyboard keymap consolefont block filesystems fsck)' "autodetect kivéve, a többi hook marad"

t_done
