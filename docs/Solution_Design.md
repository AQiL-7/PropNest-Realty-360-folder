# Solution Design Document — PropNest Realty 360

**Version:** 1.0  
**Platform:** Salesforce Lightning Experience (API v68.0)  
**Target Org (Primary):** `MyOrg` (`shaikaqilhussain.0212a209ac4c@agentforce.com`, Org ID `00Dg700000JGcMXEA1`)  
**Currency:** Indian Rupee (`INR` / `₹`)  

---

## 1. Business Context & Objectives

**PropNest Realty 360** is a residential real-estate developer managing multi-city luxury and mid-segment housing developments across Maharashtra (Mumbai), Karnataka (Bengaluru), and Telangana (Hyderabad), plus an NRI sales desk serving buyers in the United States and United Arab Emirates.

### Core Business Challenges Addressed
1. **Fragmented Lead Capture & Routing:** Enquiries arriving via web forms and channel partners must be deduplicated, auto-responded to immediately, routed cleanly by geography/NRI residency, and scored nightly so executives prioritize high-fit buyers.
2. **Inventory & Double-Booking Control:** Apartment units across towers and floors share dynamic list pricing (`Base Rate + Floor Rise`). Two sales executives must never hold or book the same unit simultaneously.
3. **Standardized Pricing & Margin Governance:** Location premiums, early-bird discounts, negotiated discounts, and GST rules must be evaluated consistently without hard-coded Apex numbers, and discounts above 5% / 10% require multi-tier management sign-off.
4. **Site Visit Coordination Without Exposing Sensitive Financials:** Field coordinators need mobile-ready site visit scheduling and unit tracking without viewing unit list prices, base rates, floor rises, or partner commission percentages.
5. **Milestone Billing, Collections & Executive Visibility:** Bookings must automatically generate instalment schedules, track overdue milestones with daily reminders, and roll up into live reports, Collaborative Forecasts, and a dynamic executive dashboard.

---

## 2. Developer Edition Licence Plan & User Personas

Developer Edition orgs include **2 full `Salesforce` licences** and **3 `Salesforce Platform` licences** (`5 MB` Data Storage, `20 MB` File Storage). Users are mapped cleanly to fit these exact limits:

| User Slot | Role in Hierarchy | Salesforce Licence | Profile | Permission Sets / PSG | Business Persona |
| --- | --- | --- | --- | --- | --- |
| **System Admin (Owner)** | `Sales Director` (`Sales_Director`) | `Salesforce` | `System Administrator` | Admin + Forecast Manager | Executive Sponsor, Approval Step 2 (`>10%`), Forecast Director |
| **Test User A** | `Karnataka Sales Manager` (`Karnataka_Sales_Manager`) | `Salesforce` | `PropNest Base` | PSG `Sales Manager` (`Sales_Core` + `Sales_Management`) | Regional Manager, Approval Step 1 (`>5%`), Forecast User |
| **Test User B** | `Karnataka Site Visit Coordinator` (`Karnataka_Site_Visit_Coordinator`) | `Salesforce Platform` | `PropNest Platform Base` | `Site_Visit_Coordination` | Field Site Visit Coordinator (no Opp/Lead access, hidden pricing FLS) |
| **Test User C** | `Maharashtra Site Visit Coordinator` *(or Inventory Exec)* | `Salesforce Platform` | `PropNest Platform Base` | `Inventory_Management` | Project & Unit Inventory Specialist (creates/updates Projects & Units) |

---

## 3. Entity-Relationship Diagram (ERD)

> **Schema Builder Export Note:** Open **Setup → Schema Builder**, select all 10 PropNest objects (`Account`, `Contact`, `Lead`, `Opportunity`, `Quote`, `Project__c`, `Unit__c`, `Site_Visit__c`, `Units_Shown__c`, `Payment_Milestone__c`), arrange cleanly, and export/screenshot alongside the diagram below.

