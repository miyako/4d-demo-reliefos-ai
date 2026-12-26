# Review against the 4D skills

After the first release, the project was checked against the 4D agent skills in `miyako/skills` (commit `d58e1e6`, 2026-12-25). The first build had opened only the start of a few of them. Three read-only reviews read the applicable skills; the fixes were then made in one pass.

## Skills checked

`4dorda`, `4dcatalog`, `4dmandatory`, `4dproject`, `4dstartup`, `4dmethods`, `4dsettings`, `4dcomponents`, `demo-shareable-repo`, `demo-sample-data`, `4dform` (with its object, layout and printing references), `4dcss`, `polish-ui-pass`, `4dlocalise`, `4dlang` (including `pitfalls.md`), `4dlsp`, `4dcli`, `4dmodernise`, `4dcompile-errors`, `4dtools` (tool locations only; nothing was downloaded or installed).

Checks run: `check-syntax` and `validate` of the LSP bridge over all `.4dm` files (before the fixes), DTD validation of the catalog, JSON-schema validation of all forms with `boon` (after the fixes), compile, tests.

## Fixed

**Defects**

| Defect | Effect |
|---|---|
| Registering a site saved the record but reported failure | A retry created a duplicate |
| Reset confirmation had its buttons swapped | By the skill's rule, pressing Esc erased all data |
| `test.sh` relied on the tool4d exit status, which `QUIT 4D` does not set | A failing test run still "passed" |
| Errors raised during tests were only logged | A skipped check left the run green |
| `Num()` applied to JSON nulls | A partial API answer raised an error |
| A geocoded place filled district and province wrongly | Wrong address on a new site |
| Reference padding overflowed past 9999 (and sites past 99) | Unreadable references |
| No guard when no allocation run or unspent cash gift existed | Meaningless dialog or error |
| `compatibilityVersion` named 21 R3 instead of 21 LTS | Contradicted the stated requirement |
| One form failed the form schema | |
| One list box was never themed and ignored density | |
| List columns clipped with no scroll bar | Unreadable columns |
| Printed column header clipped ("Handed ou") | |
| Empty date fields showed `00/00/00` | |

**Conventions and smaller items:** geocoding runs in a worker instead of blocking the dialog; the feed worker always reports back; locked-record failures of `drop()` are checked; utility methods are invisible; menus use 4D's `:xliff:` titles and forms name the menu bar; print forms are pinned to the light scheme; print preview sets A4 and clears a previous PDF destination; continuation pages repeat the table header and figures keep their heading; the coverage chart is capped at 21 rows; runtime colours are re-applied when the window is activated after an OS appearance change; single-line inputs declare `multiline: no`; dropdowns are 28 px; `.gitignore` carries the canonical entries; search says when households are truncated and takes them in order; shipment stops are listed in visiting order and lot-trace destinations by shipment; unused code removed; `capture.sh` stays in the background, stops its own 4D on timeout and fails on logged errors.

Six regression checks and one set-up check were added for these and one for geocoded addresses (75 → 83 tests; a later check for stop order makes 84).

## Deliberately left

| Item | Reason |
|---|---|
| Capture harness committed and wired into the shell (`demo-shareable-repo`) | The assignment asks for runtime evidence that can be reproduced |
| "Work time and tokens" in the README (`demo-shareable-repo`) | Requested by the owner |
| No XLIFF localisation; seed text in English | English-only application |
| Singular table names | Renaming touches every class and query for no behaviour change |
| Sidebar built from text plus transparent buttons; no style sheets or classes | Needed for run-time themes and accent colour |
| No object methods, explicit entry order, or Return key on Search | Form-method dispatch is valid; not changed |
| Entry dialogs validate after closing; Receive has no default button | Needs a dialog redesign |
| `APP_Start` uses `New process` to host the dialog | Follows `4dstartup` |
| Catalog journaling off, `roles.json` empty, no `dependencies.json` | Demonstration database without components or users |
| Controller properties typed `Variant` | No behaviour change |
| Skills not added as an `.agents` submodule | Not requested |
| Ellipsis kept on every list column, not only long-text ones (`listbox.md`) | Columns now fit their list; an ellipsis shows a long value was cut instead of clipping it silently |
| Printed forms declare `detailScreen` as destination | They print correctly; no observed effect |
| Reset message gives no record counts (`demo-sample-data`); README gives no disk-space figure | Cosmetic |
| Save-file dialogs pass a suggested folder as well as a name | Only the name is carried by 4D; harmless |

## Skill statements that did not match 4D 21.3 (not edited)

- `4dorda/references/queries.md`: a placeholder such as `:1` can be reused; the skill says it cannot.
- `4dlang/references/pitfalls.md`: a trailing `\` does continue a line; `$names[$i-1]` returned element `$i-1`; a comment above `#DECLARE` is accepted (interpreted mode).
- `4dcli`: does not say that `QUIT 4D(n)` sets no process exit status.
- `4dcss/references/dark-mode.md`: `On Clicked` on a picture input did not stop these forms opening.

Where `demo-sample-data` says regeneration drops existing records and `demo-shareable-repo` says to keep screenshot harnesses out, the assignment (`INSTRUCTIONS.md`) was followed instead.

## Not verified

No mouse or keyboard testing was done. In particular these fixes have not been exercised by hand: the reset confirmation and Esc, print preview, the menu bar, re-theming on an OS appearance switch, the "order the gap" and "decision PDF" guards, and clicking *Find on OpenStreetMap* (the worker round trip behind it ran in the capture).
