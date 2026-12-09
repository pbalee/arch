# shellcheck shell=bash
# Beállítások tárolása. Minden döntés egy CFG tömbben él (kulcs → érték).
# A konfigfájl formátuma: KULCS=érték soronként (# megjegyzés). NEM source-oljuk: nincs kódvégrehajtás.
# Titkok (jelszó-hash) memóriában maradnak, mentéskor kimaradnak.

declare -gA CFG=()
CFG_SECRET=" PASSWORD_HASH "

cfg_set() { CFG["$1"]=$2; }
cfg_get() { printf '%s' "${CFG[$1]:-${2:-}}"; }
cfg_has() { [[ -n ${CFG[$1]:-} ]]; }

cfg_load() {   # cfg_load <fájl>
  local file=$1 line key val n=0
  [[ -r $file ]] || die "A konfigfájl nem olvasható: $file"
  while IFS= read -r line || [[ -n $line ]]; do
    n=$((n+1))
    line=${line%%$'\r'}
    [[ -z ${line//[[:space:]]/} || $line =~ ^[[:space:]]*# ]] && continue
    [[ $line =~ ^[[:space:]]*([A-Z][A-Z0-9_]*)=(.*)$ ]] || die "Hibás sor a konfigban ($file:$n): $line"
    key=${BASH_REMATCH[1]}; val=${BASH_REMATCH[2]}
    if [[ $val =~ ^\"(.*)\"$ || $val =~ ^\'(.*)\'$ ]]; then val=${BASH_REMATCH[1]}; fi
    CFG["$key"]=$val
  done <"$file"
}

cfg_save() {   # cfg_save <fájl>
  local file=$1 k
  : >"$file"
  for k in $(printf '%s\n' "${!CFG[@]}" | sort); do
    [[ $CFG_SECRET == *" $k "* ]] && continue
    printf '%s=%s\n' "$k" "${CFG[$k]}" >>"$file"
  done
}

# Az elvárt kulcsok ellenőrzése (felügyelet nélküli módhoz)
cfg_require() {
  local k miss=()
  for k in "$@"; do cfg_has "$k" || miss+=("$k"); done
  (( ${#miss[@]} == 0 )) || die "Hiányzó beállítás(ok): ${miss[*]}"
}
