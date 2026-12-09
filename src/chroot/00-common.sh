# shellcheck shell=bash
has() { grep -qx "$1" <<<"$I_EXTRAS"; }

need_aur() { return 0; }   # az aur_build üres listánál nem csinál semmit

pbar() {
  [[ -n ${PROG_ROWS:-} ]] || return 0
  local p=$1 lab=${2:-} w f
  (( p > 100 )) && p=100
  w=$(( PROG_COLS - 9 )); f=$(( w * p / 100 ))
  printf '\e7\e[%d;1H\e[0;97;44m %3d%% \e[0m\e[42m%*s\e[44m%*s\e[0m\e[%d;8H\e[1;97m%s\e[0m\e8' \
    "$PROG_ROWS" "$p" "$f" "" "$(( w - f ))" "" "$PROG_ROWS" "${lab:0:$(( w - 2 ))}" 2>/dev/null
}

prog_tick() {
  [[ -n ${PROG_ROWS:-} ]] || return 0
  local n; n=$(( $(cat /tmp/.pn 2>/dev/null || echo 0) + 1 )); echo "$n" > /tmp/.pn
  pbar $(( PROG_BASE + PROG_RANGE * n / (n + PROG_K) )) "$1"
}

say()  { printf '\n\e[1;36m  -> %s\e[0m\n' "$*"; prog_tick "$*"; }

warn() { printf '\e[1;33m  [!] %s\e[0m\n' "$*"; printf '%s\n' "$*" >> /var/log/arch-install-warnings.txt; }

add_aliases() { grep -q 'pbalee aliasok' "$1" 2>/dev/null || printf '\n%s\n' "$ALIASES" >> "$1"; }

# Új home: mindent a felhasználóra állítunk. Meglévő home: csak amit mi hoztunk létre.
fix_home_owner() {
  local h="/home/$I_USER" want f
  want=$(id -u "$I_USER")
  if [[ $I_HOME_NEW == 1 || $(stat -c %u "$h") != "$want" ]]; then
    chown -R "$I_USER:$I_USER" "$h"
  else
    for f in .bashrc .face .xscreensaver .config/autostart .config/glava .config/xfce4 .config/audacious .config/gtk-3.0 .config/gtk-4.0 .config/Kvantum .config/kdeglobals .local/bin .local/share/audacious; do
      [[ -e $h/$f ]] && chown -R "$I_USER:$I_USER" "$h/$f"
    done
  fi
}

dl_pic() {   # dl_pic <mappa> <fájlnév> – meglévőt nem írunk felül
  local f="$1/$2"
  [[ -s $f ]] && return 0
  if curl -fsSL -o "$f" "https://raw.githubusercontent.com/${I_GH_USER}/${I_GH_REPO}/${I_GH_BRANCH}/Pictures/$2"; then
    chown "$I_USER:$I_USER" "$f"
  else
    rm -f "$f"
  fi
}
