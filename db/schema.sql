-- =====================================================================
--  Tabletes rendelésfelvétel – szerveroldali adatbázis (SQLite)
--  Verzió: 2.4  (2026-12-16)
--   2.4: +91: engedménycikk. A products.price_net_f, a package_items és az
--        order_package_items unit_net_f negatív is lehet (CK Product@netPrice,
--        CS Item@netUnitPrice, XSD 1.6). Negatív listaárú cikk = engedménycikk:
--        csak csomag tétele lehet, cikksor nem állhat rá (order_lines CHECK a
--        listaár pillanatképére). A beszerzési ár, a csomag ára és a rendelés
--        árai nem negatívak. A bruttó kerekítése előjelszimmetrikus (a 0,5
--        abszolút értékben felfelé, mint a FoxPro ROUND()), így az engedmény
--        bruttója a pozitív párjának pontos ellentettje.
--   2.3: +84: rendelés kartonra. products.units_per_carton (CK
--        Product@unitsPerCarton, a cikk egységében, ≥ 2; NULL = nincs
--        karton). order_lines.order_unit ('unit' / 'carton') és
--        units_per_carton (pillanatkép, csak kartonos sornál). A quantity
--        mindig a cikk egységében áll (2 karton à 24 = 48), ahogy az RN-be
--        megy; ár, sorösszeg, over_stock ebből számol. A karton csak
--        kijelzés (cartons), kartonár nincs.
--   2.2: +80/+81: a tablet a képviselő. A users tábla helyett tablets,
--        kulcsa a tabletszám (01–99); nincs felhasználónév, név, PIN és
--        token_version (belépés csak a tableten beállított helyi PIN-nel).
--        Eszközkötés: a szerver a tabletszámot az első eszközhöz köti
--        (tablets.device_id), másik eszközt elutasít (device_rejects);
--        felülírás a konfigurációs fájlból. orders.user_id helyett
--        submitted_by, reported_order_nos.user_id helyett reported_by
--        (a beküldő / jelentő tablet száma). Riport: report_tablets
--        (report_users helyett), report_device_rejects.
--   2.1: +77/+79: a tablet a lezárt, el nem küldött rendelések SZÁMAIT is
--        jelenti; a szerver minden jelentett számot megőriz
--        (reported_order_nos); a tablet aznapi legnagyobb sorszáma a
--        beérkezett és a valaha jelentett számokból (tablet_day_max_seq);
--        a hiányzó számok riportja két csoportban: „A tableten vár” /
--        „Ismeretlen”.
--   2.0: PostgreSQL helyett SQLite (Node.js + better-sqlite3); pénz egész
--        fillérben; nincs admin és nincs webes jóváhagyás (csak received /
--        exported / error); felhasználók és PIN a Pegazusból (FH); a
--        rendelésszámot a tablet adja (TT-ÉÉÉÉHHNN-NNN); a tételsorok egy
--        táblában, az RN-fájl soraival egyezően; beállítások a
--        konfigurációs fájlban.
--   1.1: bruttó árrögzítés, beszerzési ár mint alsó árkorlát, csomagok
-- =====================================================================
--  Kapcsolat megnyitásakor a programnak kell beállítania:
--    PRAGMA foreign_keys = ON;      -- SQLite-ban kapcsolatonként kell
--    PRAGMA journal_mode = WAL;
--    PRAGMA busy_timeout = 5000;
--  A konténer időzónája Europe/Budapest (TZ), mert a riport a „mai”
--  napot date(..., 'localtime')-mal számolja.
--  Legalább SQLite 3.37 kell (STRICT táblák, generált oszlopok).
-- =====================================================================
--  Alapelvek
--   * Törzsadat (products, stock, customers, packages, tablets): a Pegazus a
--     forrás, csak az import írja. A Pegazus mindig TELJES listát küld:
--       - kimaradt cikk / vevő / csomag / tablet: active = 0
--       - kimaradt cikk készlete 0
--   * Pénz: EGÉSZ FILLÉRBEN (*_f oszlopok), 707.87 Ft = 70787.
--     ÁFA-kulcs és százalék: századszázalékban (*_bp), 27.00 % = 2700.
--     Az XML-ben a program pont tizedesjellel írja/olvassa (707.87).
--   * Bruttó egységár (egész Ft) = nettó × (1 + áfa), 0,5-től felfelé:
--       (net_f * (10000 + vat_bp) + 500000) / 1000000   -- egész osztás
--     Negatív nettónál (engedménycikk, 2.4) a képlet az abszolút értékre
--     fut, és előjelet kap: bruttó(-x) = -bruttó(x):
--       CASE WHEN net_f >= 0 THEN (net_f * (10000 + vat_bp) + 500000) / 1000000
--            ELSE -((-net_f * (10000 + vat_bp) + 500000) / 1000000) END
--     Bruttó bevitelből nettó (tablet és szerver ugyanígy):
--       net_f = (gross * 2000000 + d) / (2 * d),  d = 10000 + vat_bp
--     Ebből a bruttó mindig visszaadja a beírt egész értéket.
--   * Alsó árkorlát: felülírt ár nem lehet a nettó beszerzési ár alatt.
--   * Csomag: Pegazus által definiált cikkhalmaz, tételenként rögzített
--     egységárral; ára nem módosítható; csomagként megy a Pegazusnak.
--   * Mennyiség: csak egész.
--   * Rendelés: id = a tablet UUID-ja (idempotencia); order_no = a tablet
--     adja lezáráskor: TT-ÉÉÉÉHHNN-NNN (tabletszám, a lezárás napja,
--     tabletenként naponta folyamatos sorszám). A hiányzó sorszám a
--     riportban látszik.
--   * Időpont: TEXT, UTC, ISO 8601 ('2026-12-15T20:50:00Z'); az XML-be a
--     program magyar helyi idővel, eltolással írja (+01:00 / +02:00).
--     Dátum: 'ÉÉÉÉ-HH-NN'. Logikai érték: 0 / 1.
-- =====================================================================

