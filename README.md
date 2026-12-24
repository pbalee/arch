# Bluelight Arch telepítő

Párbeszédes (dialog), moduláris, tesztelt Arch Linux telepítő **UEFI-s és régi, BIOS-os (legacy) gépekre**.
Az Arch telepítő ISO-ról indítva fut; egy átlagos gépen 7–10 perc alatt kész, használatra kész asztali rendszert kapsz.

> A régi, egy fájlos változat (v3.50) a [pbalee/arch-install](https://github.com/pbalee/arch-install) tárolóban
> marad referenciának. Ez a tároló annak moduláris újraírása: **azonos funkciók és kinézet**, de külön, tesztelhető egységekben.

## Indítás

Az Arch telepítő ISO-n, rootként (hálózattal).

**Hálózat.** Vezetékes kapcsolatnál nincs teendő, az ISO magától csatlakozik. **Wifi-nél** előbb csatlakozz az ISO-n lévő `iwctl` (iwd) programmal:

```bash
iwctl                                   # interaktív mód indul: [iwd]#
device list                             # a wifi-kártya neve (pl. wlan0); ha "Powered: off", lásd lent
station wlan0 scan
station wlan0 get-networks              # elérhető hálózatok listája
station wlan0 connect "A-Wifi-Neve"     # kéri a jelszót
exit
ping -c 3 archlinux.org                 # ha válaszol, van internet
```

Egy sorban, interaktív mód nélkül: `iwctl --passphrase "JELSZÓ" station wlan0 connect "A-Wifi-Neve"`.
Rejtett nevű hálózat: `station wlan0 connect-hidden "A-Wifi-Neve"`.
Ha a kártya ki van kapcsolva (`Powered: off`) vagy zárolt: `rfkill unblock all`, majd `iwctl device wlan0 set-property Powered on`.
Telefonos hotspot is megfelel. (Néhány régi Broadcom wifi-kártya az ISO-n nem működik: ott vezetékes kapcsolat vagy USB-s hálózati megosztás kell a telepítéshez; a telepített rendszerbe a telepítő felrakja az illesztőt.)

**Ajánlott: a rögzített, kipróbált kiadás** – a tartalma nem változik meg a háttérben:

```bash
BL_REF=v0.8.0 bash <(curl -fsSL https://raw.githubusercontent.com/pbalee/arch/v0.8.0/install.sh)
```

Fejlesztéshez / kipróbáláshoz a legfrissebb állapot (a `main` ág, ami minden új változtatással módosul):

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/pbalee/arch/main/install.sh)
```

*Haladóknak (opcionális):* `BL_SHA256=<hash>` – a letöltött csomag ellenőrzőösszege; eltérésnél a telepítő leáll. Az indító minden futáskor kiírja a hash-t tájékoztatásul, a kiadás hash-ét ezzel számolhatod ki: `curl -fsSL https://github.com/pbalee/arch/archive/v0.8.0.tar.gz | sha256sum`. Saját gépekhez nem szükséges.

## Telepítés USB-s SSD-re

Válaszd az „ÚJ partíciós tábla egy lemezen” módot, és a listából az `[USB]` jelölésű meghajtót. A telepítő ilyenkor:

- csak a kiválasztott meghajtót particionálja és formázza, a többi lemezt nem;
- a GRUB-ot csak az USB-s meghajtóra teszi (UEFI-nél `EFI/BOOT/BOOTX64.EFI`), és **nem ír az alaplap boot-bejegyzéseibe (NVRAM)**.
  Enélkül a `grub-install` törölné a belső rendszer azonos nevű `GRUB` bejegyzését;
- a gép így alapból ugyanazt indítja, mint eddig. Az USB-s rendszer a boot menüből indítható (bekapcsoláskor F8 / F11 / F12 / Esc, géptől függ).

**Hordozható mód.** USB-s célnál a telepítő rákérdez, hogy a rendszert más gépen is használni szeretnéd-e. Ha igen (vagy ha a Videókártya menüben a *Hordozható* tételt
választod), akkor:

- az **Intel, AMD és NVIDIA videóillesztők egyszerre** települnek (a rendszer azt használja, amelyiknek van kártyája a gépben);
- **mindkét processzor-mikrokód** (`intel-ucode`, `amd-ucode`) települ;
- az **initramfs** nem a mostani gép hardveréhez igazodik (nincs `autodetect`), így SATA / NVMe / USB vezérlőkön, más GPU-n is elindul. Nagyobb lesz, de megéri.