```mermaid
erDiagram
    Project__c ||--o{ Unit__c : "Units__r (Master-Detail)"
    Project__c ||--o{ Lead : "Preferred_Project__c (Lookup)"
    Project__c ||--o{ Opportunity : "Project__c (Lookup)"
    Project__c ||--o{ Site_Visit__c : "Project__c (Lookup)"
    User ||--o{ Project__c : "Project_Manager__c (Lookup)"

    Account ||--o{ Contact : "AccountId (Lookup)"
    Account ||--o{ Opportunity : "AccountId (Buyer)"
    Account ||--o{ Opportunity : "Channel_Partner__c (Lookup)"

    Opportunity ||--o{ Quote : "OpportunityId (Master-Detail)"
    Opportunity ||--o{ Payment_Milestone__c : "Payment_Milestones__r (Master-Detail)"
    Opportunity ||--o{ Site_Visit__c : "Site_Visits__r (Lookup)"
    Unit__c ||--o{ Opportunity : "Unit__c (Lookup)"

    Site_Visit__c ||--o{ Units_Shown__c : "Units_Shown__r (Primary Master-Detail)"
    Unit__c ||--o{ Units_Shown__c : "Unit__c (Secondary Master-Detail)"
```

### Key Relationship Design Decisions
- **`Unit__c → Project__c` (Master-Detail):** Enables declarative roll-ups (`Total_Units__c`, `Available_Units__c`, `Sold_Units__c`) and inherits `ControlledByParent` sharing.
- **`Payment_Milestone__c → Opportunity` (Master-Detail):** Enables `Total_Paid__c` roll-up and cascade cleanup when an Opportunity is deleted.
- **`Units_Shown__c → Site_Visit__c` (Primary MD) & `Unit__c` (Secondary MD):** Models many-to-many showings while staying within Salesforce's 3-level Master-Detail ceiling (`Project__c` → `Unit__c` → `Units_Shown__c`).
- **`Site_Visit__c → Opportunity` (Lookup, NOT Master-Detail):** Test User B uses a `Salesforce Platform` licence, which cannot read standard `Opportunity` records. A Master-Detail child would inherit sharing (`ControlledByParent`) and lock Platform coordinators out of Site Visits.

---

## 4. Object & Field Dictionary

### Standard Objects (Customizations)

| Object | Key Custom / Standard Fields | Type / Rule | Purpose |
| --- | --- | --- | --- |
| **Account** | Record Types: `Buyer`, `Channel_Partner`; `Partner_Code__c`, `Commission_Percent__c` | Unique Ext ID; Percent | Separates direct buyers from channel partners; commission % restricted to `Sales_Management`. |
| **Contact** | Standard fields | Standard | Buyer / broker points of contact. |
| **Lead** | `Budget__c`, `Preferred_Configuration__c`, `Country_of_Residence__c`, `Buyer_Type__c`, `Routing_State__c`, `Preferred_Project__c`, `Lead_Age_Days__c` | Currency, Picklist, Lookup, Formula (`TODAY() - DATEVALUE(CreatedDate)`) | Captures buyer preferences, NRI country, auto-populated routing state, and lead age. |
| **Opportunity** | Record Types: `Direct_Sale`, `Channel_Partner_Sale`; `Project__c`, `Unit__c`, `Channel_Partner__c`, `Preferred_Configuration__c`, `Budget__c`, `Discount_Percent__c`, `Discount_Approved__c`, `Booking_Date__c`, `Final_Price__c`, `Fully_Paid__c`, `Total_Paid__c`, `Balance_Due__c`, `Deal_Amount_Numeric__c` | Lookups, Percent, Checkbox, Roll-up Summary, Formulas | Tracks full sales pipeline (`Enquiry` → `Closed Won`/`Lost`); `Unit__c` filter is Optional; `Channel_Partner__c` filter is Required. |
| **Quote** | Standard fields | Standard | Generates customer cost-sheet PDFs synced to Opportunity. |

