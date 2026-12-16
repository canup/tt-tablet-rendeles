# schema.sql 2.4 próba valódi SQLite-on: betöltés, mintaadatok (xml-mintak.md), kerekítés,
# korlátok (CHECK), riportnézetek. Futtatás: python3 test_schema.py schema.sql
import sqlite3, sys

def f(s):            # '707.87' -> 70787 fillér (az XML-olvasó is így vált); 2.4: '-50.00' -> -5000
    neg = s.startswith('-'); a, _, b = s.lstrip('-').partition('.')
    v = int(a) * 100 + int((b + '00')[:2]); return -v if neg else v

def gross(net_f, vat_bp):
    return (net_f * (10000 + vat_bp) + 500000) // 1000000

def net_from_gross(g, vat_bp):
    d = 10000 + vat_bp; return (g * 2000000 + d) // (2 * d)

db = sqlite3.connect(':memory:')
db.execute('PRAGMA foreign_keys = ON')
db.executescript(open(sys.argv[1], encoding='utf-8').read())
ok = 0; fail = 0
def check(name, cond):
    global ok, fail
    print(('OK   ' if cond else 'HIBA ') + name); ok += cond; fail += (not cond)
def rejected(name, sql, args=()):
    try: db.execute(sql, args); check(name + ' (elutasítva)', False)
    except sqlite3.IntegrityError: check(name + ' (elutasítva)', True)

# --- törzsadatok a mintákból ---------------------------------------------------
P = [('10001','Napraforgó-étolaj 1 l','db','Alapélelmiszer','707.87','566.30',2700),
     ('11002','Tartós tej 2,8% 1 l','db','Tejtermék, tojás','360.95','288.76',500),
     ('14007','Fekete tea, 20 filter','db','Kávé, tea','432.28','345.82',2700),
     ('11010','Vaj 250 g','db','Tejtermék, tojás','820.00','650.00',500),       # a CS-01 tételei
     ('14001','Őrölt kávé 250 g','db','Kávé, tea','1350.00','1100.00',2700)]
for p in P:
    db.execute('INSERT INTO products (id,name,unit,category,price_net_f,purchase_net_f,vat_bp) VALUES (?,?,?,?,?,?,?)',
               (*p[:4], f(p[4]), f(p[5]), p[6]))
db.executemany('INSERT INTO stock (product_id, quantity) VALUES (?,?)', [('10001',124),('11002',520),('14007',0)])
db.executemany('INSERT INTO customers (id,name,address) VALUES (?,?,?)',
    [('V-20001','Minta Kereskedelmi Kft.','4025 Debrecen, Piac utca 10.'),
     ('V-20002','Példa & Társa Élelmiszer Bt.','4026 Debrecen, Bem tér 3.')])
db.execute("INSERT INTO packages (id,name) VALUES ('CS-01','Reggeliző csomag')")
db.executemany('INSERT INTO package_items VALUES (?,?,?,?,?)',
    [('CS-01',1,'11002',2,f('332.07')),('CS-01',2,'11010',1,f('787.69')),('CS-01',3,'14001',1,f('1296.69'))])
db.executemany('INSERT INTO tablets (tablet_no,price_right,max_discount_bp,active) VALUES (?,?,?,?)',   # FH000001
    [('01','limited',1000,1), ('02','free',0,1), ('03','none',0,1), ('04','none',0,0)])

# --- kerekítés --------------------------------------------------------------------
check('10001 bruttó 899', db.execute("SELECT price_gross FROM products WHERE id='10001'").fetchone()[0] == 899)
check('11002 bruttó 379', db.execute("SELECT price_gross FROM products WHERE id='11002'").fetchone()[0] == 379)
check('14007 bruttó 549', db.execute("SELECT price_gross FROM products WHERE id='14007'").fetchone()[0] == 549)
pp = db.execute("SELECT price_net_f, price_gross, all_products_active FROM package_prices WHERE package_id='CS-01'").fetchone()
check('CS-01 nettó 2748.52, bruttó 3172', pp == (274852, 3172, 1))
check('bruttó 854 -> nettó 672.44 (27%)', net_from_gross(854, 2700) == 67244)
# a nettóból visszaszámolt bruttó minden egész bruttóra és kulcsra visszaadja a beírtat
check('bruttó→nettó→bruttó oda-vissza (0–200000 Ft, 0/5/18/27 %)',
      all(gross(net_from_gross(g, v), v) == g for v in (0, 500, 1800, 2700) for g in range(0, 200001)))
