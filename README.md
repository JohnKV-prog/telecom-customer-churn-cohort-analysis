# Telecom Customer Churn & Retention Cohort Analysis

## Executive Summary
A subscription telecom provider faces elevated customer churn and recurring revenue loss, particularly among early-tenure and month-to-month subscribers. Using PostgreSQL and Power BI on the Maven Analytics Telecom Customer Churn dataset (**7,043** customer records across **1,671** zip codes), this project diagnoses where churn concentrates, quantifies lost Monthly Recurring Revenue (MRR), and identifies high-value active accounts for proactive retention outreach.

### Headline Findings (SQL Queries 1–6)
* **Overall vs. Established Churn:** Across all **7,043** customers (**4,720** Stayed, **454** Joined, **1,869** Churned), the overall churn rate is **26.54%** (**28.37%** among established `Stayed` + `Churned` customers).
* **Revenue Impact:** Churned accounts represent **$137,086.65** in lost Monthly Recurring Revenue (**30.61%** of total MRR of **$447,907.55**) and **$3,684,459.82** in cumulative lifetime revenue.
  
* **Lifecycle & Contract Risk:** Churn peaks in the **0-6 Months** tenure cohort and is heavily concentrated in **Month-to-Month** contracts, accounting for **41.73%** of all churned customers.
  
* **Service & Add-On Stickiness:** **Fiber Optic** subscribers with **0** protection add-ons churn at **62.73%** versus **8.38% to 18.93%** for customers with **3–4** protection add-ons (a **-14.40 to -24.95** percentage-point variance).
  
* **Top Revenue-Losing Churn Driver:** The #1 churn reason by lost MRR is **"Competitor had better devices"** (**Competitor Category**), costing **$23,891.50/month** (**17.43%** of lost MRR) with an average tenure of **16.2** months.

* **Immediate Retention Action:** Query 6 isolates **55** top-decile (`spend_decile = 1`) active Month-to-Month customers in their first 12 months with zero protection add-ons—representing **$4,536.60/month** (**$54,439.20/year**) in high-priority retention saves.

---

## Business Problem & Objectives
High churn erodes subscription margins and forces teams to overspend on customer acquisition just to stay flat. This analysis answers four core operational questions:
1. What is the baseline churn rate and monthly/lifetime revenue lost when separating brand-new (`Joined`) users from established accounts?
2. Which tenure cohorts, contract types, internet tiers, and payment/offer combinations carry the highest churn risk?
3. Which specific churn reasons drive the largest share of lost MRR?
4. Which active, high-spend, early-tenure accounts should a retention specialist prioritize first?

---

## Data Architecture & Cleaning Pipeline
* **Source Data:** Maven Analytics *Telecom Customer Churn* dataset (`customer_churn` with 7,043 rows and `zipcode_population` with 1,671 rows), loaded into a local PostgreSQL (`telecom_churn`) database.
* **Data Cleaning (`sql/01_data_cleaning.sql`):**
  * Verified primary key uniqueness on `customer_id` (**[0]** duplicates) and checked zip code join coverage (**[X]** unmatched zip rows).
  * Audited `NULL` values across key fields and preserved structural `NULL`s (such as `internet_type` when `internet_service = 'No'`, and `churn_category`/`churn_reason` for non-churned accounts) rather than dropping valid records.
  * Created the analytical view `vw_telecom_churn_clean` with standardized tenure cohorts (`0-6 Months` to `49+ Months`), age brackets, clean `COALESCE` labels, and a `protection_addon_count` feature (`0` to `4` across online security, online backup, device protection, and premium tech support).

---

## Detailed SQL Analysis (`sql/02_churn_analysis.sql`)

### 1. Executive KPIs & Revenue Lost (Query 1)
* **Total Customers:** 7,043 (`Stayed`: **4,720**, `Joined`: **454**, `Churned`: **1,869**)
* **Overall Churn Rate:** **26.54%** | **Established Base Churn Rate:** **28.37%**
* **Total MRR:** **$447,907.55** | **Lost MRR:** **$137,086.65** (**30.61%** of MRR)
* **Cumulative Revenue Lost (Churned):** **$3,684,459.82**

### 2. Contract & Tenure Cohort Matrix (Query 2)
* **Highest-Churn Contract + Tenure Segment:** **Month-to-month** in **0-6 months tenure** at **57.06%** churn (**780** churned out of **1,367** customers).
* **Largest Share of Total Churn:** **Month-to-month** in **0-6 months tenure** drives **41.73%** of all churn events and **$48,643.20** in lost MRR.

