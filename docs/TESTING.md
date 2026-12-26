# Testing and validation

| Kind of evidence | What was done | Result |
|---|---|---|
| Compiled project validation | `Compile project` for arm64 and x86_64 with tool4d 21.3 LTS | success, 0 diagnostics (`Evidence/compile.json`) |
| Form definitions | `FORM LOAD` of all 10 forms | all loaded; all pass the 4D form JSON schema |
| Automated functional tests | fresh data file, tool4d | **84/84 passed** (`Evidence/test-results.json`) |
| Persistence | second process reopens that data file | **6/6 passed** (`Evidence/reopen-results.json`) |
| Normal launch | full 4D application, `On Startup`, fresh data file, then reopened | seeded and persisted (`Evidence/startup.json`) |
| Runtime execution | full 4D application driven by `DEV_Capture` | screenshots, 5 PDFs, live API calls (`Evidence/api-run.json`, `pdf-run.json`) |
| GUI interaction tests (mouse/keyboard) | **none performed** | see below |

Run it again: `Scripts/test.sh` (headless) and `Scripts/capture.sh` (full application). `test.sh` judges each run by its report (present, non-empty, no failures, no raised errors), because tool4d's exit status says nothing about test results; a deliberately failing check was confirmed to make it exit 1.

## What is not verified

- The screenshots are of the real running forms (`FORM SCREENSHOT`), but the capture script drives them by calling controller functions, not by clicking. An attempt to post synthetic clicks delivered no events to the form, so no click-level test is claimed.
- Not exercised by any automation: button and list-box event wiring, map and pipeline clicks, confirmation and request dialogs, saving the entry dialogs, print preview, file-save dialogs (PDF and CSV from the UI), and the *Order the gap* button.
- Client/server, Windows, and remote or multi-user use are untested.

## Test list

- ✅ seed: transaction succeeds
- ✅ data: substantial dataset
- ✅ data: no negative stock
- ✅ data: no lot reserved beyond stock
- ✅ data: centres never hand out more than they received
- ✅ relations: every shipped kit is traced to lots
- ✅ capacity: no truck over weight or volume
- ✅ data: seeding is idempotent
- ✅ calc: on hand is the sum of the ledger
- ✅ calc: shelter kit weight
- ✅ calc: distance Beira–Quelimane about 310 km
- ✅ calc: dates parse from ISO and RSS forms
- ✅ calc: priority score within 0–100 and repeatable
- ✅ validation: perishable goods need an expiry date
- ✅ rollback: refused receipt leaves no donation or lot
- ✅ validation: expired goods refused
- ✅ validation: urgency out of range refused
- ✅ finance: order beyond the donation refused
- ✅ finance: uncommitted = gift minus ordered lines
- ✅ duplicate: an order is received once
- ✅ allocation: simulation writes nothing
- ✅ allocation: there is a real shortage
- ✅ allocation: cut-off centres get nothing
- ✅ allocation: fair share reaches at least as many requests
- ✅ allocation: commit reserves the simulated kits
- ✅ duplicate: same simulation cannot be committed twice
- ✅ allocation: never over-allocates
- ✅ shipment: reservations consolidated into loads
- ✅ duplicate: nothing left to consolidate
- ✅ capacity: new load fits its truck
- ✅ state: cannot deliver a planned shipment
- ✅ state: planned → loading
- ✅ traceability: a loaded lot cannot be held silently
- ✅ rollback: blocked lot stops dispatch
- ✅ rollback: no partial stock movement
- ✅ state: loading → in transit
- ✅ stock: dispatch leaves the ledger short by the loaded units
- ✅ accountability: a shortage without a reason is refused
- ✅ accountability: more than loaded is refused
- ✅ fulfilment: partial delivery recorded
- ✅ fulfilment: shortfall returns to demand
- ✅ distribution: queue is ordered by vulnerability
- ✅ distribution: household served from delivered stock
- ✅ duplicate: a household is not served twice in 30 days
- ✅ setup: households are waiting for the rollback test
- ✅ rollback: one ineligible household cancels the whole distribution
- ✅ accountability: received = handed out + lost + in stock
- ✅ expiry: an expired lot is not usable
- ✅ expiry: write-off empties the lot
- ✅ expiry: cannot write off twice or reinstate
- ✅ traceability: holding a lot releases its reservations
- ✅ state: submitted → approved once
- ✅ state: a fulfilled request cannot be cancelled
- ✅ traceability: a lot knows its source and destinations
- ✅ impact: donor reaches households
- ✅ impact: stock value balances
- ✅ impact: donor shares add up to kits handed out
- ✅ search: finds requests by centre
- ✅ search: filters combine
- ✅ search: date range excludes
- ✅ search: CSV quotes and neutralises formulas
- ✅ api: ReliefWeb RSS fixture parsed
- ✅ api: malformed feed yields nothing
- ✅ api: Open-Meteo fixture parsed
- ✅ api: forecast for the wrong number of places rejected
- ✅ api: OSRM fixture parsed
- ✅ api: OSRM error rejected
- ✅ api: Nominatim fixture parsed
- ✅ document: waybill issued with a number
- ✅ document: waybill total equals the loaded kits
- ✅ duplicate: unchanged content is not re-issued
- ✅ document: accountability total equals kits handed out
- ✅ document: impact, decision and trace issue
- ✅ document: every snapshot field printed as text stays text after parsing
- ✅ search: a saved date range survives JSON storage
- ✅ document: long reports paginate
- ✅ registering a site reports success and saves once
- ✅ references keep all digits past their padding
- ✅ api: null weather values do not raise
- ✅ api: a route with null distance is rejected
- ✅ api: a place with null coordinates is skipped
- ✅ documents: continuation pages repeat the table header
- ✅ api: a geocoded place yields district and province
- ✅ shipments: stops are listed in visiting order
- ✅ reopen: request count unchanged
- ✅ reopen: stock ledger total unchanged
- ✅ reopen: distribution records unchanged
- ✅ reopen: issued document reprints from its snapshot
- ✅ reopen: seeding again changes nothing
- ✅ reopen: reference numbers continue
