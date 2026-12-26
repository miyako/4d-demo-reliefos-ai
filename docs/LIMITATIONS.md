# Limitations and deferred functionality

**Data entry that does not exist yet.** No screen records a new cash donation, donor, supplier, item, package, policy, truck, volunteer or household; these come from the demonstration data. A newly registered site therefore has no households to serve. Site access status cannot be edited.

**Workflow simplifications.**
- Goods lost in transit are recorded as a shortage with a reason; there is no return-to-warehouse movement.
- No purchase invoices or payments; finance stops at commitment against a donation.
- Delivery and hand-out are dated today; they cannot be back-dated in the UI.
- Driver assignment is the only crew role offered in the UI.

**Deployment.** One user. Client/server and concurrent editing are untested (see Architecture). macOS only verified. English only. No user accounts or permissions; the "your name" preference labels audit entries and is not authentication.

**Protection of beneficiaries.** Households are codes with vulnerability flags. The data file is not encrypted; a real deployment must encrypt it and restrict access.

**Maps and services.** The coastline is a hand-drawn schematic. OSRM/Nominatim public servers are demonstration-grade. ReliefWeb JSON API v2 needs an approved appname and its success path is unverified.

**Interface.** Fixed 1280×800 window. No animation and no Hero component. Long list-box cells truncate with an ellipsis.

**Durability.** Journaling is switched off in the catalog; a real deployment needs a journal and backups.

**Testing.** No mouse/keyboard GUI tests (see Testing).
