# Business analysis, domain model and design rationale

The brief: a humanitarian organisation coordinates donations, suppliers, warehouses, relief packages, transport, distribution centres, volunteers and beneficiaries, under shortage, with priority rules, lot traceability, expiry, consolidation, partial fulfilment and full accountability.

ReliefOS frames it as a fictional organisation, *Harbour Relief Alliance*, responding to a fictional cyclone in central Mozambique. Place names are real; every person, donor, supplier and record is invented.

## Actors and the questions they ask

| Actor | Responsibility | Operational question |
|---|---|---|
| Operations coordinator | Priorities and allocation | What needs a decision now? Who gets the scarce kits, and why? |
| Warehouse officer | Receipts, holds, write-offs | What is free, what expires, where did this lot go? |
| Logistics officer | Loads, trucks, crews | What goes on which truck, and is the road safe? |
| Site lead | Receipt and hand-out | What arrived, who is next, does it reconcile? |
| Donor relations | Reporting | What did this gift achieve? |

## Lifecycles

```mermaid
stateDiagram-v2
  [*] --> Submitted
  Submitted --> Approved
  Approved --> PartiallyAllocated
  Approved --> Allocated
  PartiallyAllocated --> Allocated
  Allocated --> Fulfilled : delivered
  Allocated --> PartiallyAllocated : short delivery or lot held
  Submitted --> Cancelled
  Approved --> Cancelled
```

- **Shipment:** Planned → Loading → InTransit → Delivered. Cancel only from Planned or Loading (kits return to reserved).
- **Allocation (lot units):** Reserved → Dispatched, or Released.
- **Lot:** Available ⇄ Quarantine / Blocked → WrittenOff (final).
- **Purchase order:** Ordered → Received, once.
- **Document:** issued → new version only when its content changes.

## Invariants

1. On-hand stock is the sum of an append-only movement ledger and never goes negative.
2. A lot is never reserved beyond what it holds.
3. Only whole kits are allocated: every component or none.
4. Expired, quarantined, blocked, or nearly expired (< 7 days) lots are not allocated; expired or held lots are not dispatched.
5. A loaded lot cannot be held without first cancelling the load.
6. A truck is loaded within both weight and volume capacity.
7. A site cannot receive more than was loaded; every shortage needs a reason.
8. A household gets the same package at most once in 30 days, only from stock delivered to its own site.
9. Spending cannot exceed the cash donation that funds it.
10. A committed allocation must match the stock and demand the operator saw.

## Calculations

- **Priority score (0–100):** weighted mean of urgency/5, share of vulnerable households at the site, days waiting (capped at 30) and closeness of the needed-by date (within 14 days). Weights come from a versioned policy.
- **Balanced / Life-saving:** requests in score order each take as many whole kits as stock allows.
- **Fair share:** water-filling; the next step of kits goes to whichever request has the lowest coverage relative to its score.
- **First-expired, first-out** lot choice.
- **Household vulnerability points:** 2 per child under five, 2 per elderly person, 3 for pregnancy, 3 for disability, plus household size.
- **Donor impact:** a kit mixing donors' goods is credited by cost-value share.

## Snapshots, and why

| Stored copy | Reason |
|---|---|
| `PurchaseLine.unitCost`, `Lot.unitCost` | Financial history must not move when catalogue prices change. |
| `AllocationRun.decision` (JSON) | The record of *why*, as it was at commitment. It is evidence, not live data; the live rows are in `Allocation`. |
| `IssuedDoc.snapshot` (JSON) | A reprint must show what was issued. |

Everything else (on hand, reserved, fulfilment, site stock) is derived.

## Two interface concepts

**A. Situation room.** One large map; everything else opens as panels over it. Strong sense of place, but stock, allocation and accountability are tables of hundreds of rows that do not fit in map overlays, and lots and households have no geography at all.

**B. Supply pipeline workspace.** A fixed sidebar following the goods (warehouses → allocation → shipments → distribution → donors), each a master–detail desk, with an operations board on top.

**Chosen: B, with A's map as the centre of the operations board.** The work is a sequence of hand-overs and each hand-over has its own decisions; the map answers "where", the exception centre answers "what now", and the pipeline strip answers "how much is stuck where". Every exception, search hit, map marker and pipeline figure opens the underlying records.

## Visual identity

Deep petrol sidebar, signal-orange accent (hi-vis, tarpaulins), warm paper background; three themes and four accents in light and dark, all from `cs.Theme`. Printed documents keep their own fixed palette. Map, charts, gauges and lifecycle are original SVG drawn from records. No animation is used.
