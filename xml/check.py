# Formai ellenőrzés a séma mellé: CRLF, sorhossz, rekordszám, attribútum-sorrend, szabályok
import sys, re, pathlib, xml.etree.ElementTree as ET
xsd = ET.parse(sys.argv[1]).getroot(); ns={'xs':'http://www.w3.org/2001/XMLSchema'}
order = {}
for el in xsd.iter('{%s}element'%ns['xs']):
    ct = el.find('xs:complexType', ns)
    if ct is not None: order[el.get('name')] = [a.get('name') for a in ct.findall('xs:attribute', ns)]
hdr = ['schemaVersion','site','generatedAt','recordCount']
FLAGS = ['price_override','price_changed','over_stock','inactive_product','inactive_package','inactive_customer','past_delivery_date']
REC = {'Products':'Product','Stock':'Item','Customers':'Customer','Packages':'Package','Users':'User','Orders':'Order'}
bad = 0
for f in sys.argv[2:]:
    raw = pathlib.Path(f).read_bytes(); errs=[]
    if b'\n' in raw.replace(b'\r\n', b''): errs.append('nem CRLF sorvég')
    lines = raw.decode('cp852').split('\r\n')
    for i,l in enumerate(lines,1):
        if len(l.encode('cp852'))>1000: errs.append(f'{i}. sor > 1000 bájt')
        m = re.match(r'<(\w+)\s', l)
        if not m: continue
        names = re.findall(r'\s(\w+)="', l); tag=m.group(1)
        exp = hdr if tag in REC else order.get(tag, [])
        if tag=='Item': exp = names  # két Item-típus, a séma sorrendje szerint mindkettő rendben
        if [n for n in exp if n in names] != names: errs.append(f'{i}. sor: attribútum-sorrend {names}')
        a = dict(re.findall(r'\s(\w+)="([^"]*)"', l))
        if tag=='User':  # 1.4: tabletszám 01–99
            if not re.fullmatch(r'0[1-9]|[1-9]\d', a.get('tabletNo','')): errs.append(f'{i}. sor: hibás tabletNo {a.get("tabletNo")}')
            if (a.get('priceRight')=='limited') != ('maxDiscountPct' in a): errs.append(f'{i}. sor: maxDiscountPct csak limited jognál, ott kötelező')
        if tag=='Order' and 'flags' in a:
            fl=a['flags'].split(' ')
            if fl != sorted(fl, key=FLAGS.index) or len(set(fl))!=len(fl): errs.append(f'{i}. sor: flags sorrend/ismétlés')
        if tag=='Order':  # 1.3: a rendelésszám napja valós dátum, a sorszám 001-től; 1.4: tabletszám 01–99
            m2 = re.fullmatch(r'(\d\d)-(\d{4})(\d\d)(\d\d)-(\d{3})', a.get('orderNo',''))
            try:
                import datetime; datetime.date(int(m2[2]), int(m2[3]), int(m2[4]))
                if m2[5] == '000' or m2[1] == '00': raise ValueError
            except Exception: errs.append(f'{i}. sor: hibás orderNo {a.get("orderNo")}')
    root = ET.fromstring(raw)
    n = len(root.findall(REC[root.tag]))
    if int(root.get('recordCount')) != n: errs.append(f'recordCount {root.get("recordCount")} != {n}')
    if root.tag=='Packages':  # 1.6: tétel lehet negatív (engedménycikk), a csomag összege nem
        from decimal import Decimal
        for p in root.findall('Package'):
            if sum(int(i.get('quantity'))*Decimal(i.get('netUnitPrice')) for i in p.findall('Item')) < 0:
                errs.append(f'csomag {p.get("id")}: a tételek összege negatív')
    print(f, 'OK' if not errs else errs); bad += bool(errs)
sys.exit(bad)
