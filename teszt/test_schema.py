# schema.sql 2.1 próba valódi SQLite-on: betöltés, mintaadatok (xml-mintak.md), kerekítés,
# korlátok (CHECK), riportnézetek. Futtatás: python3 test_schema.py schema.sql
import sqlite3, sys

def f(s):            # '707.87' -> 70787 fillér (az XML-olvasó is így vált)
    a, _, b = s.partition('.'); return int(a) * 100 + int((b + '00')[:2])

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
db.executemany('INSERT INTO users (username,display_name,price_right,max_discount_bp,active,pin) VALUES (?,?,?,?,?,?)',
    [('kovacs.peter','Kovács Péter','limited',1000,1,'4821'),
     ('nagy.anna','Nagy Anna','free',0,1,'731905'),
     ('szabo.janos','Szabó János','none',0,0,None),
     ('toth.eva','Tóth Éva','none',0,1,None)])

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

# --- felhasználók -------------------------------------------------------------------
rejected('PIN betűvel', "INSERT INTO users (username,display_name,pin) VALUES ('x1','X','12a4')")
rejected('PIN 3 jegy', "INSERT INTO users (username,display_name,pin) VALUES ('x2','X','123')")
rejected('PIN 7 jegy', "INSERT INTO users (username,display_name,pin) VALUES ('x3','X','1234567')")
rejected('kedvezmény nem limited jognál', "INSERT INTO users (username,display_name,price_right,max_discount_bp) VALUES ('x4','X','free',500)")
rejected('felhasználónév kisbetű-nagybetű ütközés', "INSERT INTO users (username,display_name) VALUES ('Kovacs.Peter','X')")

# --- rendelések (RN000001 minta) ------------------------------------------------
uid = dict(db.execute('SELECT username, id FROM users'))
def order(oid, no, user, cust, lines, flags='', note=None, wnote=None, deliv='2026-12-09'):
    tn = sum(l[6] * l[5] for l in lines); tg = sum(l[7] * l[5] for l in lines)
    db.execute('''INSERT INTO orders (id,order_no,user_id,customer_id,requested_delivery,note,writer_note,flags,
                  total_net_f,total_gross,recorded_at,received_at) VALUES (?,?,?,?,?,?,?,?,?,?,?,?)''',
               (oid, no, uid[user], cust, deliv, note, wnote, flags, tn, tg, '2026-12-15T09:42:00Z', '2026-12-15T13:05:00Z'))
    for l in lines:
        db.execute('''INSERT INTO order_lines (order_id,no,kind,product_id,package_id,name,quantity,net_unit_f,gross_unit,
                      list_net_unit_f,purchase_net_f,vat_bp,price_reason) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)''', (oid, *l))
    return tn, tg

