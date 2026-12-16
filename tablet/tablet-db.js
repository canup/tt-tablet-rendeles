// =====================================================================
//  Tabletes rendelésfelvétel – helyi adatbázis (IndexedDB, Dexie.js 4)
//  Verzió: 1.3  (2026-12-16)  –  a szerveroldali schema.sql 2.1 párja
//   1.3: +77: a jelentés (pendingReport) a lezárt, el nem küldött rendelések
//        számait és a tabletszámot is tartalmazza.
//   1.2: pénz egész fillérben (*F), áfa és százalék századszázalékban (*Bp);
//        belépés felhasználónév + PIN (a Pegazus adja, jelszó nincs);
//        a rendelésszámot a tablet adja lezáráskor (TT-ÉÉÉÉHHNN-NNN);
//        megjegyzés a kiírónak (writerNote); szerverállapotok received /
//        exported / error; jelentés a lezárt, el nem küldött rendelésekről.
//   1.1: bruttó árrögzítés, beszerzési ár mint alsó korlát, csomagok
// =====================================================================
//  Store-ok
//   products, stock, customers, packages : a szerver teljes másolata (csak aktív rekordok)
//   meta     : szinkronállapot, verziók, beállítások, tabletszám, rendelés-sorszám
//   drafts   : folyamatban lévő rendelések (felhasználónként)
//   outbox   : lezárt, el nem küldött rendelések (a küldés kézi, rendelésenként)
//   myOrders : elküldött saját rendelések szerverállapottal
//   auth     : token és offline belépési adat (a PIN lenyomata)
//
//  A felületen MINDEN ár bruttó, egész forint. Belül nettó fillérrel
//  számolunk (ezt kapja a szerver), a bruttó mindig ebből számított.
//  A beszerzési árat a tablet csak ellenőrzésre használja, NEM jeleníti meg.
// =====================================================================

import Dexie from 'dexie';

export const db = new Dexie('tt_rendeles');

db.version(1).stores({
  products:  'id, name',
  stock:     'productId',
  customers: 'id, name',
  meta:      'key',
  drafts:    'id, userId, updatedAt',
  outbox:    'id, userId, closedAt, attempts',
  myOrders:  'id, userId, orderNo, status, receivedAt',
  auth:      'username'
});

// 1.1: csomagok store
db.version(2).stores({
  packages:  'id, name'
});

// 1.2: fillér alapú árak, PIN-es belépés, rendelésszám a tableten.
// Éles adat még nincs, ezért nem alakítunk át: a törzsadat a következő
// szinkronnál újratöltődik, a belépési adat és a piszkozatok törlődnek.
db.version(3).stores({
  outbox:    'id, userId, closedAt, orderNo',
  myOrders:  'id, userId, orderNo, status, receivedAt'
}).upgrade(async tx => {
  for (const s of ['products', 'stock', 'customers', 'packages', 'drafts', 'outbox', 'myOrders', 'auth'])
    await tx.table(s).clear();
  await tx.table('meta').delete('versions');
});

