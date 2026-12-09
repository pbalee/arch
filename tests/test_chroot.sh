# A chroot-szkriptek tesztje homokozóban: külön mount-névtér, az /etc, /boot és a systemd-könyvtár fölé overlay kerül,
# a rendszerparancsok (useradd, grub-install, systemctl ...) csonkok, amelyek naplózzák a hívásaikat.
# A valódi gép fájljai érintetlenek. Root és unshare kell hozzá, különben kihagyja.
source "$(dirname "$0")/lib.sh"; cd "$(dirname "$0")/.."
if [[ $EUID -ne 0 ]] || ! command -v unshare >/dev/null; then echo "  (root/unshare hiányzik, kihagyva)"; exit 0; fi
# az overlay-mount használhatóságának próbája (egyes környezetekben tiltott)
if ! unshare -m bash -c 'mkdir -p /tmp/.blov/{u,w} && mount -t overlay overlay -o lowerdir=/etc,upperdir=/tmp/.blov/u,workdir=/tmp/.blov/w /etc' >/dev/null 2>&1; then
  echo "  (az overlay-mount nem használható ebben a környezetben, kihagyva)"; rm -rf /tmp/.blov; exit 0
fi
rm -rf /tmp/.blov

T=$(mktemp -d)
run_case() {   # run_case <név> <CFG sorok...>  → a homokozó kimenete a $T/<név> alatt
  local name=$1; shift
  local W="$T/$name"; mkdir -p "$W"/{root/lib,root/chroot,root/data,bin,ov}
  cp src/lib/00-core.sh src/lib/10-config.sh "$W/root/lib/"; cp src/chroot/*.sh "$W/root/chroot/"; cp -r src/data/files "$W/root/data/"
  { echo 'declare -gA CFG=()'; printf 'CFG[%s]=%q\n' HOSTNAME gep1 USERNAME pbalee TIMEZONE Europe/Budapest LOCALE hu_HU.UTF-8 KEYMAP hu \
      PASSWORD_HASH '$6$salt$hash'; for kv in "$@"; do printf 'CFG[%s]=%q\n' "${kv%%=*}" "${kv#*=}"; done; } >"$W/root/env.sh"
  local s
  for s in useradd usermod passwd runuser systemctl hwclock locale-gen mkinitcpio grub-install mount umount mountpoint; do
    printf '#!/bin/sh\necho "%s $*" >>"%s/calls.log"\n[ "%s" = mountpoint ] && exit 1\nexit 0\n' "$s" "$W" "$s" >"$W/bin/$s"
    chmod +x "$W/bin/$s"
  done
  printf '#!/bin/sh\nwhile [ $# -gt 0 ]; do [ "$1" = -o ] && out=$2; shift; done\necho "menuentry Arch {}" >"$out"\necho "grub-mkconfig -o $out" >>"%s/calls.log"\n' "$W" >"$W/bin/grub-mkconfig"
  chmod +x "$W/bin/grub-mkconfig"
  W="$W" unshare -m bash -c '
    set -e
    for d in /etc /boot /usr/lib/systemd/system; do mkdir -p "$d" "$W/ov/u$(echo $d|tr / _)" "$W/ov/w$(echo $d|tr / _)"
      mount -t overlay overlay -o "lowerdir=$d,upperdir=$W/ov/u$(echo $d|tr / _),workdir=$W/ov/w$(echo $d|tr / _)" "$d"; done
    mkdir -p /etc/default /etc/ufw /etc/lightdm /boot/grub /etc/sudoers.d
    printf "GRUB_TIMEOUT=3\nGRUB_CMDLINE_LINUX_DEFAULT=\"quiet\"\n#GRUB_DISABLE_OS_PROBER=false\n" >/etc/default/grub
    printf "#en_US.UTF-8 UTF-8\n#hu_HU.UTF-8 UTF-8\n" >/etc/locale.gen
    printf "ENABLED=no\n" >/etc/ufw/ufw.conf
    printf "*filter\n:ufw-user-input - [0:0]\n### END RULES ###\nCOMMIT\n" >/etc/ufw/user.rules
    printf "[Seat:*]\n#greeter-session=example-gtk-gnome\n" >/etc/lightdm/lightdm.conf
    : >/usr/lib/systemd/system/ufw.service
    export PATH="$W/bin:$PATH" BL_LOG="$W/chroot.log" BL_WARN="$W/warn.txt"
    bash "$W/root/chroot/main.sh" >"$W/out.txt" 2>&1 && echo OK >"$W/rc" || echo FAIL >"$W/rc"
    mkdir -p "$W/snap"; cp -rL /etc/hostname /etc/hosts /etc/locale.gen /etc/locale.conf /etc/vconsole.conf /etc/default/grub \
        /etc/ufw/user.rules /etc/ufw/ufw.conf /etc/lightdm/lightdm.conf /etc/sudoers.d/10-wheel /etc/systemd/zram-generator.conf "$W/snap/" 2>/dev/null || true
    stat -c %a /etc/sudoers.d/10-wheel >"$W/snap/sudoers.mode" 2>/dev/null || true
    cp /boot/grub/grub.cfg "$W/snap/" 2>/dev/null || true
  ' >"$W/ns.out" 2>&1
}
# a chroot/main.sh a saját helyéhez képest keresi a lib/-et, ezért a homokozóban a $W/root a "chroot-könyvtár"
sed_check() { grep -q "$1" "$2" 2>/dev/null; }

run_case kde 'DE=kde' 'GPU=nvidia' 'EXTRAS=samba kvm gaming'
W="$T/kde"
assert_eq "$(cat "$W/rc" 2>/dev/null)" "OK" "KDE/NVIDIA eset lefut ($(tail -3 "$W/out.txt" 2>/dev/null | tr '\n' ' '))"
assert_eq "$(cat "$W/snap/hostname")" "gep1" "gépnév"
assert_contains "$(cat "$W/snap/hosts")" "127.0.1.1	gep1.localdomain	gep1" "hosts"
assert_contains "$(cat "$W/snap/locale.gen")" $'\nhu_HU.UTF-8 UTF-8' "hu_HU locale engedélyezve"
assert_eq "$(cat "$W/snap/locale.conf")" "LANG=hu_HU.UTF-8" "locale.conf"
assert_contains "$(cat "$W/snap/vconsole.conf")" "KEYMAP=hu" "vconsole"
assert_contains "$(cat "$W/calls.log")" "useradd -m -G wheel" "felhasználó létrehozása wheel csoporttal"
assert_contains "$(cat "$W/calls.log")" '-p $6$salt$hash pbalee' "jelszó-hash átadása"
assert_contains "$(cat "$W/snap/10-wheel")" "%wheel ALL=(ALL:ALL) ALL" "sudoers szabály"
assert_eq "$(cat "$W/snap/sudoers.mode")" "440" "sudoers jogosultság"
assert_contains "$(cat "$W/snap/grub")" "GRUB_DISABLE_OS_PROBER=false" "os-prober engedélyezve"
assert_contains "$(cat "$W/snap/grub")" "nvidia-drm.modeset=1" "NVIDIA paraméterek"
assert_contains "$(cat "$W/calls.log")" "grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=GRUB" "grub-install"
assert_contains "$(cat "$W/snap/grub.cfg")" "menuentry" "grub.cfg elkészült"
assert_contains "$(cat "$W/snap/ufw.conf")" "ENABLED=yes" "ufw bekapcsolva"
ur=$(cat "$W/snap/user.rules")
assert_contains "$ur" "--dports 139,445" "samba portok"
assert_contains "$ur" "-i virbr0 -j ACCEPT" "virbr0 szabály (kvm)"
[[ ${ur%%### END RULES ###*} == *"139,445"* ]] && t_ok "a szabályok az END RULES elé kerültek" || t_fail "a szabályok rossz helyre kerültek"
assert_contains "$(cat "$W/calls.log")" "systemctl enable sddm.service" "KDE: sddm"
assert_contains "$(cat "$W/calls.log")" "systemctl enable libvirtd.service" "kvm: libvirtd"
assert_contains "$(cat "$W/snap/zram-generator.conf")" "zstd" "zram"

run_case xfce 'DE=xfce' 'GPU=amd' 'EXTRAS='
W="$T/xfce"
assert_eq "$(cat "$W/rc" 2>/dev/null)" "OK" "XFCE/AMD eset lefut ($(tail -3 "$W/out.txt" 2>/dev/null | tr '\n' ' '))"
assert_contains "$(cat "$W/snap/lightdm.conf")" "greeter-session=lightdm-gtk-greeter" "lightdm greeter"
assert_contains "$(cat "$W/calls.log")" "systemctl enable lightdm.service" "XFCE: lightdm"
assert_not_contains "$(cat "$W/snap/grub")" "nvidia" "AMD-nél nincs nvidia paraméter"
assert_not_contains "$(cat "$W/snap/user.rules")" "139,445" "samba nélkül nincs samba-szabály"
[[ -n ${KEEP:-} ]] || rm -rf "$T"
t_done
