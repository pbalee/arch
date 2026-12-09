#!/usr/bin/env bash
# write_chroot_script próba hamis /mnt-tel nem lehetséges root nélkül; itt az install.env és a fájlmásolás tartalmát
# egy átirányított célkönyvtárral ellenőrizzük (a /mnt útvonalak sed-del a temp könyvtárra cserélve).
cd "$(dirname "${BASH_SOURCE[0]}")/.."; source tests/lib.sh
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
BL_SRC=$PWD/src; BL_HOST_FILES=$BL_SRC/data/files
source src/steps/47-chroot-prep.sh
eval "$(declare -f write_chroot_script | sed "s#/mnt#$T#g")"
USE_HOME=0 FORMAT_HOME=0 HOSTNAME_=h USERNAME_=u DE=xfce GPU=amd EXTRAS=$'a\nb' TIMEZONE=Europe/Budapest MAIN_LOCALE=hu_HU.UTF-8 KEYMAP=hu CONSOLE_FONT=ter-122b ESP_MOUNT=/boot FORMAT_ESP=1 XFCE_PROFILE_URL=x MIRROR_COUNTRIES=Hungary GRUBTHEME=bunnyram DARKTHEME=none KDELOOK=x AUDACIOUS_SKIN=s SOLIDCRAFT_URL=u GH_USER=g GH_REPO=r GH_BRANCH=b
mkdir -p $T/root
write_chroot_script
( source $T/root/install.env; assert_eq "$I_USER/$I_DE/$I_HOME_NEW" "u/xfce/1" "install.env értékei" )
[[ -x $T/root/bluelight-chroot/main.sh ]] && t_ok "chroot main.sh telepítve" || t_fail "chroot main.sh"
[[ -f $T/usr/local/share/bluelight/files/bin/arch-update ]] && t_ok "szó szerinti fájlok kimásolva" || t_fail "files"
[[ -x $T/usr/local/bin/bluelight-apps ]] && t_ok "bluelight-apps telepítve" || t_fail "bluelight-apps"
[[ -f $T/usr/local/lib/bluelight/parts/40-printer.sh ]] && t_ok "lib parts" || t_fail "parts"
# a chroot-modulok együtt betölthetők (függvények definiálódnak, nincs futás)
( set +u; I_EXTRAS=""; BL_FILES=$T/usr/local/share/bluelight/files
  source src/chroot/00-common.sh; source src/data/files/lib/bluelight/lib.sh 2>/dev/null
  for f in src/chroot/[1-9]*.sh; do source "$f"; done
  declare -F phase1 phase2 >/dev/null ) && t_ok "chroot modulok betöltődnek" || t_fail "chroot modulok betöltése"
t_done
