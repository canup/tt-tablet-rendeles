// =====================================================================
//  Tabletes rendelésfelvétel – helyi adatbázis (IndexedDB, Dexie.js 4)
//  Verzió: 1.6  (2026-12-16)  –  a szerveroldali schema.sql 2.4 párja
//   1.6: +91: engedménycikk. A negatív listaárú cikk (CK Product@netPrice < 0)
//        engedmény: önállóan nem rendelhető (newProductLine hibát ad), a
//        cikklistában és a keresésben nem jelenik meg (listableProducts),
//        csak csomag tételeként fordul elő. A csomagból rendelhető darabszám
//        (packageAvailable) az engedménytételt nem veti össze a készlettel.
//        A bruttó kerekítése előjelszimmetrikus: grossPrice(-x) = -grossPrice(x)
//        (a 0,5 abszolút értékben felfelé, mint a szerveren és a FoxPro ROUND()).
//   1.5: +84: rendelés kartonra. Product.unitsPerCarton (CK, a cikk
//        egységében, ≥ 2, vagy null). A cikksor egysége orderUnit
//        ('unit' / 'carton'); a quantity MINDIG a cikk egységében áll
//        (2 karton à 24 = 48), így az ár, a sorösszeg, a készlet- és
//        mennyiség-figyelmeztetés változatlan. Egy cikk egy sor; karton csak
//        osztható mennyiségnél. Kijelzés: „2 # (48 db)”, készlet „5 # + 10 cs”.
//        CK-import után a piszkozatok kartonos sorai igazodnak az új
//        kartonmérethez (replaceDataset). Dexie-verzióváltás nem kell: a
//        régi sorok orderUnit nélkül egységre rendelt sornak számítanak.
//   1.4: +80/+81: a tablet a képviselő. Belépés csak helyi PIN-nel, amit a
//        rendszergazda állít be a Beállításokban; a tablet csak a lenyomatát
//        tárolja, a szerver nem látja. Nincs felhasználónév, név, token és
//        offline időkorlát. Eszközazonosító (deviceId) a szinkronkéréshez; a
//        szerver elutasítását (letiltott tablet, másik eszközhöz kötött vagy
//        ismeretlen szám) a tablet megjegyzi és zárol. Az auth store és a
//        userId mezők megszűnnek; a jogok (árjog) a meta-ban.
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
//   meta     : szinkronállapot, verziók, beállítások, tabletszám, rendelés-sorszám,
//              eszközazonosító, helyi PIN lenyomata, árjog, szerveroldali elutasítás
//   drafts   : folyamatban lévő rendelések
//   outbox   : lezárt, el nem küldött rendelések (a küldés kézi, rendelésenként)
//   myOrders : elküldött rendelések szerverállapottal
//  Egy tablet = egy képviselő (+79, +80): minden rendelés a tableté.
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

