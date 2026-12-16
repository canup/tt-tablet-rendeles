// Futtatás (a repó gyökeréből): cp tablet/tablet-db.js teszt/tablet-db.mjs; cd teszt; npm i dexie@4 fake-indexeddb; node test_tablet_db.mjs
import 'fake-indexeddb/auto';
import * as T from './tablet-db.mjs';
let bad=0; const ok=(n,c)=>{console.log((c?'OK   ':'HIBA ')+n); if(!c) bad++;};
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
ok('PIN', T.isValidPin('4821')&&T.isValidPin('731905')&&!T.isValidPin('123')&&!T.isValidPin('12a4'));
await T.setTabletNo('01');
const d1=new Date(2026,11,15,10,0);
ok('első szám', await T.nextOrderNo(d1)==='01-20261215-001');
await T.noteServerOrderSeq('20261215',7);
ok('szerver szerint folytat', await T.nextOrderNo(d1)==='01-20261215-008');
await T.noteServerOrderSeq('20261215',3);
ok('kisebb szerverérték nem visz vissza', await T.nextOrderNo(d1)==='01-20261215-009');
ok('új nap 001', await T.nextOrderNo(new Date(2026,11,16,8,0))==='01-20261216-001');
await T.db.drafts.put({id:'u1',userId:1,lines:[],createdAt:'x',updatedAt:'x'});
const c1=await T.closeOrder('u1',new Date(2026,11,16,9,0));
ok('lezárás számot ad', c1.orderNo==='01-20261216-002');
// visszavétel piszkozatba és újrazárás: a szám marad
await T.db.outbox.delete('u1'); await T.db.drafts.put({...c1});
const c2=await T.closeOrder('u1',new Date(2026,11,16,11,0));
ok('újrazárás megtartja a számot és a recordedAt-et', c2.orderNo===c1.orderNo && c2.recordedAt===c1.recordedAt && c2.closedAt!==c1.closedAt);
const r=await T.pendingReport(1); ok('jelentés', r.count===1 && r.oldestClosedAt===c2.closedAt);
ok('jelentés: számok és tabletszám (+77)', r.tabletNo==='01' && JSON.stringify(r.orderNos)===JSON.stringify([c1.orderNo]));
await T.db.drafts.put({id:'u2',userId:1,lines:[],createdAt:'x',updatedAt:'x'});
const c3=await T.closeOrder('u2',new Date(2026,11,16,12,0));
await T.db.outbox.put({...c1,id:'u0',orderNo:'01-20261215-009',closedAt:'2026-12-15T09:00:00.000Z'});
const r2=await T.pendingReport(1);
ok('jelentés: több szám növekvő sorrendben, a legrégebbi lezárás',
   r2.count===3 && JSON.stringify(r2.orderNos)===JSON.stringify(['01-20261215-009',c1.orderNo,c3.orderNo]) && r2.oldestClosedAt==='2026-12-15T09:00:00.000Z');
const r3=await T.pendingReport(2); ok('üres jelentés más felhasználónak', r3.count===0 && r3.orderNos.length===0 && r3.oldestClosedAt===null);
const salt='abc'; await T.db.auth.put({username:'kovacs.peter',pinHash:await T.hashPin('Kovacs.Peter','4821',salt),salt,offlineUntil:'2099-01-01'});
ok('offline belépés', !!(await T.checkOfflineLogin('KOVACS.PETER','4821')) && !(await T.checkOfflineLogin('kovacs.peter','4822')));
console.log(bad?`${bad} hiba`:'mind rendben'); process.exit(bad);
