// Futtatás (a repó gyökeréből): cp tablet/tablet-db.js teszt/tablet-db.mjs; cd teszt; npm i dexie@4 fake-indexeddb; node test_tablet_db.mjs
import 'fake-indexeddb/auto';
import Dexie from 'dexie';
let bad=0; const ok=(n,c)=>{console.log((c?'OK   ':'HIBA ')+n); if(!c) bad++;};

// 1.3-as adatbázis (auth store, userId mezők) – a 4-es verzió átalakítja (1.4)
{
  const old = new Dexie('tt_rendeles');
  old.version(1).stores({products:'id, name',stock:'productId',customers:'id, name',meta:'key',drafts:'id, userId, updatedAt',
                         outbox:'id, userId, closedAt, attempts',myOrders:'id, userId, orderNo, status, receivedAt',auth:'username'});
  old.version(2).stores({packages:'id, name'});
  old.version(3).stores({outbox:'id, userId, closedAt, orderNo',myOrders:'id, userId, orderNo, status, receivedAt'});
  await old.open();
  await old.auth.put({username:'kovacs.peter',pinHash:'x',salt:'y',offlineUntil:'2099-01-01'});
  await old.drafts.put({id:'d-old',userId:1,lines:[],createdAt:'x',updatedAt:'x'});
  await old.outbox.put({id:'o-old',userId:1,orderNo:'01-20261214-004',closedAt:'2026-12-14T09:00:00.000Z',lines:[]});
  old.close();
}
const T = await import('./tablet-db.mjs');
await T.db.open();
ok('1.4 átalakítás: auth store megszűnt', !T.db.tables.some(t => t.name === 'auth'));
const dOld = await T.db.drafts.get('d-old'), oOld = await T.db.outbox.get('o-old');
ok('1.4 átalakítás: piszkozat és lezárt rendelés megmaradt, userId nélkül',
   !!dOld && !!oOld && !('userId' in dOld) && !('userId' in oOld) && oOld.orderNo === '01-20261214-004');
await T.db.outbox.delete('o-old'); await T.db.drafts.delete('d-old');

ok('bruttó 899', T.grossPrice(70787,2700)===899);
ok('672.44 <- 854', T.netFromGross(854,2700)===67244);
let all=true; for (const v of [0,500,1800,2700]) for (let g=0; g<=200000; g++) if (T.grossPrice(T.netFromGross(g,v),v)!==g) {all=false;break;}
ok('oda-vissza', all);
const pkg={items:[{productId:'11002',quantity:2,unitNetF:33207,vatBp:500},{productId:'11010',quantity:1,unitNetF:78769,vatBp:500},{productId:'14001',quantity:1,unitNetF:129669,vatBp:2700}]};
const p=T.packagePrice(pkg,{}); ok('CS-01 274852 / 3172', p.netF===274852 && p.gross===3172);
const line={type:'product',listNetF:70787,unitNetF:70787,purchaseNetF:56630,vatBp:2700,priceReason:null};
const lim={priceRight:'limited',maxDiscountBp:1000}, free={priceRight:'free',maxDiscountBp:0};
ok('10% határ: 637.09 ok, 637.08 nem', T.checkPrice({...line,unitNetF:63709,priceReason:'x'},lim)===null && T.checkPrice({...line,unitNetF:63708,priceReason:'x'},lim)!==null);
const mg=T.minAllowedGross(line,lim); ok('min bruttó limited = '+mg, T.netFromGross(mg,2700)>=63709 && T.netFromGross(mg-1,2700)<63709);
const mf=T.minAllowedGross(line,free); ok('min bruttó free = '+mf, T.netFromGross(mf,2700)>=56630 && T.netFromGross(mf-1,2700)<56630);

// árjog (+81)
const r0=await T.getRights(); ok('árjog az első szinkronig: csak listaár', r0.priceRight==='none' && T.checkPrice({...line,unitNetF:63709,priceReason:'x'},r0)!==null);
await T.setRights('limited',1000); ok('árjog az FH-ból', JSON.stringify(await T.getRights())===JSON.stringify(lim));
await T.setRights('free',500); ok('kedvezmény csak limited jognál', (await T.getRights()).maxDiscountBp===0);
let thrown=false; try { await T.setRights('admin',0); } catch { thrown=true; } ok('ismeretlen árjog hiba', thrown);

