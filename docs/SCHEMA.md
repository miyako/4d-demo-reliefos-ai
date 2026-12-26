# Relational schema

Generated from `Scripts/build_catalog.py`, which also writes `Project/Sources/catalog.4DCatalog`. 31 tables, 38 relations. Every table has an auto-sequenced longint `ID` primary key; relations reject deletion of referenced parents.

## Diagram (core flow)

```mermaid
erDiagram
  Donor ||--o{ Donation : donations
  Donation ||--o{ PurchaseOrder : orders
  Warehouse ||--o{ PurchaseOrder : orders
  Warehouse ||--o{ Lot : lots
  Donation ||--o{ Lot : lots
  Lot ||--o{ StockMovement : movements
  Centre ||--o{ Household : households
  Centre ||--o{ AidRequest : requests
  Warehouse ||--o{ AllocationRun : runs
  Warehouse ||--o{ Shipment : shipments
  Shipment ||--o{ ShipmentLine : lines
  AidRequest ||--o{ ShipmentLine : shipmentLines
  AidRequest ||--o{ Allocation : allocations
  Lot ||--o{ Allocation : allocations
  AllocationRun ||--o{ Allocation : allocations
  ShipmentLine ||--o{ Allocation : allocations
  Centre ||--o{ Distribution : distributions
  Distribution ||--o{ DistributionRecord : records
  Household ||--o{ DistributionRecord : receipts
  ShipmentLine ||--o{ DistributionRecord : records
```

## Donor

Who gives.

| Field | Type |
|---|---|
| `code` | alpha 12, unique |
| `name` | alpha 80 |
| `donorType` | alpha 20 |
| `country` | alpha 40 |

## Supplier

Who sells to the organisation, with lead time.

| Field | Type |
|---|---|
| `code` | alpha 12, unique |
| `name` | alpha 80 |
| `country` | alpha 40 |
| `leadDays` | longint |

## Warehouse

Where stock is held.

| Field | Type |
|---|---|
| `code` | alpha 8, unique |
| `name` | alpha 60 |
| `city` | alpha 40 |
| `lat` | real |
| `lon` | real |
| `capacityM3` | real |

## Item

Catalogue line: unit, weight, volume, cost, shelf life.

| Field | Type |
|---|---|
| `sku` | alpha 16, unique |
| `name` | alpha 60 |
| `category` | alpha 20 |
| `unit` | alpha 12 |
| `weightKg` | real |
| `volumeM3` | real |
| `unitCost` | real |
| `shelfLifeDays` | longint |

## KitType

Relief package definition.

| Field | Type |
|---|---|
| `code` | alpha 12, unique |
| `name` | alpha 60 |
| `sector` | alpha 20 |
| `purpose` | text |

## KitLine

Junction: components of a package.

| Field | Type |
|---|---|
| `kitTypeID` | → **KitType** (`.kitType` / `.lines`) |
| `itemID` | → **Item** (`.item` / `.kitLines`) |
| `qty` | longint |

## Donation

A cash pledge or an in-kind gift.

| Field | Type |
|---|---|
| `ref` | alpha 20, unique |
| `donorID` | → **Donor** (`.donor` / `.donations`) |
| `kind` | alpha 10 |
| `receivedOn` | date |
| `amountUSD` | real |
| `sector` | alpha 20 |
| `note` | alpha 160 |

## PurchaseOrder

Purchase paid from one cash donation.

| Field | Type |
|---|---|
| `ref` | alpha 20, unique |
| `supplierID` | → **Supplier** (`.supplier` / `.orders`) |
| `donationID` | → **Donation** (`.funding` / `.orders`) |
| `warehouseID` | → **Warehouse** (`.warehouse` / `.orders`) |
| `status` | alpha 12 |
| `orderedOn` | date |
| `expectedOn` | date |
| `receivedOn` | date |

## PurchaseLine

Order line; unit cost snapshot.

| Field | Type |
|---|---|
| `purchaseOrderID` | → **PurchaseOrder** (`.order` / `.lines`) |
| `itemID` | → **Item** (`.item` / `.purchaseLines`) |
| `qty` | longint |
| `unitCost` | real |