check('pontos 0,5 felfelé kerekít (nettó 100.00, áfa 0.5% -> 100.5 -> 101)', gross(10000, 50) == 101)
check('SQL és Python képlet egyezik', db.execute('SELECT (? * (10000 + ?) + 500000) / 1000000', (98765, 2700)).fetchone()[0] == gross(98765, 2700))

# --- tabletek (+80, +81) --------------------------------------------------------------
rejected('tabletszám 00', "INSERT INTO tablets (tablet_no) VALUES ('00')")
rejected('tabletszám egy jegy', "INSERT INTO tablets (tablet_no) VALUES ('5')")
rejected('tabletszám három jegy', "INSERT INTO tablets (tablet_no) VALUES ('105')")
rejected('tabletszám betűvel', "INSERT INTO tablets (tablet_no) VALUES ('1a')")
rejected('tabletszám ismétlődik', "INSERT INTO tablets (tablet_no) VALUES ('01')")
rejected('kedvezmény nem limited jognál', "INSERT INTO tablets (tablet_no,price_right,max_discount_bp) VALUES ('90','free',500)")
rejected('eszközazonosító nagybetűvel', "INSERT INTO tablets (tablet_no,device_id,device_bound_at) VALUES ('91','A1B2C3D4E5F6','x')")
rejected('eszközazonosító 11 jegy', "INSERT INTO tablets (tablet_no,device_id,device_bound_at) VALUES ('92','a1b2c3d4e5f','x')")
rejected('eszközazonosító kötési idő nélkül', "INSERT INTO tablets (tablet_no,device_id) VALUES ('93','a1b2c3d4e5f6')")
rejected('felülírás ideje eszköz nélkül', "INSERT INTO tablets (tablet_no,device_rebound_at) VALUES ('94','x')")

# --- rendelések (RN000001 minta) ------------------------------------------------
def order(oid, no, tablet, cust, lines, flags='', note=None, wnote=None, deliv='2026-12-09'):
    tn = sum(l[6] * l[5] for l in lines); tg = sum(l[7] * l[5] for l in lines)
    db.execute('''INSERT INTO orders (id,order_no,submitted_by,customer_id,requested_delivery,note,writer_note,flags,
                  total_net_f,total_gross,recorded_at,received_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)''',
               (oid, no, tablet, cust, deliv, note, wnote, flags, tn, tg, '2026-12-15T09:42:00Z', '2026-12-15T13:05:00Z'))
    for l in lines:
        db.execute('''INSERT INTO order_lines (order_id,no,kind,product_id,package_id,name,quantity,net_unit_f,gross_unit,
                      list_net_unit_f,purchase_net_f,vat_bp,price_reason) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)''', (oid, *l))
    return tn, tg

PL = lambda no, pid, name, q, net, lst, pur, vat, why=None: (no,'product',pid,None,name,q,net,gross(net,vat),lst,pur,vat,why)
tn, tg = order('3f6c2a1e-8b4d-4c9a-9e21-5d7b0c4f1a22', '01-20261215-001', '01', 'V-20001', [
    PL(1,'10001','Napraforgó-étolaj 1 l',2,f('672.44'),f('707.87'),f('566.30'),2700,'Törzsvásárlói kedvezmény'),
    (2,'package',None,'CS-01','Reggeliző csomag',1,274852,3172,None,None,None,None),
    PL(3,'14007','Fekete tea, 20 filter',6,f('432.28'),f('432.28'),f('345.82'),2700)],
    flags='price_override over_stock', note='Hátsó bejárathoz szállítani.',
    wnote='A raklapos árut külön kocsival kérik.\nSzállítás előtt hívja a boltvezetőt.')
db.executemany('INSERT INTO order_package_items (order_id,line_no,item_no,product_id,name,quantity,unit_net_f,vat_bp) VALUES (?,?,?,?,?,?,?,?)',
    [('3f6c2a1e-8b4d-4c9a-9e21-5d7b0c4f1a22',2,1,'11002','Tartós tej',2,f('332.07'),500),
     ('3f6c2a1e-8b4d-4c9a-9e21-5d7b0c4f1a22',2,2,'11010','Vaj',1,f('787.69'),500),
     ('3f6c2a1e-8b4d-4c9a-9e21-5d7b0c4f1a22',2,3,'14001','Kávé',1,f('1296.69'),2700)])