### Custom Objects & Custom Metadata / Settings

| Object | API Name | Key Fields | Purpose |
| --- | --- | --- | --- |
| **Project** | `Project__c` | `RERA_Registration_Number__c` (Unique Ext ID), `Country__c` → `State__c`, `Base_Rate_per_Sq_Ft__c`, `Floor_Rise_per_Sq_Ft__c`, `Launch_Date__c`, `Possession_Date__c`, `Status__c`, `Project_Manager__c`, `Total_Units__c`, `Available_Units__c`, `Sold_Units__c`, `Percent_Sold__c` | Master property development record with live inventory roll-ups. |
| **Unit** | `Unit__c` | `Project__c` (MD), `Unit_Code__c` (Unique Ext ID), `Tower__c`, `Floor__c`, `Configuration__c`, `Carpet_Area_in_sq_ft__c`, `Facing__c`, `Status__c`, `Blocked_Until__c`, `List_Price__c` (`Carpet Area * (Base Rate + Floor Rise * MAX(Floor - 4, 0))`) | Individual apartment inventory with live computed list price and hold expiry date. |
| **Site Visit** | `Site_Visit__c` | Auto-number `SV-{00000}`, `Visit_Date_Time__c`, `Status__c`, `Interest_Level__c`, `Pickup_Required__c`, `Pickup_Address__c`, `Visitor_Feedback__c`, `Opportunity__c`, `Project__c`, `Units_Shown_Count__c` (Roll-up COUNT) | Schedules and records customer property tours. |
| **Units Shown** | `Units_Shown__c` | Auto-number `SHW-{00000}`, `Site_Visit__c` (MD 0), `Unit__c` (MD 1), `Buyer_Reaction__c`, `Notes__c` | Junction tracking individual units inspected during a visit. |
| **Payment Milestone** | `Payment_Milestone__c` | Auto-number `PM-{00000}`, `Opportunity__c` (MD), `Milestone__c`, `Percentage__c`, `Amount__c`, `Due_Date__c`, `Paid_Date__c`, `Status__c`, `Days_Overdue__c` (Formula) | Tracks Booking (10%), Agreement (20%), Structure Completion (40%), Possession (30%) instalments. |
| **Payment Plan (CMT)** | `Payment_Plan__mdt` | `Milestone__c`, `Percentage__c`, `Due_Days_Offset__c`, `Sort_Order__c`, `Is_Active__c` | Stores default 10% / 20% / 40% / 30% instalment schedule without hard-coding. |
| **Price Rule (CMT)** | `Price_Rule__mdt` | `Rule_Class__c`, `Sort_Order__c`, `Percentage__c`, `Secondary_Percentage__c`, `Condition_Values__c`, `Is_Active__c` | Drives ordered OOP pricing rules (`LocationPremiumRule`, `EarlyBirdDiscountRule`, `NegotiatedDiscountRule`, `GstRule`). |
| **Trigger Settings (CS)** | `Trigger_Settings__c` | `Opportunity_Trigger_Enabled__c` (Hierarchy Checkbox, default `true`) | Emergency/data-load kill switch for `OpportunityTrigger`. |

---

## 5. Security Matrix

### Profiles & Permission Sets (Object CRUD Matrix)

| Object | `Sales_Core` (`Salesforce`) | `Sales_Management` (`Salesforce`) | `Site_Visit_Coordination` (`Platform`) | `Inventory_Management` (`Platform`) |
| --- | --- | --- | --- | --- |
| `Account` | C, R, E | R, E | — | — |
| `Contact` | C, R, E | — | — | — |
| `Lead` | C, R, E | — | — | — |
| `Opportunity` | C, R, E, D | — | — | — |
| `Payment_Milestone__c` | C, R, E | — | — | — |
| `Project__c` | R | — | R | C, R, E |
| `Unit__c` | R | — | R | C, R, E |
| `Site_Visit__c` | C, R, E | — | C, R, E | R |
| `Units_Shown__c` | R | — | C, R, E | R |

