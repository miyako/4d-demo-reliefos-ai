#!/usr/bin/env python3
"""Generate every .4DForm. Object-name prefixes drive theming in cs.Shell.applyTheme()."""
import json
from pathlib import Path

FORMS = Path(__file__).resolve().parents[1] / "Project/Sources/Forms"
CLICK = ["onClick"]

class Page(dict):
    def add(self, name, type_, x, y, w, h, **kw):
        self[name] = dict(type=type_, left=x, top=y, width=w, height=h, **kw)
    def rect(self, name, x, y, w, h, **kw):
        kw.setdefault("borderRadius", 10)
        self.add(name, "rectangle", x, y, w, h, **kw)
    def text(self, name, x, y, w, h, text, size=13, bold=False, **kw):
        if bold: kw["fontWeight"] = "bold"
        self.add(name, "text", x, y, w, h, text=text, fontSize=size, **kw)
    def bound(self, name, x, y, w, h, expr, size=13, bold=False, **kw):
        """Read-only, borderless value bound to Form."""
        if bold: kw["fontWeight"] = "bold"
        kw.setdefault("multiline", "no")
        self.add(name, "input", x, y, w, h, dataSource=expr, fontSize=size, enterable=False, focusable=False,
                 borderStyle="none", hideFocusRing=True, fill="transparent", scrollbarVertical="hidden", **kw)
    def multi(self, name, x, y, w, h, expr, size=12, **kw):
        self.bound(name, x, y, w, h, expr, size, multiline="yes", wordwrap="normal", **kw)
    def field(self, name, x, y, w, h, expr, hint="text", **kw):
        kw.setdefault("events", ["onDataChange"])
        kw.setdefault("multiline", "no")
        if hint == "date": kw.setdefault("dateFormat", "systemShort blankIfNull")
        self.add(name, "input", x, y, w, h, dataSource=expr, dataSourceTypeHint=hint, **kw)
    def button(self, name, x, y, w, h, text, **kw):
        self.add(name, "button", x, y, w, h, text=text, events=CLICK, **kw)
    def drop(self, name, x, y, w, expr):
        self.add(name, "dropdown", x, y - 2, w, 28, dataSource=expr, dataSourceTypeHint="object", events=["onClick", "onDataChange"])
    def check(self, name, x, y, w, text, expr):
        self.add(name, "checkbox", x, y, w, 20, text=text, dataSource=expr, dataSourceTypeHint="boolean", events=CLICK)
    def pic(self, name, x, y, w, h, expr, events=()):
        self.add(name, "input", x, y, w, h, dataSource=expr, dataSourceTypeHint="picture", pictureFormat="truncatedTopLeft",
                 enterable=False, focusable=False, borderStyle="none", fill="transparent",
                 scrollbarVertical="hidden", scrollbarHorizontal="hidden", events=list(events), dragging="none", dropping="none")
    def list(self, name, x, y, w, h, source, current, cols, multi=False, selected=None):
        extra = {}
        total = sum(c[2] for c in cols)
        widths = [max(20, c[2] * (w - 16) // total) for c in cols]
        widths[-1] += (w - 16) - sum(widths)
        cols = [(c[0], c[1], n) for c, n in zip(cols, widths)]
        if selected: extra["selectedItemsSource"] = selected
        self.add(name, "listbox", x, y, w, h, listboxType="collection", dataSource=source, currentItemSource=current,
                 selectionMode="multiple" if multi else "single", resizingMode="rightToLeft", rowHeight="24px", scrollbarHorizontal="hidden",
                 borderStyle="none", showHeaders=True, events=["onSelectionChange", "onDoubleClick", "onClick"],
                 columns=[dict(name=f"{name}_c{i}", dataSource=f"This.{key}", width=width, minWidth=20, truncateMode="withEllipsis",
                               enterable=False, verticalAlign="middle", header=dict(name=f"{name}_h{i}", text=title))
                          for i, (key, title, width) in enumerate(cols)], **extra)

def save(name, pages, width, height, title="ReliefOS", method=None, **extra):
    if name.startswith("Doc"): extra["colorScheme"] = "light"  # printed styling never follows the OS
    else: extra["menuBar"] = "Menu Bar #1"
    d = FORMS / name
    d.mkdir(parents=True, exist_ok=True)
    form = {"$4d": {"version": "1", "kind": "form"}, "width": width, "height": height, "windowTitle": title,
            "destination": "detailScreen", "windowSizingX": "fixed", "windowSizingY": "fixed",
            "rightMargin": 0, "bottomMargin": 0, "pages": [{"objects": p} for p in pages]}
    form.update(extra)
    if method:
        form["method"] = "method.4dm"
        (d / "method.4dm").write_text(method)
    (d / "form.4DForm").write_text(json.dumps(form, indent="\t", ensure_ascii=False) + "\n")

# ---------------------------------------------------------------- printed documents (fixed black on white)
def printer(name, height, page, method=None):
    method = method or "// Static layout: all content comes from the printed object.\n"
    save(name, [Page(), page], 555, height, method=method, markerHeader=0, markerBody=height, markerBreak=height,
         markerFooter=height, events=["onPrintingDetail"])

def label(pg, name, x, y, w, h, expr, size=9, bold=False, align=None, **kw):
    if bold: kw["fontWeight"] = "bold"
    if align: kw["textAlign"] = align
    kw.setdefault("stroke", "#14272B")
    kw.setdefault("multiline", "no")
    pg.add(name, "input", x, y, w, h, dataSource=expr, fontSize=size, enterable=False, borderStyle="none",
           fill="transparent", scrollbarVertical="hidden", scrollbarHorizontal="hidden", **kw)

h = Page()
h.rect("band", 0, 0, 555, 7, borderRadius=0, fill="#10333A", stroke="#10333A")
h.rect("band2", 0, 7, 110, 3, borderRadius=0, fill="#D9601A", stroke="#D9601A")
label(h, "org", 0, 16, 330, 14, "Form.org", 9, stroke="#596E72")
label(h, "meta", 305, 16, 250, 14, "Form.meta", 8, align="right", stroke="#596E72")
label(h, "title", 0, 34, 420, 24, "Form.title", 17, True)
label(h, "number", 420, 34, 135, 24, "Form.number", 15, True, "right", stroke="#D9601A")
label(h, "sub", 0, 58, 555, 14, "Form.subtitle", 10)
label(h, "left", 0, 78, 290, 56, "Form.left", 9, multiline="yes", wordwrap="normal")
label(h, "right", 315, 78, 240, 56, "Form.right", 9, align="right", multiline="yes", wordwrap="normal")
printer("DocHead", 140, h)
s = Page()
label(s, "c1", 0, 9, 555, 16, "Form.c1", 11, True, stroke="#10333A")
s.add("rule", "line", 0, 26, 555, 0, stroke="#D9601A", strokeWidth=1)
printer("DocSection", 28, s)
r = Page()
r.rect("shade", 0, 0, 555, 16, borderRadius=0, fill="#E5ECEA", stroke="transparent")
r.add("rule", "line", 0, 0, 555, 0, stroke="#14272B", strokeWidth=1)
label(r, "c1", 3, 2, 273, 13, "Form.c1"); label(r, "c2", 279, 2, 66, 13, "Form.c2"); label(r, "c3", 347, 2, 62, 13, "Form.c3")
label(r, "c4", 411, 2, 62, 13, "Form.c4"); label(r, "c5", 475, 2, 77, 13, "Form.c5", align="right")
printer("DocRow", 17, r, "If (FORM Event.code=On Printing Detail)\n\tDOC_Style\nEnd if\n")
g = Page()
g.pic("figure", 0, 4, 555, 184, "Form.figure")
printer("DocFig", 190, g)
t = Page()
t.add("rule", "line", 0, 4, 555, 0, stroke="#B9C4C2", strokeWidth=1)
label(t, "footer", 0, 8, 440, 22, "Form.footer", 8, multiline="yes", wordwrap="normal", stroke="#596E72")
label(t, "no", 445, 8, 110, 12, "Form.number", 8, align="right", stroke="#596E72")
printer("DocFoot", 34, t)

# ---------------------------------------------------------------- application shell
NAV = ["Operations", "Warehouses", "Allocation", "Shipments", "Distribution", "Donors", "Search", "Settings"]
p0 = Page(); p = [Page() for _ in range(8)]
p0.rect("bg_page", 0, 0, 1280, 800, borderRadius=0)
p0.rect("side_bar", 0, 0, 200, 800, borderRadius=0)
p0.add("pic_logo", "picture", 14, 14, 34, 34, picture="/RESOURCES/Images/mark.svg", pictureFormat="scaled")
p0.text("stx_brand", 54, 18, 140, 26, "ReliefOS", 21, True)
p0.text("smu_org", 16, 52, 180, 18, "Harbour Relief Alliance", 11)
for i, name in enumerate(NAV, 1):
    y = 78 + (i - 1) * 34
    p0.rect(f"navbar_{i}", 0, y, 4, 30, borderRadius=0)
    p0.text(f"navt_{i}", 22, y + 6, 160, 20, name, 14)
    p0.button(f"nav_{i}", 8, y, 184, 30, "", style="custom", shortcutAccel=True, shortcutKey=str(i), focusable=False)
p0.button("btn_tour", 16, 366, 168, 28, "Guided tour")
p0.multi("stx_tourtitle", 12, 366, 178, 38, "Form.tourTitle", 13, fontWeight="bold")
p0.multi("smu_tourtext", 12, 408, 178, 260, "Form.tourText", 12)
p0.button("btn_tourdo", 12, 682, 176, 28, "Do it for me")
p0.button("btn_tourback", 16, 716, 80, 28, "Back")
p0.button("btn_tournext", 104, 716, 80, 28, "Next")
p0.button("btn_tourend", 16, 750, 168, 28, "End tour")
p0.bound("tx_title", 212, 10, 500, 30, "Form.title", 22, True)
p0.bound("mu_crumb", 212, 42, 640, 18, "Form.crumb", 12)
p0.field("in_global", 912, 20, 252, 22, "Form.globalText", placeholder="Search requests, lots, trucks…")
p0.button("btn_global", 1172, 17, 92, 28, "Search")

# 1 operations
a = p[0]
for i, label_ in enumerate(["Kits still needed", "Demand delivered", "Trucks on the road", "Lots expiring in 60 days", "Households served"]):
    x = 216 + i * 212
    a.rect(f"card_t{i+1}", x, 68, 200, 74)
    a.text(f"mu_t{i+1}", x + 14, 76, 180, 18, label_, 12)
    a.bound(f"tx_t{i+1}", x + 10, 96, 184, 38, f"Form.tile{i+1}", 27, True)
a.pic("pic_pipe", 216, 150, 1048, 54, "Form.pipePic", CLICK)
a.rect("card_map", 216, 214, 664, 570)
a.text("tx_hmap", 232, 224, 620, 20, "Relief map — click a site, truck or store", 14, True)
a.pic("pic_map", 224, 250, 648, 510, "Form.mapPic", CLICK)
a.rect("card_alerts", 892, 214, 372, 352)
a.text("tx_halerts", 906, 224, 344, 20, "Exception centre — double-click to act", 14, True)
a.list("lb_alerts", 898, 250, 360, 310, "Form.alerts", "Form.alert", [("severity", "Type", 90), ("title", "What", 112), ("detail", "Detail", 142)])
a.rect("card_news", 892, 576, 372, 208)
a.text("tx_hnews", 906, 586, 344, 20, "Situation bulletins", 14, True)
a.list("lb_bulletins", 898, 610, 360, 148, "Form.bulletins", "Form.bulletin", [("date", "Published", 84), ("title", "Title (double-click opens)", 276)])
a.bound("mu_news", 902, 762, 350, 18, "Form.bulletinSource", 10)

# 2 warehouses
b = p[1]
b.drop("dd_wh", 216, 70, 230, "Form.ddWarehouse")
b.drop("dd_lotstatus", 454, 70, 140, "Form.ddLotStatus")
b.drop("dd_order", 606, 70, 320, "Form.ddOrder")
b.button("btn_receive", 934, 68, 140, 28, "Receive order")
b.button("btn_gift", 1082, 68, 182, 28, "Receive donated goods…")
b.list("lb_position", 216, 104, 520, 194, "Form.position", "Form.positionItem", [("item", "Item", 200), ("onHand", "On hand", 70), ("reserved", "Reserved", 70), ("free", "Free", 70), ("held", "Held", 50), ("expiring", "≤60 d", 56)])
b.rect("card_expiry", 748, 104, 516, 194)
b.text("tx_hexp", 764, 114, 480, 20, "Units by remaining shelf life (lots in view)", 14, True)
b.pic("pic_expiry", 756, 144, 500, 140, "Form.expiryPic")
b.list("lb_lots", 216, 310, 660, 440, "Form.lots", "Form.lotItem", [("lotNo", "Lot", 76), ("item", "Item", 190), ("store", "Store", 80), ("onHand", "On hand", 64), ("free", "Free", 56), ("expiry", "Expiry", 92), ("status", "Status", 90)])
b.multi("ac_stock", 216, 756, 660, 36, "Form.stockMessage")
b.rect("card_lot", 888, 310, 376, 474)
b.bound("tx_lot", 900, 318, 354, 20, "Form.lotTitle", 14, True)
b.multi("tx_lotfacts", 900, 342, 354, 112, "Form.lotFacts", 12)
b.list("lb_ledger", 896, 458, 360, 248, "Form.ledger", "Form.ledgerItem", [("date", "Date / site", 130), ("kind", "Movement", 90), ("qty", "Units", 56), ("ref", "Ref.", 80)])
b.button("btn_quarantine", 898, 714, 116, 28, "Quarantine…")
b.button("btn_block", 1018, 714, 116, 28, "Block…")
b.button("btn_release", 1138, 714, 116, 28, "Release")
b.button("btn_writeoff", 898, 748, 176, 28, "Write off…")
b.button("btn_trace", 1078, 748, 176, 28, "Trace dossier PDF…")

# 3 allocation
c = p[2]
c.drop("dd_simwh", 216, 70, 230, "Form.ddSimWh")
c.drop("dd_policy", 454, 70, 210, "Form.ddPolicy")
c.button("btn_simulate", 672, 68, 100, 28, "Simulate")
c.button("btn_commit", 778, 68, 150, 28, "Commit allocation")
c.button("btn_decview", 934, 68, 160, 28, "Preview decision")
c.button("btn_decision", 1100, 68, 164, 28, "Decision PDF…")
c.multi("mu_policy", 216, 100, 1048, 20, "Form.policyText", 11)
c.bound("tx_sim", 216, 122, 680, 22, "Form.simSummary", 15, True)
c.list("lb_sim", 216, 148, 680, 336, "Form.simRows", "Form.simItem", [("centre", "Site", 150), ("kit", "Package", 130), ("score", "Score", 46), ("wanted", "Wanted", 54), ("kits", "Given", 46), ("reason", "Outcome", 250)])
c.rect("card_cov", 904, 122, 360, 362)
c.pic("pic_cov", 908, 130, 352, 348, "Form.coveragePic")
c.multi("ac_alloc", 216, 490, 1048, 34, "Form.allocMessage")
c.text("tx_hshort", 216, 528, 300, 20, "Demand against free stock", 14, True)
c.button("btn_ordergap", 364, 756, 160, 28, "Order the gap…")
c.list("lb_short", 216, 552, 420, 198, "Form.shortages", "Form.shortItem", [("item", "Item", 190), ("demand", "Demand", 70), ("free", "Free", 70), ("gap", "Gap", 70)])
c.drop("dd_reqstatus", 648, 524, 180, "Form.ddReqStatus")
c.button("btn_newreq", 900, 522, 130, 28, "New request…")
c.button("btn_approve", 1036, 522, 110, 28, "Approve")
c.button("btn_reqcancel", 1152, 522, 112, 28, "Cancel…")
c.list("lb_requests", 648, 552, 616, 232, "Form.requests", "Form.requestItem", [("ref", "Ref.", 68), ("centre", "Site", 140), ("kit", "Package", 120), ("kits", "Kits", 40), ("left", "Open", 42), ("urgency", "Urg.", 36), ("due", "Needed by", 84), ("status", "Status", 100)])

# 4 shipments
d = p[3]
d.drop("dd_shstatus", 216, 70, 180, "Form.ddShStatus")
d.drop("dd_loadwh", 660, 70, 230, "Form.ddLoadWh")
d.button("btn_consolidate", 898, 68, 220, 28, "Consolidate into truck loads")
d.list("lb_ships", 216, 104, 430, 680, "Form.shipments", "Form.shipmentItem", [("ref", "Ref.", 62), ("status", "Status", 70), ("store", "From", 70), ("truck", "Truck", 90), ("stops", "Stops", 122)])
d.rect("card_ship", 660, 104, 604, 680)
d.bound("tx_sh", 674, 114, 576, 24, "Form.shTitle", 17, True)
d.multi("mu_sh", 674, 142, 576, 34, "Form.shSub", 11)
d.pic("pic_ship", 662, 180, 600, 96, "Form.shPic")
d.list("lb_shlines", 668, 286, 588, 250, "Form.shLines", "Form.shLine", [("stop", "Stop", 36), ("centre", "Site", 150), ("kit", "Package", 130), ("planned", "Loaded", 54), ("received", "Received", 62), ("reason", "Shortage reason", 200)])
d.multi("tx_risk", 674, 544, 576, 52, "Form.shRisk", 12)
d.drop("dd_vol", 672, 604, 410, "Form.ddVolunteer")
d.button("btn_assign", 1090, 602, 162, 28, "Assign driver")
d.button("btn_advance", 672, 642, 220, 32, "Advance")
d.button("btn_shcancel", 900, 642, 120, 32, "Cancel load…")
d.button("btn_waybillview", 672, 682, 180, 28, "Preview waybill")
d.button("btn_waybill", 860, 682, 160, 28, "Waybill PDF…")
d.multi("ac_sh", 674, 720, 576, 56, "Form.shMessage")

# 5 distribution
e = p[4]
e.list("lb_centres", 216, 72, 300, 674, "Form.centres", "Form.centreItem", [("name", "Distribution site", 178), ("access", "Access", 62), ("open", "Open", 46)])
e.button("btn_newcentre", 216, 756, 180, 28, "Register a site…")
e.bound("tx_c", 528, 70, 736, 26, "Form.cTitle", 19, True)
e.multi("mu_c", 528, 100, 736, 36, "Form.cFacts", 12)
e.list("lb_recon", 528, 142, 736, 156, "Form.recon", "Form.reconItem", [("kit", "Relief package", 270), ("received", "Received", 110), ("distributed", "Handed out", 110), ("lost", "Lost", 90), ("stock", "In stock", 130)])
e.bound("tx_q", 528, 308, 500, 22, "Form.queueTitle", 13, True)
e.drop("dd_distkit", 1034, 306, 230, "Form.ddDistKit")
e.list("lb_queue", 528, 336, 736, 360, "Form.queue", "Form.queueItem", [("code", "Household", 110), ("members", "People", 70), ("flags", "Vulnerability", 440), ("points", "Points", 80)], multi=True, selected="Form.picked")
e.button("btn_top", 528, 706, 180, 28, "Select up to stock")
e.button("btn_distribute", 716, 706, 190, 28, "Record distribution")
e.button("btn_loss", 914, 706, 120, 28, "Report loss…")
e.button("btn_report", 1040, 706, 224, 28, "Accountability report PDF…")
e.multi("ac_dist", 528, 742, 736, 42, "Form.distMessage")

# 6 donors
f = p[5]
f.list("lb_donors", 216, 72, 340, 712, "Form.donors", "Form.donorItem", [("name", "Donor", 170), ("type", "Type", 80), ("givenText", "Given", 90)])
f.bound("tx_dn", 572, 70, 690, 26, "Form.dnTitle", 19, True)
for i, label_ in enumerate(["Given", "Households reached", "People", "Kit equivalents"]):
    x = 572 + i * 175
    f.rect(f"card_d{i+1}", x, 104, 165, 70)
    f.text(f"mu_d{i+1}", x + 12, 112, 150, 18, label_, 11)
    f.bound(f"tx_d{i+1}", x + 8, 132, 154, 32, f"Form.dnTile{i+1}", 21, True)
f.multi("mu_dfacts", 572, 182, 690, 34, "Form.dnFacts", 11)
f.rect("card_chart", 572, 222, 692, 232)
f.text("tx_hchart", 588, 232, 500, 20, "Where their kits reached households", 14, True)
f.pic("pic_donor", 598, 260, 640, 184, "Form.donorPic")
f.list("lb_gifts", 572, 466, 692, 244, "Form.gifts", "Form.giftItem", [("ref", "Gift", 76), ("date", "Date", 96), ("kind", "Kind", 60), ("amount", "Value", 100), ("note", "Note", 360)])
f.button("btn_impactview", 572, 720, 180, 28, "Preview impact report")
f.button("btn_impact", 760, 720, 180, 28, "Impact report PDF…")
f.multi("ac_donor", 950, 720, 312, 40, "Form.donorMessage")

# 7 search
g = p[6]
g.rect("card_filters", 216, 68, 1048, 116)
g.text("mu_fq", 232, 76, 120, 16, "Text", 11); g.field("in_q", 232, 96, 230, 20, "Form.q", placeholder="site, ref, item, donor, household")
g.text("mu_fk", 476, 76, 100, 16, "In", 11); g.drop("dd_kind", 476, 94, 130, "Form.ddKind")
g.text("mu_fs", 614, 76, 100, 16, "Status", 11); g.drop("dd_status", 614, 94, 130, "Form.ddStatus")
g.text("mu_fp", 752, 76, 100, 16, "Province", 11); g.drop("dd_province", 752, 94, 130, "Form.ddProvince")
g.text("mu_fu", 890, 76, 100, 16, "Urgency", 11); g.drop("dd_urgency", 890, 94, 122, "Form.ddUrgency")
g.button("btn_run", 1134, 94, 118, 28, "Search")
g.text("mu_fsv", 232, 126, 120, 16, "Saved searches", 11); g.drop("dd_saved", 232, 144, 230, "Form.ddSaved")
g.text("mu_fh", 476, 126, 120, 16, "Recent", 11); g.drop("dd_history", 476, 144, 210, "Form.ddHistory")
g.text("mu_ff", 696, 126, 90, 16, "From", 11); g.field("in_from", 696, 146, 90, 20, "Form.fromDate", "date")
g.text("mu_ft", 798, 126, 90, 16, "To", 11); g.field("in_to", 798, 146, 90, 20, "Form.toDate", "date")
g.button("btn_save", 902, 142, 130, 28, "Save search…")
g.button("btn_clear", 1038, 142, 80, 28, "Clear")
g.button("btn_export", 1124, 142, 128, 28, "Export CSV…")
g.bound("mu_count", 216, 192, 900, 18, "Form.resultCount", 12)
g.list("lb_results", 216, 214, 1048, 570, "Form.results", "Form.result", [("kind", "Kind", 90), ("title", "Record", 300), ("detail", "Context", 420), ("status", "Status", 120), ("when", "Date", 110)])

# 8 settings
h = p[7]
h.rect("card_pref", 216, 68, 430, 440)
h.text("tx_hpref", 232, 80, 300, 20, "Your preferences", 14, True)
for i, (label_, expr) in enumerate([("Appearance", "Form.ddAppearance"), ("Theme", "Form.ddTheme"), ("Accent", "Form.ddAccent"), ("List density", "Form.ddDensity"), ("Start on", "Form.ddLanding")]):
    h.text(f"mu_p{i}", 232, 116 + i * 34, 130, 18, label_, 12)
    h.drop(f"dd_pref{i}", 370, 112 + i * 34, 250, expr)
h.text("mu_po", 232, 290, 130, 18, "Your name", 12); h.field("in_operator", 372, 290, 244, 20, "Form.operator")
h.check("cb_map", 232, 324, 380, "Show the relief map on Operations", "Form.showMap")
h.check("cb_news", 232, 350, 380, "Show situation bulletins on Operations", "Form.showBulletins")
h.text("tx_hdemo", 232, 396, 390, 20, "Demonstration data", 14, True)
h.multi("mu_demo", 232, 420, 396, 34, '"Reset removes every business record, including yours, and reloads the synthetic operation."', 12)
h.button("btn_reset", 232, 464, 230, 28, "Reset demonstration data…")
h.rect("card_feeds", 658, 68, 606, 440)
h.text("tx_hfeed", 674, 80, 400, 20, "External information", 14, True)
h.list("lb_feeds", 668, 108, 588, 110, "Form.feeds", "Form.feedItem", [("name", "Source", 300), ("count", "Records", 90), ("at", "Retrieved", 190)])
h.button("btn_feed_wx", 672, 228, 180, 28, "Refresh weather")
h.button("btn_feed_osm", 858, 228, 200, 28, "Refresh road routes")
h.button("btn_feed_rw", 1064, 228, 188, 28, "Refresh bulletins")
h.text("mu_app", 674, 272, 200, 18, "ReliefWeb API appname", 12)
h.field("in_appname", 850, 272, 398, 20, "Form.appname", placeholder="optional: approved appname for API v2")
h.multi("ac_feed", 674, 306, 574, 80, "Form.feedMessage")
h.multi("mu_attr", 674, 394, 574, 100, '"Weather: Open-Meteo.com (CC BY 4.0). Routes and places: © OpenStreetMap contributors (ODbL), via the OSRM demo server and Nominatim. Bulletins: ReliefWeb (OCHA). Without a network the application keeps working on stored records."', 11)
h.text("tx_hdocs", 216, 522, 600, 20, "Issued documents — reprinted from the stored snapshot", 14, True)
h.list("lb_docs", 216, 548, 1048, 196, "Form.documents", "Form.documentItem", [("number", "Number", 140), ("type", "Type", 260), ("version", "Version", 90), ("date", "Issued", 200), ("by", "By", 300)])
h.button("btn_reprint", 216, 754, 160, 28, "Preview again")
h.button("btn_repdf", 384, 754, 160, 28, "Save as PDF…")

save("Shell", [p0] + p, 1280, 800, method="Form.onFormEvent(FORM Event)\n",
     events=["onLoad", "onUnload", "onClick", "onDoubleClick", "onSelectionChange", "onDataChange", "onCloseBox", "onTimer", "onActivate"])

# ---------------------------------------------------------------- dialogs
def dialog(name, title, height, rows, extra=None, width=440):
    n = Page()
    n.text("tx_h", 20, 16, width - 40, 24, title, 17, True)
    for i, (label_, kind, obj, expr, hint) in enumerate(rows):
        y = 56 + i * 34
        n.text(f"l{i}", 20, y + 3, 130, 18, label_)
        if kind == "drop": n.drop(obj, 160, y, width - 180, expr)
        else: n.field(obj, 162, y + 2, width - 184, 20, expr, hint)
    if extra: extra(n)
    n.button("btn_ok", width - 110, height - 46, 90, 28, "Save", action="accept", defaultButton=True)
    n.button("btn_no", width - 208, height - 46, 90, 28, "Cancel", action="cancel")
    save(name, [Page(), n], width, height, title, method="DLG_Event\n", events=["onLoad", "onClick", "onTimer"], rightMargin=20, bottomMargin=18)

dialog("NewRequest", "New relief request", 280, [("Site", "drop", "dd_centre", "Form.ddCentre", None), ("Package", "drop", "dd_kit", "Form.ddKit", None), ("Kits", "f", "in_kits", "Form.kits", "integer"), ("Urgency 1–5", "f", "in_urg", "Form.urgency", "integer"), ("Needed by", "f", "in_need", "Form.needed", "date")])
dialog("NewGift", "Receive donated goods", 280, [("Donor", "drop", "dd_donor", "Form.ddDonor", None), ("Warehouse", "drop", "dd_gwh", "Form.ddWh", None), ("Item", "drop", "dd_item", "Form.ddItem", None), ("Quantity", "f", "in_qty", "Form.qty", "integer"), ("Expiry date", "f", "in_exp", "Form.expiry", "date")])
def geo(n):
    n.button("btn_geocode", 160, 262, 220, 28, "Find on OpenStreetMap")
    n.multi("mu_found", 20, 298, 400, 50, "Form.found", 11)
dialog("NewCentre", "Register a distribution site", 400, [("Town or site", "f", "in_name", "Form.name", "text"), ("District", "f", "in_district", "Form.district", "text"), ("Province", "f", "in_province", "Form.province", "text"), ("Population", "f", "in_pop", "Form.population", "integer"), ("Latitude", "f", "in_lat", "Form.lat", "number"), ("Longitude", "f", "in_lon", "Form.lon", "number")], geo)
r = Page()
r.bound("tx_h", 20, 14, 600, 24, "Form.title", 17, True)
r.text("mu_h", 20, 42, 700, 18, "Correct the received quantity and give a reason for any shortage, then press Save.", 12)
r.list("lb_receive", 20, 66, 720, 180, "Form.lines", "Form.line", [("centre", "Site", 180), ("kit", "Package", 150), ("planned", "Loaded", 60), ("got", "Received", 70), ("reason", "Reason for shortage", 240)])
for col in r["lb_receive"]["columns"][3:]:
    col["enterable"] = True
r.button("btn_ok", 650, 260, 90, 28, "Save", action="accept")
r.button("btn_no", 552, 260, 90, 28, "Cancel", action="cancel")
save("Receive", [Page(), r], 760, 304, "Confirm delivery", method="DLG_Event\n", events=["onLoad", "onTimer"], rightMargin=20, bottomMargin=16)
print("forms written")
