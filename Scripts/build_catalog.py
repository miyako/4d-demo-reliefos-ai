#!/usr/bin/env python3
"""Generate Project/Sources/catalog.4DCatalog from a compact schema description."""
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
# field spec  name:type   i=longint b=bool r=real d=date aN=alpha(N) t=text ; "fk>Table/many-to-one/one-to-many"
SCHEMA = """
Donor code:a12 name:a80 donorType:a20 country:a40
Supplier code:a12 name:a80 country:a40 leadDays:i
Warehouse code:a8 name:a60 city:a40 lat:r lon:r capacityM3:r
Item sku:a16 name:a60 category:a20 unit:a12 weightKg:r volumeM3:r unitCost:r shelfLifeDays:i
KitType code:a12 name:a60 sector:a20 purpose:t
KitLine kitTypeID>KitType/kitType/lines itemID>Item/item/kitLines qty:i
Donation ref:a20 donorID>Donor/donor/donations kind:a10 receivedOn:d amountUSD:r sector:a20 note:a160
PurchaseOrder ref:a20 supplierID>Supplier/supplier/orders donationID>Donation/funding/orders warehouseID>Warehouse/warehouse/orders status:a12 orderedOn:d expectedOn:d receivedOn:d
PurchaseLine purchaseOrderID>PurchaseOrder/order/lines itemID>Item/item/purchaseLines qty:i unitCost:r
Lot lotNo:a24 itemID>Item/item/lots warehouseID>Warehouse/warehouse/lots donationID>Donation/donation/lots purchaseLineID>PurchaseLine/purchaseLine/lots receivedOn:d expiresOn:d status:a12 unitCost:r note:a160
StockMovement lotID>Lot/lot/movements kind:a12 qty:i movedOn:d ref:a24 actor:a40 reason:a160
Truck plate:a12 name:a40 capacityKg:r capacityM3:r
Centre code:a8 name:a60 district:a40 province:a40 lat:r lon:r population:i access:a10 accessNote:a160
Household code:a16 centreID>Centre/centre/households members:i under5:i elderly:i pregnant:b disabled:b registeredOn:d active:b
PriorityPolicy code:a16 version:i name:a60 wUrgency:r wVulnerability:r wWaiting:r wDeadline:r fairShare:b validFrom:d description:t
AidRequest ref:a20 centreID>Centre/centre/requests kitTypeID>KitType/kitType/requests kits:i urgency:i requestedOn:d neededBy:d status:a20 note:a160
AllocationRun ref:a20 policyID>PriorityPolicy/policy/runs warehouseID>Warehouse/warehouse/runs runOn:d actor:a40 kitsRequested:i kitsAllocated:i stockStamp:a80 decision:t
Shipment ref:a20 warehouseID>Warehouse/warehouse/shipments truckID>Truck/truck/shipments status:a12 createdOn:d departedOn:d etaOn:d deliveredOn:d note:a160
ShipmentLine shipmentID>Shipment/shipment/lines requestID>AidRequest/request/shipmentLines stopOrder:i kitsPlanned:i kitsReceived:i shortReason:a160
Allocation requestID>AidRequest/request/allocations lotID>Lot/lot/allocations runID>AllocationRun/run/allocations shipmentLineID>ShipmentLine/shipmentLine/allocations qty:i status:a12
Volunteer code:a12 name:a60 skills:a80 base:a40 available:b
Assignment volunteerID>Volunteer/volunteer/assignments shipmentID>Shipment/shipment/crew centreID>Centre/centre/assignments role:a24 onDay:d
Distribution ref:a20 centreID>Centre/centre/distributions kitTypeID>KitType/kitType/distributions heldOn:d actor:a40
DistributionRecord distributionID>Distribution/distribution/records householdID>Household/household/receipts shipmentLineID>ShipmentLine/shipmentLine/records kits:i receivedOn:d
CentreLoss shipmentLineID>ShipmentLine/shipmentLine/losses kits:i lostOn:d reason:a160 actor:a40
RoadRoute warehouseID>Warehouse/warehouse/routes centreID>Centre/centre/routes km:r hours:r geometry:t source:a255 retrievedAt:a32
Forecast centreID>Centre/centre/forecasts day:d rainMm:r windKmh:r tempMax:r source:a255 retrievedAt:a32
Bulletin guid:a255 title:a255 link:a255 publishedOn:d origin:a80 source:a255 retrievedAt:a32
IssuedDoc number:a24 docType:a24 subject:a40 version:i issuedOn:d actor:a40 snapshot:t
AuditEvent atStamp:a32 onDay:d entity:a24 entityRef:a24 kind:a24 actor:a40 detail:t
Counter key:a32 value:i
"""
UNIQUE = {("Donor","code"),("Supplier","code"),("Warehouse","code"),("Item","sku"),("KitType","code"),("Donation","ref"),("PurchaseOrder","ref"),("Lot","lotNo"),("Truck","plate"),("Centre","code"),("Household","code"),("AidRequest","ref"),("AllocationRun","ref"),("Shipment","ref"),("Volunteer","code"),("Distribution","ref"),("IssuedDoc","number"),("Bulletin","guid"),("Counter","key")}
INDEXED = {"status","expiresOn","receivedOn","heldOn","onDay","entityRef","day"}
TYPES = {"i":4,"b":1,"r":6,"d":8,"t":14}
tables=[]
for tid,line in enumerate(SCHEMA.strip().splitlines(),1):
    name,*specs=line.split()
    fields=[("ID","i",None)]
    for s in specs:
        if ">" in s:
            f,target=s.split(">"); fields.append((f,"i",target.split("/")))
        else:
            f,t=s.split(":"); fields.append((f,t,None))
    tables.append((tid,name,fields))