// ---------------------------------------------------------------------
//  Rekordformák (dokumentáció)
// ---------------------------------------------------------------------
/**
 * Pénz: egész fillér (*F), 707.87 Ft = 70787. Áfa, százalék: századszázalék (*Bp), 27 % = 2700.
 *
 * @typedef {Object} Product             products
 * @property {string} id
 * @property {string} name
 * @property {string} unit
 * @property {string|null} category
 * @property {number} priceNetF
 * @property {number} purchaseNetF       alsó árkorlát – nem jelenik meg a felületen
 * @property {number} vatBp
 *
 * @typedef {Object} PackageItem
 * @property {number} itemNo
 * @property {string} productId
 * @property {string} [name]             pillanatkép a rendelésben
 * @property {number} quantity           db / 1 csomag
 * @property {number} unitNetF           csomagon belüli rögzített ár
 * @property {number} [vatBp]            pillanatkép a rendelésben
 *
 * @typedef {Object} Package             packages
 * @property {string} id
 * @property {string} name
 * @property {PackageItem[]} items
 *
 * @typedef {Object} ProductLine         egyedi cikk sor
 * @property {'product'} type
 * @property {number} no                 közös sorszám (cikk és csomag), mint az RN fájlban
 * @property {string} productId
 * @property {string} productName
 * @property {number} quantity           egész, > 0
 * @property {number} listNetF
 * @property {number} unitNetF           = listNetF, vagy a bruttó bevitelből számított nettó
 * @property {number} purchaseNetF       rögzítéskori pillanatkép
 * @property {number} vatBp
 * @property {string|null} priceReason   kötelező, ha unitNetF !== listNetF
 *
 * @typedef {Object} PackageLine         csomag sor – ára nem módosítható
 * @property {'package'} type
 * @property {number} no
 * @property {string} packageId
 * @property {string} packageName
 * @property {number} quantity           csomagok száma
 * @property {PackageItem[]} items       pillanatkép (vatBp-vel együtt)
 *
 * @typedef {Object} Order               drafts / outbox rekord
 * @property {string} id                 UUID
 * @property {string|null} orderNo       TT-ÉÉÉÉHHNN-NNN; az első lezáráskor kapja, utána nem változik
 *                                       (piszkozatba visszavéve és újra lezárva sem)
 * @property {number} userId
 * @property {string} customerId
 * @property {string} requestedDelivery  'YYYY-MM-DD'
 * @property {string|null} note          megjegyzés a vevőhöz, egysoros
 * @property {string|null} writerNote    megjegyzés a kiírónak, többsoros, legfeljebb 1000 karakter
 * @property {(ProductLine|PackageLine)[]} lines
 * @property {string} createdAt
 * @property {string} updatedAt
 * @property {string} [recordedAt]       első lezárás ideje (a szerver recorded_at mezője)
 * @property {string} [closedAt]         utolsó lezárás ideje
 * @property {number} [attempts]
 * @property {string|null} [lastError]
 *
 * @typedef {Object} MyOrder             myOrders rekord
 * @property {string} id
 * @property {string} orderNo
 * @property {number} userId
 * @property {'received'|'exported'|'error'} status   beérkezett / átadva a Pegazusnak / exporthiba
 * @property {string} receivedAt
 * @property {number} resendCount       az „Újraküldés” gomb ugyanazzal az id-vel és számmal küld újra
 * @property {Order} order               az elküldött rendelés (újraküldéshez)
 *
 * @typedef {Object} AuthRecord          auth rekord
 * @property {string} username           kisbetűsítve
 * @property {number} userId
 * @property {string} displayName
 * @property {'none'|'limited'|'free'} priceRight
 * @property {number} maxDiscountBp
 * @property {string} pinHash            SHA-256(salt + felhasználónév + PIN), hex
 * @property {string} salt
 * @property {string} token
 * @property {string} offlineUntil       eddig enged be internet nélkül (offlineLoginDays)
 *
 * @typedef {Object} Settings            a szerver konfigurációs fájljából, szinkronkor
 * @property {number} syncGreenMaxMin
 * @property {number} syncYellowMaxMin
 * @property {number} tabletSyncIntervalMin
 * @property {number} offlineLoginDays
 * @property {number} deliveryMinDays
 * @property {number} myOrdersDays
 * @property {number} closedWarnDays     lezárt, el nem küldött rendelés figyelmeztetése
 * @property {number} qtyWarn            e fölötti mennyiségnél megerősítés
 */

export const META = {
  LAST_SYNC_OK:      'lastSyncOk',       // utolsó SIKERES TELJES szinkron – a színjelző alapja
  LAST_SYNC_ATTEMPT: 'lastSyncAttempt',
  LAST_SYNC_ERROR:   'lastSyncError',
  VERSIONS:          'versions',         // { products, stock, customers, packages }
  STOCK_IMPORTED_AT: 'stockImportedAt',
  SETTINGS:          'settings',
  TABLET_NO:         'tabletNo',         // '01'…'99', telepítéskor kell megadni
  ORDER_SEQ:         'orderSeq'          // { day: 'ÉÉÉÉHHNN', seq: utoljára kiadott sorszám }
};

// ---------------------------------------------------------------------
//  Árszámítás – ugyanaz a szabály, mint a szerveren (egész számokkal)
// ---------------------------------------------------------------------

/** Bruttó egységár (egész Ft) nettó fillérből, 0,5-től felfelé. */
export function grossPrice(netF, vatBp) {
  return Math.floor((netF * (10000 + vatBp) + 500000) / 1000000);
}

/** Bruttó bevitelből nettó fillér. grossPrice(netFromGross(g, v), v) === g mindig. */
export function netFromGross(gross, vatBp) {
  const d = 10000 + vatBp;
  return Math.floor((gross * 2000000 + d) / (2 * d));
}

/** Fillér -> '707.87' (XML, kijelzés nettóban – a felületen nem használt). */
export function filler(netF) {
  return `${Math.floor(netF / 100)}.${String(netF % 100).padStart(2, '0')}`;
}

/** Csomag ára: nettó fillér és bruttó Ft, tételenként kerekített bruttóval. */
export function packagePrice(pkg, productsById) {
  let netF = 0, gross = 0;
  for (const it of pkg.items) {
    const vat = it.vatBp ?? productsById[it.productId].vatBp;
    netF  += it.unitNetF * it.quantity;
    gross += grossPrice(it.unitNetF, vat) * it.quantity;
  }
  return { netF, gross };
}