check('minta 1: nettó 6687.08, bruttó 8174', (tn, tg) == (668708, 8174))
check('minta 1: order_totals egyezik', db.execute("SELECT total_net_f,total_gross FROM order_totals WHERE order_id LIKE '3f6c%'").fetchone() == (668708, 8174))
check('csomagpillanatkép bruttó = csomagsor bruttó',
      db.execute("SELECT sum(gross_unit*quantity) FROM order_package_items WHERE order_id LIKE '3f6c%'").fetchone()[0] == 3172)
tn, tg = order('9a1d7e52-4c3b-4f0e-8d16-2b7c5e9f0a31', '02-20261215-001', '02', 'V-20002', [
    PL(1,'11002','Tartós tej 2,8% 1 l',24,f('360.95'),f('360.95'),f('288.76'),500)], deliv='2026-12-08')
check('minta 2: nettó 8662.80, bruttó 9096', (tn, tg) == (866280, 9096))
check('generált oszlopok: tablet_no, order_day, order_seq',
      db.execute("SELECT tablet_no, order_day, order_seq FROM orders WHERE order_no='01-20261215-001'").fetchone() == ('01','20261215',1))
check('price_overridden', db.execute("SELECT group_concat(price_overridden) FROM order_lines WHERE order_id LIKE '3f6c%' ORDER BY no").fetchone()[0] == '1,0,0')

# --- korlátok a tételsorokon -----------------------------------------------------
oid = '3f6c2a1e-8b4d-4c9a-9e21-5d7b0c4f1a22'
ins = '''INSERT INTO order_lines (order_id,no,kind,product_id,package_id,name,quantity,net_unit_f,gross_unit,
         list_net_unit_f,purchase_net_f,vat_bp,price_reason) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)'''
rejected('felülírt ár indoklás nélkül', ins, (oid,9,'product','10001',None,'x',1,60000,gross(60000,2700),70787,56630,2700,None))
rejected('felülírt ár csak szóköz indoklással', ins, (oid,9,'product','10001',None,'x',1,60000,gross(60000,2700),70787,56630,2700,'  '))
rejected('beszerzési ár alatt', ins, (oid,9,'product','10001',None,'x',1,50000,gross(50000,2700),70787,56630,2700,'ok'))
rejected('hibás bruttó a cikksoron', ins, (oid,9,'product','10001',None,'x',1,70787,900,70787,56630,2700,None))
rejected('csomagsor listaárral', ins, (oid,9,'package',None,'CS-01','x',1,274852,3172,274852,None,None,None))
rejected('csomagsor indoklással', ins, (oid,9,'package',None,'CS-01','x',1,274852,3172,None,None,None,'ok'))
rejected('0 mennyiség', ins, (oid,9,'product','14007',None,'x',0,43228,549,43228,34582,2700,None))
rejected('nem létező cikk (FK)', ins, (oid,9,'product','99999',None,'x',1,43228,549,43228,34582,2700,None))

# --- karton (+84) -------------------------------------------------------------------
db.execute("UPDATE products SET units_per_carton = 12 WHERE id = '11002'")      # CK000001 1.5
db.execute("UPDATE products SET units_per_carton = 15 WHERE id = '10001'")
check('kartonméret a cikktörzsben', db.execute("SELECT units_per_carton FROM products WHERE id='11002'").fetchone() == (12,))
check('kartonméret nélküli cikk: NULL', db.execute("SELECT units_per_carton FROM products WHERE id='14007'").fetchone() == (None,))
rejected('kartonméret 1', "UPDATE products SET units_per_carton = 1 WHERE id = '14007'")
rejected('kartonméret 0', "UPDATE products SET units_per_carton = 0 WHERE id = '14007'")
check('régi sor alapértelmezése: egységre, kartonméret nélkül',
      db.execute("SELECT order_unit, units_per_carton, cartons FROM order_lines WHERE order_id LIKE '9a1d%'").fetchone() == ('unit', None, None))
insc = '''INSERT INTO order_lines (order_id,no,kind,product_id,package_id,name,quantity,net_unit_f,gross_unit,
          list_net_unit_f,purchase_net_f,vat_bp,price_reason,order_unit,units_per_carton) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)'''