- **Permission Set Group:** `Sales_Manager` (`Sales Manager`) combines `Sales_Core` + `Sales_Management`.
- **Field-Level Security (FLS):**
  - `Site_Visit_Coordination` hides `Unit__c.List_Price__c`, `Project__c.Base_Rate_per_Sq_Ft__c`, and `Project__c.Floor_Rise_per_Sq_Ft__c`.
  - `Account.Commission_Percent__c` is granted solely via `Sales_Management`.
- **Custom Permission:** `Bypass_Validation` disables `VR-01` through `VR-05` for admins/migration loads.

### Organization-Wide Defaults (OWD), Roles & Sharing Rules
- **OWD:**
  - `Account`, `Contact`, `Lead`, `Opportunity`, `Case` = `Private`
  - `Project__c`, `Site_Visit__c` = `Public Read Only`
  - `Unit__c`, `Units_Shown__c`, `Payment_Milestone__c` = `Controlled by Parent`
- **Role Hierarchy:** `Sales_Director` > `Regional_Head_{Maharashtra|Karnataka|Telangana|NRI_Desk}` > `{State}_Sales_Manager` > `{State}_Sales_Executive` & `{State}_Site_Visit_Coordinator`.
- **Public Group & Sharing Rules:**
  - Public Group `Finance_Review`: Criteria-based sharing rule `High_Value_Bookings_Finance_Review` shares Opportunities with `Deal_Amount_Numeric__c > 20000000` (₹2 Cr) **Read Only**.
  - Owner-based sharing rule `Karnataka_Site_Visits_To_Manager` shares `Site_Visit__c` records owned by `Karnataka_Site_Visit_Coordinator` with `Karnataka_Sales_Manager` (**Read/Write**).
- **Opportunity Teams:** `SalesTeamRole` includes `Co-Seller`.

---

## 6. Automation Inventory & 7. Flow vs Apex Design Decisions