BEGIN;

-- ---------------------------------------------------------------------
--  Törzsadatok
-- ---------------------------------------------------------------------

CREATE TABLE products (
    id                  TEXT    PRIMARY KEY,                 -- Pegazus cikkazonosító
    name                TEXT    NOT NULL,
    unit                TEXT    NOT NULL DEFAULT 'db',
    category            TEXT,
    price_net_f         INTEGER NOT NULL,                    -- 2.4: negatív = engedménycikk (+91)
    purchase_net_f      INTEGER NOT NULL CHECK (purchase_net_f >= 0),     -- alsó árkorlát
    vat_bp              INTEGER NOT NULL CHECK (vat_bp BETWEEN 0 AND 10000),
    units_per_carton    INTEGER CHECK (units_per_carton IS NULL
                                   OR units_per_carton BETWEEN 2 AND 99999),  -- 2.3: kartonméret, NULL = nincs
    price_gross         INTEGER GENERATED ALWAYS AS
                          (CASE WHEN price_net_f >= 0 THEN (price_net_f * (10000 + vat_bp) + 500000) / 1000000
                                ELSE -((-price_net_f * (10000 + vat_bp) + 500000) / 1000000) END) STORED,
    active              INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    updated_at          TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))
) STRICT;
CREATE INDEX products_active_name_idx ON products (active, name);

CREATE TABLE stock (
    product_id   TEXT    PRIMARY KEY REFERENCES products(id),
    quantity     INTEGER NOT NULL,                           -- negatív is lehet, ha a Pegazus így adja
    updated_at   TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))
) STRICT;

CREATE TABLE customers (
    id           TEXT    PRIMARY KEY,                        -- Pegazus vevőazonosító
    name         TEXT    NOT NULL,
    address      TEXT    NOT NULL,
    active       INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    updated_at   TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))
) STRICT;
CREATE INDEX customers_active_name_idx ON customers (active, name);

CREATE TABLE packages (
    id           TEXT    PRIMARY KEY,                        -- Pegazus csomagazonosító
    name         TEXT    NOT NULL,
    active       INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    updated_at   TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now'))
) STRICT;
CREATE INDEX packages_active_name_idx ON packages (active, name);

CREATE TABLE package_items (
    package_id    TEXT    NOT NULL REFERENCES packages(id) ON DELETE CASCADE,
    item_no       INTEGER NOT NULL,                          -- sorrend a CS fájl szerint
    product_id    TEXT    NOT NULL REFERENCES products(id),
    quantity      INTEGER NOT NULL CHECK (quantity > 0),     -- db / 1 csomag
    unit_net_f    INTEGER NOT NULL,                          -- csomagon belüli rögzített ár; 2.4: negatív = engedmény
    PRIMARY KEY (package_id, item_no)
) STRICT;

-- Csomag ára: nettó = Σ egységár × db; bruttó = Σ kerekített bruttó egységár × db.
-- Az áfakulcs a cikktörzsből jön. 2.4: egy tétel negatív lehet (engedmény), a csomag
-- ára nem: a CS-import a negatív összegű csomagot elutasítja (check.py is ellenőrzi).
CREATE VIEW package_prices AS
SELECT pi.package_id,
       sum(pi.unit_net_f * pi.quantity)                                         AS price_net_f,
       sum(CASE WHEN pi.unit_net_f >= 0 THEN (pi.unit_net_f * (10000 + p.vat_bp) + 500000) / 1000000
                ELSE -((-pi.unit_net_f * (10000 + p.vat_bp) + 500000) / 1000000) END * pi.quantity) AS price_gross,
       min(p.active)                                                            AS all_products_active
FROM package_items pi
JOIN products p ON p.id = pi.product_id
GROUP BY pi.package_id;