### 3. Internet Type & Protection Add-On Stickiness (Query 3)
* **Fiber Optic (Highest Volume & Risk):** Customers with **0** add-ons churn at **62.73%** (520/829; avg monthly charge: **$78.21**, **+29.40 pp** above tier avg), dropping to **8.38%** at **4** add-ons (16/191; avg monthly charge: **$108.85**, **-24.95 pp** below tier avg).
* **Cable:** Churn falls from **55.92%** (0 add-ons) to **4.04%** (4 add-ons).
* **DSL:** Churn falls from **39.51%** (0 add-ons) to **2.78%** (4 add-ons).
* **Key Takeaway:** Although adding protection services increases average monthly charges by ~$30/month, every single internet tier sees a sharp, step-by-step drop in churn—proving that bundling security, backup, device protection, and tech support creates strong product stickiness.

### 4. Top Churn Reasons by Lost MRR (Query 4)
| Rank | Churn Category | Churn Reason | Churned Customers | Avg Tenure (Mos) | Lost MRR ($) | % of Lost MRR |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: |
| 1 | Competitor | Competitor had better devices | 313 | 16.2 | $23,891.50 | 17.43% |
| 2 | Competitor | Competitor made better offer | 311 | 16.5 | $22,903.35 | 16.71% |
| 3 | Attitude | Attitude of support person | 220 | 17.3 | $14,934.70 | 10.89% |
| 4 | Other | Don't know | 130 | 18.4 | $9,646.60 | 7.04% |
| 5 | Competitor | Competitor offered more data | 117 | 23.2 | $9,371.40 | 6.84% |

* **Key Takeaway:** Competitor offers and device upgrades drive **46.51%** of total lost MRR across the top 6 reasons (**$63,742.85/month**), while **Attitude of support person** ranks #3 overall (**$14,934.70/month**)—highlighting an immediate CX/support coaching lever alongside device trade-in incentives.

### 5. Offers & Payment Method Friction (Query 5)
* **Highest-Churn Offer / Payment Combination (`COUNT >= 25`):** **Offer E** + **Mailed Check** at **67.44%** churn (58/86; avg LTV: **$203.99**), followed closely by **Offer E** + **Bank Withdrawal** at **63.27%** churn (286/452; avg LTV: **$344.41**).
* **Lowest-Churn / Highest-LTV Combination (`COUNT >= 25`):** **Offer A** + **Credit Card** at **5.86%** churn (14/239; avg LTV: **$6,865.59**), alongside **Offer A** + **Bank Withdrawal** at **7.72%** churn (21/272; avg LTV: **$7,196.74**).
* **Key Takeaway:** **Credit Card** users consistently churn at less than half the rate of **Bank Withdrawal** users across most offers and non-promo accounts, while **Offer E** drives heavy early defection and low lifetime value compared to **Offer A** and **Offer B**.

### 6. High-Value At-Risk Retention Call List (Query 6)
* Exported top-decile (`spend_decile = 1`) active Month-to-Month customers (`tenure_in_months <= 12`, `protection_addon_count = 0`) to `data/high_risk_retention_targets.csv` (**55** accounts, monthly charges ranging from **$74.85** to **$96.20**, totaling **$4,536.60/month** in recurring revenue).
* **Risk Concentration Inside Target List:** **100%** of the top-decile targets subscribe to **Fiber Optic** internet, and **83.6%** (**46/55**) use **Bank Withdrawal** or **Mailed Check** rather than Credit Card auto-pay—making them prime candidates for a bundled security/tech-support add-on offer paired with a 1-year contract upgrade.

---

## Actionable Recommendations
1. **First-Year Month-to-Month Onboarding & Contract Migration:** Target Month-to-Month customers during their first 6–12 months with structured check-ins and an incentive (e.g., discounted security/tech-support bundle or bill credit) to transition onto 1-year or 2-year commitments.
2. **Proactive Outreach to High-Spend Zero-Add-On Accounts:** Assign retention specialists to the **[XX]** high-spend early-tenure accounts from Query 6 before friction escalates into cancellation.
3. **Address Top Root-Cause Friction (`Query 4`):** Focus product, pricing, and support interventions on the top 2–3 churn reasons driving the highest share of lost MRR rather than treating all cancellations equally.
4. **Reduce Payment & Promo Friction (`Query 5`):** Encourage recurring auto-pay methods where churn is lower and review promotional offers showing elevated early defection.

---

## Power BI Dashboard & Repository Structure
* **Dashboard (`powerbi/`):**
![Executive Churn Overview](powerbi/page1_executive_overview.png)
![Churn Risk Demographics](powerbi/page2_retention_targets.png)

* 
```markdown
├── data/
│   └── high_risk_retention_targets.csv
├── powerbi/
│   ├── telecom_churn_dashboard.pbix
│   └── page1_executive_overview.png
│   └── page2_retention_targets.png
├── sql/
│   ├── 01_data_cleaning.sql
│   └── 02_churn_analysis.sql
└── README.md