| Object | Event / Schedule | Component Name | Type | Summary & Purpose | Flow vs Apex Decision |
| --- | --- | --- | --- | --- | --- |
| `Lead` | Before Assign / Save | `PropNest_Lead_Assignment`, `PropNest_Lead_Auto_Response`, `PropNest_Lead_Duplicate_Rule` | Native Rules | Routes Leads by Country/State, emails brochure acknowledgement, warns on Email/Mobile duplicates. | Declarative standard platform features; zero code required. |
| `Opportunity` | Save Validation | `VR_01_Booking_Requires_Unit_And_Date`, `VR_02_Discount_Limit_And_Approval`, `VR_03_Unit_Must_Match_Project` | Validation Rules | Enforces booking unit/date, 15% cap & >5% approval, project/unit match (bypassed via `$Permission.Bypass_Validation`). | Declarative field validation enforces rules synchronously on UI & API. |
| `Lead` | Save Validation | `VR_04_Lead_Mobile_By_Country` | Validation Rule | `REGEX` checks IN/US/AE phone patterns (bypassed via `$Permission.Bypass_Validation`). | Declarative regex validation avoids trigger overhead. |
| `Payment_Milestone__c` | Save Validation | `VR_05_Milestone_Paid_Date_Valid` | Validation Rule | Enforces `Paid_Date__c` presence & `Paid_Date__c >= Booking_Date__c`. | Declarative cross-object date check. |
| `Lead` | Before Save | `Flow_Lead_Routing_State_Before_Save` | Flow (Before) | Copies `Preferred_Project__r.State__c` to `Routing_State__c` before Lead Assignment runs. | **Flow:** Single-record fast field update before assignment rules with zero DML. |
| `Opportunity` | Before Save | `Flow_Opportunity_Before_Save` | Flow (Before) | Standardizes `Name`, backfills `Project__c` from `Unit__c`, mirrors `Amount` to `Deal_Amount_Numeric__c`. | **Flow:** Zero-DML before-save field initialization; keeps `Amount` mirror fresh for sharing rule. |
| `Opportunity` | After Save | `Flow_Opportunity_Unit_Status` | Flow (After) | Syncs `Unit__c.Status__c` (`Negotiation`→`Blocked`+7d, `Booking`→`Booked`, `Closed Won`→`Sold`, `Closed Lost`→`Available`). | **Flow:** Declarative cross-object update with fault email handler and `ISCHANGED` entry guard. |
| `Opportunity` | After Save | `Flow_Opportunity_Payment_Plan` | Flow (After) | On newly reaching `Booking`, queries `Payment_Plan__mdt` and bulk-creates 4 milestones (`Final_Price__c * %`). | **Flow:** Declarative CMT loop + single bulk `Create Records` easily maintained by admins. |
| `Payment_Milestone__c` | After Save | `Flow_Milestone_Check_Fully_Paid` | Flow (After) | When all milestones are `Paid`, sets `Opportunity.Fully_Paid__c = true` & creates `"Issue possession letter"` Task. | **Flow:** Simple parent flag update + Task creation with fault handler. |
| `Site_Visit__c` / Utility Bar | Interactive | `Flow_Book_Site_Visit` | Screen Flow | Guided booking: time window 09:00–18:00 future check, mobile search, config-filtered Available unit DataTable (max 5), conditional pickup address, email confirmation. | **Flow:** Multi-screen wizard works in Quick Action & Utility Bar without custom LWC. |
| `Payment_Milestone__c` | Daily 07:00 IST | `Flow_Daily_Overdue_Milestones` | Scheduled Flow | Marks past-due `Pending` milestones `Overdue` and assigns owner Tasks. | **Flow:** Built-in declarative batching for daily status sweeps. |
| `Unit__c` | Nightly | `Flow_Nightly_Release_Expired_Holds` | Scheduled Flow | Releases expired `Blocked` units (`Blocked_Until__c < TODAY`) to `Available` and emails Opportunity Owner. | **Flow:** Simple scheduled cleanup with native email alert. |
| `Lead` | +1 Hr After Create | `Flow_Lead_Uncalled_1Hr_Reminder` | Flow (Sched. Path) | If Lead remains `Open - Not Contacted` 1 hour after creation, emails Queue members/owner. | **Flow:** Declarative time-dependent path auto-cancels if Lead is worked within 1 hour. |
| `Opportunity` | Discount > 5% | `Opportunity.Discount_Approval` | Approval Process | Locks record; Step 1 `Test User A`; Step 2 Admin if `> 10%`; sets `Discount_Approved__c = true` or resets Discount to `0` + email alert. | Declarative record locking, multi-step routing, and Approval History UI. |
| `Opportunity` | Before Insert / Update | `OpportunityTrigger` + `OpportunityTriggerHandler` + `PricingEngine` | Apex Trigger & OOP | Cross-record + intra-batch double-booking lock (`Unit <code> is already booked on <opp>`); polymorphic CMT-driven pricing engine (`Final_Price__c`). | **Apex:** Flows cannot perform intra-batch duplicate detection across incoming `Trigger.new` records or implement extensible Strategy/Template Method OOP rules cleanly. |
| `Lead` | Nightly 01:00 IST | `LeadScoringScheduler` → `LeadScoringBatch` | Batch + Schedulable | Aggregate `MIN(List_Price__c)` by Project & `COUNT(Id)` completed Tasks by `WhoId`, scores 0–100 (`Hot`/`Warm`/`Cold`), logs `Limits`, emails summary in `finish()`. | **Apex:** `AggregateResult` joins across thousands of Leads with `Database.Stateful` summary and 200-record chunking require Batch Apex. |

---

## 8. Apex Class Diagram & Governor Limits Architecture