-- ---------------------------------------------------------------------
--  Tabletek (= képviselők) – a Pegazus adja (FH fájl, User@tabletNo)
-- ---------------------------------------------------------------------
--  Egy tablet = egy képviselő (+79, +80). A szerver felé a tabletszám
--  azonosít; név nincs (a Pegazus társítja a tablethez, +81). Belépés csak
--  a tableten beállított helyi PIN-nel, a szerver a PIN-t nem látja. A
--  szerver felé a hitelesítést a hálózati hozzáférés (VPN / telephelyi
--  hálózat) adja.
--  Árjog (csak egyedi cikkre, csomagra soha):
--   none    = csak listaár
--   limited = legfeljebb max_discount_bp századszázalék kedvezmény, emelés nincs
--   free    = szabad
--  Mindig: felülírt nettó >= nettó beszerzési ár, és indoklás kötelező.
--
--  Eszközkötés (+80, +81): a tablet telepítéskor véletlen eszközazonosítót
--  készít (12 hexa jegy) és minden szinkronkor küldi a tabletszámmal együtt.
--  A szinkronkérés ellenőrzése, EGY tranzakcióban (?1 = tabletszám,
--  ?2 = eszközazonosító, ?3 = most, :rebind = a konfigurációs fájl
--  rebind[tabletszám] értéke vagy NULL):
--    1. SELECT active, device_id FROM tablets WHERE tablet_no = ?1;
--         nincs sor  -> elutasítás 'unknown_tablet'
--         active = 0 -> elutasítás 'inactive' (a tablet zárol)
--    2. device_id IS NULL      -> UPDATE tablets SET device_id = ?2, device_bound_at = ?3
--       device_id = ?2         -> rendben
--       :rebind = ?2           -> UPDATE tablets SET device_id = ?2, device_rebound_at = ?3
--                                 (a rendszergazda tudatos felülírása; a régi eszköz
--                                 ettől kezdve elutasított)
--       egyébként             -> elutasítás 'other_device'
--    3. Elfogadáskor: DELETE FROM device_rejects WHERE tablet_no = ?1 AND device_id = ?2;
--       UPDATE tablets SET last_sync_at = ?3 (teljes sikeres szinkron végén).
--  Elutasítás:
--    INSERT INTO device_rejects (tablet_no, device_id, reason, first_at, last_at)
--    VALUES (?1, ?2, :reason, ?3, ?3)
--    ON CONFLICT (tablet_no, device_id) DO UPDATE SET reason = excluded.reason,
--        last_at = excluded.last_at, attempts = attempts + 1;
--  Az elutasított tablet nem küldhet rendelést és jelentést sem.
--  Riport fiókállapot: active = 0 -> letiltva; device_id IS NULL -> még nem
--  szinkronizált; egyébként aktív.

CREATE TABLE tablets (
    tablet_no           TEXT    PRIMARY KEY
                          CHECK (tablet_no GLOB '[0-9][0-9]' AND tablet_no <> '00'),
    price_right         TEXT    NOT NULL DEFAULT 'none'
                          CHECK (price_right IN ('none', 'limited', 'free')),
    max_discount_bp     INTEGER NOT NULL DEFAULT 0
                          CHECK (max_discount_bp BETWEEN 0 AND 10000),
    active              INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    device_id           TEXT    CHECK (device_id IS NULL OR (length(device_id) = 12
                                                             AND device_id NOT GLOB '*[^0-9a-f]*')),
    device_bound_at     TEXT,                                -- első kötés ideje
    device_rebound_at   TEXT,                                -- utolsó felülírás ideje (konfigurációs fájlból)
    last_sync_at        TEXT,                                -- utolsó sikeres teljes szinkron
    -- a tablet szinkronkor jelenti a lezárt, el nem küldött rendeléseit (+65)
    pending_count       INTEGER NOT NULL DEFAULT 0 CHECK (pending_count >= 0),
    pending_oldest_at   TEXT,                                -- a legrégebbi lezárás ideje
    pending_reported_at TEXT,                                -- mikor jelentette
    created_at          TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    updated_at          TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    CHECK (price_right = 'limited' OR max_discount_bp = 0),
    CHECK ((device_id IS NULL) = (device_bound_at IS NULL)),
    CHECK (device_rebound_at IS NULL OR device_id IS NOT NULL)
) STRICT;