## Lot

Traceable batch with expiry, source and hold status.

| Field | Type |
|---|---|
| `lotNo` | alpha 24, unique |
| `itemID` | → **Item** (`.item` / `.lots`) |
| `warehouseID` | → **Warehouse** (`.warehouse` / `.lots`) |
| `donationID` | → **Donation** (`.donation` / `.lots`) |
| `purchaseLineID` | → **PurchaseLine** (`.purchaseLine` / `.lots`) |
| `receivedOn` | date |
| `expiresOn` | date |
| `status` | alpha 12 |
| `unitCost` | real |
| `note` | alpha 160 |

## StockMovement

Append-only ledger; on hand is its sum.

| Field | Type |
|---|---|
| `lotID` | → **Lot** (`.lot` / `.movements`) |
| `kind` | alpha 12 |
| `qty` | longint |
| `movedOn` | date |
| `ref` | alpha 24 |
| `actor` | alpha 40 |
| `reason` | alpha 160 |

## Truck

Vehicle capacity by weight and volume.

| Field | Type |
|---|---|
| `plate` | alpha 12, unique |
| `name` | alpha 40 |
| `capacityKg` | real |
| `capacityM3` | real |

## Centre

Distribution site and its road access.

| Field | Type |
|---|---|
| `code` | alpha 8, unique |
| `name` | alpha 60 |
| `district` | alpha 40 |
| `province` | alpha 40 |
| `lat` | real |
| `lon` | real |
| `population` | longint |
| `access` | alpha 10 |
| `accessNote` | alpha 160 |

## Household

Pseudonymous beneficiary household.

| Field | Type |
|---|---|
| `code` | alpha 16, unique |
| `centreID` | → **Centre** (`.centre` / `.households`) |
| `members` | longint |
| `under5` | longint |
| `elderly` | longint |
| `pregnant` | boolean |
| `disabled` | boolean |
| `registeredOn` | date |
| `active` | boolean |

## PriorityPolicy

Versioned priority weights.

| Field | Type |
|---|---|
| `code` | alpha 16 |
| `version` | longint |
| `name` | alpha 60 |
| `wUrgency` | real |
| `wVulnerability` | real |
| `wWaiting` | real |
| `wDeadline` | real |
| `fairShare` | boolean |
| `validFrom` | date |
| `description` | text |

## AidRequest

Need expressed by a site for kits.

| Field | Type |
|---|---|
| `ref` | alpha 20, unique |
| `centreID` | → **Centre** (`.centre` / `.requests`) |
| `kitTypeID` | → **KitType** (`.kitType` / `.requests`) |
| `kits` | longint |
| `urgency` | longint |
| `requestedOn` | date |
| `neededBy` | date |
| `status` | alpha 20 |
| `note` | alpha 160 |

## AllocationRun

One committed allocation decision, with its rows as a JSON snapshot.

| Field | Type |
|---|---|
| `ref` | alpha 20, unique |
| `policyID` | → **PriorityPolicy** (`.policy` / `.runs`) |
| `warehouseID` | → **Warehouse** (`.warehouse` / `.runs`) |
| `runOn` | date |
| `actor` | alpha 40 |
| `kitsRequested` | longint |
| `kitsAllocated` | longint |
| `stockStamp` | alpha 80 |
| `decision` | text |

## Shipment

One truck journey.

| Field | Type |
|---|---|
| `ref` | alpha 20, unique |
| `warehouseID` | → **Warehouse** (`.warehouse` / `.shipments`) |
| `truckID` | → **Truck** (`.truck` / `.shipments`) |
| `status` | alpha 12 |
| `createdOn` | date |
| `departedOn` | date |
| `etaOn` | date |
| `deliveredOn` | date |
| `note` | alpha 160 |

## ShipmentLine

Kits for one request on one shipment.

| Field | Type |
|---|---|
| `shipmentID` | → **Shipment** (`.shipment` / `.lines`) |
| `requestID` | → **AidRequest** (`.request` / `.shipmentLines`) |
| `stopOrder` | longint |
| `kitsPlanned` | longint |
| `kitsReceived` | longint |
| `shortReason` | alpha 160 |