db.execute(insc, ('9a1d7e52-4c3b-4f0e-8d16-2b7c5e9f0a31',2,'product','11002',None,'Tartós tej 2,8% 1 l',24,f('360.95'),379,f('360.95'),f('288.76'),500,None,'carton',12))
check('kartonos sor: 2 karton (24 db), sorösszeg az egységárból',
      db.execute("SELECT cartons, quantity, line_gross, line_net_f FROM order_lines WHERE order_id LIKE '9a1d%' AND no=2").fetchone() == (2, 24, 24*379, 24*f('360.95')))
check('order_totals a kartonos sorral is a cikk egységében számol',
      db.execute("SELECT total_gross FROM order_totals WHERE order_id LIKE '9a1d%'").fetchone() == (2*9096,))
db.execute("DELETE FROM order_lines WHERE order_id LIKE '9a1d%' AND no=2")
cl = lambda q, upc, unit='carton', kind='product': (oid,9,kind,'11002' if kind=='product' else None,None if kind=='product' else 'CS-01','x',q,
        f('360.95') if kind=='product' else 274852, 379 if kind=='product' else 3172,
        f('360.95') if kind=='product' else None, f('288.76') if kind=='product' else None, 500 if kind=='product' else None, None, unit, upc)
rejected('kartonos sor nem egész kartonnal (25 db, 12-es karton)', insc, cl(25, 12))
rejected('kartonos sor kartonméret nélkül', insc, cl(24, None))
rejected('kartonos sor 1-es kartonmérettel', insc, cl(24, 1))
rejected('egységre rendelt sor kartonmérettel', insc, cl(24, 12, 'unit'))
rejected('kartonos csomagsor', insc, cl(24, 12, 'carton', 'package'))
rejected('ismeretlen egység', insc, cl(24, None, 'pack'))

# --- rendelésszám ------------------------------------------------------------------
base = ('V-20001','2026-12-20',0,0,'2026-12-15T10:00:00Z')
oins = 'INSERT INTO orders (id,order_no,submitted_by,customer_id,requested_delivery,total_net_f,total_gross,recorded_at) VALUES (?,?,?,?,?,?,?,?)'
rejected('rossz formátum (perjel)', oins, ('u1','01/20261215.002','01',*base))
rejected('000 sorszám', oins, ('u2','01-20261215-000','01',*base))
rejected('ugyanaz a szám más UUID-val', oins, ('u3','01-20261215-001','01',*base))
rejected('00 tabletszám a rendelésszámban', oins, ('u4','00-20261215-002','01',*base))
rejected('ismeretlen beküldő tablet (FK)', oins, ('u5','01-20261215-007','99',*base))
rejected('ugyanaz a UUID újra', oins, ('3f6c2a1e-8b4d-4c9a-9e21-5d7b0c4f1a22','01-20261215-009','01',*base))
rejected('ismeretlen állapot', "UPDATE orders SET status='review' WHERE order_no='02-20261215-001'")
rejected('exported RN fájl nélkül', "UPDATE orders SET status='exported', exported_at='2026-12-15T13:06:00Z' WHERE order_no='02-20261215-001'")
rejected('error hibaszöveg nélkül', "UPDATE orders SET status='error' WHERE order_no='02-20261215-001'")
rejected('kiírónak szóló megjegyzés > 1000', "UPDATE orders SET writer_note=? WHERE order_no='02-20261215-001'", ('x'*1001,))
for no in ('01-20261215-004', '01-20261215-005', '01-20261214-003'):
    db.execute(oins, ('u-' + no, no, '01', *base))
gaps = [r[0] for r in db.execute('SELECT missing_order_no FROM report_order_no_gaps')]
check('hiányzó sorszámok: 01-…15-002, -003; 01-…14-001, -002',
      gaps == ['01-20261215-002','01-20261215-003','01-20261214-001','01-20261214-002'])

# --- export, újraküldés -------------------------------------------------------------
n = db.execute("UPDATE counters SET value = value + 1 WHERE name='RN' RETURNING value").fetchone()[0]
check('RN sorszám 1', n == 1)
db.execute("INSERT INTO export_log (file_name,file_seq,status,order_count) VALUES ('RN000001.XML',1,'ok',2)")
db.execute("UPDATE orders SET status='exported', exported_at='2026-12-15T13:06:00Z', rn_file='RN000001.XML' WHERE status='received'")
db.execute("UPDATE orders SET status='error', export_attempts=1, last_export_error='Nincs írási jog: \\\\TTXML\\\\TTPEG' WHERE order_no='01-20261215-004'")
db.execute("UPDATE orders SET status='received', resend_count=resend_count+1, last_resend_at='2026-12-15T15:00:00Z' WHERE order_no='02-20261215-001'")
check('újraküldött rendelés újra exportra vár', db.execute("SELECT status, resend_count, rn_file FROM orders WHERE order_no='02-20261215-001'").fetchone() == ('received',1,'RN000001.XML'))