-- Elutasított szinkronkérések tabletszám + eszköz szerint (a riport mutatja).
-- A tabletszámra nincs idegen kulcs: ismeretlen (az FH-ban nem szereplő)
-- szám is ide kerül.
--   other_device   = a szám másik eszközhöz kötött (azonos tabletszám, vagy
--                    újratelepített / törölt böngészőadatú tablet: felülírás a
--                    konfigurációs fájlban)
--   unknown_tablet = a tabletszám nincs az FH-ban
--   inactive       = a tablet letiltott (FH active="0")
CREATE TABLE device_rejects (
    tablet_no    TEXT    NOT NULL CHECK (tablet_no GLOB '[0-9][0-9]' AND tablet_no <> '00'),
    device_id    TEXT    NOT NULL CHECK (length(device_id) = 12 AND device_id NOT GLOB '*[^0-9a-f]*'),
    reason       TEXT    NOT NULL CHECK (reason IN ('other_device', 'unknown_tablet', 'inactive')),
    first_at     TEXT    NOT NULL,
    last_at      TEXT    NOT NULL,
    attempts     INTEGER NOT NULL DEFAULT 1 CHECK (attempts >= 1),
    PRIMARY KEY (tablet_no, device_id)
) STRICT;

-- ---------------------------------------------------------------------
--  Rendelések
-- ---------------------------------------------------------------------
--  Állapotok (a tableten magyar felirattal):
--   received = beérkezett, a következő exportfutás írja RN fájlba
--   exported = RN fájlba írva (végállapot; a Pegazus nem igazol vissza)
--   error    = az RN fájl írása nem sikerült; a következő futás újrapróbálja,
--              siker esetén exported
--  Újraküldés: a tablet az elküldött rendelést ugyanazzal az id-vel és
--  számmal újraküldheti; ekkor status = 'received', resend_count + 1, és a
--  következő RN fájlba újra bekerül. A Pegazus a már ismert rendelésszámot
--  kihagyja.
--  Jelzések (flags): a beérkezéskor számolja a szerver; szóközzel elválasztott
--  kódok, mindig ebben a sorrendben (ahogy az RN fájlba kerül):
--   price_override price_changed over_stock inactive_product
--   inactive_package inactive_customer past_delivery_date
--  Egyik sem tartja vissza a rendelést.
--  over_stock (2.4, +91): a csomag engedménycikk-tételét (negatív egységár)
--  a szerver nem veti össze a készlettel.

CREATE TABLE orders (
    id                  TEXT    PRIMARY KEY,                 -- UUID, a tablet generálja
    order_no            TEXT    NOT NULL UNIQUE
                          CHECK (order_no GLOB '[0-9][0-9]-[2-9][0-9][0-9][0-9][01][0-9][0-3][0-9]-[0-9][0-9][0-9]'
                                 AND substr(order_no, 1, 2) <> '00' AND substr(order_no, 13) <> '000'),
    tablet_no           TEXT    GENERATED ALWAYS AS (substr(order_no, 1, 2)) VIRTUAL,   -- a szám kiadásakor beállított tabletszám
    order_day           TEXT    GENERATED ALWAYS AS (substr(order_no, 4, 8)) VIRTUAL,   -- ÉÉÉÉHHNN
    order_seq           INTEGER GENERATED ALWAYS AS (CAST(substr(order_no, 13, 3) AS INTEGER)) VIRTUAL,
    -- a beküldő tablet; tabletszám-csere után (+75) eltérhet a tablet_no-tól
    submitted_by        TEXT    NOT NULL REFERENCES tablets(tablet_no),
    customer_id         TEXT    NOT NULL REFERENCES customers(id),
    requested_delivery  TEXT    NOT NULL CHECK (date(requested_delivery) = requested_delivery),
    note                TEXT    CHECK (note IS NULL OR length(note) <= 250),        -- a vevőhöz, egysoros
    writer_note         TEXT    CHECK (writer_note IS NULL OR length(writer_note) <= 1000), -- a kiírónak
    status              TEXT    NOT NULL DEFAULT 'received'
                          CHECK (status IN ('received', 'exported', 'error')),
    flags               TEXT    NOT NULL DEFAULT '',         -- '' = nincs jelzés
    total_net_f         INTEGER NOT NULL CHECK (total_net_f >= 0),
    total_gross         INTEGER NOT NULL CHECK (total_gross >= 0),
    recorded_at         TEXT    NOT NULL,                    -- első lezárás ideje a tableten
    received_at         TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    exported_at         TEXT,
    rn_file             TEXT,                                -- utolsó RN fájl, amelybe bekerült
    export_attempts     INTEGER NOT NULL DEFAULT 0,          -- sikertelen próbák az utolsó siker óta
    last_export_error   TEXT,
    resend_count        INTEGER NOT NULL DEFAULT 0,
    last_resend_at      TEXT,
    updated_at          TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    CHECK (status <> 'exported' OR (exported_at IS NOT NULL AND rn_file IS NOT NULL)),
    CHECK (status <> 'error' OR last_export_error IS NOT NULL)
) STRICT;
CREATE INDEX orders_status_idx   ON orders (status);
CREATE INDEX orders_submitted_idx ON orders (submitted_by, received_at);
CREATE INDEX orders_customer_idx ON orders (customer_id, received_at);
CREATE INDEX orders_received_idx ON orders (received_at);
CREATE INDEX orders_number_idx   ON orders (tablet_no, order_day, order_seq);

