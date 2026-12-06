# Design Notes — PropNest Realty 360

Running architecture and implementation notes for **PropNest Realty 360**.

## Project Baseline
- **Org:** `MyOrg` (`shaikaqilhussain.0212a209ac4c@agentforce.com`, Org ID `00Dg700000JGcMXEA1`, API v68.0)
- **Currency:** Single currency INR (`₹`)
- **Governance:**
  - Custom Metadata Types: `Payment_Plan__mdt`, `Price_Rule__mdt` (no hard-coded percentages or pricing rules in Apex)
  - Custom Setting: Trigger on/off switch
  - Apex standards: Handler pattern, recursion guard, bulkified, no SOQL/DML in loops, `WITH USER_MODE`, `Assert.areEqual` with messages, >=85% overall coverage, >=75% per-class coverage
  - Developer Edition constraints: 5 MB data storage, 3 test users max (A = Salesforce licence, B & C = Salesforce Platform licence); use `System.runAs` with test-created users in unit tests.

## Phase 1: Data Model, Relationships, Formulas & UI (US-01 to US-05)

### Data Model (10 Objects)
- **Standard Objects:**
  - `Account`: Record types `Buyer` (`Buyer Layout`) and `Channel_Partner` (`Channel Partner Layout`), with `Partner_Code__c` (unique, external ID) and `Commission_Percent__c`.
  - `Contact`: Standard contact linked to Account.
  - `Lead`: `Budget__c`, `Preferred_Configuration__c`, `Country_of_Residence__c`, `Buyer_Type__c`, `Routing_State__c`, `Preferred_Project__c` (Lookup to `Project__c`), `Lead_Age_Days__c` (Formula).
  - `Opportunity`: Record types `Direct_Sale` (`Direct_Sale_Process`, `Direct Sale Layout`) and `Channel_Partner_Sale` (`Channel_Partner_Sale_Process`, `Channel Partner Sale Layout` with `Channel_Partner__c` required on layout); stages `Enquiry` → `Site Visit Done` → `Negotiation` → `Booking` → `Agreement Signed` → `Closed Won` / `Closed Lost`; fields `Project__c`, `Unit__c`, `Channel_Partner__c`, `Preferred_Configuration__c`, `Budget__c`, `Discount_Percent__c`, `Discount_Approved__c`, `Booking_Date__c`, `Final_Price__c`, `Fully_Paid__c`, `Total_Paid__c`, `Balance_Due__c`.
  - `Quote`: Standard Quote (master-detail to Opportunity).
- **Custom Objects:**
  - `Project__c`: Text name, `RERA_Registration_Number__c` (unique, external ID), `Country__c` -> `State__c` dependent picklist (`Maharashtra`, `Karnataka`, `Telangana`), `Base_Rate_per_Sq_Ft__c`, `Floor_Rise_per_Sq_Ft__c`, `Launch_Date__c`, `Possession_Date__c`, `Status__c`, `Project_Manager__c`, `Total_Units__c`, `Available_Units__c`, `Sold_Units__c`, `Percent_Sold__c`.
  - `Unit__c`: Text name, master-detail to `Project__c`, `Unit_Code__c` (unique, external ID), `Tower__c`, `Floor__c`, `Configuration__c`, `Carpet_Area_in_sq_ft__c`, `Facing__c`, `Status__c`, `Blocked_Until__c`, `List_Price__c`.
  - `Site_Visit__c`: Auto-number `SV-{00000}`, `Visit_Date_Time__c`, `Status__c`, `Interest_Level__c`, `Pickup_Required__c`, `Pickup_Address__c`, `Visitor_Feedback__c`, `Opportunity__c` (Lookup), `Project__c` (Lookup), `Units_Shown_Count__c` (Roll-up COUNT).
  - `Units_Shown__c`: Auto-number `SHW-{00000}`, junction object (`Site_Visit__c` primary Master-Detail order 0, `Unit__c` secondary Master-Detail order 1), `Buyer_Reaction__c`, `Notes__c`.
  - `Payment_Milestone__c`: Auto-number `PM-{00000}`, master-detail to `Opportunity`, `Milestone__c`, `Percentage__c`, `Amount__c`, `Due_Date__c`, `Paid_Date__c`, `Status__c`.

