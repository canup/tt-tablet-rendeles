-- =====================================================================
--  Tabletes rendelésfelvétel – szerveroldali adatbázis (SQLite)
--  Verzió: 2.1  (2026-12-16)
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
--   * Törzsadat (products, stock, customers, packages, users): a Pegazus a
--     forrás, csak az import írja. A Pegazus mindig TELJES listát küld:
--       - kimaradt cikk / vevő / csomag / felhasználó: active = 0
--       - kimaradt cikk készlete 0
--   * Pénz: EGÉSZ FILLÉRBEN (*_f oszlopok), 707.87 Ft = 70787.
--     ÁFA-kulcs és százalék: századszázalékban (*_bp), 27.00 % = 2700.
--     Az XML-ben a program pont tizedesjellel írja/olvassa (707.87).
--   * Bruttó egységár (egész Ft) = nettó × (1 + áfa), 0,5-től felfelé:
--       (net_f * (10000 + vat_bp) + 500000) / 1000000   -- egész osztás
--     Csak nem negatív árakra érvényes (CHECK biztosítja).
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
    price_net_f         INTEGER NOT NULL CHECK (price_net_f >= 0),
    purchase_net_f      INTEGER NOT NULL CHECK (purchase_net_f >= 0),     -- alsó árkorlát
    vat_bp              INTEGER NOT NULL CHECK (vat_bp BETWEEN 0 AND 10000),
    price_gross         INTEGER GENERATED ALWAYS AS
                          ((price_net_f * (10000 + vat_bp) + 500000) / 1000000) STORED,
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
    unit_net_f    INTEGER NOT NULL CHECK (unit_net_f >= 0),  -- csomagon belüli rögzített ár
    PRIMARY KEY (package_id, item_no)
) STRICT;

-- Csomag ára: nettó = Σ egységár × db; bruttó = Σ kerekített bruttó egységár × db.
-- Az áfakulcs a cikktörzsből jön.
CREATE VIEW package_prices AS
SELECT pi.package_id,
       sum(pi.unit_net_f * pi.quantity)                                         AS price_net_f,
       sum((pi.unit_net_f * (10000 + p.vat_bp) + 500000) / 1000000 * pi.quantity) AS price_gross,
       min(p.active)                                                            AS all_products_active
FROM package_items pi
JOIN products p ON p.id = pi.product_id
GROUP BY pi.package_id;

-- ---------------------------------------------------------------------
--  Felhasználók (képviselők) – a Pegazus adja (FH fájl), nem szerkeszthető
-- ---------------------------------------------------------------------
--  Belépés: felhasználónév + PIN (4–6 számjegy). A PIN-t a Pegazus adja,
--  jelszó nincs. Új PIN vagy letiltás: token_version + 1, a tablet a
--  következő szinkronnál kijelentkezik. A PIN szándékosan nyíltan tárolt
--  (az FH fájlban is nyíltan van; a rendszer feltörése nem cél).
--  Árjog (csak egyedi cikkre, csomagra soha):
--   none    = csak listaár
--   limited = legfeljebb max_discount_bp századszázalék kedvezmény, emelés nincs
--   free    = szabad
--  Mindig: felülírt nettó >= nettó beszerzési ár, és indoklás kötelező.
--  Riport fiókállapot: active = 0 -> letiltva; pin IS NULL -> PIN-re vár;
--  egyébként aktív.