// helyi PIN (+80)
ok('PIN formátum', T.isValidPin('4821')&&T.isValidPin('731905')&&!T.isValidPin('123')&&!T.isValidPin('12a4')&&!T.isValidPin('1234567'));
ok('PIN beállítása előtt nincs belépés', !(await T.hasLocalPin()) && !(await T.checkLocalPin('4821')));
await T.setLocalPin('4821');
ok('PIN beállítva, csak a lenyomat tárolódik', await T.hasLocalPin() && !JSON.stringify((await T.db.meta.get('localPin')).value).includes('4821'));
ok('belépés jó PIN-nel, rosszal nem', await T.checkLocalPin('4821') && !(await T.checkLocalPin('4822')) && !(await T.checkLocalPin('482')));
thrown=false; try { await T.setLocalPin('12a4'); } catch { thrown=true; } ok('hibás PIN nem állítható be', thrown && await T.checkLocalPin('4821'));
await T.setLocalPin('731905');
ok('új PIN: a régi már nem enged be', await T.checkLocalPin('731905') && !(await T.checkLocalPin('4821')));

// tabletszám, eszközazonosító (+80)
thrown=false; try { await T.syncIdentity(); } catch { thrown=true; } ok('tabletszám nélkül nincs szinkron', thrown);
thrown=false; try { await T.setTabletNo('00'); } catch { thrown=true; } ok('00 tabletszám tiltva', thrown);
await T.setTabletNo('01');
const id1=await T.getDeviceId();
ok('eszközazonosító 12 hexa jegy, nem változik', /^[0-9a-f]{12}$/.test(id1) && await T.getDeviceId()===id1);
ok('szinkronkérés azonosítója', JSON.stringify(await T.syncIdentity())===JSON.stringify({tabletNo:'01',deviceId:id1}));
ok('nincs elutasítás', await T.getSyncRejected()===null);
await T.setSyncRejected('other_device', new Date('2026-12-16T09:00:00Z'));
ok('elutasítás megjegyezve', JSON.stringify(await T.getSyncRejected())===JSON.stringify({reason:'other_device',at:'2026-12-16T09:00:00.000Z'}));
thrown=false; try { await T.setSyncRejected('x'); } catch { thrown=true; } ok('ismeretlen elutasítási ok hiba', thrown);
await T.clearSyncRejected(); ok('sikeres szinkron feloldja', await T.getSyncRejected()===null);

// rendelésszám
const d1=new Date(2026,11,15,10,0);
ok('első szám', await T.nextOrderNo(d1)==='01-20261215-001');
await T.noteServerOrderSeq('20261215',7);
ok('szerver szerint folytat', await T.nextOrderNo(d1)==='01-20261215-008');
await T.noteServerOrderSeq('20261215',3);
ok('kisebb szerverérték nem visz vissza', await T.nextOrderNo(d1)==='01-20261215-009');
ok('új nap 001', await T.nextOrderNo(new Date(2026,11,16,8,0))==='01-20261216-001');
await T.db.drafts.put({id:'u1',lines:[],createdAt:'x',updatedAt:'x'});
const c1=await T.closeOrder('u1',new Date(2026,11,16,9,0));
ok('lezárás számot ad', c1.orderNo==='01-20261216-002');
// visszavétel piszkozatba és újrazárás: a szám marad
await T.db.outbox.delete('u1'); await T.db.drafts.put({...c1});
const c2=await T.closeOrder('u1',new Date(2026,11,16,11,0));
ok('újrazárás megtartja a számot és a recordedAt-et', c2.orderNo===c1.orderNo && c2.recordedAt===c1.recordedAt && c2.closedAt!==c1.closedAt);
const r=await T.pendingReport(); ok('jelentés', r.count===1 && r.oldestClosedAt===c2.closedAt && await T.pendingCount()===1);
ok('jelentés: számok és tabletszám (+77)', r.tabletNo==='01' && JSON.stringify(r.orderNos)===JSON.stringify([c1.orderNo]));
await T.db.drafts.put({id:'u2',lines:[],createdAt:'x',updatedAt:'x'});
const c3=await T.closeOrder('u2',new Date(2026,11,16,12,0));
await T.db.outbox.put({...c1,id:'u0',orderNo:'01-20261215-009',closedAt:'2026-12-15T09:00:00.000Z'});
const r2=await T.pendingReport();
ok('jelentés: több szám növekvő sorrendben, a legrégebbi lezárás',
   r2.count===3 && JSON.stringify(r2.orderNos)===JSON.stringify(['01-20261215-009',c1.orderNo,c3.orderNo]) && r2.oldestClosedAt==='2026-12-15T09:00:00.000Z');