### Relationship Justifications
1. **`Unit__c -> Project__c` (Master-Detail):** Units cannot exist without a Project; enables `Available_Units__c`, `Sold_Units__c`, and `Total_Units__c` roll-up summaries on Project and inherits sharing (`ControlledByParent`).
2. **`Payment_Milestone__c -> Opportunity` (Master-Detail):** Payment milestones belong strictly to a booked Opportunity; enables `Total_Paid__c` roll-up summary on Opportunity and cascade deletion.
3. **`Units_Shown__c -> Site_Visit__c` (Primary Master-Detail) & `Units_Shown__c -> Unit__c` (Secondary Master-Detail):** Forms a many-to-many junction between Site Visits and Units; enables `Units_Shown_Count__c` roll-up on Site Visit. Stays within Salesforce's 3-level master-detail limit: `Project__c` (Level 1) → `Unit__c` (Level 2) → `Units_Shown__c` (Level 3) via the secondary master; `Site_Visit__c` is independent (lookup to Opportunity/Project), so `Site_Visit__c` → `Units_Shown__c` is only Level 2.
4. **`Quote -> Opportunity` (Standard Master-Detail):** Standard Sales Cloud relationship enabling quote syncing back to Opportunity.
5. **`Site_Visit__c -> Opportunity` (Lookup):** Deliberately a Lookup (not Master-Detail) because Site Visit Coordinators (Test User B) use **Salesforce Platform** licences, which cannot access standard `Opportunity` records. A master-detail child inherits sharing from its master (`ControlledByParent`), which would block Platform-licensed coordinators from accessing Site Visits.
6. **`Site_Visit__c -> Project__c` (Lookup):** Allows tracking which project a visit is for even before an Opportunity is linked, without adding another master-detail parent on Site Visit.
7. **`Opportunity -> Unit__c` & `Opportunity -> Project__c` (Lookups):** Standard Opportunity cannot be the detail side of a custom master-detail relationship, and multiple Opportunities (e.g., Closed Lost + active) can reference a Unit over time.
8. **`Opportunity -> Channel_Partner__c` (Lookup to Account):** Links a deal to a broker account separately from the buyer `AccountId`; constrained by a required lookup filter (`Account.RecordTypeId = Channel Partner`).
9. **`Lead -> Preferred_Project__c` (Lookup):** Captures buyer project interest on web/walk-in leads before conversion.
10. **`Project__c -> Project_Manager__c` (Lookup to User):** Identifies the project manager without overriding record ownership.

### Key Architecture Decisions
- **Why `Project__c` cannot roll up total Unit List Price:** `Unit__c.List_Price__c` references `Project__r.Base_Rate_per_Sq_Ft__c` and `Project__r.Floor_Rise_per_Sq_Ft__c` (cross-object formula). Salesforce does not allow Roll-Up Summary fields to summarize cross-object formula fields.
- **Why `Opportunity.Unit__c` lookup filter is Optional (`isOptional = true`):** Shows Available units matching the Opportunity's Project in the lookup dialog. Making it *Required* would fail subsequent saves when the Opportunity moves to `Negotiation` (unit becomes `Blocked`), `Booking` (`Booked`), or `Closed Won` (`Sold`), because Salesforce re-evaluates required lookup filters on every record edit. Double-booking is strictly enforced by Apex in US-18.
- **UI & Cleanup Notes:** Replaced manual org typos `Project__c.ERA_Registration_Number__c` with `RERA_Registration_Number__c` and `Unit__c.Number__c` with `Floor__c`, and stripped trailing commas from manually created picklist values.

