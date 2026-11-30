# Thermal printer device test — 24 November 2026

## Updated receipt template

The 58mm/80mm layout now uses full-width medicine names, separate batch/expiry
details, aligned quantity/rate/amount rows, MRP and GST per item, and a prominent
total. Long store names, invoice numbers and batch identifiers wrap rather than
competing for narrow columns. Test slips use the same template as real invoices
and clearly say `TEST PRINT - DO NOT PAY`.

Nine thermal layout and existing thermal tests passed. An updated audit APK was
built and installed, and the new two-item sample was sent to the paired 58mm
printer. The app reported `Professional test slip printed successfully!` and its
log confirmed connection. Evidence: `.adb-audit/thermal_new_template.png` and
`.adb-audit/thermal-new-template-logcat.txt`. Physical confirmation of this updated
layout was confirmed clear by the user. At their request, the separate shop-name
text below the logo was then removed; a text-name fallback remains only when the
logo cannot load. All ten thermal tests pass with that adjustment.

## Earlier hardware verification

Tested through ADB on the Redmi 8, using the separate `PharmaBilling Test`
installation (`com.pharmabilling.pharmabilling_mobile.audit`).

| Check | Result |
| --- | --- |
| Bluetooth enabled and printer configured | Passed |
| Saved printer | Thermal Printer, AB:0A:20:24:43:1D |
| Paper setting | 58mm |
| First test receipt | App reported success; user confirmed clear logo, text and UPI QR |
| Printer retained after force-stop and restart | Passed; saved MAC and paper width persisted |
| Automatic reconnect | Log recorded `result status connect: true` |
| Second test receipt after restart | User confirmed it printed clearly |
| Thermal software regression tests | All four passed |

Evidence is saved locally under `.adb-audit/`, including
`thermal_test_result.png`, `thermal-logcat.txt`,
`thermal_reconnect_final.png`, and `thermal-reconnect-logcat.txt`.

The second UI snapshot was captured while printing was still in progress; final
success is supported by the connection log and the user's paper-output confirmation.

This verifies 58mm test-slip printing and reconnection. It does not establish
80mm hardware compatibility, actual UPI payment processing/QR scan reliability,
or checkout-triggered invoice printing. The original pharmacy app's database was
not used for these tests.
