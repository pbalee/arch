# Felépítés – áttekintés

A részletes, indoklásokkal és kódmintákkal kiegészített leírás: [DESIGN.md](DESIGN.md). Itt csak a térkép.

```
install.sh                 indító: letölti a repót (BL_REF / BL_SHA256), futtatja src/main.sh-t
src/main.sh                főfolyamat; set -uo pipefail (szándékosan nincs -e)
src/config.sh              átírható beállítások (időzóna, alapnevek, KPARAM_QUIRKS)
src/lib/                   alapsegédek (00-core: színek, folyamatjelző, must/die/warn, clean_log) és dialog-burkolók (20-ui)
src/steps/                 host oldali lépések: preflight, hardver, lemez, kérdések, csomaglista, base,
                           chroot-előkészítés (install.env + fájlok a célra), configure, finish
src/chroot/                a célrendszerben futó modulok; a main.sh tölti be őket (phase1 / phase2)
src/data/files/            szó szerinti fájlok (konfigok, szkriptek, .desktop), extras.conf, patches/
  lib/bluelight/           a célon: lib.sh + parts/ (katalógus, AUR, extrák, KVM, nyomtató, automatikus frissítés)
  bin/bluelight-apps       utólagos telepítő/eltávolító, GRUB-téma váltó
tests/                     szintaxis, modulok, katalógus, hardver, chroot-előkészítés, naplótisztítás, lemezvédelem
```

A célrendszerre kerül: `/usr/local/lib/bluelight/`, `/usr/local/share/bluelight/files/`, `/usr/local/bin/bluelight-apps`;
a chroot-modulok ideiglenesen a `/root/bluelight-chroot/` alatt (a telepítés végén törlődnek).

Biztonsági áttekintés: [SECURITY.md](SECURITY.md). Változások: [CHANGELOG.md](CHANGELOG.md).
