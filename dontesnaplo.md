# TT tablet rendelés – döntésnapló

A D-0XX+1…+58 döntések a „01 ERP rendszer offline mód megvalósítása” chatben vannak; innentől ez a fájl vezeti a naplót.

> Számozási ütközés: a chatben a +57 a „nincs felugró ablak a megjegyzéshez” döntés volt. A „jelzések a rendelés XML-jébe” döntés ezért itt +57b néven szerepel.

| Szám | Döntés | Dátum |
|---|---|---|
| +57b | A rendelés jelzései (flags) a rendelés XML-jébe kerülnek: `Order@flags`, szóközzel elválasztott kódok, kötött sorrendben. Egyik sem tartja vissza a rendelést. | 2026-12-15 |
| +59 | Nincs webes admin. A rendelés beérkezéskor rögtön RN XML-be kerül, ellenőrzés nélkül; minden döntés a Pegazusban. | 2026-12-15 |
| +60 | A felhasználókat a Pegazus adja: `FHnnnnnn.XML`, teljes lista (felhasználónév, név, árjog none / limited + % / free, aktív, PIN). | 2026-12-15 |
| +61 | ~~Első belépés és jelszócsere egyszer használható belépőkóddal.~~ Felváltotta: +71. | 2026-12-15 |
| +62 | Csak státuszriport marad: csak olvasható, sima HTTP a belső hálózaton, belépés nélkül, + szövegfájl a `\TTXML\` mappában (`STATUSZ.TXT`). A tablet API csak Tailscale-en át érhető el. | 2026-12-15 |
| +63 | A státuszriportot mai Windows-os gépekről nézik, XP-hez nem kell igazodni. | 2026-12-15 |
| +64 | A beállítások (szinkronszínek, qtyWarn, closedWarnDays stb.) konfigurációs fájlban vannak a NAS-on. | 2026-12-15 |
| +65 | A tablet szinkronkor jelenti a lezárt, el nem küldött rendeléseinek számát; ez megjelenik a riportban. | 2026-12-15 |
| +66 | Adatbázis: SQLite (a DS216+II 1 GB memóriája miatt, bővítés nélkül), egy alkalmazáskonténerben. Szerver: Node.js + better-sqlite3. A specifikáció 2. fejezetében a „PostgreSQL” átírandó. | 2026-12-15 |
| +67 | Pénz egész fillérben (707,87 Ft = 70787), áfa és kedvezmény-százalék századszázalékban (27 % = 2700), a szerveren és a tableten is. A bruttó egész számos képlettel, 0,5-től felfelé kerekítve; az XML-ben változatlanul pont tizedesjellel. | 2026-12-15 |
| +68 | A rendelésszámot a tablet adja az első lezáráskor: `TT-ÉÉÉÉHHNN-NNN` (pl. `01-20261215-001`). TT = tabletszám, a tablet beállítása (telepítéskor adja meg a rendszergazda); NNN tabletenként naponta 001-től. A szerver szinkronkor megadja a tablet aznapi legnagyobb beérkezett sorszámát, így újratelepítés után sem ismétlődik szám. A riport mutatja a hiányzó számokat. A szerver által adott `T-ÉÉÉÉ-NNNNNN` szám megszűnik. | 2026-12-15 |
| +69 | Újraküldés: az elküldött rendelés a tabletről újraküldhető ugyanazzal az azonosítóval és számmal; a következő RN fájlba újra bekerül, a Pegazus a már ismert rendelésszámot kihagyja. | 2026-12-15 |
| +70 | Elküldött rendelés törlésével a rendszer nem foglalkozik: lemondás telefonon, a Pegazusban. | 2026-12-15 |
| +71 | Belépés felhasználónévvel és PIN-nel (4–6 számjegy). A PIN-t a Pegazus adja (FH `pin`); jelszó és egyszer használható belépőkód nincs. Új PIN vagy letiltás a következő szinkronnál kijelentkeztet; PIN nélkül nem lehet belépni („PIN-re vár”). Próbálkozáskorlát nincs, a PIN a szerveren nyíltan, a tableten lenyomatként tárolódik (a rendszer feltörése nem cél). | 2026-12-15 |
| +72 | Exporthiba: a rendszer minden exportfutáskor magától újrapróbálja kiírni a rendelést, korlát nélkül; addig a státuszriport mutatja, az első hibánál e-mail a rendszergazdának. | 2026-12-15 |
| +73 | A rendelés szerverállapotai: `received` (beérkezett, a következő exportfutásra vár) → `exported` (RN fájlban, végállapot); hiba esetén `error`, sikeres újrapróbálás után `exported`. | 2026-12-15 |

## Megvalósítás (2026-12-15)

- `claude/schema.sql` 2.0 – SQLite, a fenti döntésekkel; a tételsorok egy táblában (`order_lines`), az RN-fájl soraival egyezően, a csomag tartalma pillanatképként (`order_package_items`); riportnézetek; tesztelve: `claude/teszt/test_schema.py` (45 próba).
- `claude/tablet-db.js` 1.2 – fillér, PIN, tabletszám és rendelésszám, `writerNote`, jelentés; tesztelve: `claude/teszt/test_tablet_db.mjs`.
- XSD 1.3, minták, `check.py` (rendelésszám napjának ellenőrzése).

## Átvezetésre vár (következő lépés)

| Hol | Mit |
|---|---|
| Specifikáció | 2. fejezet: SQLite; 3. és 5. fejezet: PIN-es belépés (belépőkód és jelszó helyett), tabletszám beállítása; 4. fejezet: XSD 1.3, FH `pin`, rendelésszám, újraküldés; 5. fejezet: „Újraküldés” gomb; 9. fejezet: állapotok, rendelésszám a tableten; 10. fejezet: hiányzó rendelésszámok a riportban, „PIN-re vár”; 12. fejezet: elfogadott pontok törlése. |
| Felhasználói áttekintő | belépés PIN-nel, rendelésszám, újraküldés |
| Prototípus | PIN-es belépés, rendelésszám a lezáráskor, „Újraküldés” gomb, fillér alapú árszámítás, riportban hiányzó számok |

## Nyitott kérdések

| Téma | Kérdés | Állapot |
|---|---|---|
| Szinkron helye | Csak a telephelyi WiFi-n (megszokás, ellenőrzés), vagy távolról is (Tailscale)? Csak telephelyen: HTTPS saját domainnel + Let's Encrypt (DNS-alapú igénylés, nyitott port nélkül), napi alapú lámpák (zöld: ma, sárga: tegnap, piros: régebben); a távoli elérés később bekapcsolható. Feltétel: a webcím később nem változhat, mert a tablet a helyi adatokat (el nem küldött rendelések) a címhez kötve tárolja; a távoli elérés ezért a saját domainen, Tailscale-útvonallal jöjjön. Kérdések a megrendelőnek: naponta visszajárnak-e a képviselők, mennyi késés fér bele; szabály vagy megszokás az ellenőrzés; elfogadható-e, hogy elveszett tablettel a napi rendelések elvesznek. Érinti: D-0XX+47, specifikáció 6. és 11. fejezet, státuszriport színei, prototípus küszöbei, tablet-db.js `syncLevel`. | 2026-12-15: a megrendelő visszajelzésére várunk |
| STATUSZ.TXT | Kódolása: CP852 (FoxPro) vagy UTF-8 (Jegyzettömb)? | nyitott |
| Státuszriport címe | A NAS neve és portja a belső hálózaton. | nyitott |