## Phase 2: Lead Routing, Catalog & Data Migration (US-06 to US-08)
- **Lead Capture & Queues:** Created 4 Lead queues (`Maharashtra_Sales`, `Karnataka_Sales`, `Telangana_Sales`, `NRI_Desk`), `PropNest_Lead_Assignment`, `PropNest_Lead_Auto_Response`, `PropNest_Enquiry_Thank_You` email template, `LeadConvertSettings` mapping (`Budget__c`, `Preferred_Configuration__c`, `Preferred_Project__c`), and local Web-to-Lead page `web/web-to-lead.html`.
- **Products & Price Books:** Activated `Standard Price Book` and seeded 4 `Product2` records (`Apartment Unit`, `Covered Car Parking`, `Club Membership`, `Modular Kitchen Upgrade`) with Standard and `Channel Partner Price Book` INR prices (`scripts/apex/seedCatalog.apex`).
- **Data Migration & Duplicates:** Added `Bypass_Validation` custom permission, Lead Matching/Duplicate rules on `Email` or `MobilePhone`, and generated `data/projects.csv` (3 projects), `data/units.csv` (120 units linked via `Project__r.RERA_Registration_Number__c`), and `data/leads.csv` (100 leads).

## Phase 3: Multi-Tier Security Model (US-09 to US-11)
- **Profiles & Permission Sets:**
  - `PropNest Base` (cloned from `Standard`, `Salesforce` licence) and `PropNest Platform Base` (cloned from `StandardAul`, `Salesforce Platform` licence).
  - Permission Sets: `Sales_Core` (`Salesforce`), `Sales_Management` (`Salesforce`), `Site_Visit_Coordination` (`Salesforce Platform`), `Inventory_Management` (`Salesforce Platform`).
  - Permission Set Group: `Sales_Manager` (`Sales Manager`) bundling `Sales_Core` + `Sales_Management`.
  - **FLS Controls:** `Site_Visit_Coordination` hides `Unit__c.List_Price__c`, `Project__c.Base_Rate_per_Sq_Ft__c`, and `Project__c.Floor_Rise_per_Sq_Ft__c`. `Account.Commission_Percent__c` is granted solely through `Sales_Management`.
- **OWD & Role Hierarchy:**
  - OWD: `Account`, `Contact`, `Lead`, `Opportunity` = `Private`; `Project__c`, `Site_Visit__c` = `Public Read Only` (`Read`); `Unit__c`, `Units_Shown__c`, `Payment_Milestone__c` = `ControlledByParent`.
  - Role Hierarchy: `Sales_Director` > `Regional_Head_*` (`Maharashtra`, `Karnataka`, `Telangana`, `NRI_Desk`) > `*_Sales_Manager` > `*_Sales_Executive` & `*_Site_Visit_Coordinator`.
- **Groups, Sharing Rules & Teams:**
  - Public Group `Finance_Review`; Criteria Sharing Rule `High_Value_Bookings_Finance_Review` (`Deal_Amount_Numeric__c > 20000000` Read Only — Salesforce criteria-based sharing does not support Currency fields like `Amount` or Formula fields, so `Deal_Amount_Numeric__c` Number(16,2) mirrors `Amount` via the Opportunity before-save flow); Owner Sharing Rule `Karnataka_Site_Visits_To_Manager` (`Karnataka_Site_Visit_Coordinator` -> `Karnataka_Sales_Manager` Read/Write); `SalesTeamRole` includes `Co-Seller`.
  - OWD Note: Setting `Account` OWD to `Private` also required setting `Case` OWD to `Private` (since `ReadWriteTransfer` on Case is invalid when Account is Private).

## Phase 4: Declarative Automation (US-12 to US-16)
- **Validation Rules (`VR-01`..`VR-05`):** All five rules bypass when `$Permission.Bypass_Validation` is true and display errors next to their target fields (`Booking_Date__c`, `Discount_Percent__c`, `Unit__c`, `MobilePhone`, `Paid_Date__c`). Note `Percent` fields evaluate in formula context as decimals (`0.05` = 5%, `0.10` = 10%, `0.15` = 15%).
- **Custom Metadata (`Payment_Plan__mdt`):** 4 active milestone records (`Booking` 10% +0d, `Agreement` 20% +30d, `Structure Completion` 40% +180d, `Possession` 30% +365d) drive `Flow_Opportunity_Payment_Plan` with zero hard-coded percentages.
- **Lead Status & Timezone Alignment:** Org `LeadStatus` default uncalled status is `Open - Not Contacted` (verified via SOQL), so `Flow_Lead_Uncalled_1Hr_Reminder` monitors `Open - Not Contacted`. Org `TimeZoneSidKey` is `America/Los_Angeles`, so `Flow_Daily_Overdue_Milestones` `startTime` is set to `17:30:00.000Z` (= 07:00 IST in PST).
- **Approval Process (`Opportunity.Discount_Approval`):** Uses `<formula>` entry criteria (`Discount_Percent__c > 0.05 && NOT(Discount_Approved__c)` and Step 2 `Discount_Percent__c > 0.10`), locks records (`AdminOnly`), exposes `Submit` and `RelatedProcessHistoryList` on both Opportunity layouts.