```mermaid
classDiagram
    class IPriceRule {
        <<interface>>
        +apply(Decimal currentPrice, PricingContext ctx) Decimal
    }
    class PercentagePriceRule {
        <<abstract>>
        +apply(Decimal currentPrice, PricingContext ctx) Decimal
        +resolvePercentage(PricingContext ctx) Decimal
        #getAppliedPercentage(PricingContext ctx)* Decimal
        #matchesCsvValue(String actualValue, String csvList) Boolean
    }
    class LocationPremiumRule {
        #getAppliedPercentage(PricingContext ctx) Decimal
    }
    class EarlyBirdDiscountRule {
        #getAppliedPercentage(PricingContext ctx) Decimal
    }
    class NegotiatedDiscountRule {
        #getAppliedPercentage(PricingContext ctx) Decimal
    }
    class GstRule {
        #getAppliedPercentage(PricingContext ctx) Decimal
    }
    class PricingContext {
        -Unit__c unitRecord
        -Project__c projectRecord
        -Opportunity opportunityRecord
        -Price_Rule__mdt ruleConfig
        +getUnit() Unit__c
        +getProject() Project__c
        +getOpportunity() Opportunity
        +getRuleConfig() Price_Rule__mdt
        +withRuleConfig(Price_Rule__mdt config) PricingContext
    }
    class PricingEngine {
        +calculate(PricingContext ctx) PricingBreakdown
    }
    class OpportunityTriggerHandler {
        -Boolean isExecuting
        +handleBeforeInsert(List~Opportunity~ newOpps)
        +handleBeforeUpdate(List~Opportunity~ newOpps, Map~Id,Opportunity~ oldMap)
    }
    class LeadScoringBatch {
        -Integer totalScored
        -Integer hotCount
        +start(Database.BatchableContext bc) Database.QueryLocator
        +execute(Database.BatchableContext bc, List~Lead~ scope)
        +finish(Database.BatchableContext bc)
    }
    class LeadScoringScheduler {
        +execute(SchedulableContext sc)
    }

    IPriceRule <|.. PercentagePriceRule
    PercentagePriceRule <|-- LocationPremiumRule
    PercentagePriceRule <|-- EarlyBirdDiscountRule
    PercentagePriceRule <|-- NegotiatedDiscountRule
    PercentagePriceRule <|-- GstRule
    PricingEngine --> IPriceRule : instantiates via Price_Rule__mdt
    PricingEngine ..> PricingContext : passes
    OpportunityTriggerHandler --> PricingEngine : invokes on Unit or Discount change
    LeadScoringScheduler --> LeadScoringBatch : executes scope 200
```

### Multi-Tenancy & Synchronous vs Asynchronous Limits
- **Why Multi-Tenancy Enforces Limits:** Salesforce shares database, application compute, and memory pods across tenants. Per-transaction governor limits prevent any unbulkified trigger or runaway loop from degrading platform availability for neighboring orgs.
- **Limit Comparison & Design Compliance:**
  - **SOQL Queries:** `100` (Sync) vs `200` (Async Batch/Schedulable) — `OpportunityTriggerHandler` runs **1 SOQL** into a `Map<Id, Unit__c>` & existing booked Opportunity map; `LeadScoringBatch` runs **2 aggregate SOQL** queries per 200-Lead chunk.
  - **CPU Time:** `10,000 ms` (`10s` Sync) vs `60,000 ms` (`60s` Async).
  - **Heap Size / DML Rows:** `6 MB` Sync vs `12 MB` Async heap; `10,000` DML rows per transaction.

---

## 9. LWC MVC Architecture (`unitAvailabilityGrid`)