// tabletszám-csere (+75): a lezárt rendelések száma marad, az új szám a következőtől
await T.setTabletNo('05');
ok('tabletszám-csere: a lezárt számok maradnak, az eszközazonosító is',
   JSON.stringify((await T.pendingReport()).orderNos)===JSON.stringify(r2.orderNos) && await T.getDeviceId()===id1 && await T.checkLocalPin('731905'));

// karton (+84)
{
  const tej={id:'11002',name:'Tartós tej 2,8% 1 l',unit:'db',priceNetF:36095,purchaseNetF:28876,vatBp:500,unitsPerCarton:12};
  const tea={id:'14007',name:'Fekete tea',unit:'db',priceNetF:43228,purchaseNetF:34582,vatBp:2700};
  ok('kartonméret: 12, nincs: null, 1 érvénytelen', T.cartonSize(tej)===12 && T.cartonSize(tea)===null && T.cartonSize({unitsPerCarton:1})===null);
  let l=T.newProductLine(tej,1,'carton');
  ok('új kartonos sor: 1 karton = 12 db', l.quantity===12 && l.orderUnit==='carton' && l.unitsPerCarton===12 && T.lineCount(l)===1);
  let threw=false; try{T.newProductLine(tea,2,'carton')}catch{threw=true}
  ok('karton nélküli cikk kartonra: hiba', threw);
  l=T.addToLine(l,'carton',tej); ok('+ karton: 2 karton (24 db)', l.quantity===24 && T.lineCount(l)===2);
  l=T.addToLine(l,'unit',tej); ok('kartonos sorra „+”: +1 karton, egész marad', l.quantity===36);
  ok('sorösszeg egységárból: 36 × 379', T.lineTotals(l).gross===36*379 && T.lineTotals(l).netF===36*36095);
  l=T.stepLine(l,-1); ok('léptetés −1 karton', l.quantity===24);
  l=T.setLineCount(l,5); ok('beírt 5 karton = 60 db', l.quantity===60);
  ok('kijelzés „5 # (60 db)”', T.formatLineQty(l,'db')==='5 # (60 db)');
  let u2=T.setLineUnit(l,'unit',tej).line; ok('karton → db: mennyiség marad', u2.quantity===60 && u2.orderUnit==='unit' && u2.unitsPerCarton===null);
  u2=T.stepLine(u2,1); const r1=T.setLineUnit(u2,'carton',tej);
  ok('61 db → karton: elutasítva, a sor nem változik', r1.error && r1.line.orderUnit==='unit' && r1.line.quantity===61);
  u2=T.stepLine(u2,-1); ok('60 db → karton: 5 karton', T.setLineUnit(u2,'carton',tej).line.orderUnit==='carton' && T.lineCount(T.setLineUnit(u2,'carton',tej).line)===5);
  ok('karton nélküli cikk: kapcsoló hibát ad', !!T.setLineUnit(T.newProductLine(tea,2),'carton',tea).error);
  let d=T.newProductLine(tea,2); d=T.addToLine(d,'unit',tea); ok('egységsor „+”: +1', d.quantity===2 && T.formatLineQty(d,'db')==='2 db');
  d=T.newProductLine(tej,3); d=T.addToLine(d,'carton',tej); ok('egységsorra „+ karton”: +12, egység marad', d.quantity===13 && d.orderUnit==='unit');
  ok('léptetés 0 alá nem megy', T.stepLine(T.newProductLine(tej,1,'carton'),-3).quantity===0);
  ok('készlet „5 # + 10 cs”', T.formatStock(70,'cs',12)==='5 # + 10 cs');
  ok('készlet „5 #” / „10 cs” / karton nélkül (a hu-HU 4 jegyűt nem tagol) / negatív', T.formatStock(60,'cs',12)==='5 #' && T.formatStock(10,'cs',12)==='10 cs'
     && T.formatStock(1300,'üv',null)==='1300 üv' && T.formatStock(13000,'üv',null)==='13\u00a0000 üv' && T.formatStock(-4,'db',12)==='-4 db');
  ok('kijelzés ezres tagolással', T.formatLineQty({type:'product',orderUnit:'carton',unitsPerCarton:12,quantity:12000},'db')==='1000 # (12 000 db)');
  // CK-import után a piszkozat igazodik
  const draft={id:'k1',lines:[{...T.newProductLine(tej,1,'carton'),quantity:24},{...T.newProductLine(tej,2,'carton'),productId:'10001',quantity:36,unitsPerCarton:12},
               {...T.newProductLine(tej,3,'carton'),productId:'14001',quantity:12}, T.newProductLine(tea,4)],createdAt:'x',updatedAt:'x'};
  const rc=T.reconcileCartons(draft,{'11002':tej,'10001':{...tej,id:'10001',unitsPerCarton:18},'14001':{...tej,id:'14001',unitsPerCarton:6},'14007':tea});
  ok('igazítás: változatlan méret marad, 36 a 18-ashoz karton marad, 12 a 6-oshoz is (új méret)',
     JSON.stringify(rc.changedLineNos)===JSON.stringify([2,3]) && rc.order.lines[1].unitsPerCarton===18 && rc.order.lines[2].unitsPerCarton===6 && rc.order.lines[0]===draft.lines[0]);
  const rc2=T.reconcileCartons(draft,{'11002':{...tej,unitsPerCarton:10},'14007':tea});
  ok('igazítás: nem osztható vagy eltűnt méret → db, mennyiség marad',
     rc2.order.lines[0].orderUnit==='unit' && rc2.order.lines[0].quantity===24 && rc2.order.lines[1].orderUnit==='unit' && rc2.order.lines[1].quantity===36);
  await T.db.drafts.put(draft);
  const res=await T.replaceDataset('products',[{...tej,unitsPerCarton:10},tea],7);
  const dd=await T.db.drafts.get('k1');
  ok('replaceDataset (cikk): piszkozat igazítva, változások visszaadva',
     dd.lines[0].orderUnit==='unit' && dd.lines[0].quantity===24 && res.cartonChanges.length===1 && res.cartonChanges[0].orderId==='k1');
  const res2=await T.replaceDataset('stock',[{productId:'11002',quantity:5}],8);
  ok('replaceDataset (készlet): nincs igazítás', res2.cartonChanges.length===0);
  await T.db.drafts.delete('k1');
}
// engedménycikk (+91, 1.6)
{
  const olaj={id:'10001',name:'Napraforgó-étolaj 1 l',unit:'db',priceNetF:70787,purchaseNetF:56630,vatBp:2700,unitsPerCarton:15};
  const eng={id:'19001',name:'Engedmény olaj kartonhoz',unit:'db',priceNetF:-5000,purchaseNetF:0,vatBp:2700};
  ok('bruttó -50.00 × 1,27 = -63,5 -> -64 (szimmetrikus)', T.grossPrice(-5000,2700)===-64 && T.grossPrice(5000,2700)===64);
  let sym=true; for (const v of [0,500,2700]) for (let n=0; n<=20000; n++) if (T.grossPrice(-n,v)!==-T.grossPrice(n,v)) {sym=false;break;}
  ok('grossPrice(-x) = -grossPrice(x)', sym);
  ok('nem negatív árnál a képlet változatlan', T.grossPrice(70787,2700)===899 && T.grossPrice(10000,50)===101);
  ok('filler negatív árral', T.filler(-5050)==='-50.50' && T.filler(-79)==='-0.79' && T.filler(70787)==='707.87');
  ok('engedménycikk felismerése', T.isDiscountProduct(eng) && !T.isDiscountProduct(olaj) && !T.isDiscountProduct({priceNetF:0}));
  ok('cikklista az engedménycikk nélkül', JSON.stringify(T.listableProducts([olaj,eng]).map(p=>p.id))==='["10001"]');
  let threw=false; try{T.newProductLine(eng,1)}catch{threw=true}
  ok('engedménycikk önállóan nem rendelhető', threw);
  const cs2={items:[{productId:'10001',quantity:15,unitNetF:70787},{productId:'19001',quantity:15,unitNetF:-5000}]};
  const pp=T.packagePrice(cs2,{'10001':olaj,'19001':eng});
  ok('CS-02 ára: nettó 986805, bruttó 12525 (a szerverrel egyezik)', pp.netF===986805 && pp.gross===12525);
  ok('csomag készletből: az engedménytétel nem számít (0 készlet mellett is 2 rendelhető)',
     T.packageAvailable(cs2,{'10001':{quantity:30},'19001':{quantity:0}},{'10001':olaj,'19001':eng})===2
     && T.packageAvailable(cs2,{'10001':{quantity:30}})===2);
  ok('csomag készletből: rendes tétel 0 készlettel továbbra is 0', T.packageAvailable(cs2,{'10001':{quantity:14},'19001':{quantity:99}})===0);
}
console.log(bad?`${bad} hiba`:'mind rendben'); process.exit(bad);
