#!/usr/bin/env bash
# Bluelight Arch telepítő – belépési pont (a régi, bevált install.sh moduláris változata).
# Szándékosan NINCS -e: a telepítő a hibákat maga kezeli (must/die/warn), egy mellékes hiba ne állítsa le az egészet.
set -uo pipefail

BL_SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
BL_ROOT=$(dirname "$BL_SRC")
BL_HOST_FILES="$BL_SRC/data/files"
SCRIPT_VERSION="v$(tr -d '[:space:]' <"$BL_ROOT/VERSION" 2>/dev/null || echo dev)"
SCRIPT_DATE=$(date +%F)
LOG_FILE="/tmp/arch-install.log"
WARN_FILE="/tmp/arch-install-warnings.txt"

case ${1:-} in
  --version) echo "$SCRIPT_VERSION"; exit 0 ;;
  -h|--help) echo "Bluelight Arch telepítő $SCRIPT_VERSION – indítás: sudo bash install.sh (vagy a README szerint)"; exit 0 ;;
esac

# shellcheck disable=SC1090
for f in "$BL_SRC"/config.sh "$BL_SRC"/lib/*.sh "$BL_SRC"/steps/*.sh; do source "$f"; done
# az extrák katalógusa (ugyanaz a fájl és értelmező, mint a célrendszeren)
source "$BL_HOST_FILES/lib/bluelight/parts/05-catalog.sh"
catalog_load "$BL_HOST_FILES/extras.conf"




main() {
  : > "$LOG_FILE"
  set_console
  banner
  read -r _
  preflight
  detect_hardware
  set_console   # a terminus-font ekkor már biztosan fent van
  ask_basics
  ask_software
  ask_disk
  confirm_all
  usb_notice
  INSTALL_START=$SECONDS   # az utolsó megerősítés (Enter) pillanata
  prog_init
  pbar 2 "Lemezek előkészítése"
  prepare_disks
  pbar 8 "Alaprendszer telepítése (pacstrap)"
  install_base
  pbar 45 "Rendszerbeállítás"
  configure_system
  pbar 100 "Kész"
  finish
}
main "$@"