| MVC Layer | Components | Responsibilities |
| --- | --- | --- |
| **Model** | `Unit__c`, `Project__c`, `Opportunity`, `UnitGridController.TowerGroup`, `UnitGridController.FloorGroup` | Persistent schema, `List_Price__c` calculations, and typed Apex wrapper DTOs queried `WITH USER_MODE`. |
| **View** | `unitAvailabilityGrid.html`, `unitAvailabilityGrid.css` | SLDS floor-by-floor grid (highest floor first), colour-coded unit tiles (Available green, Blocked amber, Booked blue, Sold grey), legend, horizontal mobile scroll, loading/empty/error banners, and Hold detail panel. |
| **Controller** | `unitAvailabilityGrid.js` + `UnitGridController.cls` | Client-side JavaScript `Configuration` & `Facing` filtering (zero Apex round-trips), `@wire` adapters (`getUnits`, `getOpenOpportunities`), imperative `holdUnitForOpportunity`, `refreshApex`, and `ShowToastEvent` notifications. |

```mermaid
flowchart LR
    View["View: unitAvailabilityGrid.html + .css"] -->|Filters / Hold click| JS["Controller (Client): unitAvailabilityGrid.js"]
    JS -->|"@wire getUnits & getOpenOpportunities / imperative holdUnitForOpportunity"| Apex["Controller (Server): UnitGridController.cls"]
    Apex -->|"SOQL WITH USER_MODE / DML"| Model["Model: Unit__c, Project__c, Opportunity"]
    Model -->|TowerGroup / FloorGroup wrappers| Apex
    Apex -->|refreshApex + Toast| JS
    JS -->|Reactive render| View
```

---

## 10. Reports, Collaborative Forecasts & Executive Dashboard Catalogue

- **Custom Report Types:** `Opportunities_with_Payment_Milestones`, `Projects_with_Units`, `Site_Visits_with_Units_Shown`, `Opportunities_with_or_without_Site_Visits`, `Opportunities_Summary`.
- **Report Folder (`PropNest_Sales_Ops`, View-Only to Sales Managers):**
  - `R1_Lead_Funnel_By_Source_And_Country`: Lead Source × Country of Residence summary + chart.
  - `R2_Lead_To_Booking_Conversion_Rate`: Routing State conversion rate (`FORMULA1` state %, `FORMULA2` overall %).
  - `R3_Inventory_Status_Matrix`: Matrix of Project × Unit Status counting units.
  - `R4_Collections_Ageing`: Overdue milestones bucketed `0-30`, `31-60`, `61-90`, `Over 90 Days` via `Days_Overdue__c`.
  - `R5_Opportunities_Without_Site_Visits`: Cross filter (`without Site_Visit__c`).
  - `R6_Bookings_And_Collections_By_Project`: Joined (`MultiBlock`) report grouped by `Opportunity$Project__c`.
  - Dashboard helper reports: `R7_Pipeline_And_Channel_Bookings`, `R8_Site_Visits_Per_Week`, `R9_Bookings_This_Month`, `R10_Bookings_By_Record_Type`.
- **Collaborative Forecasts (`Forecasting.settings-meta.xml`):** Type `OpportunityRevenue` (active, Monthly, 3-month display range `<displaying>3</displaying>`, quotas & manager adjustments enabled; `Negotiation` = `BestCase`, `Booking` & `Agreement Signed` = `Forecast` Commit, `Closed Won` = `Closed`).
- **Executive Dashboard (`PropNest_Dashboards/PropNest_Sales_Command_Centre`):** Dynamic (`LoggedInUser`) with 7 KPI widgets (Monthly Bookings Gauge, Lead Conversion % Metric, Overdue Collections Metric, Pipeline Funnel, Unit Inventory Donut, Channel vs Direct Bar, Site Visits per Week Line), colour thresholds, and `Project` dashboard filter.

---

## 11. Test Results & Verification Evidence

### Apex Test Execution (`sf apex run test --code-coverage --result-format human --wait 20`)
- **Run ID:** `707g700001HG7gH` | **Outcome:** Passed (`21/21` tests passed, `0` failed, `0` skipped)
- **Org-Wide Code Coverage:** **91%**

