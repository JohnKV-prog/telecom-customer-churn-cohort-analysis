/* ============================================================================
   PROJECT: Telecom Customer Churn & Retention Cohort Analysis
   SCRIPT:  01_data_cleaning.sql
   PURPOSE: 1. Audit primary keys, duplicates, and NULL values across raw tables
            2. Inspect categorical values and business logic anomalies
            3. Create a clean, enriched analytical view (vw_telecom_churn_clean)
   ============================================================================ */

-- ============================================================================
-- SECTION 1: DATA QUALITY & DUPLICATE AUDIT
-- ============================================================================

-- 1A. Verify row counts and check for duplicate customer_ids
SELECT 
    COUNT(*) AS total_rows,
    COUNT(DISTINCT customer_id) AS unique_customers,
    COUNT(*) - COUNT(DISTINCT customer_id) AS duplicate_count
FROM customer_churn;

-- 1B. Check referential integrity (any customer zip codes missing from lookup?)
SELECT 
    COUNT(*) AS unmatched_zip_rows
FROM customer_churn c
LEFT JOIN zipcode_population z ON c.zip_code = z.zip_code
WHERE z.zip_code IS NULL;

-- 1C. Audit NULL counts across key analytical columns
SELECT
    COUNT(*) FILTER (WHERE customer_status IS NULL) AS null_status,
    COUNT(*) FILTER (WHERE tenure_in_months IS NULL) AS null_tenure,
    COUNT(*) FILTER (WHERE contract IS NULL) AS null_contract,
    COUNT(*) FILTER (WHERE monthly_charge IS NULL) AS null_monthly_charge,
    COUNT(*) FILTER (WHERE total_revenue IS NULL) AS null_total_revenue,
    COUNT(*) FILTER (WHERE internet_type IS NULL) AS null_internet_type,
    COUNT(*) FILTER (WHERE offer IS NULL) AS null_offer,
    COUNT(*) FILTER (WHERE churn_category IS NULL) AS null_churn_category,
    COUNT(*) FILTER (WHERE churn_reason IS NULL) AS null_churn_reason
FROM customer_churn;


-- ============================================================================
-- SECTION 2: INVESTIGATE STRUCTURAL NULLS & CATEGORICAL VALUES
-- ============================================================================

-- 2A. Inspect customer_status distribution ('Stayed', 'Churned', 'Joined')
SELECT 
    customer_status,
    COUNT(*) AS customer_count,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER(), 2) AS pct_of_total
FROM customer_churn
GROUP BY customer_status
ORDER BY customer_count DESC;

-- 2B. Confirm why internet_type, offer, and churn_category have NULLs
-- (Expected: Customers without internet_service have NULL internet_type;
--  non-churned customers have NULL churn_category/churn_reason)
SELECT 
    internet_service,
    COALESCE(internet_type, 'NULL') AS internet_type_val,
    COUNT(*) AS row_count
FROM customer_churn
GROUP BY internet_service, internet_type
ORDER BY internet_service, row_count DESC;


-- ============================================================================
-- SECTION 3: BUILD CLEAN ANALYTICAL VIEW (vw_telecom_churn_clean)
-- ============================================================================

DROP VIEW IF EXISTS vw_telecom_churn_clean;

CREATE VIEW vw_telecom_churn_clean AS
SELECT
    -- Primary Keys & Demographics
    c.customer_id,
    c.gender,
    c.age,
    CASE 
        WHEN c.age < 30 THEN 'Under 30'
        WHEN c.age BETWEEN 30 AND 44 THEN '30-44'
        WHEN c.age BETWEEN 45 AND 59 THEN '45-59'
        ELSE '60+'
    END AS age_group,
    c.married,
    c.number_of_dependents,
    CASE WHEN c.number_of_dependents > 0 THEN 'Yes' ELSE 'No' END AS has_dependents,
    c.city,
    c.zip_code,
    z.population AS zip_population,
    c.latitude,
    c.longitude,

    -- Tenure & Standardized Cohorts
    c.tenure_in_months,
    CASE
        WHEN c.tenure_in_months <= 6 THEN '0-6 Months'
        WHEN c.tenure_in_months BETWEEN 7 AND 12 THEN '7-12 Months'
        WHEN c.tenure_in_months BETWEEN 13 AND 24 THEN '13-24 Months'
        WHEN c.tenure_in_months BETWEEN 25 AND 48 THEN '25-48 Months'
        ELSE '49+ Months'
    END AS tenure_cohort,

    -- Account & Contract Details (Imputing structural NULLs cleanly)
    COALESCE(c.offer, 'No Offer') AS offer_clean,
    c.contract,
    c.paperless_billing,
    c.payment_method,
    c.number_of_referrals,

    -- Services & Add-On Stickiness Score
    c.phone_service,
    c.multiple_lines,
    c.internet_service,
    CASE 
        WHEN c.internet_service = 'No' THEN 'No Internet'
        ELSE COALESCE(c.internet_type, 'Unknown')
    END AS internet_type_clean,
    c.avg_monthly_gb_download,
    c.online_security,
    c.online_backup,
    c.device_protection_plan,
    c.premium_tech_support,
    c.streaming_tv,
    c.streaming_movies,
    c.streaming_music,
    c.unlimited_data,

    -- Engineered Feature: Count of Security & Support Add-Ons (0 to 4)
    (
        CASE WHEN c.online_security = 'Yes' THEN 1 ELSE 0 END +
        CASE WHEN c.online_backup = 'Yes' THEN 1 ELSE 0 END +
        CASE WHEN c.device_protection_plan = 'Yes' THEN 1 ELSE 0 END +
        CASE WHEN c.premium_tech_support = 'Yes' THEN 1 ELSE 0 END
    ) AS protection_addon_count,

    -- Financial Metrics (Ensuring zero NULLs in numeric calculations)
    COALESCE(c.monthly_charge, 0) AS monthly_charge,
    COALESCE(c.total_charges, 0) AS total_charges,
    COALESCE(c.total_refunds, 0) AS total_refunds,
    COALESCE(c.total_extra_data_charges, 0) AS total_extra_data_charges,
    COALESCE(c.total_long_distance_charges, 0) AS total_long_distance_charges,
    COALESCE(c.total_revenue, 0) AS total_revenue,

    -- Standardized Churn Flags & Reasons
    c.customer_status,
    CASE 
        WHEN c.customer_status = 'Churned' THEN 1 
        ELSE 0 
    END AS is_churned,
    CASE 
        WHEN c.customer_status = 'Churned' THEN COALESCE(c.churn_category, 'Uncategorized')
        ELSE 'Not Churned'
    END AS churn_category_clean,
    CASE 
        WHEN c.customer_status = 'Churned' THEN COALESCE(c.churn_reason, 'Unspecified')
        ELSE 'Not Churned'
    END AS churn_reason_clean

FROM customer_churn c
LEFT JOIN zipcode_population z 
    ON c.zip_code = z.zip_code;


-- ============================================================================
-- SECTION 4: VERIFY CLEAN VIEW OUTPUT
-- ============================================================================

SELECT 
    customer_status,
    is_churned,
    tenure_cohort,
    COUNT(*) AS customers,
    ROUND(SUM(monthly_charge), 2) AS total_mrr,
    ROUND(SUM(total_revenue), 2) AS cumulative_revenue
FROM vw_telecom_churn_clean
GROUP BY customer_status, is_churned, tenure_cohort
ORDER BY customer_status, tenure_cohort;