# --- import napló és riport -----------------------------------------------------------
db.executemany('''INSERT INTO import_log (file_name,file_type,file_seq,site,record_count,started_at,status,rows_skipped,skipped_detail,error,moved_to)
                  VALUES (?,?,?,?,?,?,?,?,?,?,?)''',
    [('KS000001.XML','KS',1,'DEB',3,'2026-12-15T12:30:00Z','ok',0,None,None,'ARCHIV'),
     ('KS000002.XML','KS',2,'DEB',4,'2026-12-15T13:00:00Z','ok',1,'99999',None,'ARCHIV'),
     ('CK000001.XML','CK',1,'MSZ',3,'2026-12-15T05:00:00Z','error',None,None,'Idegen telephely: MSZ','HIBA'),
     ('FH000001.XML','FH',1,'DEB',4,'2026-12-15T05:00:00Z','ok',0,None,None,'ARCHIV')])
rejected('ismeretlen fájltípus', "INSERT INTO import_log (file_name,file_type,file_seq,status) VALUES ('RN000001.XML','RN',1,'ok')")
li = db.execute('SELECT file_type, file_name FROM report_last_import ORDER BY file_type').fetchall()
check('utolsó fájl típusonként', li == [('CK','CK000001.XML'),('FH','FH000001.XML'),('KS','KS000002.XML')])
check('importproblémák: hibás CK + kihagyott sor', len(db.execute('SELECT * FROM report_import_problems').fetchall()) == 2)
check('utolsó RN', db.execute('SELECT file_name FROM report_last_export').fetchone()[0] == 'RN000001.XML')
check('exporthibák', db.execute('SELECT order_no FROM report_export_errors').fetchall() == [('01-20261215-004',)])

# --- eszközkötés (+80, +81) -----------------------------------------------------------
# Pontosan a schema.sql megjegyzésében leírt lépésekkel; rebind = a konfigurációs fájl értéke.
def sync_auth(tablet, dev, at, rebind=None):
    with db:
        row = db.execute('SELECT active, device_id FROM tablets WHERE tablet_no=?', (tablet,)).fetchone()
        reason = None
        if row is None: reason = 'unknown_tablet'
        elif row[0] == 0: reason = 'inactive'
        elif row[1] is None: db.execute('UPDATE tablets SET device_id=?, device_bound_at=? WHERE tablet_no=?', (dev, at, tablet))
        elif row[1] == dev: pass
        elif rebind == dev: db.execute('UPDATE tablets SET device_id=?, device_rebound_at=? WHERE tablet_no=?', (dev, at, tablet))
        else: reason = 'other_device'
        if reason:
            db.execute('''INSERT INTO device_rejects (tablet_no, device_id, reason, first_at, last_at) VALUES (?,?,?,?,?)
                          ON CONFLICT (tablet_no, device_id) DO UPDATE SET reason = excluded.reason,
                              last_at = excluded.last_at, attempts = attempts + 1''', (tablet, dev, reason, at, at))
            return reason
        db.execute('DELETE FROM device_rejects WHERE tablet_no=? AND device_id=?', (tablet, dev))
        db.execute('UPDATE tablets SET last_sync_at=? WHERE tablet_no=?', (at, tablet))
        return 'ok'
A, B, C, E = 'a1b2c3d4e5f6', '0f0e0d0c0b0a', 'c0ffee000001', '123456abcdef'
check('első eszköz megköti a számot', sync_auth('01', A, '2026-12-16T08:00:00Z') == 'ok')
check('ugyanaz az eszköz újra rendben', sync_auth('01', A, '2026-12-16T08:30:00Z') == 'ok')
check('másik eszköz ugyanazzal a számmal: elutasítva', sync_auth('01', B, '2026-12-16T09:00:00Z') == 'other_device')
sync_auth('01', B, '2026-12-16T09:10:00Z')
check('elutasítás a riportban: kötött eszköz, próbálkozások',
      db.execute("SELECT tablet_no, device_id, reason_text, bound_device_id, first_at, last_at, attempts FROM report_device_rejects").fetchall()
      == [('01', B, 'Másik eszközhöz kötött szám', A, '2026-12-16T09:00:00Z', '2026-12-16T09:10:00Z', 2)])