| Apex Class | Coverage | Notes |
| --- | --- | --- |
| `OpportunityTrigger` | `100%` | Trigger delegation verified |
| `OpportunityTriggerHandler` | `95%` | Positive, negative intra-batch/DB double-booking, bulk 200, trigger switch |
| `PricingContext` | `100%` | Encapsulation & immutable rule context cloning |
| `PricingEngine` | `90%` | Ordered CMT evaluation + breakdown wrapper |
| `LocationPremiumRule` | `91%` | Lake/Pool +3%, Garden +1.5% |
| `EarlyBirdDiscountRule` | `88%` | Pre-launch -4% |
| `NegotiatedDiscountRule` | `100%` | Enforces `Discount_Approved__c = true` |
| `GstRule` | `88%` | Under Construction +5%, Ready to Move 0% |
| `PercentagePriceRule` | `84%` | Shared percentage & CSV matcher |
| `LeadScoringBatch` | `93%` | Aggregate MIN price & completed Task counts + admin summary email |
| `LeadScoringScheduler` | `100%` | Scheduled execution at `0 0 1 * * ?` verified |
| `UnitGridController` | `92%` | `WITH USER_MODE`, hold transaction, `System.runAs` with Platform licence user |

### LWC Jest Unit Test (`npm run test:unit`)
- **Result:** `1 passed, 1 total` (`unitAvailabilityGrid.test.js`: verifies wire render, client-side configuration filter, imperative `holdUnitForOpportunity`, and `lightning__showtoast` dispatch).

### Storage Verification (`sf org list limits`)
- **Data Storage:** `5 MB` max / `5 MB` remaining (`< 5 MB` limit respected).
- **File Storage:** `20 MB` max / `20 MB` remaining.

---

## 12. Known Limitations & Post-Deploy Checklist

1. **Developer Edition Licence & Storage Caps:** Limited to 2 Salesforce + 3 Salesforce Platform licences and `5 MB` Data Storage; full 3-sales-rep territory testing shares `Test User A` across manager personas via role switching, and test data volume is kept compact (~120 Units, ~100 Leads).
2. **Dynamic Dashboard Quota:** Developer Edition permits max **5 dynamic dashboards** org-wide; `PropNest_Sales_Command_Centre` uses one dynamic dashboard slot (`LoggedInUser`).
3. **Dashboard Filter Scope (`Country of Residence`):** Salesforce Dashboard Metadata API requires every component on a dashboard to expose a column matching every dashboard filter. Because `Country_of_Residence__c` exists only on `Lead` (and `Projects_with_Units` has no buyer relationship), `Project` filters all 7 dashboard widgets while `Country of Residence` analysis is built natively into `R1` and `R2`.
4. **Criteria Sharing Currency Workaround:** Salesforce criteria-based sharing does not support Currency fields (`Amount`). `Deal_Amount_Numeric__c` (`Number(16,2)`) is synchronized by `Flow_Opportunity_Before_Save` to drive `High_Value_Bookings_Finance_Review`.
5. **US-21 Order-of-Execution Debugging Note:** Any trainer-supplied bug-pack defects should be diagnosed using the simplified save order (`System Validation → Before-Save Flows → Before Triggers → Custom Validation → Duplicate Rules → Save → After Triggers → Assignment/Auto-Response Rules → After-Save Flows → Roll-Ups & Sharing → Commit → Post-Commit Emails`) and documented in the UAT/RCA log after running against the bug pack.
6. **Manual Post-Deploy Steps:** Configure `R4` Monday 09:00 IST subscription, upload 3-month `ForecastingQuota` records via Data Loader, record a manager forecast adjustment with note, verify Dynamic Dashboard viewer setting, schedule `LeadScoringScheduler` (`0 0 1 * * ?`), and configure `Bypass_Validation` / Test Users A, B, and C.