--  order_lines: egy sor = egy RN-sor (közös sorszám: no).
--   kind = 'product': egyedi cikk; ár felülírható a szabályok szerint
--   kind = 'package': csomag; net_unit_f = Σ csomagtétel-egységár × db,
--                     gross_unit = Σ kerekített bruttó × db; ár fix
--   order_unit (2.3, +84): 'unit' = a cikk egységében rendelték,
--                     'carton' = kartonra (csak cikk). A quantity mindkét
--                     esetben a cikk egységében áll (az RN-be így megy);
--                     kartonnál units_per_carton a rögzítéskori kartonméret
--                     és a quantity annak egész számú többszöröse.
CREATE TABLE order_lines (
    order_id            TEXT    NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    no                  INTEGER NOT NULL CHECK (no >= 1),
    kind                TEXT    NOT NULL CHECK (kind IN ('product', 'package')),
    product_id          TEXT    REFERENCES products(id),
    package_id          TEXT    REFERENCES packages(id),
    name                TEXT    NOT NULL,                    -- pillanatkép
    quantity            INTEGER NOT NULL CHECK (quantity > 0),
    net_unit_f          INTEGER NOT NULL CHECK (net_unit_f >= 0),   -- ténylegesen alkalmazott ár
    gross_unit          INTEGER NOT NULL CHECK (gross_unit >= 0),
    list_net_unit_f     INTEGER,                             -- csak cikk: rögzítéskori listaár
    purchase_net_f      INTEGER,                             -- csak cikk: rögzítéskori beszerzési ár
    vat_bp              INTEGER,                             -- csak cikk (a csomag vegyes áfás lehet)
    price_reason        TEXT,                                -- csak cikk, felülírt árnál kötelező
    server_net_unit_f   INTEGER,                             -- beérkezéskori Pegazus-ár (price_changed)
    order_unit          TEXT    NOT NULL DEFAULT 'unit'
                          CHECK (order_unit IN ('unit', 'carton')),
    units_per_carton    INTEGER,                             -- csak kartonos sor: kartonméret (pillanatkép)
    cartons             INTEGER GENERATED ALWAYS AS
                          (CASE WHEN order_unit = 'carton' THEN quantity / units_per_carton END) VIRTUAL,
    line_net_f          INTEGER GENERATED ALWAYS AS (net_unit_f * quantity) STORED,
    line_gross          INTEGER GENERATED ALWAYS AS (gross_unit * quantity) STORED,
    price_overridden    INTEGER GENERATED ALWAYS AS
                          (kind = 'product' AND net_unit_f <> list_net_unit_f) VIRTUAL,
    PRIMARY KEY (order_id, no),
    -- cikk sor: minden ármező kitöltve, a bruttó a képletből jön
    CHECK (kind <> 'product' OR (
             product_id IS NOT NULL AND package_id IS NULL
         AND list_net_unit_f IS NOT NULL AND purchase_net_f IS NOT NULL AND vat_bp IS NOT NULL
         AND gross_unit = (net_unit_f * (10000 + vat_bp) + 500000) / 1000000)),
    -- csomag sor: nincs listaár, beszerzési ár, áfa és indoklás
    CHECK (kind <> 'package' OR (
             package_id IS NOT NULL AND product_id IS NULL
         AND list_net_unit_f IS NULL AND purchase_net_f IS NULL AND vat_bp IS NULL
         AND price_reason IS NULL)),
    -- 2.4 (+91): engedménycikkre (negatív listaár) nem állhat cikksor
    CHECK (kind <> 'product' OR list_net_unit_f >= 0),
    -- felülírt ár: indoklás kötelező
    CHECK (kind <> 'product' OR net_unit_f = list_net_unit_f OR coalesce(trim(price_reason), '') <> ''),
    -- felülírt ár: nem mehet a beszerzési ár alá
    CHECK (kind <> 'product' OR net_unit_f = list_net_unit_f OR net_unit_f >= purchase_net_f),
    -- karton (+84): csak cikksor, kartonméret ≥ 2, a mennyiség egész karton;
    -- egységre rendelt sornál nincs kartonméret
    CHECK (order_unit <> 'carton' OR (
             kind = 'product' AND units_per_carton IS NOT NULL AND units_per_carton BETWEEN 2 AND 99999
         AND quantity % units_per_carton = 0)),
    CHECK (order_unit <> 'unit' OR units_per_carton IS NULL)
) STRICT;
CREATE INDEX order_lines_product_idx ON order_lines (product_id);