check('más rebind érték nem köt át', sync_auth('01', B, '2026-12-16T09:20:00Z', rebind=C) == 'other_device')
check('felülírás a konfigurációs fájlból: átköt', sync_auth('01', B, '2026-12-16T10:00:00Z', rebind=B) == 'ok')
check('átkötés után: új eszköz, első kötés ideje marad, felülírás ideje, elutasítás törölve',
      db.execute("SELECT device_id, device_bound_at, device_rebound_at FROM tablets WHERE tablet_no='01'").fetchone()
      == (B, '2026-12-16T08:00:00Z', '2026-12-16T10:00:00Z')
      and db.execute("SELECT count(*) FROM device_rejects WHERE tablet_no='01' AND device_id=?", (B,)).fetchone()[0] == 0)
check('átkötés után a régi eszköz elutasítva', sync_auth('01', A, '2026-12-16T10:05:00Z', rebind=B) == 'other_device')
check('letiltott tablet elutasítva', sync_auth('04', E, '2026-12-16T10:10:00Z') == 'inactive')
check('letiltott tablet nem köt eszközt', db.execute("SELECT device_id FROM tablets WHERE tablet_no='04'").fetchone()[0] is None)
check('ismeretlen tabletszám elutasítva', sync_auth('55', C, '2026-12-16T10:20:00Z') == 'unknown_tablet')
sync_auth('02', C, '2026-12-16T10:30:00Z')
rejected('elutasítás ismeretlen okkal', "INSERT INTO device_rejects (tablet_no,device_id,reason,first_at,last_at) VALUES ('01','aaaaaaaaaaaa','x','x','x')")
st = dict(db.execute('SELECT tablet_no, account_state FROM report_tablets'))
check('fiókállapotok', st == {'01':'aktív','02':'aktív','03':'még nem szinkronizált','04':'letiltva'})
check('riport: elutasított eszközök tabletenként (01: régi eszköz, 04: letiltva)',
      dict(db.execute('SELECT tablet_no, rejected_devices FROM report_tablets')) == {'01':1,'02':0,'03':0,'04':1})
check('riport: utolsó beküldés tabletenként',
      db.execute("SELECT last_submit_at FROM report_tablets WHERE tablet_no='02'").fetchone()[0] == '2026-12-15T13:05:00Z')
db.execute("UPDATE orders SET received_at = strftime('%Y-%m-%dT%H:%M:%SZ','now')")
check('mai rendelések (összes, jelzéses, exportra vár, hibás)',
      db.execute('SELECT * FROM report_orders_today').fetchone() == (5, 1, 1, 1))

# --- jelentett számok (+77, +79) ---------------------------------------------------------
# A feldolgozás pontosan a schema.sql megjegyzésében leírt lépésekkel.
import json
def report(by, at, nos, tablet, day):
    with db:
        mx = db.execute('SELECT coalesce(max(max_seq), 0) FROM tablet_day_max_seq WHERE tablet_no=? AND order_day=?',
                        (tablet, day)).fetchone()[0]
        js = json.dumps(nos)
        db.execute('''UPDATE reported_order_nos SET pending = 0
                      WHERE reported_by = ?1 AND pending = 1 AND order_no NOT IN (SELECT value FROM json_each(?3))''',
                   (by, at, js))
        db.execute('''INSERT INTO reported_order_nos (order_no, reported_by, first_reported_at, last_reported_at)
                      SELECT value, ?1, ?2, ?2 FROM json_each(?3) WHERE true
                      ON CONFLICT (order_no) DO UPDATE SET pending = 1, reported_by = excluded.reported_by,
                                                           last_reported_at = excluded.last_reported_at''',
                   (by, at, js))
        db.execute('UPDATE tablets SET pending_count=?, pending_reported_at=? WHERE tablet_no=?', (len(nos), at, by))
    return mx
gaps3 = lambda: db.execute("""SELECT missing_order_no, gap_group, reported_by, last_reported_at
                              FROM report_order_no_gaps WHERE tablet_no='03'""").fetchall()
