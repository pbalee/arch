# Teljes folyamat próba módban (lemezhez nem nyúl): a vezérlés, a csomaglista és a kimenet ellenőrzése
source "$(dirname "$0")/lib.sh"; cd "$(dirname "$0")/.."
export BL_LOG=$(mktemp) BL_WARN=$(mktemp) BL_PKGLIST=$(mktemp)
out=$(BL_PASSWORD=teszt bash src/main.sh --config docs/example.conf --unattended --dry-run 2>&1); rc=$?
out=$(sed "s/\x1b\[[0-9;]*m//g" <<<"$out")
assert_eq "$rc" "0" "a dry-run hibátlanul lefut"
assert_contains "$out" "DRY: sgdisk -n 1:0:+1G -t 1:ef00 -c 1:EFI /dev/vda" "EFI partíció terve"
assert_contains "$out" "DRY: mkfs.ext4 -q -F -L root /dev/vda2" "gyökér formázás terve"
assert_contains "$out" "DRY: mount -o noatime /dev/vda2 /mnt" "csatolás terve"
pk=$(cat "$BL_PKGLIST")
assert_contains "$pk" "plasma-meta" "KDE csomagok a listában"
assert_contains "$pk" "libreoffice-fresh" "az office extra csomagjai"
assert_not_contains "$pk" "gdm" "GNOME nem kerül a KDE mellé"
assert_not_contains "$pk" "godot" "ki nem választott extra nincs a listában"
assert_contains "$pk" "vulkan-radeon" "AMD driver"
assert_eq "$(sort "$BL_PKGLIST" | uniq -d | wc -l)" "0" "nincs duplikáció a csomaglistában"
# biztonság: törlés megerősítés nélkül nem mehet
printf 'HOSTNAME=x\nUSERNAME=u\nTIMEZONE=Europe/Budapest\nLOCALE=hu_HU.UTF-8\nKEYMAP=hu\nDE=none\nGPU=other\nROOT_FS=ext4\nEXTRAS=\nDISK=/dev/vda\n' >/tmp/noconfirm.conf
out=$(BL_PASSWORD=x bash src/main.sh --config /tmp/noconfirm.conf --unattended --dry-run 2>&1); rc=$?
assert_eq "$rc" "1" "WIPE_CONFIRM nélkül leáll"
assert_contains "$out" "WIPE_CONFIRM" "érthető hibaüzenet a megerősítésről"
# érvénytelen érték
sed 's/^DE=.*/DE=kde; rm -rf \//' /tmp/noconfirm.conf >/tmp/bad.conf
out=$(BL_PASSWORD=x bash src/main.sh --config /tmp/bad.conf --unattended --dry-run 2>&1); rc=$?
assert_eq "$rc" "1" "érvénytelen DE elutasítva"
t_done
