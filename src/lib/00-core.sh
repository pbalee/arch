# shellcheck shell=bash
# Alap segédek: színek, kiírások, folyamatjelző (a régi script 40–73. sora)
#################################################################################

export LANG=C.UTF-8
RST=$'\e[0m'; RED=$'\e[1;31m'; GRN=$'\e[1;32m'; YEL=$'\e[1;33m'
BLU=$'\e[1;34m'; CYN=$'\e[1;36m'; WHT=$'\e[1;37m'

step() { printf '\n%s==>%s %s%s%s\n' "$BLU" "$RST" "$CYN" "$*" "$RST"; }

# ---- Folyamatjelző: felső (zöld) címsor + alsó (zöld/kék) százalékos sáv, a kettő között görgetődik a napló ----
PROG_ON=0
pbar() {   # pbar <százalék> <felirat>
  (( PROG_ON )) || return 0
  local p=$1 lab=${2:-} w f
  (( p > 100 )) && p=100
  w=$(( PROG_COLS - 9 )); f=$(( w * p / 100 ))
  printf '\e7\e[%d;1H\e[0;97;44m %3d%% \e[0m\e[42m%*s\e[44m%*s\e[0m\e[%d;8H\e[1;97m%s\e[0m\e8' \
    "$PROG_ROWS" "$p" "$f" "" "$(( w - f ))" "" "$PROG_ROWS" "${lab:0:$(( w - 2 ))}" 2>/dev/null
}
prog_init() {
  [[ -t 1 ]] || return 0
  PROG_ROWS=$(tput lines 2>/dev/null || echo 25); PROG_COLS=$(tput cols 2>/dev/null || echo 80)
  (( PROG_ROWS >= 12 )) || return 0
  PROG_ON=1
  printf '\e[0m\e[2J\e[1;1H\e[42;30m%-*s\e[0m' "$PROG_COLS" "  ARCH LINUX TELEPÍTŐ  ::  BLUELIGHT SYSTEM  ($SCRIPT_VERSION)"
  printf '\e[2;%dr\e[2;1H' "$(( PROG_ROWS - 1 ))"
  pbar 0 "Indítás..."
}
prog_end() { (( PROG_ON )) && printf '\e[r\e[0m\e[2J\e[1;1H'; PROG_ON=0; }
ok()   { printf '%s [OK]%s %s\n' "$GRN" "$RST" "$*"; }

warn() { printf '%s [!]%s %s\n' "$YEL" "$RST" "$*" >&2; printf '%s\n' "$*" >> "$WARN_FILE"; }
die()  { prog_end 2>/dev/null; printf '\n%s [HIBA]%s %s\n' "$RED" "$RST" "$*" >&2; exit 1; }
must() { "$@" || die "Sikertelen parancs: $*  (napló: $LOG_FILE)"; }
# Parancs futtatása pty-n keresztül: marad a szín / ILoveCandy, közben naplózódik.
run_logged() { script -qefa -c "$(printf '%q ' "$@")" "$LOG_FILE"; }
cancel() { clear; printf '%sA telepítés megszakítva.%s\n' "$YEL" "$RST"; exit 1; }

# clean_log <nyers napló> <tiszta napló>: a terminál-vezérlőkódok, a pacman folyamatjelzői és az ismétlődések nélküli, olvasható napló
clean_log() {
  sed -E 's/\x1b\[[0-9;?]*[a-zA-Z]//g; s/\x1b\]8;;[^\x07\x1b]*(\x07|\x1b\\)//g; s/\x1b7//g; s/\x1b8/\n/g' "$1" 2>/dev/null \
    | tr '\r' '\n' \
    | grep -vE '\[[-Cco ]{8,}\] *[0-9]+%|^(remote: )?(Counting|Compressing|Receiving|Resolving|Enumerating) (objects|deltas)|^ *[0-9]{1,3}% {5,}|^ *\(?[0-9]+/[0-9]+\)? +[^ ]+.* [0-9]+%$' \
    | sed '/^[[:space:]]*$/d' | uniq > "$2"
}