// 1.4: a tablet a képviselő (+80, +81). Az auth store megszűnik (a PIN
// lenyomata és az árjog a meta-ba kerül; a PIN-t a rendszergazda újra
// beállítja), a userId indexek kimaradnak. A piszkozatok és a lezárt,
// el nem küldött rendelések megmaradnak, csak a userId mezőjük törlődik.
db.version(4).stores({
  auth:      null,
  drafts:    'id, updatedAt',
  outbox:    'id, closedAt, orderNo',
  myOrders:  'id, orderNo, status, receivedAt'
}).upgrade(async tx => {
  for (const s of ['drafts', 'outbox', 'myOrders'])
    await tx.table(s).toCollection().modify(r => { delete r.userId; });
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
 * @property {number|null} [unitsPerCarton]  1.5: kartonméret a cikk egységében (≥ 2), null = nincs karton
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
 * @property {number} quantity           egész, > 0, MINDIG a cikk egységében (kartonnál is)
 * @property {'unit'|'carton'} [orderUnit]   1.5: hiánya = 'unit'
 * @property {number|null} [unitsPerCarton]  1.5: csak kartonos sornál, a kartonméret pillanatképe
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
 * @property {'received'|'exported'|'error'} status   beérkezett / átadva a Pegazusnak / exporthiba
 * @property {string} receivedAt
 * @property {number} resendCount       az „Újraküldés” gomb ugyanazzal az id-vel és számmal küld újra
 * @property {Order} order               az elküldött rendelés (újraküldéshez)
 *
 * @typedef {Object} LocalPin            meta 'localPin' – a rendszergazda állítja be (+80)
 * @property {string} hash               SHA-256(salt + ':' + PIN), hex
 * @property {string} salt
 * @property {string} setAt
 *
 * @typedef {Object} Rights              meta 'rights' – az FH-ból, szinkronkor (+81)
 * @property {'none'|'limited'|'free'} priceRight
 * @property {number} maxDiscountBp
 *
 * @typedef {Object} SyncRejection       meta 'syncRejected' – a szerver elutasította a tabletet
 * @property {'inactive'|'other_device'|'unknown_tablet'} reason
 * @property {string} at
 *
 * @typedef {Object} Settings            a szerver konfigurációs fájljából, szinkronkor
 * @property {number} syncGreenMaxMin
 * @property {number} syncYellowMaxMin
 * @property {number} tabletSyncIntervalMin
 * @property {number} deliveryMinDays
 * @property {number} myOrdersDays
 * @property {number} closedWarnDays     lezárt, el nem küldött rendelés figyelmeztetése
 * @property {number} qtyWarn            e fölötti mennyiségnél megerősítés (a cikk egységében, kartonnál is)
 */

export const META = {
  LAST_SYNC_OK:      'lastSyncOk',       // utolsó SIKERES TELJES szinkron – a színjelző alapja
  LAST_SYNC_ATTEMPT: 'lastSyncAttempt',
  LAST_SYNC_ERROR:   'lastSyncError',
  VERSIONS:          'versions',         // { products, stock, customers, packages }
  STOCK_IMPORTED_AT: 'stockImportedAt',
  SETTINGS:          'settings',
  TABLET_NO:         'tabletNo',         // '01'…'99', telepítéskor kell megadni
  ORDER_SEQ:         'orderSeq',         // { day: 'ÉÉÉÉHHNN', seq: utoljára kiadott sorszám }
  DEVICE_ID:         'deviceId',         // 12 hexa jegy, az első használatkor készül, nem változik
  LOCAL_PIN:         'localPin',         // LocalPin
  RIGHTS:            'rights',           // Rights
  SYNC_REJECTED:     'syncRejected'      // SyncRejection, vagy nincs
};

// ---------------------------------------------------------------------
//  Árszámítás – ugyanaz a szabály, mint a szerveren (egész számokkal)
// ---------------------------------------------------------------------

/** Bruttó egységár (egész Ft) nettó fillérből, 0,5-től felfelé; negatív árnál
 *  (engedmény, 1.6) az abszolút értékre: grossPrice(-x, v) === -grossPrice(x, v). */
export function grossPrice(netF, vatBp) {
  const g = Math.floor((Math.abs(netF) * (10000 + vatBp) + 500000) / 1000000);
  return netF < 0 ? -g : g;
}

/** Bruttó bevitelből nettó fillér. grossPrice(netFromGross(g, v), v) === g mindig. */
export function netFromGross(gross, vatBp) {
  const d = 10000 + vatBp;
  return Math.floor((gross * 2000000 + d) / (2 * d));
}

/** Fillér -> '707.87' (XML, kijelzés nettóban – a felületen nem használt). */
export function filler(netF) {
  const a = Math.abs(netF);
  return `${netF < 0 ? '-' : ''}${Math.floor(a / 100)}.${String(a % 100).padStart(2, '0')}`;
}

/** Engedménycikk (1.6, +91): negatív listaár. Csak csomag tétele lehet. */
export function isDiscountProduct(product) {
  return !!product && product.priceNetF < 0;
}

/** A cikklistában és a keresésben megjelenő cikkek: az engedménycikk nélkül (1.6). */
export function listableProducts(products) {
  return products.filter(p => !isDiscountProduct(p));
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

/** Csomagból rendelhető darabszám a komponensek készlete alapján (tájékoztató).
 *  1.6: az engedménytétel (negatív egységár vagy engedménycikk) nem számít. */
export function packageAvailable(pkg, stockById, productsById = {}) {
  const items = pkg.items.filter(it => it.unitNetF >= 0 && !isDiscountProduct(productsById[it.productId]));
  if (!items.length) return 0;
  return Math.min(...items.map(it =>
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
export function setLineGross(line, enteredGross, rights) {
  const updated = { ...line, unitNetF: netFromGross(enteredGross, line.vatBp) };
  return { line: updated, error: checkPrice(updated, rights) };
}

/** Legkisebb nettó fillér, amit a jog a listaárból enged (limited). */
function discountFloorF(listNetF, maxDiscountBp) {
  return Math.ceil(listNetF * (10000 - maxDiscountBp) / 10000);
}

/**
 * Árellenőrzés a tablet árjoga szerint (getRights()). A szerver ugyanezt újra ellenőrzi.
 * Az üzenetek szándékosan nem tartalmazzák a beszerzési árat.
 * @returns {string|null} hibaüzenet vagy null
 */
export function checkPrice(line, rights) {
  if (line.type === 'package') return null;                    // csomag ára fix
  if (line.unitNetF === line.listNetF) return null;            // listaár mindig elfogadott
  if (rights.priceRight === 'none') return 'Az árat nem módosíthatod.';
  if (line.unitNetF < line.purchaseNetF) return 'Ennél alacsonyabb ár nem adható.';
  if (rights.priceRight === 'limited') {
    if (line.unitNetF > line.listNetF) return 'Az ár nem lehet magasabb a listaárnál.';
    if (line.unitNetF < discountFloorF(line.listNetF, rights.maxDiscountBp))
      return `Legfeljebb ${rights.maxDiscountBp / 100}% kedvezmény adható.`;
  }
  if (!line.priceReason || !line.priceReason.trim()) return 'Add meg az árváltoztatás okát.';
  return null;
}

/**
 * A legalacsonyabb bruttó ár, amit a képviselő beírhat (a beviteli mező
 * alsó határához). null, ha nem módosíthat. Nem árulja el, melyik korlát köt.
 */
export function minAllowedGross(line, rights) {
  if (line.type === 'package' || rights.priceRight === 'none') return null;
  let minF = line.purchaseNetF;
  if (rights.priceRight === 'limited')
    minF = Math.max(minF, discountFloorF(line.listNetF, rights.maxDiscountBp));
  let g = Math.max(0, grossPrice(minF, line.vatBp) - 1);
  while (netFromGross(g, line.vatBp) < minF) g++;
  return g;
}

// ---------------------------------------------------------------------
//  Karton (+84)
//  A quantity mindig a cikk egységében áll; a karton csak a rendelés módja
//  és a kijelzés. Egy cikk egy sor. A szerver felé a sor orderUnit és
//  unitsPerCarton mezője a schema.sql order_unit / units_per_carton oszlopa.
// ---------------------------------------------------------------------

/** A cikk kartonmérete (≥ 2), vagy null, ha nincs kartonja. */
export function cartonSize(product) {
  const n = product?.unitsPerCarton;
  return Number.isInteger(n) && n >= 2 ? n : null;
}

/** Kartonos-e a sor. */
export function isCartonLine(line) {
  return line.type === 'product' && line.orderUnit === 'carton';
}

/** Kartonra váltható-e a mennyiség: van karton és egész számú karton. */
export function canBeCartons(quantity, size) {
  return !!size && quantity > 0 && quantity % size === 0;
}

/**
 * Új cikksor a cikktörzsből. how = 'unit' (1 egység) vagy 'carton' (1 karton).
 * @returns {ProductLine}
 */
export function newProductLine(product, no, how = 'unit') {
  if (isDiscountProduct(product)) throw new Error('Engedménycikk csak csomagban rendelhető.');
  const size = cartonSize(product);
  if (how === 'carton' && !size) throw new Error('A cikknek nincs kartonja.');
  const carton = how === 'carton';
  return {
    type: 'product', no, productId: product.id, productName: product.name,
    quantity: carton ? size : 1,
    orderUnit: carton ? 'carton' : 'unit', unitsPerCarton: carton ? size : null,
    listNetF: product.priceNetF, unitNetF: product.priceNetF,
    purchaseNetF: product.purchaseNetF, vatBp: product.vatBp, priceReason: null
  };
}

/**
 * Hozzáadás meglévő sorhoz (a cikklista „+” és „+ karton” gombja; egy cikk egy sor).
 * 'unit': +1 egység (kartonos sornál +1 karton, hogy egész maradjon);
 * 'carton': +1 karton = +kartonméret egység. Az egység nem vált magától.
 */
export function addToLine(line, how, product) {
  const size = isCartonLine(line) ? line.unitsPerCarton : cartonSize(product);
  if (how === 'carton' && !size) throw new Error('A cikknek nincs kartonja.');
  const step = isCartonLine(line) || how === 'carton' ? size : 1;
  return { ...line, quantity: line.quantity + step };
}

/** A sor mennyisége a sor saját egységében (kartonos sornál kartonszám). */
export function lineCount(line) {
  return isCartonLine(line) ? line.quantity / line.unitsPerCarton : line.quantity;
}

/**
 * Léptetés (−/+) a sor egységében: kartonos sornál ± 1 karton. 0 alá nem megy;
 * 0-nál a hívó törli a sort.
 */
export function stepLine(line, delta) {
  const step = isCartonLine(line) ? line.unitsPerCarton : 1;
  return { ...line, quantity: Math.max(0, line.quantity + delta * step) };
}

/** Beírt mennyiség a sor egységében (kartonos sornál kartonszám). */
export function setLineCount(line, count) {
  const n = Math.max(0, Math.floor(count));
  return { ...line, quantity: isCartonLine(line) ? n * line.unitsPerCarton : n };
}

/**
 * Egységváltás a kosársorban (db | karton kapcsoló). Egység → karton csak
 * osztható mennyiségnél; karton → egység mindig (a mennyiség marad).
 * @returns {{line: ProductLine, error: string|null}}
 */
export function setLineUnit(line, unit, product) {
  if (line.type !== 'product') return { line, error: 'Csomag nem rendelhető kartonra.' };
  if (unit === 'unit') return { line: { ...line, orderUnit: 'unit', unitsPerCarton: null }, error: null };
  if (isCartonLine(line)) return { line, error: null };
  const size = cartonSize(product);
  if (!size) return { line, error: 'Ennek a cikknek nincs kartonja.' };
  if (!canBeCartons(line.quantity, size))
    return { line, error: `Kartonra csak ${size} többszöröse rendelhető.` };
  return { line: { ...line, orderUnit: 'carton', unitsPerCarton: size }, error: null };
}

const huInt = n => new Intl.NumberFormat('hu-HU').format(n);

/**
 * Sor mennyisége kijelzésre: „2 # (48 db)” vagy „7 db”.
 * cartonLabel: a karton jele ('#' a listákban; a gombokon a felület írja ki a „karton” szót).
 */
export function formatLineQty(line, unit, cartonLabel = '#') {
  if (isCartonLine(line))
    return `${huInt(line.quantity / line.unitsPerCarton)} ${cartonLabel} (${huInt(line.quantity)} ${unit})`;
  return `${huInt(line.quantity)} ${unit}`;
}

/**
 * Készlet két egységben: „5 # + 10 cs”, „5 #”, „10 cs”. Karton nélkül, illetve
 * 0 vagy negatív készletnél csak a cikk egységében.
 */
export function formatStock(quantity, unit, size, cartonLabel = '#') {
  if (!size || quantity < size) return `${huInt(quantity)} ${unit}`;
  const c = Math.floor(quantity / size), rest = quantity % size;
  return rest ? `${huInt(c)} ${cartonLabel} + ${huInt(rest)} ${unit}` : `${huInt(c)} ${cartonLabel}`;
}

/**
 * Piszkozat kartonos sorainak igazítása a (frissített) cikktörzshöz: ha a
 * mennyiség az új kartonmérettel is egész karton, karton marad (új mérettel),
 * különben egységre vált; a mennyiség nem változik. Lezárt rendelést nem érint.
 * @returns {{order: Order, changedLineNos: number[]}}
 */
export function reconcileCartons(order, productsById) {
  const changedLineNos = [];
  const lines = order.lines.map(l => {
    if (!isCartonLine(l)) return l;
    const size = cartonSize(productsById[l.productId]);
    if (size === l.unitsPerCarton) return l;
    changedLineNos.push(l.no);
    return canBeCartons(l.quantity, size)
      ? { ...l, unitsPerCarton: size }
      : { ...l, orderUnit: 'unit', unitsPerCarton: null };
  });
  return { order: changedLineNos.length ? { ...order, lines } : order, changedLineNos };
}

// ---------------------------------------------------------------------
//  Belépés helyi PIN-nel (+80)
//  A PIN-t (4–6 számjegy) a rendszergazda állítja be a Beállítások
//  képernyőn (rendszergazda-PIN-nel); a tablet csak a lenyomatát tárolja.
//  Időkorlát és próbálkozáskorlát nincs (a feltörés elleni védelem nem cél).
//  Elfelejtett PIN: a rendszergazda újat állít be.
// ---------------------------------------------------------------------

function hex(buf) {
  return [...new Uint8Array(buf)].map(b => b.toString(16).padStart(2, '0')).join('');
}

export async function hashPin(pin, salt) {
  return hex(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(`${salt}:${pin}`)));
}

export function isValidPin(pin) {
  return /^[0-9]{4,6}$/.test(pin);
}

/** PIN beállítása vagy cseréje (csak a Beállításokból, rendszergazda-PIN után). */
export async function setLocalPin(pin, now = new Date()) {
  if (!isValidPin(pin)) throw new Error('A PIN 4–6 számjegy lehet.');
  const salt = hex(crypto.getRandomValues(new Uint8Array(8)));
  await db.meta.put({ key: META.LOCAL_PIN, value: { hash: await hashPin(pin, salt), salt, setAt: now.toISOString() } });
}

export async function hasLocalPin() {
  return !!(await db.meta.get(META.LOCAL_PIN));
}

/** Belépés: a beírt PIN lenyomata egyezik-e. PIN beállítása előtt nem lehet belépni. */
export async function checkLocalPin(pin) {
  const p = (await db.meta.get(META.LOCAL_PIN))?.value;
  if (!p || !isValidPin(pin)) return false;
  return (await hashPin(pin, p.salt)) === p.hash;
}

// ---------------------------------------------------------------------
//  Eszközazonosító, árjog, szerveroldali elutasítás (+80, +81)
// ---------------------------------------------------------------------

/**
 * Az eszköz véletlen azonosítója (12 hexa jegy). Az első híváskor készül, és
 * minden szinkronkérésben a tabletszámmal együtt megy. A szerver a tabletszámot
 * az első eszközhöz köti. Böngészőadat-törlés vagy újratelepítés után új
 * azonosító készül: ilyenkor a rendszergazda a szerver konfigurációs fájljában
 * köti át a számot (a riport mutatja az új azonosítót).
 */
export async function getDeviceId() {
  return db.transaction('rw', db.meta, async () => {
    const cur = (await db.meta.get(META.DEVICE_ID))?.value;
    if (cur) return cur;
    const id = hex(crypto.getRandomValues(new Uint8Array(6)));
    await db.meta.put({ key: META.DEVICE_ID, value: id });
    return id;
  });
}

/** A szinkronkérés azonosító része. */
export async function syncIdentity() {
  const tabletNo = await getTabletNo();
  if (!tabletNo) throw new Error('Nincs beállítva a tabletszám.');
  return { tabletNo, deviceId: await getDeviceId() };
}

/** Árjog az FH-ból (sikeres szinkronkor). checkPrice / minAllowedGross ezt kapja. */
export async function setRights(priceRight, maxDiscountBp) {
  if (!['none', 'limited', 'free'].includes(priceRight)) throw new Error('Ismeretlen árjog.');
  await db.meta.put({ key: META.RIGHTS, value: { priceRight, maxDiscountBp: priceRight === 'limited' ? maxDiscountBp : 0 } });
}

/** Az első sikeres szinkronig: csak listaár. */
export async function getRights() {
  return (await db.meta.get(META.RIGHTS))?.value ?? { priceRight: 'none', maxDiscountBp: 0 };
}

/**
 * A szerver elutasította a szinkronkérést: a tablet zárol (új rendelés nem
 * rögzíthető, a lezárt rendelések megmaradnak). A felület a reason szerint ír:
 *   inactive       – „A tabletet letiltották. Fordulj az irodához.”
 *   other_device   – „Ez a tabletszám másik eszközhöz tartozik. Fordulj a rendszergazdához.”
 *   unknown_tablet – „Ismeretlen tabletszám. Fordulj a rendszergazdához.”
 * A következő sikeres szinkron feloldja.
 */
export async function setSyncRejected(reason, now = new Date()) {
  if (!['inactive', 'other_device', 'unknown_tablet'].includes(reason)) throw new Error('Ismeretlen elutasítási ok.');
  await db.meta.put({ key: META.SYNC_REJECTED, value: { reason, at: now.toISOString() } });
}

export async function clearSyncRejected() {
  await db.meta.delete(META.SYNC_REJECTED);
}

/** @returns {Promise<SyncRejection|null>} */
export async function getSyncRejected() {
  return (await db.meta.get(META.SYNC_REJECTED))?.value ?? null;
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

// A megrendelő szerint távolról (VPN) is szinkronizálnak (2026-12-16), ezért a
// jelzés idő alapú marad.
export function syncLevel(lastSyncOkIso, settings, now = new Date()) {
  if (!lastSyncOkIso) return 'red';
  const min = (now - new Date(lastSyncOkIso)) / 60000;
  if (min < settings.syncGreenMaxMin) return 'green';
  if (min < settings.syncYellowMaxMin) return 'yellow';
  return 'red';
}

export function pendingCount() {
  return db.outbox.count();
}

/**
 * A szinkronkor küldött jelentés (+65, +77): a lezárt, el nem küldött
 * rendelések darabszáma, a legrégebbi lezárás és a rendelésszámok (növekvő
 * sorrendben). Egy tablet = egy képviselő, ezért ez a tablet teljes listája.
 * A szerver a tablet legutóbbi jelentését tekinti érvényesnek: ami
 * kimaradt belőle és nem érkezett be, a riportban „Ismeretlen” lesz.
 */
export async function pendingReport() {
  const rows = await db.outbox.toArray();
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
// 1.5: a cikktörzs cseréje után a piszkozatok kartonos sorai igazodnak
// (reconcileCartons). Visszaadja az érintett sorokat, hogy a felület jelezhesse.
export async function replaceDataset(storeName, rows, newVersion) {
  const cartonChanges = [];
  await db.transaction('rw', db[storeName], db.meta, db.drafts, async () => {
    await db[storeName].clear();
    await db[storeName].bulkAdd(rows);
    const v = (await db.meta.get(META.VERSIONS))?.value ?? {};
    await db.meta.put({ key: META.VERSIONS, value: { ...v, [storeName]: newVersion } });
    if (storeName !== 'products') return;
    const byId = Object.fromEntries(rows.map(r => [r.id, r]));
    for (const d of await db.drafts.toArray()) {
      const { order, changedLineNos } = reconcileCartons(d, byId);
      if (changedLineNos.length) {
        await db.drafts.put(order);
        cartonChanges.push({ orderId: d.id, lineNos: changedLineNos });
      }
    }
  });
  return { cartonChanges };
}

export async function requestPersistence() {
  if (navigator.storage?.persist) {
    try { return await navigator.storage.persist(); } catch { return false; }
  }
  return false;
}
