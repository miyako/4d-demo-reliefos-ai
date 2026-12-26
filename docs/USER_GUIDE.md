# User guide

## Launch

Open `Project/ReliefOS.4DProject` in 4D 21 LTS and create a data file when asked. The first start loads the demonstration operation (dated relative to today) and opens ReliefOS. Later starts never change your records.

Open **Settings → Refresh weather / road routes / bulletins** once to pull live information.

Registering a site: **Distribution → Register a site…**; *Find on OpenStreetMap* fills the position.

## The eight desks (⌘1 – ⌘8)

| Desk | What you do there |
|---|---|
| Operations | Headline figures, pipeline strip, map, ranked exceptions, bulletins. Click a marker or figure, double-click an exception. |
| Warehouses | Stock position, shelf-life chart, lots and their ledger. Receive orders and gifts; quarantine, block, release, write off; lot trace PDF. |
| Allocation | Choose store and policy, **Simulate** (writes nothing), **Commit**. Approve, add or cancel requests. **Order the gap** buys what is missing. |
| Shipments | **Consolidate** reserved kits into truck loads; assign a driver; Start loading → Dispatch → Confirm delivery (enter shortages). Waybill. |
| Distribution | Site reconciliation and vulnerability-ordered queue. Select households, **Record distribution**; report loss; accountability report; register a site. |
| Donors | What each gift became: households, people, kit equivalents, where the money is. Impact report. |
| Search | Text plus kind, status, province, urgency and date range; saved and recent searches; CSV export; double-click opens the record. |
| Settings | Appearance, theme, accent, density, start page, your name, board widgets; feeds; issued-document archive; reset. |

## Guided tour

Press **Guided tour** in the sidebar. Eight steps walk one crisis day and each has a **do it** button that performs the real operation.

## Acceptance scenarios (by hand)

Start from fresh demonstration data (Settings → Reset).

1. **Expired stock.** Operations → double-click the *Expired* exception → Write off. On hand becomes 0; the ledger shows the write-off.
2. **Shortage.** Allocation → Beira → Simulate *Balanced*. Búzi gets nothing (road cut) and shortfalls name the missing item. Switch to *Fair share* and compare.
3. **Stale decision.** Simulate, quarantine a lot on Warehouses, return: the simulation is re-run before you can commit.
4. **Consolidation.** Commit, then Shipments → Consolidate. Check the weight and volume bars.
5. **Partial delivery.** Start loading → Dispatch → Confirm delivery; lower one quantity. Without a reason it is refused.
6. **Double hand-out.** Distribution → select a household → Record; it leaves the queue for 30 days.
7. **Blocked lot.** Block a lot that sits on a loading truck: refused, naming the shipment.
8. **Reprint.** Settings → select an issued document → Preview again.
