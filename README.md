# PropNest Realty 360 — Salesforce DX Project

End-to-end residential real estate CRM, inventory management, dynamic pricing, site visit scheduling, milestone billing, and analytics platform built on **Salesforce Lightning Experience (API v68.0)**.

---

## Repository Structure

```text
propnest-realty-360/
├── force-app/main/default/
│   ├── classes/                # OOP PricingEngine, TriggerHandler, LeadScoringBatch, UnitGridController + Tests
│   ├── customMetadata/         # Payment_Plan__mdt (4 records) & Price_Rule__mdt (4 records)
│   ├── dashboards/             # PropNest_Sales_Command_Centre (Dynamic Dashboard)
│   ├── flows/                  # 9 Before-Save, After-Save, Screen, & Scheduled Flows
│   ├── lwc/unitAvailabilityGrid/ # LWC Unit Grid + Jest test
│   ├── objects/                # Custom Objects, Standard Object Customizations, Formulas, Roll-ups, VRs
│   ├── permissionsets/         # Sales_Core, Sales_Management, Site_Visit_Coordination, Inventory_Management
│   ├── permissionsetgroups/    # Sales_Manager
│   ├── profiles/               # PropNest Base, PropNest Platform Base, Admin FLS
│   ├── reportTypes/            # 5 Custom Report Types
│   ├── reports/                # PropNest_Sales_Ops folder + Reports R1–R10
│   ├── roles/                  # Multi-state Role Hierarchy
│   ├── settings/               # Forecasting.settings-meta.xml
│   ├── sharingRules/           # High-value criteria sharing & Karnataka site-visit owner sharing
│   └── workflows/              # Approval alert & field updates
├── data/                       # Seed CSVs: projects.csv (3), units.csv (120), leads.csv (100)
├── docs/                       # Solution_Design.md, automation_inventory.md, design_notes.md, UAT_Script.md, Demo_Script.md
├── scripts/apex/               # seedCatalog.apex, seedLeads.apex
├── web/web-to-lead.html        # Web-to-Lead capture form
├── .gitignore                  # Ignores .sf/, .sfdx/, node_modules/, coverage/, logs
└── sfdx-project.json           # SFDX manifest (sourceApiVersion: 68.0)
```

---

## Prerequisites

- **Salesforce CLI (`sf`):** `npm install -g @salesforce/cli` (or native installer)
- **Node.js (v18+):** Required for LWC Jest unit tests and ESLint/Prettier checks
- **Visual Studio Code** with **Salesforce Extension Pack**
- A **Salesforce Developer Edition** org with **My Domain** enabled

---

## Primary Org Setup, Build & Test

1. **Install Node dependencies (for LWC Jest & linting):**
   ```powershell
   npm install
   ```
2. **Authorize your org (replace alias if needed):**
   ```powershell
   sf org login web --alias MyOrg --set-default
   ```
3. **Deploy metadata:**
   ```powershell
   sf project deploy start --source-dir force-app/main/default --wait 10
   ```
4. **Run all Apex tests with code coverage:**
   ```powershell
   sf apex run test --code-coverage --result-format human --wait 20
   ```
5. **Run LWC Jest unit tests:**
   ```powershell
   npm run test:unit
   ```
6. **Verify storage usage stays under Developer Edition 5 MB limit:**
   ```powershell
   sf org list limits
   ```

---

## Deploying to a Second Developer Edition Org (`propnest-dev2`)

Because Developer Edition orgs do not include sandboxes, replicate the full build into a second Developer Edition org using the Salesforce CLI:

1. **Authenticate the second Developer Edition org:**
   ```powershell
   sf org login web --alias propnest-dev2
   ```
2. **Deploy all project metadata to `propnest-dev2`:**
   ```powershell
   sf project deploy start --target-org propnest-dev2 --source-dir force-app/main/default --wait 20
   ```
3. **Run the complete Apex test suite in `propnest-dev2`:**
   ```powershell
   sf apex run test --target-org propnest-dev2 --code-coverage --result-format human --wait 20
   ```
4. **Confirm org data storage limit (< 5 MB):**
   ```powershell
   sf org list limits --target-org propnest-dev2
   ```

---

## Manual Post-Deploy Setup Steps (New / Second DE Org)

Complete these org-specific and runtime setup tasks in **Setup** after `sf project deploy start`:

1. **Create Test Users & Assign Licences / Permission Sets / Roles:**
   - **Admin User (Owner):** Assign Role `Sales Director`; check **Allow Forecasting**; ensure `Bypass Validation` custom permission is only assigned temporarily during data loads.
   - **Test User A (`Salesforce` licence):** Profile `PropNest Base`, Role `Karnataka Sales Manager`, assign Permission Set Group `Sales Manager` (`Sales_Manager`), check **Allow Forecasting**, and set Test User A as the Step 1 approver on `Opportunity.Discount_Approval` if user username differs in the new org.
   - **Test User B (`Salesforce Platform` licence):** Profile `PropNest Platform Base`, Role `Karnataka Site Visit Coordinator`, assign Permission Set `Site_Visit_Coordination`.
   - **Test User C (`Salesforce Platform` licence):** Profile `PropNest Platform Base`, Role `Maharashtra Site Visit Coordinator`, assign Permission Set `Inventory_Management`.
2. **Seed Catalog & Sample Data:**
   - Run `sf apex run --file scripts/apex/seedCatalog.apex --target-org propnest-dev2` to activate the Standard Price Book, create `Channel Partner Price Book`, and seed the 4 Products & Price Book Entries.
   - Assign `Bypass_Validation` temporarily to your admin user, import `data/projects.csv`, `data/units.csv`, and `data/leads.csv` via Data Loader / `sf data import`, then **remove `Bypass_Validation`**.
3. **Verify Web-to-Lead & Queues:**
   - Enable **Web-to-Lead** in Setup, update `oid` in [`web/web-to-lead.html`](web/web-to-lead.html) with the target Org ID (`00D...`), and confirm `PropNest_Lead_Assignment` and `PropNest_Lead_Auto_Response` rules are **Active**.
4. **Schedule Nightly Lead Scoring Apex Job:**
   - In Anonymous Apex (`sf apex run --target-org propnest-dev2`), schedule `LeadScoringScheduler` at 01:00 IST:
     ```apex
     System.schedule('PropNest Nightly Lead Scoring', '0 0 1 * * ?', new LeadScoringScheduler());
     ```
5. **Configure Reports Subscription & Collaborative Forecasts:**
   - Open **Reports → `PropNest Sales Ops` → `R4 Collections Ageing` → Subscribe**: schedule Weekly, **Monday at 09:00 AM IST**, sent to Sales Managers / Regional Heads.
   - Load 3 months of `ForecastingQuota` records via Data Loader, then open the **Forecasts** tab to enter one manager adjustment with an explanatory note.
   - Open **Dashboards → `PropNest Sales Command Centre` → Edit → Properties** and verify **View Dashboard As** is set to **The dashboard viewer** (Dynamic Dashboard).
6. **Confirm Utility Bar Screen Flow:**
   - In **Setup → App Manager → PropNest Sales App**, verify `Flow_Book_Site_Visit` is added to the Utility Bar (or opened via Quick Action) and test both Entry Modes.
