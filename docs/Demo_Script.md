# PropNest Realty 360 — Final Demo & Technical Walkthrough Script (15–20 Minutes)

**Recording Standards:**
- **Format:** Single `.mp4` screen recording (`>= 720p`, browser zoom `>= 100%`), voice narration throughout.
- **Safety:** Hide passwords, personal email credentials, and security tokens; run live in `MyOrg` (no screenshots or slide-ware substituting live working steps).
- **Target Filename:** `P2__PropNest_Demo.mp4` (upload unlisted to Google Drive or YouTube with view access for your trainer).

---

## Segment 1: Introduction & Architecture Overview (~2 Minutes | `00:00 – 02:00`)

- **Screen:** Start on an architecture diagram slide (or [`Solution_Design.md`](Solution_Design.md) Mermaid ERD + Automation Map).
- **Login As:** *Admin (No login needed yet)*
- **Talking Points:**
  1. **Self-Introduction & Business Problem (`00:00 – 00:45`):** Introduce yourself and PropNest Realty 360 — a multi-city residential developer operating projects across Mumbai, Bengaluru, and Hyderabad plus an NRI desk in the US/UAE. Explain the pain points solved: fragmented lead routing, manual pricing/discount leaks, double-booking risk on popular units, unprotected cost visibility for site-visit coordinators, and delayed payment collections.
  2. **Architecture Slide (`00:45 – 02:00`):** Walk briefly through the 10-object ERD (`Project__c` → `Unit__c`, `Site_Visit__c` ↔ `Units_Shown__c` ↔ `Unit__c`, `Opportunity` → `Payment_Milestone__c` + `Quote`) and point out the automation split (Flows + Validation Rules + Approval Process vs OOP Apex `PricingEngine`, `OpportunityTriggerHandler`, `LeadScoringBatch`, and `unitAvailabilityGrid` LWC).

---

## Segment 2: Live End-to-End Buyer Journey (~10 Minutes | `02:00 – 12:00`)

### Step 2.1 — Web Enquiry & Automated Lead Routing (`02:00 – 03:45`)
- **Login As:** **Admin (System Administrator)**
- **Actions:**
  1. Open [`web/web-to-lead.html`](../web/web-to-lead.html) in the browser, fill in a new buyer enquiry (`Country of Residence = India`, `Preferred Project = PropNest Crest Bengaluru`, valid 10-digit Indian mobile `9876543210`), and click **Submit**.
  2. Switch to Salesforce → **Leads** list view, refresh to show the newly captured Lead. Highlight `Routing_State__c = Karnataka` (populated by `Flow_Lead_Routing_State_Before_Save`), Queue Owner = `Karnataka_Sales` (`PropNest_Lead_Assignment`), and show the auto-response thank-you email activity (`PropNest_Lead_Auto_Response`).
  3. Briefly demonstrate `VR_04_Lead_Mobile_By_Country` (optional quick edit test or point out the active rule) and click **Convert** to create the Buyer **Account**, **Contact**, and Direct Sale **Opportunity**.
- **Talking Points:** Emphasize how Before-Save Flow prepares `Routing_State__c` *before* Assignment Rules execute, and how `LeadConvertSettings` carries `Preferred_Project__c`, `Preferred_Configuration__c`, and `Budget__c` straight onto the Opportunity.

### Step 2.2 — Book a Site Visit (Screen Flow) & Coordinator Execution (`03:45 – 06:00`)
- **Login As:** **Admin** (for booking), then **Login As → Test User B** (`Karnataka Site Visit Coordinator`)
- **Actions:**
  1. From the converted Opportunity (or Utility Bar), launch **Book a Site Visit** (`Flow_Book_Site_Visit`). Show the 09:00–18:00 IST future-date validation, select `Pickup Required = true` (conditional Pickup Address), pick 1–2 Available units matching configuration, and complete the confirmation screen.
  2. Switch persona: **Setup → Users → Login As → Test User B** (`Salesforce Platform` licence).
  3. Open the newly created `Site_Visit__c` (`SV-...`), update `Interest_Level__c = High` and `Units_Shown__c` `Buyer_Reaction__c`.
  4. Click into a linked `Unit__c` and `Project__c` to prove **Field-Level Security**: `List_Price__c`, `Base_Rate_per_Sq_Ft__c`, and `Floor_Rise_per_Sq_Ft__c` are completely hidden from coordinators, and standard **Opportunities** are inaccessible under the Platform licence.
- **Talking Points:** Explain why a single Utility-Bar/Quick-Action Screen Flow supports both buyers calling in by mobile and existing Opportunity records, and prove how FLS protects financial margins.