## Allocation

Junction: units of a lot reserved for a request, later tied to a shipment line.

| Field | Type |
|---|---|
| `requestID` | → **AidRequest** (`.request` / `.allocations`) |
| `lotID` | → **Lot** (`.lot` / `.allocations`) |
| `runID` | → **AllocationRun** (`.run` / `.allocations`) |
| `shipmentLineID` | → **ShipmentLine** (`.shipmentLine` / `.allocations`) |
| `qty` | longint |
| `status` | alpha 12 |

## Volunteer

Person who can crew a shipment.

| Field | Type |
|---|---|
| `code` | alpha 12, unique |
| `name` | alpha 60 |
| `skills` | alpha 80 |
| `base` | alpha 40 |
| `available` | boolean |

## Assignment

Junction: volunteer on a shipment.

| Field | Type |
|---|---|
| `volunteerID` | → **Volunteer** (`.volunteer` / `.assignments`) |
| `shipmentID` | → **Shipment** (`.shipment` / `.crew`) |
| `centreID` | → **Centre** (`.centre` / `.assignments`) |
| `role` | alpha 24 |
| `onDay` | date |

## Distribution

One hand-out event at a site.

| Field | Type |
|---|---|
| `ref` | alpha 20, unique |
| `centreID` | → **Centre** (`.centre` / `.distributions`) |
| `kitTypeID` | → **KitType** (`.kitType` / `.distributions`) |
| `heldOn` | date |
| `actor` | alpha 40 |

## DistributionRecord

Junction: household, event and the delivery the kit came from.

| Field | Type |
|---|---|
| `distributionID` | → **Distribution** (`.distribution` / `.records`) |
| `householdID` | → **Household** (`.household` / `.receipts`) |
| `shipmentLineID` | → **ShipmentLine** (`.shipmentLine` / `.records`) |
| `kits` | longint |
| `receivedOn` | date |

## CentreLoss

Kits lost at a site, with reason.

| Field | Type |
|---|---|
| `shipmentLineID` | → **ShipmentLine** (`.shipmentLine` / `.losses`) |
| `kits` | longint |
| `lostOn` | date |
| `reason` | alpha 160 |
| `actor` | alpha 40 |

## RoadRoute

Cached OpenStreetMap route.

| Field | Type |
|---|---|
| `warehouseID` | → **Warehouse** (`.warehouse` / `.routes`) |
| `centreID` | → **Centre** (`.centre` / `.routes`) |
| `km` | real |
| `hours` | real |
| `geometry` | text |
| `source` | alpha 255 |
| `retrievedAt` | alpha 32 |

## Forecast

Cached Open-Meteo daily forecast.

| Field | Type |
|---|---|
| `centreID` | → **Centre** (`.centre` / `.forecasts`) |
| `day` | date |
| `rainMm` | real |
| `windKmh` | real |
| `tempMax` | real |
| `source` | alpha 255 |
| `retrievedAt` | alpha 32 |

## Bulletin

Cached ReliefWeb item.

| Field | Type |
|---|---|
| `guid` | alpha 255, unique |
| `title` | alpha 255 |
| `link` | alpha 255 |
| `publishedOn` | date |
| `origin` | alpha 80 |
| `source` | alpha 255 |
| `retrievedAt` | alpha 32 |

## IssuedDoc

Numbered, versioned document snapshot.

| Field | Type |
|---|---|
| `number` | alpha 24, unique |
| `docType` | alpha 24 |
| `subject` | alpha 40 |
| `version` | longint |
| `issuedOn` | date |
| `actor` | alpha 40 |
| `snapshot` | text |

## AuditEvent

Who did what, when.

| Field | Type |
|---|---|
| `atStamp` | alpha 32 |
| `onDay` | date |
| `entity` | alpha 24 |
| `entityRef` | alpha 24 |
| `kind` | alpha 24 |
| `actor` | alpha 40 |
| `detail` | text |

## Counter

Sequential business references.

| Field | Type |
|---|---|
| `key` | alpha 32, unique |
| `value` | longint |

