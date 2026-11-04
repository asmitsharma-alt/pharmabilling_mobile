# PharmaBilling Mobile

> **Next-generation offline-first retail pharmacy management & thermal POS system built with Flutter.**

Designed specifically for Indian retail pharmacies, chemists, and medical stores. PharmaBilling Mobile provides lightning-fast counter billing, multi-batch expiry tracking, drug schedule compliance, automated database backups, and hardware-grade Bluetooth ESC/POS thermal printing with dynamic UPI QR codes.

---

## Key Features

### 1. Counter POS & Rapid Billing
- **Sub-second Checkout:** Instant medicine search by trade name, generic composition, or rack location.
- **Auto-Batch Allocation:** Automatically picks the earliest-expiring batch (FIFO) to prevent store expiry losses.
- **Patient & Doctor Tracking:** Record patient name, phone number, and prescribing physician for schedule drug compliance.
- **Flexible Discounts & Modes:** Line-item or bill-level discounts with Cash, UPI, and Card reconciliation.

### 2. High-Performance Thermal Printing (ESC/POS)
- **Engineered for 2-Inch (58mm) & 3-Inch (80mm) Rolls:** Carefully calibrated column layouts with 2-tier item typography to eliminate awkward character wrapping on 384-dot / 576-dot print heads.
- **Monochrome Raster Logo Printing:** High-contrast binary rasterization (`GS v 0`) prints store branding cleanly on any 203 DPI thermal printer without anti-aliasing fuzz.
- **Dynamic NPCI UPI QR Codes:** Pure-Dart raster QR generation encodes `upi://pay?pa=...&am={netTotal}&cu=INR` directly as bitmap data. Bypasses budget printer firmware limitations and scans instantly on GPay, PhonePe, Paytm, and BHIM with locked payment amounts.
- **Dual Format Support:** Seamless toggle between 58mm compact slips and 80mm full-width receipts.

### 3. A4 Digital PDF Invoices
- Generate GST-compliant Tax Invoices in A4 format on demand.
- Full tax breakdown (CGST, SGST, IGST), store license numbers (D.L. No., GSTIN), and terms of sale.
- Direct sharing via WhatsApp, Email, or printing to Wi-Fi / Mopria printers.

### 4. Comprehensive Inventory & Expiry Tracking
- **Multi-Batch Management:** Track multiple batches per SKU with independent purchase rates, MRP, selling rates, and stock counts.
- **Schedule Badges:** Visual indicators for Schedule H, Schedule H1, Schedule X, and Narcotics to adhere to drug dispensing regulations.
- **Expiry Warnings:** Highlight expired and near-expiry batches (30/60/90 days threshold).
- **Rack / Shelf Locator:** Locate medicines quickly in physical shelves.

### 5. Sales Register & Financial Reports
- Daily, monthly, and custom date range sales summaries.
- Breakdown of Cash vs. UPI collections for end-of-day cash drawer balancing.
- Item-wise sales frequency and profit margin estimation.

### 6. Offline-First & Data Sovereignty
- Zero cloud dependency — all records reside in a fast local SQLite database (`sqflite`).
- **One-Click Backup & Restore:** Export complete database backups to external storage or cloud drive and restore on any device seamlessly.

---

## Architecture & Codebase Layout

```
lib/
├── main.dart                          # Application entry point & service initialization
├── core/
│   └── theme/
│       └── app_theme.dart             # Modern Material 3 theme & typography
├── data/
│   ├── database/
│   │   └── database_helper.dart       # SQLite migrations, schema definitions, and DAOs
│   ├── models/
│   │   ├── invoice.dart               # Invoice & InvoiceItem data entities
│   │   ├── medicine.dart              # Medicine, Batch, and Schedule Drug models
│   │   └── settings.dart              # Store profile, printer MAC, and tax preferences
│   └── services/
│       ├── backup_service.dart        # Database export/import and snapshot engine
│       ├── pdf_invoice_service.dart   # A4 PDF invoice generator via 'pdf' package
│       └── thermal_printer_service.dart# ESC/POS byte generator, raster logo & UPI QR engine
└── presentation/
    ├── billing/                       # Counter POS checkout & cart management
    ├── home/                          # Root navigation & shell
    ├── inventory/                     # Medicine catalogue, stock addition & batch edit
    ├── invoices/                      # Invoice ledger, reprint & thermal dispatch
    ├── registers/                     # Daily sales register & analytics reports
    ├── settings/                      # Store setup, Bluetooth thermal printer pairing
    └── widgets/                       # Reusable UI components (Schedule badges, haptic buttons)
```

---

## Tech Stack & Dependencies

| Layer | Package / Technology | Description |
|---|---|---|
| **Core** | Flutter 3.x / Dart 3.x | Cross-platform client framework |
| **Database** | `sqflite: ^2.4.2` | Local relational storage |
| **Bluetooth Thermal** | `blue_thermal_printer: ^1.2.4` | Serial port profile communication |
| **Raster Graphics** | `image: ^4.1.2` | Monochrome thresholding & raster bit-mapping |
| **QR Generation** | `qr: ^3.0.2` | Pure Dart NPCI UPI matrix generation |
| **PDF Reporting** | `pdf: ^3.11.3`, `printing: ^5.14.2` | Standard vector A4 document compilation |
| **Permissions** | `permission_handler: ^11.4.0` | Runtime Bluetooth & Storage permissions |

---

## Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>= 3.0.0`)
- Android Studio / Android SDK (API Level 21+)
- Android device or emulator with Bluetooth support

### Installation
1. Clone the repository:
   ```bash
   git clone <repo-url>
   cd pharmabilling_mobile
   ```

2. Install dependencies:
   ```bash
   flutter pub get
   ```

3. Run automated tests:
   ```bash
   flutter test
   ```

4. Build and install on connected Android device:
   ```bash
   flutter run
   ```
   Or assemble a release APK:
   ```bash
   flutter build apk --release
   ```

---

## Thermal Printer Setup Guide

1. **Power on** your 58mm or 80mm Bluetooth thermal printer.
2. In your Android device settings, pair the printer via Bluetooth (PIN is typically `0000` or `1234`).
3. Open **PharmaBilling Mobile** → Navigate to **Settings** (`⚙️`).
4. Under **Thermal Printer Settings**:
   - Tap **Select Printer** and choose your paired device.
   - Select **58mm (2-inch)** or **80mm (3-inch)** roll width.
   - Enter your **UPI VPA / ID** (e.g., `store@upi`) to enable dynamic QR codes.
   - Tap **Print Test Slip** to verify raster logo rendering, alignment, and QR scanning.

---

## License

Proprietary — All rights reserved. Built for private pharmacy operations.