-- A rendelt csomag tartalmának pillanatképe (over_stock jelzés, előző rendelések)
CREATE TABLE order_package_items (
    order_id     TEXT    NOT NULL,
    line_no      INTEGER NOT NULL,                           -- order_lines.no
    item_no      INTEGER NOT NULL,
    product_id   TEXT    NOT NULL REFERENCES products(id),
    name         TEXT    NOT NULL,
    quantity     INTEGER NOT NULL CHECK (quantity > 0),      -- db / 1 csomag
    unit_net_f   INTEGER NOT NULL,                           -- 2.4: negatív = engedmény
    vat_bp       INTEGER NOT NULL,
    gross_unit   INTEGER GENERATED ALWAYS AS
                   (CASE WHEN unit_net_f >= 0 THEN (unit_net_f * (10000 + vat_bp) + 500000) / 1000000
                    ELSE -((-unit_net_f * (10000 + vat_bp) + 500000) / 1000000) END) STORED,
    PRIMARY KEY (order_id, line_no, item_no),
    FOREIGN KEY (order_id, line_no) REFERENCES order_lines (order_id, no) ON DELETE CASCADE
) STRICT;

-- ---------------------------------------------------------------------
--  Jelentett rendelésszámok (+65, +77, +79)
-- ---------------------------------------------------------------------
--  A tablet szinkronkor jelenti a lezárt, el nem küldött rendelései
--  számát (tablets.pending_*) és a SZÁMAIT is. Egy tablet = egy képviselő;
--  elveszett tablet helyett új tablet jön, új tabletszámmal. A jelentő a
--  szinkronizáló tablet (reported_by); tabletszám-csere után (+75) régi
--  számú rendeléseket is jelenthet.
--  A szerver minden valaha jelentett számot megőriz (nem töröl):
--    pending = 1  a tablet legutóbbi jelentésében szerepelt („A tableten vár”)
--    pending = 0  korábban jelentette, a legutóbbiban már nem; ha be sem
--                 érkezett: törölték, vagy elveszett a tablettel („Ismeretlen”)
--  Mivel semmi nem törlődik, a tablet aznapi legnagyobb sorszáma
--  (tablet_day_max_seq) a jelentés feldolgozásának sorrendjétől független:
--  törölt tárhelyű, újratelepített tablet sem ad ki újra jelentett számot.
--
--  A jelentés feldolgozása, az eszközkötés ellenőrzése után, EGY
--  tranzakcióban (?1 = a jelentő tabletszáma,
--  ?2 = a jelentés ideje, ?3 = a számok JSON-tömbként, pl. '["01-20261216-002"]'):
--    1. SELECT coalesce(max(max_seq), 0) FROM tablet_day_max_seq
--        WHERE tablet_no = :tablet AND order_day = :nap;   -- ezt kapja vissza a tablet
--    2. UPDATE reported_order_nos SET pending = 0
--        WHERE reported_by = ?1 AND pending = 1
--          AND order_no NOT IN (SELECT value FROM json_each(?3));
--    3. INSERT INTO reported_order_nos (order_no, reported_by, first_reported_at, last_reported_at)
--        SELECT value, ?1, ?2, ?2 FROM json_each(?3) WHERE true
--        ON CONFLICT (order_no) DO UPDATE SET pending = 1, reported_by = excluded.reported_by,
--                                             last_reported_at = excluded.last_reported_at;
--    4. UPDATE tablets SET pending_count = …, pending_oldest_at = …, pending_reported_at = ?2
--        WHERE tablet_no = ?1;
--  A beérkezett rendelés száma itt maradhat (akár pending = 1-gyel a
--  következő jelentésig): a riport a beérkezetteket nem mutatja hiányzónak.
--  Takarítás egyelőre nincs (évente legfeljebb néhány ezer sor).

CREATE TABLE reported_order_nos (
    order_no            TEXT    PRIMARY KEY
                          CHECK (order_no GLOB '[0-9][0-9]-[2-9][0-9][0-9][0-9][01][0-9][0-3][0-9]-[0-9][0-9][0-9]'
                                 AND substr(order_no, 1, 2) <> '00' AND substr(order_no, 13) <> '000'),
    tablet_no           TEXT    GENERATED ALWAYS AS (substr(order_no, 1, 2)) VIRTUAL,
    order_day           TEXT    GENERATED ALWAYS AS (substr(order_no, 4, 8)) VIRTUAL,
    order_seq           INTEGER GENERATED ALWAYS AS (CAST(substr(order_no, 13, 3) AS INTEGER)) VIRTUAL,
    reported_by         TEXT    NOT NULL REFERENCES tablets(tablet_no),
    first_reported_at   TEXT    NOT NULL,
    last_reported_at    TEXT    NOT NULL,
    pending             INTEGER NOT NULL DEFAULT 1 CHECK (pending IN (0, 1))
) STRICT;
CREATE INDEX reported_order_nos_number_idx ON reported_order_nos (tablet_no, order_day, order_seq);
CREATE INDEX reported_order_nos_by_idx     ON reported_order_nos (reported_by, pending);

