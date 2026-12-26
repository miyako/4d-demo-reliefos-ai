# ReliefOS — humanitarian aid and emergency logistics

A native 4D desktop application for a (fictional) relief organisation that must share too little among too many, and account for every item afterwards.

**[Showcase site](https://miyako.github.io/4d-demo-reliefos-ai/)** · **[Brochure (PDF)](docs/brochure.pdf)**

![Operations board](docs/screenshots/operations.png)

## Features

- Live operations board: figures, supply pipeline, relief map, exception centre, situation bulletins
- Lot-traceable warehouse inventory with expiry, quarantine and write-off, on an append-only stock ledger
- Allocation simulator with three priority policies, partial fulfilment and a kept decision record
- Truck consolidation by weight and volume, shipment lifecycle, shortage reasons
- Household distribution with duplicate prevention and site reconciliation
- Donor impact traced from gift to household
- Global search with filters, saved searches, CSV export
- Five versioned documents with preview and PDF
- Light, dark or system appearance, three themes, four accents, density and start page
- Guided in-app tour
- OpenStreetMap (OSRM, Nominatim), Open-Meteo and ReliefWeb, with provenance and offline cache

## Install and launch

Requires **4D 21 LTS** (built with 21.3, build 100719; verified on macOS only). No plug-ins, components or paid services. A network connection is needed only for live information.

1. Clone this repository.
2. Open `Project/ReliefOS.4DProject` in 4D and create a data file when asked.
3. The demonstration operation is loaded on first start. Your data is never overwritten on later starts.
4. In **Settings**, refresh weather, routes and bulletins to pull live information.

## Rebuilding the data

**Settings → Reset demonstration data** removes every business record, including yours, and reloads the synthetic operation. Deleting the data file and opening the project again does the same.

## How it works

Business rules live in singleton classes (`AllocationService`, `LogisticsService`, `StockService`, `DistributionService`, `ImpactService`) over ORDA, with every multi-record change in `ds.startTransaction()` through `cs.Db`. `Shell` is the form controller; `Svg` draws the map and charts; `DocumentService` prints with `OPEN PRINTING JOB` and `Print form`; `FeedService` uses `4D.HTTPRequest` in a worker and returns with `CALL FORM`. See [Architecture](docs/ARCHITECTURE.md) and the [4D documentation](https://developer.4d.com).

## Walkthrough: one crisis day

1. **Operations** shows what needs a decision: a cut road, an expired lot, overdue requests.
2. **Allocation** → Simulate, compare policies, **Commit**.
3. **Shipments** → Consolidate, assign a driver, load, dispatch, confirm delivery.
4. **Distribution** → record hand-outs to the most vulnerable households first.
5. **Donors** → see what a gift became.

| Warehouses | Allocation |
|---|---|
| ![](docs/screenshots/warehouses.png) | ![](docs/screenshots/allocation.png) |
| **Shipments** | **Distribution** |
| ![](docs/screenshots/shipments.png) | ![](docs/screenshots/distribution.png) |
| **Donors** | **Dark appearance** |
| ![](docs/screenshots/donors.png) | ![](docs/screenshots/operations-dark.png) |

## Acceptance

By hand: follow the eight [acceptance scenarios](docs/USER_GUIDE.md#acceptance-scenarios-by-hand).

Automated (set `TOOL4D=` or `FOURD_APP=` if 4D is installed elsewhere):

```bash
Scripts/test.sh
```

```bash
Scripts/capture.sh
```

The first compiles, runs the acceptance tests on a fresh data file and reopens it; the second drives the full application to produce screenshots and PDFs.

Latest results: compile 0 errors and 0 warnings, **84/84** tests, **6/6** persistence checks. **No mouse/keyboard GUI interaction tests were performed**; see [Testing](docs/TESTING.md).

## Documentation

[Design and domain model](docs/DESIGN.md) · [Schema](docs/SCHEMA.md) · [Architecture](docs/ARCHITECTURE.md) · [APIs](docs/APIS.md) · [User guide](docs/USER_GUIDE.md) · [Testing](docs/TESTING.md) · [Limitations](docs/LIMITATIONS.md) · [Skills review](docs/SKILLS_REVIEW.md) · Sample PDFs: [waybill](docs/samples/waybill.pdf), [accountability](docs/samples/accountability.pdf), [donor impact](docs/samples/donor-impact.pdf), [allocation decision](docs/samples/allocation-decision.pdf), [lot trace](docs/samples/lot-trace.pdf)

## Main limitations

No screens to add donors, suppliers, items, trucks, households or cash gifts; single user (client/server untested); no user accounts or data encryption; fixed window size, English only; no GUI interaction tests; ReliefWeb's JSON API needs an approved appname, so the RSS feed is used. Full list: [Limitations](docs/LIMITATIONS.md).

## Site

`site/` is an Astro site, published to GitHub Pages by `.github/workflows/pages.yml`. The two illustrations on it are AI-generated (Gemini image model through OpenRouter).

<!-- effort -->
## Work time and tokens

**Work time:** 30 minutes of wall-clock time, from 2026-12-26 18:09 to 18:39 JST. It includes waiting for 4D, builds and deployment.

**Tokens** (model `claude-sonnet-5-6`):

| Session | Model calls | Input (uncached) | Cache write | Cache read | Output | Total |
|---|---|---|---|---|---|---|
| Build session | 58 | 1,849 | 400,780 | 12,362,407 | 196,775 | 12,961,811 |
| Launching session | 8 | 20 | 37,808 | 640,280 | 4,304 | 682,412 |
| **All** | 66 | 1,869 | 438,588 | 13,002,687 | 201,079 | 13,644,223 |

*How measured:* the `usage` fields in Claude Code's local session transcripts, one count per response ID, including the context-compaction call, taken at 18:39 JST. *Left out:* responses after that moment (the final commit and report), any internal calls the transcripts do not record, and the two OpenRouter image generations (2,248 and 1,241 tokens, US$0.169).

### Second round: review against the 4D skills

**Work time:** 19 minutes of wall-clock time, 2026-12-26 18:59 to 19:19 JST. **Total for both rounds: 49 minutes** of active work (the gap between them is not counted).

| Session | Model calls | Input (uncached) | Cache write | Cache read | Output | Total |
|---|---|---|---|---|---|---|
| Build session | 38 | 79,346 | 172,829 | 8,468,501 | 64,375 | 8,785,051 |
| Its review agents | 52 | 104 | 1,189,851 | 7,867,787 | 91,839 | 9,149,581 |
| Launching session | 16 | 48 | 11,898 | 1,564,331 | 4,230 | 1,580,507 |
| **Second round** | 106 | 79,498 | 1,374,578 | 17,900,619 | 160,444 | 19,515,139 |

**Both rounds together: 33,159,362 tokens.**

*How measured:* as above, now including the three review agents' transcripts; everything after the first measurement (18:39 JST) up to 19:19 JST, so it also holds the closing responses of the first round. Later responses are not counted.
