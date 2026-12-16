## CK000001.XML
```xml
<?xml version="1.0" encoding="IBM852"?>
<Products schemaVersion="1.6" site="DEB" generatedAt="2026-12-07T06:00:00+01:00" recordCount="4">
<Product id="10001" name="Napraforgó-étolaj 1 l" unit="db" category="Alapélelmiszer" netPrice="707.87" purchaseNetPrice="566.30" vatRate="27.00" unitsPerCarton="15"/>
<Product id="11002" name="Tartós tej 2,8% 1 l" unit="db" category="Tejtermék, tojás" netPrice="360.95" purchaseNetPrice="288.76" vatRate="5.00" unitsPerCarton="12"/>
<Product id="14007" name="Fekete tea, 20 filter" unit="db" category="Kávé, tea" netPrice="432.28" purchaseNetPrice="345.82" vatRate="27.00"/>
<Product id="19001" name="Engedmény olaj kartonhoz" unit="db" netPrice="-50.00" purchaseNetPrice="0.00" vatRate="27.00"/>
</Products>
```

## CS000001.XML
```xml
<?xml version="1.0" encoding="IBM852"?>
<Packages schemaVersion="1.6" site="DEB" generatedAt="2026-12-07T06:00:00+01:00" recordCount="2">
<Package id="CS-01" name="Reggeliző csomag">
<Item productId="11002" quantity="2" netUnitPrice="332.07"/>
<Item productId="11010" quantity="1" netUnitPrice="787.69"/>
<Item productId="14001" quantity="1" netUnitPrice="1296.69"/>
</Package>
<Package id="CS-02" name="Olaj karton engedménnyel">
<Item productId="10001" quantity="15" netUnitPrice="707.87"/>
<Item productId="19001" quantity="15" netUnitPrice="-50.00"/>
</Package>
</Packages>
```

## FH000001.XML
```xml
<?xml version="1.0" encoding="IBM852"?>
<Users schemaVersion="1.6" site="DEB" generatedAt="2026-12-07T06:00:00+01:00" recordCount="4">
<User tabletNo="01" priceRight="limited" maxDiscountPct="10.00" active="1"/>
<User tabletNo="02" priceRight="free" active="1"/>
<User tabletNo="03" priceRight="none" active="1"/>
<User tabletNo="04" priceRight="none" active="0"/>
</Users>
```

## KS000001.XML
```xml
<?xml version="1.0" encoding="IBM852"?>
<Stock schemaVersion="1.6" site="DEB" generatedAt="2026-12-07T13:30:00+01:00" recordCount="4">
<Item productId="10001" quantity="124"/>
<Item productId="11002" quantity="520"/>
<Item productId="14007" quantity="0"/>
<Item productId="19001" quantity="0"/>
</Stock>
```

## RN000001.XML
```xml
<?xml version="1.0" encoding="IBM852"?>
<Orders schemaVersion="1.6" site="DEB" generatedAt="2026-12-07T14:30:00+01:00" recordCount="2">
<Order id="3f6c2a1e-8b4d-4c9a-9e21-5d7b0c4f1a22" orderNo="01-20261207-001" customerId="V-20001" recordedAt="2026-12-07T10:42:00+01:00" receivedAt="2026-12-07T14:05:00+01:00" requestedDelivery="2026-12-09" totalNet="6687.08" totalGross="8174" note="Hátsó bejárathoz szállítani." flags="price_override over_stock">
<WriterNote no="1" text="A raklapos árut külön kocsival kérik."/>
<WriterNote no="2" text="Szállítás előtt hívja a boltvezetőt."/>
<ProductLine no="1" productId="10001" quantity="2" netUnitPrice="672.44" listNetUnitPrice="707.87" vatRate="27.00" grossUnitPrice="854" priceReason="Törzsvásárlói kedvezmény"/>
<PackageLine no="2" packageId="CS-01" quantity="1" netUnitPrice="2748.52" grossUnitPrice="3172"/>
<ProductLine no="3" productId="14007" quantity="6" netUnitPrice="432.28" listNetUnitPrice="432.28" vatRate="27.00" grossUnitPrice="549"/>
</Order>
<Order id="9a1d7e52-4c3b-4f0e-8d16-2b7c5e9f0a31" orderNo="02-20261207-003" customerId="V-20002" recordedAt="2026-12-07T11:15:00+01:00" receivedAt="2026-12-07T14:12:00+01:00" requestedDelivery="2026-12-08" totalNet="8662.80" totalGross="9096">
<ProductLine no="1" productId="11002" quantity="24" netUnitPrice="360.95" listNetUnitPrice="360.95" vatRate="5.00" grossUnitPrice="379"/>
</Order>
</Orders>
```

## VV000001.XML
```xml
<?xml version="1.0" encoding="IBM852"?>
<Customers schemaVersion="1.6" site="DEB" generatedAt="2026-12-07T06:00:00+01:00" recordCount="2">
<Customer id="V-20001" name="Minta Kereskedelmi Kft." address="4025 Debrecen, Piac utca 10."/>
<Customer id="V-20002" name="Példa &amp; Társa Élelmiszer Bt." address="4026 Debrecen, Bem tér 3."/>
</Customers>
```