D = '20261216'
db.execute(oins, ('u-03-001', '03-20261216-001', '03', *base))
check('jelentés előtt: legnagyobb = 1', report('03', '2026-12-16T08:00:00Z', [], '03', D) == 1)
check('legnagyobb a jelentés előtt számolva (az első jelentés még nem számít bele)',
      report('03', '2026-12-16T09:00:00Z', ['03-20261216-002', '03-20261216-003'], '03', D) == 1)
check('legnagyobb a jelentett számokkal: 3',
      db.execute("SELECT max_seq FROM tablet_day_max_seq WHERE tablet_no='03' AND order_day=?", (D,)).fetchone()[0] == 3)
check('hiányzó: 002, 003 „A tableten vár”, a 03-as tablettől',
      gaps3() == [('03-20261216-002','A tableten vár','03','2026-12-16T09:00:00Z'),
                  ('03-20261216-003','A tableten vár','03','2026-12-16T09:00:00Z')])
# a 002 beérkezik; a következő jelentés már csak a 003-at tartalmazza
db.execute(oins, ('u-03-002', '03-20261216-002', '03', *base))
report('03', '2026-12-16T10:00:00Z', ['03-20261216-003'], '03', D)
check('beérkezett szám nem hiányzó', gaps3() == [('03-20261216-003','A tableten vár','03','2026-12-16T10:00:00Z')])
# törölt tárhely, újratelepítés: üres jelentés – a 003 nem ismétlődhet
mx = report('03', '2026-12-16T11:00:00Z', [], '03', D)
check('újratelepítés után is 3 (nem ad ki újra 003-at)', mx == 3)
check('újratelepítés után is 3 (a következő szinkronnál is)', report('03', '2026-12-16T11:05:00Z', [], '03', D) == 3)
check('a 003 „Ismeretlen”, látszik, mikor jelentették utoljára',
      gaps3() == [('03-20261216-003','Ismeretlen','03','2026-12-16T10:00:00Z')])
# ugyanaz a szám újra jelentve: visszakerül „A tableten vár”-ba, az első jelentés ideje marad
report('03', '2026-12-16T12:00:00Z', ['03-20261216-003'], '03', D)
check('újra jelentve: „A tableten vár”, first_reported_at marad',
      db.execute("SELECT pending, first_reported_at, last_reported_at FROM reported_order_nos WHERE order_no='03-20261216-003'").fetchone()
      == (1, '2026-12-16T09:00:00Z', '2026-12-16T12:00:00Z'))
# más tablet jelentése nem érinti a 03-as számait
report('01', '2026-12-16T12:10:00Z', ['01-20261216-001'], '01', D)
check('más tablet jelentése nem állítja át', gaps3()[0][1] == 'A tableten vár')
check('soha be nem érkezett nap: 01-…16-001 „A tableten vár”',
      db.execute("SELECT gap_group FROM report_order_no_gaps WHERE missing_order_no='01-20261216-001'").fetchone() == ('A tableten vár',))
check('a régi hiányzók „Ismeretlen”, jelentés nélkül',
      db.execute("SELECT gap_group, reported_by, last_reported_at FROM report_order_no_gaps WHERE missing_order_no='01-20261215-002'").fetchone()
      == ('Ismeretlen', None, None))
rejected('jelentett szám rossz formátumban', "INSERT INTO reported_order_nos (order_no,reported_by,first_reported_at,last_reported_at) VALUES ('1-20261216-004','01','x','x')")
rejected('jelentett szám 000', "INSERT INTO reported_order_nos (order_no,reported_by,first_reported_at,last_reported_at) VALUES ('03-20261216-000','01','x','x')")
rejected('jelentett szám 00 tabletszámmal', "INSERT INTO reported_order_nos (order_no,reported_by,first_reported_at,last_reported_at) VALUES ('00-20261216-001','01','x','x')")
rejected('jelentett szám ismeretlen tablettől (FK)', "INSERT INTO reported_order_nos (order_no,reported_by,first_reported_at,last_reported_at) VALUES ('03-20261216-009','99','x','x')")
# tabletszám-csere (+75): a 02-es (korábban 03-as) tablet a régi számú rendelést küldi és jelenti
report('02', '2026-12-16T13:00:00Z', ['03-20261216-004'], '02', D)
db.execute(oins, ('u-03-004', '03-20261216-004', '02', *base))
check('tabletszám-csere után: régi számú rendelés más beküldővel',
      db.execute("SELECT tablet_no, submitted_by FROM orders WHERE order_no='03-20261216-004'").fetchone() == ('03', '02'))
