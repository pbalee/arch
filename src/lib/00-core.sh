# shellcheck shell=bash
# Alap: színek, naplózás, hibakezelés, futtatás (valódi vagy próba módban), folyamatjelző.
# Minden lépés hibára megáll (set -Eeuo pipefail a main.sh-ban), a hiba helyét kiírjuk.

BL_LOG=${BL_LOG:-/tmp/bluelight-install.log}
BL_WARN=${BL_WARN:-/tmp/bluelight-warnings.txt}
BL_DRY=${BL_DRY:-0}              # 1 = próba mód: a lemezt/rendszert módosító parancsokat csak kiírja
BL_UNATTENDED=${BL_UNATTENDED:-0} # 1 = felügyelet nélküli: kérdés helyett a konfigból dolgozik

RST=$'\e[0m'; RED=$'\e[1;31m'; GRN=$'\e[1;32m'; YEL=$'\e[1;33m'
BLU=$'\e[1;34m'; CYN=$'\e[1;36m'

: >>"$BL_LOG"

step() { printf '\n%s==>%s %s%s%s\n' "$BLU" "$RST" "$CYN" "$*" "$RST"; printf '==> %s\n' "$*" >>"$BL_LOG"; }
say()  { printf '%s  ->%s %s\n' "$CYN" "$RST" "$*"; }
ok()   { printf '%s [OK]%s %s\n' "$GRN" "$RST" "$*"; }
warn() { printf '%s [!]%s %s\n' "$YEL" "$RST" "$*" >&2; printf '%s\n' "$*" >>"$BL_WARN"; printf '[!] %s\n' "$*" >>"$BL_LOG"; }

die() {
  prog_end 2>/dev/null || true
  printf '\n%s [HIBA]%s %s\n' "$RED" "$RST" "$*" >&2
  printf '[HIBA] %s\n' "$*" >>"$BL_LOG"
  printf '       Napló: %s\n' "$BL_LOG" >&2
  exit 1
}

# Nem várt hiba (set -e): megmondjuk, hol történt.
on_err() {
  local rc=$1 line=$2 cmd=$3
  trap - ERR
  die "Váratlan hiba (kód: $rc) a(z) ${BASH_SOURCE[1]:-?}:$line sorban: $cmd"
}

# run: módosító parancs futtatása; próba módban csak kiírja.
run() {
  if (( BL_DRY )); then printf '%sDRY:%s %s\n' "$YEL" "$RST" "$*"; return 0; fi
  printf '+ %s\n' "$*" >>"$BL_LOG"
  "$@"
}

# must: mint a run, de hibánál érthető üzenettel áll le.
must() { run "$@" || die "Sikertelen parancs: $*"; }

# run_logged: hosszú, látványos kimenetű parancs (pacstrap) – pty-n át, hogy színes maradjon, közben naplóz.
run_logged() {
  if (( BL_DRY )); then printf '%sDRY:%s %s\n' "$YEL" "$RST" "$*"; return 0; fi
  if command -v script >/dev/null 2>&1; then
    script -qefa -c "$(printf '%q ' "$@")" "$BL_LOG"
  else
    "$@" 2>&1 | tee -a "$BL_LOG"
  fi
}

# retry <próbák> <várakozás mp> parancs...: átmeneti hálózati hibák ellen
retry() {
  local n=$1 wait=$2 i; shift 2
  for (( i = 1; i <= n; i++ )); do
    "$@" && return 0
    (( i < n )) && { warn "Sikertelen: $* – újrapróbálom ($i/$n)..."; sleep "$wait"; }
  done
  return 1
}

# ---- Folyamatjelző: felső címsor + alsó százalékos sáv, a kettő között görgetődik a napló ----
PROG_ON=0; PROG_ROWS=25; PROG_COLS=80
pbar() {   # pbar <százalék> <felirat>
  (( PROG_ON )) || return 0
  local p=$1 lab=${2:-} w f
  (( p > 100 )) && p=100
  w=$(( PROG_COLS - 9 )); f=$(( w * p / 100 ))
  printf '\e7\e[%d;1H\e[0;97;44m %3d%% \e[0m\e[42m%*s\e[44m%*s\e[0m\e[%d;8H\e[1;97m%s\e[0m\e8' \
    "$PROG_ROWS" "$p" "$f" "" "$(( w - f ))" "" "$PROG_ROWS" "${lab:0:$(( w - 2 ))}" 2>/dev/null || true
}
prog_init() {
  [[ -t 1 ]] || return 0
  PROG_ROWS=$(tput lines 2>/dev/null || echo 25); PROG_COLS=$(tput cols 2>/dev/null || echo 80)
  (( PROG_ROWS >= 12 )) || return 0
  PROG_ON=1
  printf '\e[0m\e[2J\e[1;1H\e[42;30m%-*s\e[0m' "$PROG_COLS" "  ARCH LINUX TELEPÍTŐ  ::  BLUELIGHT  (v${BL_VERSION:-?})"
  printf '\e[2;%dr\e[2;1H' "$(( PROG_ROWS - 1 ))"
  pbar 0 "Indítás..."
}
prog_end() { (( PROG_ON )) && printf '\e[r\e[0m\e[2J\e[1;1H'; PROG_ON=0; return 0; }
