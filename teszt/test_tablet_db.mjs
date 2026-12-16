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
console.log(bad?`${bad} hiba`:'mind rendben'); process.exit(bad);