check('tabletszám-csere után: a 03-as nap legnagyobb sorszáma 4',
      db.execute("SELECT max_seq FROM tablet_day_max_seq WHERE tablet_no='03' AND order_day=?", (D,)).fetchone()[0] == 4)

# --- engedménycikk (+91, 2.4) -----------------------------------------------------------
def gross_s(net_f, vat_bp):   # előjelszimmetrikus: bruttó(-x) = -bruttó(x)
    return gross(net_f, vat_bp) if net_f >= 0 else -gross(-net_f, vat_bp)
db.execute("INSERT INTO products (id,name,unit,price_net_f,purchase_net_f,vat_bp) VALUES ('19001','Engedmény olaj kartonhoz','db',-5000,0,2700)")
check('engedménycikk negatív árral felvehető; bruttó -50.00 × 1,27 = -63,5 -> -64',
      db.execute("SELECT price_gross FROM products WHERE id='19001'").fetchone()[0] == -64)
rejected('negatív beszerzési ár', "INSERT INTO products (id,name,price_net_f,purchase_net_f,vat_bp) VALUES ('19002','x',-100,-1,2700)")
sym = True
for n in list(range(0, 20001)) + [88819, 2047, 79, 98765, 123456789]:
    for v in (0, 500, 2700):
        db.execute("UPDATE products SET price_net_f=?, vat_bp=? WHERE id='19001'", (-n, v))
        g = db.execute("SELECT price_gross FROM products WHERE id='19001'").fetchone()[0]
        if g != -gross(n, v) or g != gross_s(-n, v): sym = False
check('bruttó(-x) = -bruttó(x) a products.price_gross-ban (0–200.00 Ft és nagy árak, 0/5/27 %)', sym)
db.execute("UPDATE products SET price_net_f=-5000, vat_bp=2700 WHERE id='19001'")
db.execute("INSERT INTO stock (product_id, quantity) VALUES ('19001', 0)")
db.execute("INSERT INTO packages (id,name) VALUES ('CS-02','Olaj karton engedménnyel')")   # CS000001 1.6
db.executemany('INSERT INTO package_items VALUES (?,?,?,?,?)',
    [('CS-02',1,'10001',15,f('707.87')),('CS-02',2,'19001',15,f('-50.00'))])
check('f() negatív árra: -0.79 -> -79, -888.19 -> -88819', f('-0.79') == -79 and f('-888.19') == -88819)
pp = db.execute("SELECT price_net_f, price_gross FROM package_prices WHERE package_id='CS-02'").fetchone()
check('CS-02 nettó 15×707.87 − 15×50.00 = 9868.05, bruttó 15×899 − 15×64 = 12525', pp == (986805, 12525))
eo = 'e1d2c3b4-0000-4000-8000-000000000091'
order(eo, '02-20261215-002', '02', 'V-20001', [(1,'package',None,'CS-02','Olaj karton engedménnyel',1,986805,12525,None,None,None,None)])
db.executemany('INSERT INTO order_package_items (order_id,line_no,item_no,product_id,name,quantity,unit_net_f,vat_bp) VALUES (?,?,?,?,?,?,?,?)',
    [(eo,1,1,'10001','Napraforgó-étolaj 1 l',15,70787,2700),(eo,1,2,'19001','Engedmény olaj kartonhoz',15,-5000,2700)])
check('engedményes csomag a rendelésben; pillanatkép bruttó = csomagsor bruttó',
      db.execute("SELECT sum(gross_unit*quantity), min(gross_unit) FROM order_package_items WHERE order_id=?", (eo,)).fetchone() == (12525, -64))
rejected('cikksor engedménycikkre (listaár negatív, 0 Ft-ra felülírva)', ins,
         (eo,9,'product','19001',None,'x',1,0,0,-5000,0,2700,'ingyen'))
rejected('cikksor negatív egységárral', ins, (eo,9,'product','19001',None,'x',1,-5000,-64,-5000,0,2700,None))
rejected('csomagsor negatív árral', ins, (eo,9,'package',None,'CS-02','x',1,-1,0,None,None,None,None))

print(f'\n{ok} rendben, {fail} hiba'); sys.exit(fail > 0)
