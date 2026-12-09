# --- pbalee aliasok ---
alias cl='clear'
alias e='exit'
alias sr='sudo reboot'
alias in='sudo pacman -S '
alias rem='arch-clean'
alias u='arch-update'
alias ll='ls -lah --color=auto'
alias ls='ls --color=auto'
alias grep='grep --color=auto'
if command -v yay >/dev/null 2>&1; then alias y='yay -Syu'; else alias y='sudo pacman -Syu'; fi
# Terminálnyitáskor minimális rendszerinfó (kis logó + CPU, memória, ablakkezelő, téma, betű)
if [[ $- == *i* ]] && command -v fastfetch >/dev/null 2>&1; then fastfetch; fi
