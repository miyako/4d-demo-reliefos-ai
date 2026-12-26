# External information

All requests use `4D.HTTPRequest` with a 25-second timeout and a descriptive User-Agent. Each stored record keeps `source` and `retrievedAt`. A failed refresh leaves the previous cache untouched. No business rule depends on a service: without a network, routes are labelled estimates and weather and bulletins are simply absent or old.

| Service | Use | Request | Cached in |
|---|---|---|---|
| [Open-Meteo](https://open-meteo.com) (CC BY 4.0) | 7-day rain, wind, temperature per site; route-risk warnings | one call for all sites (`/v1/forecast?latitude=a,b,…`) | `Forecast` |
| [OSRM demo server](https://router.project-osrm.org) (© OpenStreetMap contributors, ODbL) | road distance, time and geometry, one per site, paced at 1 request per second | `/route/v1/driving/…?geometries=geojson` | `RoadRoute` |
| [Nominatim](https://nominatim.openstreetmap.org) (OpenStreetMap) | geocoding when registering a site; only on a button press | `/search?countrycodes=mz` | not cached |
| [ReliefWeb](https://reliefweb.int) | Mozambique situation bulletins | RSS feed filtered to Mozambique; JSON API v2 if an appname is set | `Bulletin` |

## ReliefWeb: a real constraint

The ReliefWeb JSON API v1 is decommissioned and v2 accepts only pre-approved appnames; an unapproved one gets HTTP 403 (recorded in `Evidence/api-run.json`). ReliefOS therefore reads ReliefWeb's public RSS feed by default. Put an approved appname in **Settings** to use v2. The v2 parser is implemented but **has not been run against a successful v2 response**.

## Production note

The OSRM and Nominatim public servers are for light, demonstration use. A real deployment needs its own or a contracted instance.