PL = lambda no, pid, name, q, net, lst, pur, vat, why=None: (no,'product',pid,None,name,q,net,gross(net,vat),lst,pur,vat,why)
tn, tg = order('3f6c2a1e-8b4d-4c9a-9e21-5d7b0c4f1a22', '01-20261215-001', 'kovacs.peter', 'V-20001', [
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
tn, tg = order('9a1d7e52-4c3b-4f0e-8d16-2b7c5e9f0a31', '02-20261215-001', 'nagy.anna', 'V-20002', [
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

# --- rendelésszám ------------------------------------------------------------------
base = ('V-20001','2026-12-20',0,0,'2026-12-15T10:00:00Z')
oins = 'INSERT INTO orders (id,order_no,user_id,customer_id,requested_delivery,total_net_f,total_gross,recorded_at) VALUES (?,?,?,?,?,?,?,?)'
rejected('rossz formátum (perjel)', oins, ('u1','01/20261215.002',1,*base))
rejected('000 sorszám', oins, ('u2','01-20261215-000',1,*base))
rejected('ugyanaz a szám más UUID-val', oins, ('u3','01-20261215-001',1,*base))
rejected('ugyanaz a UUID újra', oins, ('3f6c2a1e-8b4d-4c9a-9e21-5d7b0c4f1a22','01-20261215-009',1,*base))
rejected('ismeretlen állapot', "UPDATE orders SET status='review' WHERE order_no='02-20261215-001'")
rejected('exported RN fájl nélkül', "UPDATE orders SET status='exported', exported_at='2026-12-15T13:06:00Z' WHERE order_no='02-20261215-001'")
rejected('error hibaszöveg nélkül', "UPDATE orders SET status='error' WHERE order_no='02-20261215-001'")
rejected('kiírónak szóló megjegyzés > 1000', "UPDATE orders SET writer_note=? WHERE order_no='02-20261215-001'", ('x'*1001,))
for no in ('01-20261215-004', '01-20261215-005', '01-20261214-003'):
    db.execute(oins, ('u-' + no, no, 1, *base))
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
st = dict(db.execute('SELECT username, account_state FROM report_users'))
check('fiókállapotok', st == {'kovacs.peter':'aktív','nagy.anna':'aktív','toth.eva':'PIN-re vár','szabo.janos':'letiltva'})
db.execute("UPDATE orders SET received_at = strftime('%Y-%m-%dT%H:%M:%SZ','now')")
check('mai rendelések (összes, jelzéses, exportra vár, hibás)',
      db.execute('SELECT * FROM report_orders_today').fetchone() == (5, 1, 1, 1))

# --- jelentett számok (+77, +79) ---------------------------------------------------------
# A feldolgozás pontosan a schema.sql megjegyzésében leírt lépésekkel.
import json
def report(user, at, nos, tablet, day):
    with db:
        mx = db.execute('SELECT coalesce(max(max_seq), 0) FROM tablet_day_max_seq WHERE tablet_no=? AND order_day=?',
                        (tablet, day)).fetchone()[0]
        js = json.dumps(nos)
        db.execute('''UPDATE reported_order_nos SET pending = 0
                      WHERE user_id = ?1 AND pending = 1 AND order_no NOT IN (SELECT value FROM json_each(?3))''',
                   (uid[user], at, js))
        db.execute('''INSERT INTO reported_order_nos (order_no, user_id, first_reported_at, last_reported_at)
                      SELECT value, ?1, ?2, ?2 FROM json_each(?3) WHERE true
                      ON CONFLICT (order_no) DO UPDATE SET pending = 1, user_id = excluded.user_id,
                                                           last_reported_at = excluded.last_reported_at''',
                   (uid[user], at, js))
        db.execute('UPDATE users SET pending_count=?, pending_reported_at=? WHERE id=?', (len(nos), at, uid[user]))
    return mx
gaps3 = lambda: db.execute("""SELECT missing_order_no, gap_group, reported_by, last_reported_at
                              FROM report_order_no_gaps WHERE tablet_no='03'""").fetchall()
D = '20261216'
db.execute(oins, ('u-03-001', '03-20261216-001', uid['nagy.anna'], *base))
check('jelentés előtt: legnagyobb = 1', report('nagy.anna', '2026-12-16T08:00:00Z', [], '03', D) == 1)
check('legnagyobb a jelentés előtt számolva (az első jelentés még nem számít bele)',
      report('nagy.anna', '2026-12-16T09:00:00Z', ['03-20261216-002', '03-20261216-003'], '03', D) == 1)
check('legnagyobb a jelentett számokkal: 3',
      db.execute("SELECT max_seq FROM tablet_day_max_seq WHERE tablet_no='03' AND order_day=?", (D,)).fetchone()[0] == 3)
check('hiányzó: 002, 003 „A tableten vár”, Nagy Annától',
      gaps3() == [('03-20261216-002','A tableten vár','Nagy Anna','2026-12-16T09:00:00Z'),
                  ('03-20261216-003','A tableten vár','Nagy Anna','2026-12-16T09:00:00Z')])
# a 002 beérkezik; a következő jelentés már csak a 003-at tartalmazza
db.execute(oins, ('u-03-002', '03-20261216-002', uid['nagy.anna'], *base))
report('nagy.anna', '2026-12-16T10:00:00Z', ['03-20261216-003'], '03', D)
check('beérkezett szám nem hiányzó', gaps3() == [('03-20261216-003','A tableten vár','Nagy Anna','2026-12-16T10:00:00Z')])
# törölt tárhely, újratelepítés: üres jelentés – a 003 nem ismétlődhet
mx = report('nagy.anna', '2026-12-16T11:00:00Z', [], '03', D)
check('újratelepítés után is 3 (nem ad ki újra 003-at)', mx == 3)
check('újratelepítés után is 3 (a következő szinkronnál is)', report('nagy.anna', '2026-12-16T11:05:00Z', [], '03', D) == 3)
check('a 003 „Ismeretlen”, látszik, mikor jelentették utoljára',
      gaps3() == [('03-20261216-003','Ismeretlen','Nagy Anna','2026-12-16T10:00:00Z')])
# ugyanaz a szám újra jelentve: visszakerül „A tableten vár”-ba, az első jelentés ideje marad
report('nagy.anna', '2026-12-16T12:00:00Z', ['03-20261216-003'], '03', D)
check('újra jelentve: „A tableten vár”, first_reported_at marad',
      db.execute("SELECT pending, first_reported_at, last_reported_at FROM reported_order_nos WHERE order_no='03-20261216-003'").fetchone()
      == (1, '2026-12-16T09:00:00Z', '2026-12-16T12:00:00Z'))
# más képviselő jelentése nem érinti Nagy Anna számait
report('kovacs.peter', '2026-12-16T12:10:00Z', ['01-20261216-001'], '01', D)
check('más képviselő jelentése nem állítja át', gaps3()[0][1] == 'A tableten vár')
check('soha be nem érkezett nap: 01-…16-001 „A tableten vár”',
      db.execute("SELECT gap_group FROM report_order_no_gaps WHERE missing_order_no='01-20261216-001'").fetchone() == ('A tableten vár',))
check('a régi hiányzók „Ismeretlen”, jelentés nélkül',
      db.execute("SELECT gap_group, reported_by, last_reported_at FROM report_order_no_gaps WHERE missing_order_no='01-20261215-002'").fetchone()
      == ('Ismeretlen', None, None))
rejected('jelentett szám rossz formátumban', "INSERT INTO reported_order_nos (order_no,user_id,first_reported_at,last_reported_at) VALUES ('1-20261216-004',1,'x','x')")
rejected('jelentett szám 000', "INSERT INTO reported_order_nos (order_no,user_id,first_reported_at,last_reported_at) VALUES ('03-20261216-000',1,'x','x')")
rejected('jelentett szám ismeretlen képviselőtől (FK)', "INSERT INTO reported_order_nos (order_no,user_id,first_reported_at,last_reported_at) VALUES ('03-20261216-009',999,'x','x')")

print(f'\n{ok} rendben, {fail} hiba'); sys.exit(fail > 0)