### Step 2.3 — Unit Availability Grid LWC Hold & Double-Booking Guard (`06:00 – 07:45`)
- **Login As:** **Log out as Test User B → Admin (acting as Sales Executive)**
- **Actions:**
  1. Navigate to **Project: `PropNest Crest Bengaluru`** to showcase the **`unitAvailabilityGrid`** LWC on the Lightning Record Page.
  2. Demonstrate the colour legend (Available green, Blocked amber, Booked blue, Sold grey) and toggle **Configuration** & **Facing** filters (point out instant client-side JS filtering with zero server spinner).
  3. Click an **Available** unit cell → detail drawer opens → select your open Opportunity → click **Hold for Opportunity**. Watch `refreshApex` repaint the unit **Amber (`Blocked`)** with a success toast.
  4. Optional/Quick Proof: Show attempting to assign the same unit to a second Opportunity at `Booking` stage triggers the Apex double-booking error (`Unit <code> is already booked on <opp>`).
- **Talking Points:** Highlight MVC cleanly separating SLDS View, reactive JS filtering, and `WITH USER_MODE` Apex controller + intra-batch `OpportunityTriggerHandler` protection.

### Step 2.4 — OOP Pricing Calculation, Multi-Tier Discount Approval & Cost-Sheet Quote (`07:45 – 09:45`)
- **Login As:** **Admin (Submitter)** → **Test User A (`Karnataka Sales Manager`)** → **Admin (`Sales Director`)**
- **Actions:**
  1. Open the Opportunity: inspect `Final_Price__c` computed automatically by `PricingEngine` from `Price_Rule__mdt` (`LocationPremiumRule` + `EarlyBirdDiscountRule` + `GstRule`, skipping `NegotiatedDiscountRule` because `Discount_Approved__c = false`).
  2. Enter `Discount_Percent__c = 12%` and click **Submit for Approval**. Note record lock and `Approval History`.
  3. **Login As → Test User A** (`Karnataka Sales Manager`): approve **Step 1** from the Approval notification/work item.
  4. **Log out → Admin (`Sales Director`)**: approve **Step 2** (triggered because discount `> 10%`).
  5. Show `Discount_Approved__c` flipped to `true` and `Final_Price__c` recalculated automatically by `OpportunityTriggerHandler` to reflect the 12% discount.
  6. Generate a **Quote** from the Opportunity (sync/create PDF cost sheet) to show the final buyer quote.

### Step 2.5 — Booking, Milestone Plan Creation, Payment Completion & Live Analytics (`09:45 – 12:00`)
- **Login As:** **Admin**
- **Actions:**
  1. Set `Booking_Date__c = TODAY` and advance Stage to **`Booking`**. Show `Unit__c.Status__c = Booked` and the 4 `Payment_Milestone__c` child records created by `Flow_Opportunity_Payment_Plan` from `Payment_Plan__mdt` (`Booking` 10%, `Agreement` 20%, `Structure Completion` 40%, `Possession` 30% summing to `Final_Price__c`).
  2. Mark the milestones `Paid` with valid `Paid_Date__c` (`>= Booking_Date__c`) to trigger `Flow_Milestone_Check_Fully_Paid`: show `Opportunity.Total_Paid__c`, `Balance_Due__c = 0`, `Fully_Paid__c = true`, and the generated Task **`"Issue possession letter"`**.
  3. Open **Reports (`PropNest Sales Ops`)**, **Forecasts** tab (showing monthly Commit/Best Case/Closed, 3-month quotas, and manager adjustment note), and **Dashboards → `PropNest Sales Command Centre`**, click **Refresh** to show live updates, then briefly **Login As → Test User A** to demonstrate Dynamic Dashboard row/role visibility difference.

---

## Segment 3: Technical Walkthrough — The 5 Set Questions (~4 Minutes | `12:00 – 16:00`)

Keep answers crisp (~45 seconds each), pointing directly to code/metadata in VS Code or Setup as you speak:

1. **What is multi-tenancy, and how do synchronous and asynchronous governor limits differ?**
   - *Talking Points:* Multiple customer orgs share underlying compute, JVM memory, and database infrastructure on Salesforce pods. Governor limits prevent one runaway transaction ("noisy neighbor") from starving shared resources.
   - *Numbers:* Synchronous (Triggers, LWC `@AuraEnabled`, Flows) allows **100 SOQL queries**, **10,000 ms (10s) CPU time**, and **6 MB heap**; Asynchronous (`Database.Batchable`, `Schedulable` like `LeadScoringBatch`) raises limits to **200 SOQL queries**, **60,000 ms (60s) CPU time**, and **12 MB heap** per `execute()` chunk. Show how `OpportunityTriggerHandler` uses 1 SOQL + Maps and `LeadScoringBatch` runs only 2 aggregate SOQLs per 200-record chunk while logging `Limits.getQueries()` and `Limits.getCpuTime()`.

