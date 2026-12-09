# Felépítés (v0.2 – a régi, bevált `install.sh` v3.50 moduláris portja)

A működés és a kinézet szándékosan megegyezik a régi egyfájlos scriptével
(<https://github.com/pbalee/arch-install>); csak külön fájlokra van bontva.

```
install.sh                 indító: letölti a repót (BL_REF / BL_SHA256), futtatja src/main.sh-t
src/main.sh                főfolyamat (a régi main()), set -uo pipefail (szándékosan nincs -e)
src/config.sh              szabadon átírható beállítások (régi fejléc)
src/lib/                   alapsegédek (00-core: színek, pbar, must…) és dialog-burkolók (20-ui)
src/steps/                 host oldali lépések: preflight, lemez, kérdések, csomaglista, base,
                           47-chroot-prep (install.env + fájlok a célra), 50-configure, 60-finish
src/chroot/                a célrendszerben futó modulok; main.sh tölti be őket (phase1/phase2)
src/data/files/            szó szerinti fájlok (konfigok, szkriptek, .desktop) – put_file másolja
  lib/bluelight/           a célon: lib.sh + parts/ (AUR, extrák, KVM, nyomtató)
  bin/bluelight-apps       utólagos telepítő/eltávolító, GRUB-téma váltó
tests/                     szintaxis, modul-paritás, chroot-előkészítés
```

A célrendszerre kerül: `/usr/local/lib/bluelight/`, `/usr/local/share/bluelight/files/`,
`/usr/local/bin/bluelight-apps`; a chroot-modulok ideiglenesen a `/root/bluelight-chroot/` alatt.
