# App audit — 14 November 2026

Reviewed the Flutter application, SQLite schema and migrations, checkout, inventory,
invoice history, reports, backup/restore, PDF generation, thermal printing, and
Android configuration. Used the existing Graphify graph to locate related code,
then refreshed its structural extraction after the changes.

## Fixes

- Checkout now checks batch identity, expiry and available stock inside the same
  transaction that saves the invoice. Insufficient stock rolls back the complete
  sale instead of silently clamping inventory to zero.
- Duplicate checkout submissions are blocked while saving or printing. Printing
  errors after a successful save tell the user to reprint from invoice history.
- Invalid, negative, non-finite and fractional stock quantities are rejected.
  The current inventory model stores whole units; fractional dispensing needs a
  consistent stock-unit model before it can be supported safely.
- Expired batches are excluded from POS results. Expiry-month stock remains valid
  until the next month, consistently across inventory and expiry reports.
- Invoice line items retain batch IDs and the medicine schedule at the time of
  sale. Schedule reports survive deletion of the medicine catalogue entry.
- Schema version 3 migrates existing data and enables foreign-key enforcement.
  Settings columns are added through a migration instead of swallowed ALTER errors
  on every database open. Concurrent callers share database initialization.
- Invoice numbering uses the highest existing daily sequence, so gaps no longer
  cause duplicate invoice numbers.
- Backup restore validates SQLite integrity, version and required columns before
  replacement. Failed replacement/open restores the previous database. A successful
  restore retains the previous database as an app-private recovery snapshot.
- Backup saving uses the system file picker rather than writing directly into
  Android's restricted Downloads directory. Busy WAL checkpoints fail explicitly.
- Returning to tabs refreshes inventory, invoices, reports and billing settings.
  Restoring a database resets the old billing cart. Stale search results cannot
  overwrite a newer search.
- Batch forms report invalid input; editing a batch retains its purchase rate.
  Inventory and POS searches include rack location.
- Long invoices use multiple A4 pages. Thermal QR bitmaps respect requested width
  and include a four-module quiet zone.
- Disposed text and tab controllers, guarded asynchronous context use, updated
  deprecated radio controls, and constrained long pill-button labels.

## Validation

- `flutter analyze --no-pub`: no issues found.
- `flutter test --no-pub`: 23 tests passed, including 12 SQLite regression tests,
  a 100-item multipage PDF test, and thermal QR sizing checks.
- `git diff --check`: passed.
- `flutter build apk --debug --no-pub`: stopped after more than ten minutes in
  Gradle/tooling and dependency preparation. No completed build result; APK/native
  compilation remains unverified. The older APK already present in `build/` was
  not regenerated and must not be used as evidence for these changes.

Graphify outputs: [interactive graph](graphify-out/graph.html) and
[graph report](graphify-out/GRAPH_REPORT.md), with 548 nodes and 635 edges.
The graph reports two self-loop edges, no dangling/missing endpoint edges, and
no duplicate edges. Its parser partially extracted one Linux runner header and
does not classify 46 files, including XML and platform configuration formats.
Graph extraction is a navigation aid, not proof of application correctness.

## Remaining verification and limitations

- No Android device or emulator was connected. Bluetooth pairing, physical thermal
  printing, system file dialogs, UPI app scanning, and on-device navigation need a
  device smoke test. iOS builds require a macOS environment.
- PDF generation still uses the existing built-in Helvetica fonts. The PDF library
  warns that these fonts do not provide full Unicode support; multilingual names
  require bundled fonts and further rendering checks.
- Existing invoices whose medicine was deleted before migration cannot have their
  original schedule category reconstructed reliably.
- Android release configuration currently uses the debug signing key. Production
  release signing was not configured or changed during this audit.
- This review does not certify tax/drug-law compliance or guarantee absence of all
  bugs. No live store database was opened or modified by the tests.