-- A tablet napi legnagyobb sorszáma: beérkezett és valaha jelentett számokból.
-- Ezt adja a szerver szinkronkor (+68, +77); a tablet csak növelhet rajta.
CREATE VIEW tablet_day_max_seq AS
SELECT tablet_no, order_day, max(order_seq) AS max_seq
FROM (SELECT tablet_no, order_day, order_seq FROM orders
      UNION ALL
      SELECT tablet_no, order_day, order_seq FROM reported_order_nos)
GROUP BY tablet_no, order_day;

CREATE TABLE order_status_history (
    id         INTEGER PRIMARY KEY,
    order_id   TEXT    NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    status     TEXT    NOT NULL CHECK (status IN ('received', 'exported', 'error')),
    at         TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    note       TEXT                                          -- pl. 'újraküldés', RN fájlnév, hibaszöveg
) STRICT;
CREATE INDEX order_status_history_order_idx ON order_status_history (order_id, at);

-- ---------------------------------------------------------------------
--  Technikai táblák
-- ---------------------------------------------------------------------

-- A tablet ebből tudja, mit kell újratöltenie. A version csak tényleges
-- változáskor nő; az imported_at a sikeres import ideje (a tableten a
-- készletadat Pegazusból érkezésének ideje).
CREATE TABLE dataset_version (
    dataset      TEXT    PRIMARY KEY
                   CHECK (dataset IN ('products', 'stock', 'customers', 'packages')),
    version      INTEGER NOT NULL DEFAULT 0,
    imported_at  TEXT,
    source_file  TEXT
) STRICT;
INSERT INTO dataset_version (dataset)
VALUES ('products'), ('stock'), ('customers'), ('packages');

-- Pegazus → rendszer fájlok feldolgozása. Fájlonként egy sor.
CREATE TABLE import_log (
    id               INTEGER PRIMARY KEY,
    file_name        TEXT    NOT NULL,                       -- pl. KS000123.XML
    file_type        TEXT    NOT NULL CHECK (file_type IN ('CK', 'KS', 'VV', 'CS', 'FH')),
    file_seq         INTEGER NOT NULL,                       -- a fájlnév sorszáma
    site             TEXT,                                   -- fejléc (DEB / MSZ)
    generated_at     TEXT,                                   -- fejléc
    record_count     INTEGER,                                -- fejléc
    started_at       TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    finished_at      TEXT,
    status           TEXT    NOT NULL CHECK (status IN ('running', 'ok', 'error')),
    rows_inserted    INTEGER,
    rows_updated     INTEGER,
    rows_deactivated INTEGER,
    rows_skipped     INTEGER,                                -- pl. ismeretlen cikkre hivatkozó készletsor
    skipped_detail   TEXT,                                   -- a kihagyott azonosítók (rövidítve)
    error            TEXT,                                   -- hibás fájlnál az ok
    moved_to         TEXT    CHECK (moved_to IN ('ARCHIV', 'HIBA'))
) STRICT;
CREATE INDEX import_log_type_idx    ON import_log (file_type, started_at);
CREATE INDEX import_log_started_idx ON import_log (started_at);

-- Rendszer → Pegazus: RN fájlonként egy sor (hibás próbálkozás is).
CREATE TABLE export_log (
    id           INTEGER PRIMARY KEY,
    file_name    TEXT    NOT NULL,                           -- pl. RN000045.XML
    file_seq     INTEGER NOT NULL,
    created_at   TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    status       TEXT    NOT NULL CHECK (status IN ('ok', 'error')),
    order_count  INTEGER NOT NULL CHECK (order_count >= 0),
    error        TEXT,
    CHECK (status <> 'error' OR error IS NOT NULL)
) STRICT;
CREATE INDEX export_log_created_idx ON export_log (created_at);

-- Folyó sorszámok (a PostgreSQL sequence helyett). Növelés a fájlírással
-- egy tranzakcióban:  UPDATE counters SET value = value + 1 WHERE name = 'RN'
--                     RETURNING value;
CREATE TABLE counters (
    name   TEXT    PRIMARY KEY CHECK (name IN ('RN')),
    value  INTEGER NOT NULL DEFAULT 0
) STRICT;
INSERT INTO counters (name) VALUES ('RN');

-- ---------------------------------------------------------------------
--  Nézetek a státuszriporthoz (webes oldal és STATUSZ.TXT)
-- ---------------------------------------------------------------------

-- Típusonként az utolsó feldolgozott fájl
CREATE VIEW report_last_import AS
SELECT file_type, file_name, file_seq, generated_at, finished_at, record_count, status, error
FROM (SELECT il.*, row_number() OVER (PARTITION BY file_type ORDER BY started_at DESC, id DESC) AS rn
      FROM import_log il)
WHERE rn = 1;

