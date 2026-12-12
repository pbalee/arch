# shellcheck shell=bash
# ---------------------------------------------------------------- dialog -----
d()    { dialog --backtitle "$BACKTITLE" --cr-wrap --no-collapse "$@" 3>&1 1>&2 2>&3; }
yn()   { d --title "$1" --yesno "$2" 0 0; }
ynn()  { d --title "$1" --defaultno --yesno "$2" 0 0; }
msg()  { d --title "$1" --msgbox "$2" 0 0; }
menu() { local t=$1 q=$2; shift 2; d --title "$t" --menu "$q" 0 0 0 "$@"; }
menu_def() { local t=$1 q=$2 def=$3; shift 3; d --title "$t" --default-item "$def" --menu "$q" 0 0 0 "$@"; }
ask()  { d --title "$1" --inputbox "$2" 0 70 "${3:-}"; }

ask_int() {
  local v
  while true; do
    v=$(ask "$1" "$2" "$3") || return 1
    if [[ $v =~ ^[0-9]{1,6}$ ]] && (( 10#$v >= $4 && 10#$v <= $5 )); then v=$((10#$v)); printf '%s' "$v"; return 0; fi
    msg "Hibás érték" "Egész számot adj meg ($4 – $5 között)."
  done
}

ask_password() {
  local a b
  while true; do
    a=$(d --insecure --title "$1" --passwordbox "Jelszó:" 0 50) || return 1
    b=$(d --insecure --title "$1" --passwordbox "Jelszó újra:" 0 50) || return 1
    if [[ -z $a ]]; then msg "Hiba" "A jelszó nem lehet üres."; continue; fi
    if [[ $a != "$b" ]]; then msg "Hiba" "A két jelszó nem egyezik, próbáld újra."; continue; fi
    printf '%s' "$a"; return 0
  done
}

# ---------------------------------------------------------------- logó -------
banner() {
  local cols rows i vpad pad total col
  local -a art
  cols=$(tput cols 2>/dev/null); rows=$(tput lines 2>/dev/null)
  [[ $cols =~ ^[0-9]+$ ]] || cols=80
  [[ $rows =~ ^[0-9]+$ ]] || rows=24
  mapfile -t art < "$BL_HOST_FILES/banner.txt"
  local -a txt=(
    "B L U E L I G H T   ::   A R C H   I N S T A L L E R"
    "[ Customized by pbalee ]"
    ""
    "Arch Linux Automata Telepítő  |  Blackice / Bunnyram GRUB  |  UEFI / BIOS"
    "${SCRIPT_VERSION}  ·  ${SCRIPT_DATE}"
    ""
    "Nyomj Entert a folytatáshoz..."
  )
  total=$(( ${#art[@]} + 1 + ${#txt[@]} ))
  vpad=$(( (rows - total) / 2 )); (( vpad < 0 )) && vpad=0
  clear
  for ((i = 0; i < vpad; i++)); do printf '\n'; done
  # a logó egy blokként, azonos bal margóval (hogy ne torzuljon)
  pad=$(( (cols - 41) / 2 )); (( pad < 0 )) && pad=0
  printf '%s' "$CYN"
  for i in "${!art[@]}"; do printf '%*s%s\n' "$pad" '' "${art[$i]}"; done
  printf '%s\n' "$RST"
  for i in "${!txt[@]}"; do
    case $i in 0) col=$WHT ;; 4) col=$CYN ;; *) col=$RST ;; esac
    pad=$(( (cols - ${#txt[$i]}) / 2 )); (( pad < 0 )) && pad=0
    if (( i == ${#txt[@]} - 1 )); then
      printf '%*s%s%s%s ' "$pad" '' "$col" "${txt[$i]}" "$RST"
    else
      printf '%*s%s%s%s\n' "$pad" '' "$col" "${txt[$i]}" "$RST"
    fi
  done
}