tu=lambda t:f"A{t:03d}"+"0"*28
fu=lambda t,f:f"F{t:03d}{f:04d}"+"0"*24
x=['<?xml version="1.0" encoding="UTF-8"?>','<!DOCTYPE base SYSTEM "http://www.4d.com/dtd/2007/base.dtd" >',
   '<base name="ReliefOS" uuid="B'+"0"*31+'" collation_locale="en-gb">','  <schema name="DEFAULT_SCHEMA"/>']
for tid,name,fields in tables:
    x.append(f'  <table name="{name}" uuid="{tu(tid)}" id="{tid}">')
    for fid,(f,t,fk) in enumerate(fields,1):
        a=f'    <field name="{f}" uuid="{fu(tid,fid)}" type="{10 if t[0]=="a" else TYPES[t]}"'
        if t[0]=="a": a+=f' limiting_length="{t[1:]}"'
        if f=="ID": a+=' unique="true" autosequence="true" not_null="true"'
        else:
            if (name,f) in UNIQUE: a+=' unique="true"'
            a+=' never_null="true"'
        x.append(a+f' id="{fid}"/>')
    x.append(f'    <primary_key field_name="ID" field_uuid="{fu(tid,1)}"/>\n  </table>')
ids={n:t for t,n,_ in tables}
ref=lambda t,f,fn,tn:f'<field_ref uuid="{fu(t,f)}" name="{fn}"><table_ref uuid="{tu(t)}" name="{tn}"/></field_ref>'
rel=0
for tid,name,fields in tables:
    for fid,(f,t,fk) in enumerate(fields,1):
        if fk:
            rel+=1; target,n1,n2=fk
            x.append(f'  <relation name_Nto1="{n1}" name_1toN="{n2}" uuid="D{rel:03d}'+"0"*28+'" auto_load_Nto1="false" auto_load_1toN="false" integrity="reject" state="1">')
            x.append(f'    <related_field kind="source">{ref(tid,fid,f,name)}</related_field>')
            x.append(f'    <related_field kind="destination">{ref(ids[target],1,"ID",target)}</related_field>\n  </relation>')
for tid,name,fields in tables:
    for fid,(f,t,fk) in enumerate(fields,1):
        if f=="ID" or fk or (name,f) in UNIQUE or f in INDEXED:
            uq="true" if (f=="ID" or (name,f) in UNIQUE) else "false"
            x.append(f'  <index kind="regular" unique_keys="{uq}" uuid="C{tid:03d}{fid:04d}'+"0"*24+f'" type="{3 if fk else 7}">{ref(tid,fid,f,name)}</index>')
x+=['  <base_extra>','    <journal_file journal_file_enabled="false"/>','  </base_extra>','</base>']
(ROOT/"Project/Sources/catalog.4DCatalog").write_text("\n".join(x)+"\n")
print(len(tables),"tables",rel,"relations")