2. **Why is `Site_Visit__c → Opportunity` a Lookup rather than Master-Detail?**
   - *Talking Points:* Master-Detail forces the child's sharing (`Controlled by Parent`) to depend on the parent and requires parent access. In PropNest, **Site Visit Coordinators (`Test User B`) hold `Salesforce Platform` licences**, which cannot read standard `Opportunity` objects at all. A Lookup decouples `Site_Visit__c` sharing (`Public Read Only`) so Platform users can own and update site visits while keeping Opportunity links optional. *(Also keeps us safely within Salesforce's 3-level Master-Detail ceiling `Project__c → Unit__c → Units_Shown__c`.)*

3. **Where did you choose Flow over Apex, and why?**
   - *Talking Points:* We follow *"declarative first, code when complexity or limits demand it"*.
     - **Flows (9 total):** `Flow_Lead_Routing_State_Before_Save` and `Flow_Opportunity_Before_Save` (zero-DML fast field updates), `Flow_Opportunity_Unit_Status`, `Flow_Opportunity_Payment_Plan` (admin-editable `Payment_Plan__mdt` loop), `Flow_Milestone_Check_Fully_Paid`, `Flow_Book_Site_Visit` (guided UI wizard without LWC boilerplate), and the 3 scheduled/time-based reminder sweeps.
     - **Apex:** Chosen strictly for (1) **intra-batch + DB double-booking detection** in `OpportunityTriggerHandler`, (2) extensible **OOP `IPriceRule` / `PercentagePriceRule` Strategy engine** driven by `Price_Rule__mdt`, (3) **aggregate Batch + Schedulable `LeadScoringBatch`**, and (4) **`WITH USER_MODE` LWC server controller `UnitGridController`**.

4. **How do the 4 security layers work: Org, Object, Record, and Field?**
   - *Talking Points:* Walk top-down through Salesforce's "funnel of access":
     - **Org:** Licence boundaries (`Salesforce` vs `Salesforce Platform`), Profiles (`PropNest Base`, `PropNest Platform Base`), password/session policies.
     - **Object:** Profiles + Additive Permission Sets (`Sales_Core`, `Sales_Management`, `Site_Visit_Coordination`, `Inventory_Management`) + Permission Set Group `Sales_Manager` controlling CRUD (`C/R/E/D`).
     - **Record:** Opened strictly from **OWD** (`Private` on Lead/Account/Opp vs `Public Read Only` on Project/Site Visit vs `ControlledByParent` on Unit/Milestone/Units Shown) → opened upward via **Role Hierarchy** (`Sales Director` > `Regional Head` > `Sales Manager` > `Exec/Coordinator`), **Criteria Sharing Rule** (`Deal_Amount_Numeric__c > 2 Cr` Read Only to `Finance_Review`), **Owner Sharing Rule** (`Karnataka Coordinator → Karnataka Manager` Read/Write), and **Opportunity Teams** (`Co-Seller`).
     - **Field (FLS):** Granular field hiding even when a user can open the record — coordinators cannot see `Unit__c.List_Price__c`, `Project__c.Base_Rate_per_Sq_Ft__c`, or `Floor_Rise_per_Sq_Ft__c`; only `Sales_Management` exposes `Account.Commission_Percent__c`.

5. **Order of Execution & One Bug Fixed in US-21:**
   - *Talking Points:* Recite the simplified save order cleanly: *System Validation → Before-Save Flows → Before Triggers → Custom Validation Rules → Duplicate Rules → Database Save → After Triggers → Assignment / Auto-Response Rules → After-Save Flows → Roll-Up Summaries & Sharing Evaluation → Commit → Post-Commit Emails.*
   - **US-21 Defect RCA Note:** *(Insert the exact Symptom, Root Cause, Order-of-Execution step, Fix, and Prevention from the two defects you resolved in the US-21 trainer bug pack — or pair with a real build bug such as: why Criteria Sharing rejected Currency `Amount` and required `Deal_Amount_Numeric__c` updated in Before-Save Flow prior to Step 11 Sharing evaluation, or why `Opportunity.Unit__c` lookup filter had to be Optional so After-Save Flow / Before-Save saves don't fail once a Unit turns `Blocked`/`Booked`.)*

---

## Segment 4: Close (~30 Seconds | `16:00 – 16:30`)

- **Screen:** **Dashboards → `PropNest Sales Command Centre`** (viewed as Sales Director / Admin).
- **Talking Points:**
  - Summarize business readiness: automated lead capture and nightly scoring, zero double-bookings, audit-proof pricing and multi-step margin approval, Platform-licence cost savings for site visit & inventory teams, and real-time KPI visibility across projects.
  - Thank the Sales Director / stakeholders and invite sign-off for rollout.