/** Csomagból rendelhető darabszám a komponensek készlete alapján (tájékoztató). */
export function packageAvailable(pkg, stockById) {
  return Math.min(...pkg.items.map(it =>
    Math.floor(Math.max(0, stockById[it.productId]?.quantity ?? 0) / it.quantity)));
}

/** Sorösszegek (nettó fillér, bruttó Ft) egyedi cikkre vagy csomagra. */
export function lineTotals(line, productsById) {
  if (line.type === 'package') {
    const p = packagePrice(line, productsById);
    return { netF: p.netF * line.quantity, gross: p.gross * line.quantity };
  }
  return { netF: line.unitNetF * line.quantity, gross: grossPrice(line.unitNetF, line.vatBp) * line.quantity };
}

/** Bruttó ár módosítása egyedi cikk soron. Visszaadja a frissített sort és az esetleges hibát. */
export function setLineGross(line, enteredGross, auth) {
  const updated = { ...line, unitNetF: netFromGross(enteredGross, line.vatBp) };
  return { line: updated, error: checkPrice(updated, auth) };
}

/** Legkisebb nettó fillér, amit a jog a listaárból enged (limited). */
function discountFloorF(listNetF, maxDiscountBp) {
  return Math.ceil(listNetF * (10000 - maxDiscountBp) / 10000);
}

/**
 * Árellenőrzés a felhasználó joga szerint. A szerver ugyanezt újra ellenőrzi.
 * Az üzenetek szándékosan nem tartalmazzák a beszerzési árat.
 * @returns {string|null} hibaüzenet vagy null
 */
export function checkPrice(line, auth) {
  if (line.type === 'package') return null;                    // csomag ára fix
  if (line.unitNetF === line.listNetF) return null;            // listaár mindig elfogadott
  if (auth.priceRight === 'none') return 'Az árat nem módosíthatod.';
  if (line.unitNetF < line.purchaseNetF) return 'Ennél alacsonyabb ár nem adható.';
  if (auth.priceRight === 'limited') {
    if (line.unitNetF > line.listNetF) return 'Az ár nem lehet magasabb a listaárnál.';
    if (line.unitNetF < discountFloorF(line.listNetF, auth.maxDiscountBp))
      return `Legfeljebb ${auth.maxDiscountBp / 100}% kedvezmény adható.`;
  }
  if (!line.priceReason || !line.priceReason.trim()) return 'Add meg az árváltoztatás okát.';
  return null;
}

/**
 * A legalacsonyabb bruttó ár, amit a felhasználó beírhat (a beviteli mező
 * alsó határához). null, ha nem módosíthat. Nem árulja el, melyik korlát köt.
 */
export function minAllowedGross(line, auth) {
  if (line.type === 'package' || auth.priceRight === 'none') return null;
  let minF = line.purchaseNetF;
  if (auth.priceRight === 'limited')
    minF = Math.max(minF, discountFloorF(line.listNetF, auth.maxDiscountBp));
  let g = Math.max(0, grossPrice(minF, line.vatBp) - 1);
  while (netFromGross(g, line.vatBp) < minF) g++;
  return g;
}

// ---------------------------------------------------------------------
//  Belépés PIN-nel (offline ellenőrzéshez csak a lenyomat tárolódik)
// ---------------------------------------------------------------------

export async function hashPin(username, pin, salt) {
  const data = new TextEncoder().encode(`${salt}:${username.toLowerCase()}:${pin}`);
  const buf = await crypto.subtle.digest('SHA-256', data);
  return [...new Uint8Array(buf)].map(b => b.toString(16).padStart(2, '0')).join('');
}

export function isValidPin(pin) {
  return /^[0-9]{4,6}$/.test(pin);
}

/** Offline belépés: a lenyomat egyezik és az offline érvényesség nem járt le. */
export async function checkOfflineLogin(username, pin, now = new Date()) {
  const a = await db.auth.get(username.toLowerCase());
  if (!a || now > new Date(a.offlineUntil)) return null;
  return (await hashPin(username, pin, a.salt)) === a.pinHash ? a : null;
}

// ---------------------------------------------------------------------
//  Tabletszám és rendelésszám (TT-ÉÉÉÉHHNN-NNN)
// ---------------------------------------------------------------------

export async function setTabletNo(no) {
  if (!/^[0-9]{2}$/.test(no) || no === '00') throw new Error('A tabletszám 01–99 lehet.');
  await db.meta.put({ key: META.TABLET_NO, value: no });
}

export async function getTabletNo() {
  return (await db.meta.get(META.TABLET_NO))?.value ?? null;
}

/** Helyi nap ÉÉÉÉHHNN alakban. */
export function localDay(d = new Date()) {
  return `${d.getFullYear()}${String(d.getMonth() + 1).padStart(2, '0')}${String(d.getDate()).padStart(2, '0')}`;
}