CREATE TABLE users (
    id                  INTEGER PRIMARY KEY,
    username            TEXT    NOT NULL COLLATE NOCASE UNIQUE,  -- kis- és nagybetű nem számít
    display_name        TEXT    NOT NULL,
    price_right         TEXT    NOT NULL DEFAULT 'none'
                          CHECK (price_right IN ('none', 'limited', 'free')),
    max_discount_bp     INTEGER NOT NULL DEFAULT 0
                          CHECK (max_discount_bp BETWEEN 0 AND 10000),
    active              INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    pin                 TEXT    CHECK (pin IS NULL OR (length(pin) BETWEEN 4 AND 6
                                                       AND pin NOT GLOB '*[^0-9]*')),
    token_version       INTEGER NOT NULL DEFAULT 1,          -- növelése érvényteleníti a kiadott tokeneket
    last_login_at       TEXT,
    last_sync_at        TEXT,                                -- utolsó sikeres teljes szinkron
    last_tablet_no      TEXT,                                -- melyik tabletről szinkronizált utoljára
    -- a tablet szinkronkor jelenti a lezárt, el nem küldött rendeléseit (+65)
    pending_count       INTEGER NOT NULL DEFAULT 0 CHECK (pending_count >= 0),
    pending_oldest_at   TEXT,                                -- a legrégebbi lezárás ideje
    pending_reported_at TEXT,                                -- mikor jelentette
    created_at          TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    updated_at          TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ', 'now')),
    CHECK (price_right = 'limited' OR max_discount_bp = 0)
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

CREATE TABLE orders (
    id                  TEXT    PRIMARY KEY,                 -- UUID, a tablet generálja
    order_no            TEXT    NOT NULL UNIQUE
                          CHECK (order_no GLOB '[0-9][0-9]-[2-9][0-9][0-9][0-9][01][0-9][0-3][0-9]-[0-9][0-9][0-9]'
                                 AND substr(order_no, 13) <> '000'),
    tablet_no           TEXT    GENERATED ALWAYS AS (substr(order_no, 1, 2)) VIRTUAL,
    order_day           TEXT    GENERATED ALWAYS AS (substr(order_no, 4, 8)) VIRTUAL,   -- ÉÉÉÉHHNN
    order_seq           INTEGER GENERATED ALWAYS AS (CAST(substr(order_no, 13, 3) AS INTEGER)) VIRTUAL,
    user_id             INTEGER NOT NULL REFERENCES users(id),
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
CREATE INDEX orders_user_idx     ON orders (user_id, received_at);
CREATE INDEX orders_customer_idx ON orders (customer_id, received_at);
CREATE INDEX orders_received_idx ON orders (received_at);
CREATE INDEX orders_number_idx   ON orders (tablet_no, order_day, order_seq);

--  order_lines: egy sor = egy RN-sor (közös sorszám: no).
--   kind = 'product': egyedi cikk; ár felülírható a szabályok szerint
--   kind = 'package': csomag; net_unit_f = Σ csomagtétel-egységár × db,
--                     gross_unit = Σ kerekített bruttó × db; ár fix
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
    -- felülírt ár: indoklás kötelező
    CHECK (kind <> 'product' OR net_unit_f = list_net_unit_f OR coalesce(trim(price_reason), '') <> ''),
    -- felülírt ár: nem mehet a beszerzési ár alá
    CHECK (kind <> 'product' OR net_unit_f = list_net_unit_f OR net_unit_f >= purchase_net_f)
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
    unit_net_f   INTEGER NOT NULL CHECK (unit_net_f >= 0),
    vat_bp       INTEGER NOT NULL,
    gross_unit   INTEGER GENERATED ALWAYS AS
                   ((unit_net_f * (10000 + vat_bp) + 500000) / 1000000) STORED,
    PRIMARY KEY (order_id, line_no, item_no),
    FOREIGN KEY (order_id, line_no) REFERENCES order_lines (order_id, no) ON DELETE CASCADE
) STRICT;

-- ---------------------------------------------------------------------
--  Jelentett rendelésszámok (+65, +77, +79)
-- ---------------------------------------------------------------------
--  A tablet szinkronkor jelenti a lezárt, el nem küldött rendelései
--  számát (users.pending_*) és a SZÁMAIT is. Egy tablet = egy képviselő;
--  elveszett tablet helyett új tablet jön, új tabletszámmal.
--  A szerver minden valaha jelentett számot megőriz (nem töröl):
--    pending = 1  a képviselő legutóbbi jelentésében szerepelt („A tableten vár”)
--    pending = 0  korábban jelentette, a legutóbbiban már nem; ha be sem
--                 érkezett: törölték, vagy elveszett a tablettel („Ismeretlen”)
--  Mivel semmi nem törlődik, a tablet aznapi legnagyobb sorszáma
--  (tablet_day_max_seq) a jelentés feldolgozásának sorrendjétől független:
--  törölt tárhelyű, újratelepített tablet sem ad ki újra jelentett számot.
--
--  A jelentés feldolgozása, EGY tranzakcióban (?1 = user_id,
--  ?2 = a jelentés ideje, ?3 = a számok JSON-tömbként, pl. '["01-20261216-002"]'):
--    1. SELECT coalesce(max(max_seq), 0) FROM tablet_day_max_seq
--        WHERE tablet_no = :tablet AND order_day = :nap;   -- ezt kapja vissza a tablet
--    2. UPDATE reported_order_nos SET pending = 0
--        WHERE user_id = ?1 AND pending = 1
--          AND order_no NOT IN (SELECT value FROM json_each(?3));
--    3. INSERT INTO reported_order_nos (order_no, user_id, first_reported_at, last_reported_at)
--        SELECT value, ?1, ?2, ?2 FROM json_each(?3) WHERE true
--        ON CONFLICT (order_no) DO UPDATE SET pending = 1, user_id = excluded.user_id,
--                                             last_reported_at = excluded.last_reported_at;
--    4. UPDATE users SET pending_count = …, pending_oldest_at = …, pending_reported_at = ?2
--        WHERE id = ?1;
--  A beérkezett rendelés száma itt maradhat (akár pending = 1-gyel a
--  következő jelentésig): a riport a beérkezetteket nem mutatja hiányzónak.
--  Takarítás egyelőre nincs (évente legfeljebb néhány ezer sor).

CREATE TABLE reported_order_nos (
    order_no            TEXT    PRIMARY KEY
                          CHECK (order_no GLOB '[0-9][0-9]-[2-9][0-9][0-9][0-9][01][0-9][0-3][0-9]-[0-9][0-9][0-9]'
                                 AND substr(order_no, 13) <> '000'),
    tablet_no           TEXT    GENERATED ALWAYS AS (substr(order_no, 1, 2)) VIRTUAL,
    order_day           TEXT    GENERATED ALWAYS AS (substr(order_no, 4, 8)) VIRTUAL,
    order_seq           INTEGER GENERATED ALWAYS AS (CAST(substr(order_no, 13, 3) AS INTEGER)) VIRTUAL,
    user_id             INTEGER NOT NULL REFERENCES users(id),
    first_reported_at   TEXT    NOT NULL,
    last_reported_at    TEXT    NOT NULL,
    pending             INTEGER NOT NULL DEFAULT 1 CHECK (pending IN (0, 1))
) STRICT;
CREATE INDEX reported_order_nos_number_idx ON reported_order_nos (tablet_no, order_day, order_seq);
CREATE INDEX reported_order_nos_user_idx   ON reported_order_nos (user_id, pending);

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
SELECT o.order_no, u.display_name AS sales_rep, o.received_at, o.export_attempts, o.last_export_error
FROM orders o JOIN users u ON u.id = o.user_id
WHERE o.status = 'error'
ORDER BY o.received_at;

-- Képviselők
CREATE VIEW report_users AS
SELECT u.username,
       u.display_name,
       u.price_right,
       u.max_discount_bp,
       CASE WHEN u.active = 0   THEN 'letiltva'
            WHEN u.pin IS NULL  THEN 'PIN-re vár'
            ELSE 'aktív' END                    AS account_state,
       u.last_sync_at,
       u.last_tablet_no,
       u.pending_count,
       u.pending_oldest_at,
       u.pending_reported_at,
       (SELECT max(o.received_at) FROM orders o WHERE o.user_id = u.id) AS last_submit_at
FROM users u
ORDER BY u.active DESC, u.display_name;

-- Hiányzó (be nem érkezett) rendelésszámok tabletenként és naponként, a
-- legnagyobb beérkezett VAGY jelentett sorszámig (+77), két csoportban:
--   'A tableten vár' – a képviselő legutóbbi jelentésében szerepel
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
       u.display_name                                                AS reported_by,
       r.last_reported_at
FROM missing m
LEFT JOIN reported_order_nos r ON r.order_no = m.order_no
LEFT JOIN users u              ON u.id = r.user_id
ORDER BY m.order_day DESC, m.tablet_no, m.n;

-- Rendelésösszegek a tételsorokból (ellenőrzéshez: egyezik-e az orders-ben tárolttal)
CREATE VIEW order_totals AS
SELECT order_id, sum(line_net_f) AS total_net_f, sum(line_gross) AS total_gross
FROM order_lines
GROUP BY order_id;

COMMIT;