## Phase 5: Apex & Platform Logic (US-17 to US-20)

### Pricing Engine UML Class Diagram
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
    IPriceRule <|.. PercentagePriceRule
    PercentagePriceRule <|-- LocationPremiumRule
    PercentagePriceRule <|-- EarlyBirdDiscountRule
    PercentagePriceRule <|-- NegotiatedDiscountRule
    PercentagePriceRule <|-- GstRule
    PricingEngine --> IPriceRule : instantiates via Price_Rule__mdt
    PricingEngine ..> PricingContext : passes
```

### Batch Size, Governor Limits & Multi-Tenancy
- **Batch Size (`200`):** `LeadScoringScheduler` executes `LeadScoringBatch` with scope size `200`. Each `execute` runs only 2 aggregate SOQL queries (`MIN(List_Price__c)` grouped by `Project__c`, `COUNT(Id)` grouped by `WhoId`) plus 1 DML update (`Database.update(..., AccessLevel.USER_MODE)`), keeping SOQL usage at `2/200` and heap/CPU minimal even across thousands of open Leads.
- **Synchronous vs Asynchronous Governor Limits:**
  - **SOQL Queries:** `100` (synchronous) vs `200` (asynchronous Batch/Future/Queueable).
  - **CPU Time:** `10,000 ms` (`10s` synchronous) vs `60,000 ms` (`60s` asynchronous).
  - **Heap / DML Rows:** `6 MB` sync vs `12 MB` async heap; `10,000` DML rows per transaction (chunked per batch `execute`).
- **Why Multi-Tenancy Enforces Governor Limits:** All customer orgs share underlying compute, memory, and database resources on Salesforce's multi-tenant pods. Strict per-transaction limits prevent a single runaway loop or unbulkified query ("noisy neighbor") from starving CPU, DB connections, or memory for other tenants.

## Phase 6: Lightning Web Components & MVC (`unitAvailabilityGrid` — US-22)

### MVC Architecture Mapping
| MVC Layer | PropNest Components | Responsibility |
| --- | --- | --- |
| **Model** | `Unit__c`, `Project__c`, `Opportunity`, `UnitGridController.TowerGroup`, `UnitGridController.FloorGroup` | Persistent schema, `List_Price__c` & roll-up calculations, and typed Apex wrapper DTOs queried `WITH USER_MODE`. |
| **View** | `unitAvailabilityGrid.html`, `unitAvailabilityGrid.css` | SLDS-only floor-by-floor matrix (top floor first), status colour coding (Available green, Blocked amber, Booked blue, Sold grey), legend, sideways mobile scroll, loading/empty/error states, and hold detail panel. |
| **Controller** | `unitAvailabilityGrid.js` + `UnitGridController.cls` | Client-side JS filtering (`Configuration`, `Facing`) without server round-trips, `@wire` data loading, imperative `holdUnitForOpportunity` call, `refreshApex`, and `ShowToastEvent` notifications; Apex controller enforces `WITH USER_MODE` and friendly `AuraHandledException` handling. |

```mermaid
flowchart LR
    View["View: unitAvailabilityGrid.html + .css"] -->|User filters / clicks Hold| JS["Controller (Client): unitAvailabilityGrid.js"]
    JS -->|"@wire getUnits / imperative holdUnitForOpportunity"| Apex["Controller (Server): UnitGridController.cls"]
    Apex -->|"SOQL WITH USER_MODE / DML"| Model["Model: Unit__c, Project__c, Opportunity"]
    Model -->|TowerGroup / FloorGroup wrappers| Apex
    Apex -->|refreshApex + Toast| JS
    JS -->|Reactive DOM update| View
