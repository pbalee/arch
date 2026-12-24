# Biztonsági áttekintés (v0.8.0)

Forráskód-szintű átnézés három területen. Amit nem lehetett valódi telepítéssel ellenőrizni, azt külön jelzem.

## 1. Lemezkezelés
**Védelmek:**
- A célmeghajtó listájából kimarad a live ISO lemeze, a zram, a loop és az optikai eszköz; **v0.6.6 óta** minden csatolt vagy swapként használt lemez/partíció is (független a live-lemez felismerésétől).
- Törlés előtt (és **még a swap leválasztása előtt** – globális `swapoff -a` nincs, csak a telepítő saját swapját kapcsolja ki) `assert_targets_safe` újra ellenőriz (blokkeszköz-e, nincs-e használatban) – hiba esetén `die`, mielőtt bármi sérülne.
- Egyetlen összegző megerősítés, alapértelmezett **Nem**; kiírja a lemezt (modell, sorozatszám), és hogy mi formázódik / marad.
- Minden romboló parancs `must`-on keresztül fut (hiba → leáll), nincs `|| true` a `sgdisk`/`mkfs`/`wipefs` hívásokon (az új partíciók előzetes `wipefs`-e kivételével).
- Megtartott /home: csak a kijelölt (`DEL_PARTS`) partíciók törlődnek; a /home partíció UUID-ját a munka után újra ellenőrzi, eltérésnél leáll; a /home csak akkor formázódik, ha ezt külön kérted.

**Maradó kockázat:** ha a felhasználó maga választja ki a rossz lemezt/partíciót és megerősíti, a program azt végrehajtja (ez a feladata). Egy stabil azonosítóval (sorozatszám) most könnyebb ellenőrizni.

## 2. Chroot és jogosultságok
- A telepítő rootként fut (ISO-n ez szükséges). A chroot-fázisok konfigurációja `/root/install.env` (0600), a végén törlődik (a `/root/bluelight-chroot` is).
- Jelszavak: `printf | chpasswd` – nem kerül parancssorba/`ps`-be; a dialog `--insecure` csak a csillagozott beírást jelenti. A jelszó a telepítés alatt az `install.env`-ben (0600) is megvan, a végén törlődik. A napló nem tartalmazza (nem ellenőrizve minden külső eszköz kimenetére).
- A felhasználó `wheel` tagként sudózhat jelszóval; a **root jelszó be van állítva** (nincs zárolva).
- AUR-építéshez ideiglenes `builder` felhasználó `NOPASSWD: ALL` sudóval (`/etc/sudoers.d/99-builder`); az építés végén `builder_down` törli a felhasználót és a sudoers-fájlt. **Kockázat:** az építés alatt a PKGBUILD-ek gyakorlatilag root-jogúak. Ez az AUR/yay alapvető működése; a maradványt a telepítés vége előtt takarítja.
- Tűzfal (ufw): bejövő tiltva, Samba/wsdd csak magánhálózatokból, qBittorrent portja nyitva.

## 3. Külső források
| Forrás | Megbízhatóság / ellenőrzés |
|---|---|
| Arch tükrök, pacman (PGP aláírás) | Hivatalos, aláírt csomagok |
| AUR (yay-bin és a kért csomagok) | Nincs telepítés előtti PKGBUILD-átnézés (a v0.7.0–0.7.3 közti választható átnézést a v0.7.4 kivette: túl körülményes volt, kevés haszonnal); a telepítő az építés előtt figyelmeztet; PGP-ellenőrzés csomagonként |
| GLava | Saját PKGBUILD, a forrás a saját `pbalee/glava` fork, rögzített commit (`2cee755` = upstream v1.6.3 + a `glad` beolvasztva + új GCC-hez szükséges javítások); nem AUR, nincs külső repó |
| `pbalee/*` GitHub (xfce-backup, témák, wxscreensaver, flipclock-hack) | Saját repó, **ágra (main) hivatkozik, nincs commit/hash rögzítés** – a repó tulajdonosa (te) a megbízható fél |
| Eszterga CNC Editor | A saját `pbalee/Eszterga` repó `legujabb` kiadásából, **kész, aláíratlan Arch-csomag** (a saját GitHub Actions fordítja); a telepítő a csomag nevét ellenőrzi, de **nincs ellenőrzőösszeg** (a kiadás minden feltöltéskor cserélődik) – a tulajdonos (te) a megbízható fél |
| Harmadik fél GitHub (Hanabi, Tela/Reversal/Win12X témák, sddm-astronaut, solidcraft) | **Nincs rögzítés**, `--depth 1` a legfrissebb állapotra; a Hanabi `npm install`-t futtat (root, build közben) |
| SolidCraft AppImage | SHA256SUMS ellenőrzés; **v0.6.6 óta ellenőrzőösszeg nélkül nem települ** |
| Terep2 (Google Drive + `pip install gdown`) | Nincs ellenőrzőösszeg |
| `install.sh` bootstrap | Ajánlott a rögzített kiadás (`BL_REF=v0.7.0`); a `BL_SHA256` opcionális (szándékosan nem kötelező); alapból a `main` ág; a takarítás a kilépéskor lefut |

**Javaslatok (nem végrehajtva, mert kompromisszumot jelentenek):** külső GitHub-forrásoknál commit-hash rögzítés (`BL_PIN_*`), a saját letöltések mellé SHA256, a `bash <(curl …)` helyett tag-hez rögzített URL + `BL_SHA256` a fő gépen való használathoz, és a Terep2/Hanabi (npm) opcionális jelölése „harmadik fél kódja" figyelmeztetéssel.

## Amit nem ellenőriztem
Valódi telepítést ebben a környezetben nem tudok futtatni; a lemezvédelem tesztje stubbolt `lsblk`-val fut (`tests/test_disksafe.sh`). Független emberi átnézés és próbatelepítés (VM) továbbra is ajánlott fő gépre kerülés előtt.