/**
 * A szerver szinkronkor megadja, mi a legnagyobb beérkezett sorszám erről a
 * tabletről a mai napon. Újratelepített vagy törölt tárhelyű tabletnél így nem
 * ismétlődik szám. A helyi érték csak nőhet.
 */
export async function noteServerOrderSeq(day, serverSeq) {
  await db.transaction('rw', db.meta, async () => {
    const cur = (await db.meta.get(META.ORDER_SEQ))?.value;
    if (!cur || cur.day < day) await db.meta.put({ key: META.ORDER_SEQ, value: { day, seq: serverSeq } });
    else if (cur.day === day && cur.seq < serverSeq) await db.meta.put({ key: META.ORDER_SEQ, value: { day, seq: serverSeq } });
  });
}

/** Következő rendelésszám kiadása (lezáráskor, ha a rendelésnek még nincs száma). */
export async function nextOrderNo(now = new Date()) {
  return db.transaction('rw', db.meta, async () => {
    const tabletNo = (await db.meta.get(META.TABLET_NO))?.value;
    if (!tabletNo) throw new Error('Nincs beállítva a tabletszám.');
    const day = localDay(now);
    const cur = (await db.meta.get(META.ORDER_SEQ))?.value;
    const seq = (cur && cur.day === day ? cur.seq : 0) + 1;
    if (seq > 999) throw new Error('Ma erről a tabletről nem adható ki több rendelésszám.');
    await db.meta.put({ key: META.ORDER_SEQ, value: { day, seq } });
    return `${tabletNo}-${day}-${String(seq).padStart(3, '0')}`;
  });
}

/** Lezárás: piszkozatból outbox; számot csak az első lezárás ad. */
export async function closeOrder(orderId, now = new Date()) {
  const nowIso = now.toISOString();
  return db.transaction('rw', db.drafts, db.outbox, db.meta, async () => {
    const o = await db.drafts.get(orderId);
    if (!o) throw new Error('A rendelés nem található.');
    const orderNo = o.orderNo ?? await nextOrderNo(now);
    const closed = { ...o, orderNo, recordedAt: o.recordedAt ?? nowIso, closedAt: nowIso, attempts: 0, lastError: null };
    await db.outbox.put(closed);
    await db.drafts.delete(orderId);
    return closed;
  });
}

// ---------------------------------------------------------------------
//  Szinkron-jelző és számlálók
// ---------------------------------------------------------------------

// A szinkron helye (telephelyi WiFi vagy Tailscale) nyitott kérdés; ha csak
// telephelyi lesz, a jelzés napi alapúra vált (zöld: ma, sárga: tegnap).
export function syncLevel(lastSyncOkIso, settings, now = new Date()) {
  if (!lastSyncOkIso) return 'red';
  const min = (now - new Date(lastSyncOkIso)) / 60000;
  if (min < settings.syncGreenMaxMin) return 'green';
  if (min < settings.syncYellowMaxMin) return 'yellow';
  return 'red';
}

export function pendingCount(userId) {
  return db.outbox.where('userId').equals(userId).count();
}

/**
 * A szinkronkor küldött jelentés (+65, +77): a lezárt, el nem küldött
 * rendelések darabszáma, a legrégebbi lezárás és a rendelésszámok (növekvő
 * sorrendben). Egy tablet = egy képviselő, ezért ez a tablet teljes listája.
 * A szerver a képviselő legutóbbi jelentését tekinti érvényesnek: ami
 * kimaradt belőle és nem érkezett be, a riportban „Ismeretlen” lesz.
 */
export async function pendingReport(userId) {
  const rows = await db.outbox.where('userId').equals(userId).toArray();
  const oldest = rows.reduce((m, o) => (!m || o.closedAt < m ? o.closedAt : m), null);
  const orderNos = rows.map(o => o.orderNo).filter(Boolean).sort();
  return { tabletNo: await getTabletNo(), count: rows.length, oldestClosedAt: oldest, orderNos };
}

/** Régóta váró lezárt rendelés (a számláló pirosra vált). */
export function isOverdue(order, settings, now = new Date()) {
  return (now - new Date(order.closedAt)) / 86400000 >= settings.closedWarnDays;
}

// ---------------------------------------------------------------------
//  Törzsadat-csere egy tranzakcióban
// ---------------------------------------------------------------------
export async function replaceDataset(storeName, rows, newVersion) {
  await db.transaction('rw', db[storeName], db.meta, async () => {
    await db[storeName].clear();
    await db[storeName].bulkAdd(rows);
    const v = (await db.meta.get(META.VERSIONS))?.value ?? {};
    await db.meta.put({ key: META.VERSIONS, value: { ...v, [storeName]: newVersion } });
  });
}

export async function requestPersistence() {
  if (navigator.storage?.persist) {
    try { return await navigator.storage.persist(); } catch { return false; }
  }
  return false;
}