```

## Phase 7: Analytics, Collaborative Forecasts & Executive Dashboard (US-23 – US-25)

### Custom Report Types (`force-app/main/default/reportTypes`)
1. `Opportunities_with_Payment_Milestones` (`Opportunity` -> `Payment_Milestone__c` via `Payment_Milestones__r`)
2. `Projects_with_Units` (`Project__c` -> `Unit__c` via `Units__r`)
3. `Site_Visits_with_Units_Shown` (`Site_Visit__c` -> `Units_Shown__c` via `Units_Shown__r`)
4. `Opportunities_with_or_without_Site_Visits` (`Opportunity` outer-joined to `Site_Visit__c` via `Site_Visits__r`)

### Reports Folder: `PropNest_Sales_Ops` (Shared View-Only with Sales Manager Roles)
- **R1 (`R1_Lead_Funnel_By_Source_And_Country`):** Summary report grouped by `LEAD_SOURCE` and `Lead.Country_of_Residence__c` with grouped vertical column chart.
- **R2 (`R2_Lead_To_Booking_Conversion_Rate`):** Summary report grouped by `Lead.Routing_State__c` with summary formulas `FORMULA1` (`CONVERTED:SUM / RowCount` per state) and `FORMULA2` (grand-summary conversion % for Dashboard Metric).
- **R3 (`R3_Inventory_Status_Matrix`):** Matrix report (`Project__c` rows × `Unit__c.Status__c` columns) counting units across statuses.
- **R4 (`R4_Collections_Ageing`):** Summary report on `Opportunities_with_Payment_Milestones` filtered to `Status__c = Overdue`, using custom formula field `Payment_Milestone__c.Days_Overdue__c` bucketed into `0-30 Days`, `31-60 Days`, `61-90 Days`, and `Over 90 Days`.
- **R5 (`R5_Opportunities_Without_Site_Visits`):** Opportunity summary report with a `without Site_Visit__c` cross filter to catch pipeline deals lacking an inspection visit.
- **R6 (`R6_Bookings_And_Collections_By_Project`):** Joined (`MultiBlock`) report grouped by `Opportunity.Project__c` combining Booked Deals (`Opportunity.Final_Price__c` & `Total_Paid__c`) and Overdue Milestones (`Payment_Milestone__c.Amount__c`).
- **Dashboard Support Reports (`R7`–`R10`):**
  - `R7_Pipeline_And_Channel_Bookings`: Pipeline Funnel by `STAGE_NAME`.
  - `R8_Site_Visits_Per_Week`: Site Visits grouped by `Visit_Date_Time__c` (Week).
  - `R9_Bookings_This_Month`: Closed/Booked Opportunities (`Booking`, `Agreement Signed`, `Closed Won`) closed in `THIS_MONTH` for the Monthly Target Gauge.
  - `R10_Bookings_By_Record_Type`: Booked Opportunities grouped by `RECORDTYPE` (`Channel_Partner` vs `Direct_Buyer`).

### Collaborative Forecasts (`Forecasting.settings-meta.xml`)
- **Type:** `OpportunityRevenue` (active, Opportunity Amount, monthly periods, 3-month display range `<displaying>3</displaying>`, quotas enabled, manager adjustments enabled).
- **Stage-to-Forecast Category Mapping (`OpportunityStage.standardValueSet-meta.xml`):** `Negotiation` → `BestCase`, `Booking` & `Agreement Signed` → `Forecast` (Commit), `Closed Won` → `Closed`, `Closed Lost` → `Omitted`.

### Executive Dashboard (`PropNest_Sales_Command_Centre`)
- Dynamic dashboard (`<dashboardType>LoggedInUser</dashboardType>`) in folder `PropNest_Dashboards` with 7 KPI widgets, threshold colour bands, and a `Project` dashboard filter mapped across all 7 underlying reports. (`Country_of_Residence__c` exists only on `Lead`, and Salesforce requires every dashboard widget's report type to expose a matching column for each dashboard filter, so `Country of Residence` filtering is provided natively in `R1` and `R2` rather than as a cross-object dashboard filter over `Projects_with_Units`.)





