# TT tablet rendelés

Tabletes rendelésfelvétel a Tisza-Trade Kft.-nek (fejlesztő: Canup Bt.). A képviselők Android
tableten, böngészőből, offline is rögzítik a rendeléseket; a rendszer a telephelyi Synology NAS-on,
konténerben fut, és XML-fájlokkal cserél adatot a Pegazus ERP-vel (DOS-os FoxPro 2.6).

## Tartalom

| Mappa | Mi van benne |
|---|---|
| `db/schema.sql` | szerveroldali adatbázis, SQLite (2.4) |
| `tablet/tablet-db.js` | a tablet helyi adatbázisa (IndexedDB, Dexie 4) és az árszámítás (1.6) |
| `xml/` | Pegazus-adatcsere: XSD (1.6), minták (`xml-mintak.md`, `minta/*.XML` CP852, CRLF), `check.py` |
| `pegazus/` | Pegazus oldali FoxPro 2.6 (DOS) programok, CP852, CRLF; XML-író és exportok (`pegazus/README.md`), `eszkoz/TTKIVON.PRG`: táblaszerkezet- és mintakivonat |
| `teszt/` | a séma és a tablet-db.js tesztjei |
| `docs/dontesnaplo.md` | döntésnapló, átvezetésre váró pontok, nyitott kérdések |
| `prototipus/index.html` | kattintható prototípus (v1.3) mintaadatokkal; egyetlen fájl, böngészőben megnyitható |

A működési specifikáció és a felhasználói áttekintő Claude-dokumentumként él, nem ebben a repóban. A prototípus élő változata Claude-artifact; a `prototipus/index.html` annak másolata.

## Tesztek

```bash
# séma (Python 3, SQLite >= 3.37)
TZ=Europe/Budapest python3 teszt/test_schema.py db/schema.sql

# tablet-db.js (Node.js 18+)
cp tablet/tablet-db.js teszt/tablet-db.mjs
cd teszt && npm i dexie@4 fake-indexeddb && node test_tablet_db.mjs && cd ..

# XML-minták
python3 xml/check.py xml/tt-pegazus-adatcsere.xsd xml/minta/*.XML
xmllint --noout --schema xml/tt-pegazus-adatcsere.xsd xml/minta/*.XML
```