Korlátok: az `nvidia-open` csak RTX 20xx / GTX 16xx és újabb NVIDIA-kártyát ismer (régebbin szoftveres rajzolás lesz). A gépspecifikus kernelparamétert (pl. `nomodeset`) a telepítő a kérdésnél felajánlja; hordozható rendszerbe ne vedd be. A Broadcom wifi-illesztő csak akkor települ, ha a telepítő gépében van ilyen kártya.
Ha mégis elakad egy másik gépen, a GRUB „Advanced options” menüjében válaszd a *fallback* bejegyzést.

Jó tudni: az „extra meghajtók” extra az USB-s rendszerbe is írhatóan felcsatolja a Games és Download meghajtót (nem formázza); ha nem
kell, vedd ki a pipát.

## Mit tud

**Rendszer**
- KDE Plasma / GNOME / XFCE / csak parancssor; NVIDIA / AMD / Intel driver (automatikus felismerés), vagy **hordozható** mód: mind egyszerre (USB-s rendszerhez)
- Új lemez, **meglévő /home megtartása**, vagy kézzel választott partíciók; ext4 / btrfs / xfs
- GRUB + os-prober, témákkal (utólag is váltható); UEFI és **BIOS (legacy)**
- Régi gépek: hardverfelismerés, gépspecifikus kernelparaméterek (pl. Dell Latitude E5410 → `nomodeset`), Broadcom wifi
- Tűzfal (ufw), zram, sudo (wheel csoport; a root jelszavát is bekéri), magyar nyelv/billentyűzet alapból, SSD-trim, tükörlista-frissítés

**Pipálós extrák** (telepítéskor, és utólag is: `bluelight-apps`)
LibreOffice, játékok (Steam, Lutris, Wine…), VirtualBox, QEMU/KVM, Flatpak, Samba (Windows-hálózat), média, videó,
FreeCAD, fejlesztés (Godot + Android SDK), Ollama, nyomtató (HP LaserJet M1005), Chrome/Brave, RustDesk, GLava,
wxscreensaver, Flip óra, Xbox vezérlő (Bluetooth), Eszterga CNC Editor, Hanabi élő háttér (GNOME), automatikus heti frissítés.
Az extrák listája egyetlen fájlban él: [`src/data/files/extras.conf`](src/data/files/extras.conf).

## Dokumentáció

| Dokumentum | Tartalma |
|---|---|
| [docs/DESIGN.md](docs/DESIGN.md) | **Részletes tervezési és megvalósítási leírás**: mit hogyan és miért valósítottunk meg, kódmintákkal |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Rövid szerkezeti áttekintés |
| [docs/SECURITY.md](docs/SECURITY.md) | Biztonsági áttekintés: lemezvédelem, jogosultságok, külső források, maradó kockázatok |
| [docs/CHANGELOG.md](docs/CHANGELOG.md) | Változásnapló |

## Fejlesztés

```bash
bash tests/run.sh      # tesztek: nem kell hozzájuk root, lemez vagy internet
```

A tesztek ellenőrzik a szintaxist, a modulok és a katalógus épségét, a hardverfelismerést, a naplótisztítást és a
chroot-előkészítést. A GitHub Actions minden pusholásnál lefuttatja őket.

## Biztonság

- Az ISO-t tartalmazó, valamint minden csatolt vagy swapként használt lemezre/partícióra soha nem telepít (a törlés előtt még egyszer ellenőriz); a megerősítő ablak a lemez típusát és sorozatszámát is mutatja; a lemez törlése előtt összegzést mutat, és megerősítést kér (az alapértelmezett válasz a „nem").
- A chroot-környezetfájl (`install.env`) és a segédszkriptek a telepítés végén törlődnek.
- `curl | bash` kockázata: használj rögzített kiadást (`BL_REF=v0.8.0`); az opcionális `BL_SHA256` ellenőrzés haladóknak való.
- A felhasználói bemenet beíráskor ellenőrzött (felhasználónév, kernelparaméterek…), nem kerül `eval`-ba.
- Az AUR közösségi forrás: építés alatt az ideiglenes `builder` felhasználó teljes sudót kap (utána törlődik); a külső GitHub-források nincsenek commit-hashhez rögzítve. Részletek: [docs/SECURITY.md](docs/SECURITY.md).
- Bejövő forgalom tiltva; a Samba/Windows-hálózat csak a helyi (magán) hálózatok felől érhető el.

## Naplók

A telepített rendszeren: `/var/log/arch-install.log` (olvasható), `/var/log/arch-install.raw.log.gz` (nyers) és –
csak ha volt figyelmeztetés – `/var/log/arch-install-warnings.txt`.

Licenc: MIT, lásd a [LICENSE](LICENSE) fájlt.