-- Hibás bejövő fájlok (HIBA mappa) és a kihagyott sorok, legújabb elöl
CREATE VIEW report_import_problems AS
SELECT file_name, file_type, started_at, status, error, rows_skipped, skipped_detail
FROM import_log
WHERE status = 'error' OR coalesce(rows_skipped, 0) > 0
ORDER BY started_at DESC;

-- A mai (helyi idő szerinti) beérkezett rendelések
CREATE VIEW report_orders_today AS
SELECT count(*)                                   AS orders_total,
       coalesce(sum(flags <> ''), 0)              AS orders_flagged,
       coalesce(sum(status = 'received'), 0)      AS waiting_export,
       coalesce(sum(status = 'error'), 0)         AS export_errors
FROM orders
WHERE date(received_at, 'localtime') = date('now', 'localtime');

-- Az utolsó RN fájl
CREATE VIEW report_last_export AS
SELECT file_name, created_at, order_count, status, error
FROM export_log
ORDER BY created_at DESC, id DESC
LIMIT 1;

-- Exporthibás rendelések (a következő futás újrapróbálja)
CREATE VIEW report_export_errors AS
SELECT o.order_no, o.submitted_by, o.received_at, o.export_attempts, o.last_export_error
FROM orders o
WHERE o.status = 'error'
ORDER BY o.received_at;

-- Tabletek (= képviselők)
CREATE VIEW report_tablets AS
SELECT t.tablet_no,
       t.price_right,
       t.max_discount_bp,
       CASE WHEN t.active = 0         THEN 'letiltva'
            WHEN t.device_id IS NULL  THEN 'még nem szinkronizált'
            ELSE 'aktív' END                    AS account_state,
       t.device_id,
       t.device_bound_at,
       t.device_rebound_at,
       t.last_sync_at,
       t.pending_count,
       t.pending_oldest_at,
       t.pending_reported_at,
       (SELECT max(o.received_at) FROM orders o WHERE o.submitted_by = t.tablet_no) AS last_submit_at,
       (SELECT count(*) FROM device_rejects r WHERE r.tablet_no = t.tablet_no)      AS rejected_devices
FROM tablets t
ORDER BY t.active DESC, t.tablet_no;

-- Elutasított eszközök, legutóbbi elöl. Felülírás: a konfigurációs fájlban
-- rebind[tablet_no] = device_id, utána a következő szinkron átköti.
CREATE VIEW report_device_rejects AS
SELECT r.tablet_no,
       r.device_id,
       CASE r.reason WHEN 'other_device'   THEN 'Másik eszközhöz kötött szám'
                     WHEN 'unknown_tablet' THEN 'Ismeretlen tabletszám'
                     ELSE 'Letiltott tablet' END AS reason_text,
       r.reason,
       t.device_id                               AS bound_device_id,
       r.first_at,
       r.last_at,
       r.attempts
FROM device_rejects r
LEFT JOIN tablets t ON t.tablet_no = r.tablet_no
ORDER BY r.last_at DESC;

-- Hiányzó (be nem érkezett) rendelésszámok tabletenként és naponként, a
-- legnagyobb beérkezett VAGY jelentett sorszámig (+77), két csoportban:
--   'A tableten vár' – egy tablet legutóbbi jelentésében szerepel
--   'Ismeretlen'     – most senki nem jelenti: törölt rendelés vagy elveszett
--                      tablet; ha korábban jelentették, last_reported_at mutatja, mikor
CREATE VIEW report_order_no_gaps AS
WITH RECURSIVE
  seqs (tablet_no, order_day, n, mx) AS (
           SELECT tablet_no, order_day, 1, max_seq FROM tablet_day_max_seq
           UNION ALL
           SELECT tablet_no, order_day, n + 1, mx FROM seqs WHERE n < mx),
  missing AS (
           SELECT s.tablet_no, s.order_day, s.n,
                  s.tablet_no || '-' || s.order_day || '-' || substr('00' || s.n, -3) AS order_no
           FROM seqs s
           WHERE NOT EXISTS (SELECT 1 FROM orders o
                             WHERE o.tablet_no = s.tablet_no AND o.order_day = s.order_day
                               AND o.order_seq = s.n))
SELECT m.tablet_no, m.order_day,
       m.order_no                                                    AS missing_order_no,
       CASE WHEN r.pending = 1 THEN 'A tableten vár' ELSE 'Ismeretlen' END AS gap_group,
       r.reported_by,
       r.last_reported_at
FROM missing m
LEFT JOIN reported_order_nos r ON r.order_no = m.order_no
ORDER BY m.order_day DESC, m.tablet_no, m.n;

-- Rendelésösszegek a tételsorokból (ellenőrzéshez: egyezik-e az orders-ben tárolttal)
CREATE VIEW order_totals AS
SELECT order_id, sum(line_net_f) AS total_net_f, sum(line_gross) AS total_gross
FROM order_lines
GROUP BY order_id;

COMMIT;
