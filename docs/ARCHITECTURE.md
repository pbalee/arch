# Felépítés

```
install.sh              kis indító: letölti a forrást (BL_REF), opcionálisan ellenőrzi (BL_SHA256), elindítja a src/main.sh-t
VERSION                 verziószám
src/
  main.sh               belépési pont: kapcsolók, lépések sorrendje
  lib/                  közös függvények (00-core: napló/hiba/futtatás, 10-config, 20-ui, 30-pkgs)
  steps/                a telepítő lépései (10-preflight … 60-finish) – az élő rendszeren futnak
  chroot/               az új rendszeren belül futó lépések (arch-chroot): valódi fájlok, nem heredocok
  data/
    packages/           csomaglisták: base, filesystems, de/*, gpu/*, extras/*
    files/              az új rendszerbe másolandó konfigurációs fájlok (később)
tests/                  tesztek (bash tests/run.sh)
docs/                   dokumentáció, példa-konfig, átviteli lista
```

## Elvek

1. **Egy lépés = egy függvény**, sorszámozott fájlban. Hibára az egész megáll (`set -Eeuo pipefail` + `ERR` csapda), a hiba helye kiíródik.
2. **Nincs egymásba ágyazott heredoc.** Ami a célrendszerbe kerül, az külön fájl a `data/files/` alatt, a chroot-lépések pedig a `src/chroot/` alatt. A telepítő bemásolja őket.
3. **Minden döntés a `CFG` tömbben él.** Az interaktív kérdések és a konfigfájl (`--config`) ugyanazt töltik. Így a teljes folyamat felügyelet nélkül is futtatható és tesztelhető (`--unattended`).
4. **A konfigfájlt nem `source`-oljuk**, hanem soronként feldolgozzuk (kulcs-ellenőrzés), tehát nem hajthat végre kódot. A jelszó SHA-512 hash-ként él a memóriában, fájlba nem kerül (a chroot-környezetfájl is törlődik).
5. **Pusztító művelet csak kifejezett megerősítéssel:** interaktívan alapból „Mégse”, felügyelet nélkül `WIPE_CONFIRM=yes` kell. Az ISO-t tartalmazó lemezt soha nem kínáljuk fel.
6. **Csomaglisták külön fájlban**, egy csomag soronként. Ami nem létezik a tárolóban, azt figyelmeztetéssel kihagyjuk (nem bukik el miatta a telepítés).
7. **Próba mód (`--dry-run`)**: a módosító parancsok (`run`/`must`) csak kiíródnak. Erre épülnek a vezérlési tesztek.
8. **Hálózati hibák ellen** `retry` (pacstrap 3×, pacman szinkron 3×).

## Tesztelés

`bash tests/run.sh` – internet, lemez és root nélkül is fut (a chroot-homokozó teszt root-tal fut, overlay-jel és csonkolt rendszerparancsokkal, a valódi gép fájljait nem érinti).

A tényleges telepítés (pacstrap, GRUB, boot) továbbra is virtuális gépen próbálható ki.
