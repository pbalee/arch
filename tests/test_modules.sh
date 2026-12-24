#!/usr/bin/env bash
# A host- és chroot-modulok betöltése után minden várt függvény létezik; nincs duplikált definíció.
cd "$(dirname "${BASH_SOURCE[0]}")/.."; source tests/lib.sh
host="step pbar detect_hardware ensure_bios_boot menu_def prog_init prog_end ok warn die must run_logged cancel d yn ynn msg menu ask ask_int ask_password banner tune_pacman preflight set_console ask_basics ask_software ask_disk confirm_all prepare_disks build_package_list filter_packages install_base write_chroot_script configure_system finish usb_notice main"
chr="has need_aur pbar prog_tick say warn add_aliases fix_home_owner dl_pic phase1 phase2 aur_build install_gnome_look install_kde_look xfce_user_setup gnome_setup firefox_addons qbittorrent_setup glava_setup"
lib="builder_up builder_down aur_install install_wxscreensaver install_eszterga install_gamepad setup_kvm setup_printer hplin_dummy put_file"
lib=${lib/hplin_dummy/hplip_state_sync}
dups() { grep -hoE '^[A-Za-z_0-9]+\(\)' "$@" | sort | uniq -d; }
d=$(dups src/lib/*.sh src/steps/*.sh src/config.sh); assert_eq "$d" "" "nincs duplikált host-függvény"
d=$(dups src/chroot/[0-9]*.sh); assert_eq "$d" "" "nincs duplikált chroot-függvény"
for fn in $host; do grep -qhE "^$fn\(\)" src/lib/*.sh src/steps/*.sh src/main.sh && t_ok "host: $fn" || t_fail "host hiányzik: $fn"; done
for fn in $chr; do grep -qhE "^$fn\(\)" src/chroot/*.sh && t_ok "chroot: $fn" || t_fail "chroot hiányzik: $fn"; done
for fn in $lib; do grep -qhE "^$fn\(\)" src/data/files/lib/bluelight/lib.sh src/data/files/lib/bluelight/parts/*.sh && t_ok "lib: $fn" || t_fail "lib hiányzik: $fn"; done
for f in $(grep -rhoE 'put_file [^ ]+' src/chroot src/data/files/lib | awk '{print $2}' | grep -v '^[<$]' | sort -u); do [[ -f src/data/files/$f ]] && t_ok "fájl: $f" || t_fail "hiányzó fájl: $f"; done
t_done
