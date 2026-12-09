#!/usr/bin/env bash
# Chroot-főszkript: a célrendszerben fut (arch-chroot /mnt /root/bluelight-chroot/main.sh phase1|phase2).
# Beállítások: /root/install.env (I_* változók). A modulok sorrendben töltődnek be.
set -u
source /root/install.env
export GIT_HTTP_LOW_SPEED_LIMIT=1000 GIT_HTTP_LOW_SPEED_TIME=60   # 60 mp-nél tovább tartó leállt letöltés megszakad
CH=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

case ${I_DARK:-none} in
  arc)     GTK_THEME=Arc-Dark;      WM_THEME=Arc-Dark;      KV_THEME=KvArcDark ;;
  materia) GTK_THEME=Materia-dark;  WM_THEME=Materia-dark;  KV_THEME=MateriaDark ;;
  *)       GTK_THEME="";            WM_THEME="";            KV_THEME="" ;;
esac
ICON_THEME=Papirus-Dark

# shellcheck disable=SC1090
source "$CH/00-common.sh"
export I_USER
# shellcheck disable=SC1091
source /usr/local/lib/bluelight/lib.sh
catalog_load "$BL_FILES/extras.conf"
for f in "$CH"/[1-9]*.sh; do source "$f"; done

ALIASES=$(cat "$BL_FILES/shell/aliases.sh")

rm -f /tmp/.pn
case "${1:-}" in
  phase1) phase1 ;;
  phase2) phase2 ;;
esac
