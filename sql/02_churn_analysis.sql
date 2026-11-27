/* ============================================================================
   PROJECT: Telecom Customer Churn & Retention Cohort Analysis
   SCRIPT:  02_churn_analysis.sql
   PURPOSE: Extract executive KPIs, cohort churn drivers, revenue at risk,
            and prioritized retention call lists using CTEs & Window Functions.
   ============================================================================ */

-- ============================================================================
-- QUERY 1: EXECUTIVE KPI SUMMARY (OVERALL VS. ESTABLISHED BASE CHURN)
-- Business Question: What is our true churn rate and Monthly Recurring 
--                    Revenue (MRR) lost, separating brand-new 'Joined' users?
-- ============================================================================
WITH kpi_base AS (
    SELECT
        COUNT(*) AS total_customers,
        COUNT(*) FILTER (WHERE customer_status = 'Stayed') AS stayed_customers,
        COUNT(*) FILTER (WHERE customer_status = 'Joined') AS joined_customers,
        SUM(is_churned) AS churned_customers,
        SUM(monthly_charge) AS total_mrr,
        SUM(monthly_charge) FILTER (WHERE is_churned = 1) AS lost_mrr,
        SUM(total_revenue) AS cumulative_revenue,
        SUM(total_revenue) FILTER (WHERE is_churned = 1) AS churned_cumulative_revenue
    FROM vw_telecom_churn_clean
)
SELECT
    total_customers,
    stayed_customers,
    joined_customers,
    churned_customers,
    ROUND(100.0 * churned_customers / total_customers, 2) AS overall_churn_rate_pct,
    ROUND(100.0 * churned_customers / NULLIF(stayed_customers + churned_customers, 0), 2) AS established_base_churn_pct,
    ROUND(total_mrr, 2) AS total_mrr,
    ROUND(lost_mrr, 2) AS monthly_revenue_lost,
    ROUND(100.0 * lost_mrr / NULLIF(total_mrr, 0), 2) AS pct_mrr_lost,
    ROUND(churned_cumulative_revenue, 2) AS lifetime_revenue_lost
FROM kpi_base;


-- ============================================================================
-- QUERY 2: CONTRACT TYPE & TENURE COHORT VULNERABILITY MATRIX
-- Business Question: Where in the customer lifecycle—and under which 
--                    contract structures—is churn concentrated?
-- ============================================================================
SELECT
    contract,
    tenure_cohort,
    COUNT(*) AS total_customers,
    SUM(is_churned) AS churned_customers,
    ROUND(100.0 * SUM(is_churned) / COUNT(*), 2) AS churn_rate_pct,
    ROUND(SUM(monthly_charge) FILTER (WHERE is_churned = 1), 2) AS mrr_lost,
    ROUND(
        100.0 * SUM(is_churned) / SUM(SUM(is_churned)) OVER(), 
        2
    ) AS pct_of_all_churn
FROM vw_telecom_churn_clean
GROUP BY contract, tenure_cohort
ORDER BY 
    contract,
    CASE tenure_cohort
        WHEN '0-6 Months' THEN 1
        WHEN '7-12 Months' THEN 2
        WHEN '13-24 Months' THEN 3
        WHEN '25-48 Months' THEN 4
        ELSE 5
    END;


-- ============================================================================
-- QUERY 3: INTERNET INFRASTRUCTURE & ADD-ON STICKINESS ANALYSIS
-- Business Question: Does Fiber Optic pricing/service friction drive churn, 
--                    and do security/support add-ons reduce defection?
-- ============================================================================
WITH service_segments AS (
    SELECT
        internet_type_clean,
        protection_addon_count,
        COUNT(*) AS customers,
        SUM(is_churned) AS churned,
        ROUND(AVG(monthly_charge), 2) AS avg_monthly_charge,
        ROUND(100.0 * SUM(is_churned) / COUNT(*), 2) AS churn_rate_pct
    FROM vw_telecom_churn_clean
    WHERE internet_service = 'Yes'
    GROUP BY internet_type_clean, protection_addon_count
)
SELECT
    internet_type_clean,
    protection_addon_count,
    customers,
    churned,
    avg_monthly_charge,
    churn_rate_pct,
    ROUND(
        churn_rate_pct - AVG(churn_rate_pct) OVER(PARTITION BY internet_type_clean),
        2
    ) AS variance_vs_internet_avg
FROM service_segments
ORDER BY internet_type_clean, protection_addon_count;


-- ============================================================================
-- QUERY 4: ROOT-CAUSE CHURN DRIVERS & REVENUE IMPACT RANKING
-- Business Question: Which specific churn categories and reasons cost the 
--                    business the most recurring revenue?
-- ============================================================================
WITH churn_reasons AS (
    SELECT
        churn_category_clean AS churn_category,
        churn_reason_clean AS churn_reason,
        COUNT(*) AS churned_count,
        ROUND(SUM(monthly_charge), 2) AS mrr_lost,
        ROUND(AVG(tenure_in_months), 1) AS avg_tenure_months
    FROM vw_telecom_churn_clean
    WHERE is_churned = 1
    GROUP BY churn_category_clean, churn_reason_clean
)
SELECT
    churn_category,
    churn_reason,
    churned_count,
    mrr_lost,
    avg_tenure_months,
    ROUND(100.0 * mrr_lost / SUM(mrr_lost) OVER(), 2) AS pct_of_lost_mrr,
    DENSE_RANK() OVER(ORDER BY mrr_lost DESC) AS revenue_loss_rank
FROM churn_reasons
ORDER BY revenue_loss_rank
LIMIT 15;


-- ============================================================================
-- QUERY 5: PROMOTIONAL OFFER EFFECTIVENESS & PAYMENT FRICTION
-- Business Question: Which acquisition offers retain customers best, and how 
--                    does payment method correlate with churn?
-- ============================================================================
SELECT
    offer_clean AS promo_offer,
    payment_method,
    COUNT(*) AS total_customers,
    SUM(is_churned) AS churned_customers,
    ROUND(100.0 * SUM(is_churned) / COUNT(*), 2) AS churn_rate_pct,
    ROUND(AVG(total_revenue), 2) AS avg_ltv
FROM vw_telecom_churn_clean
GROUP BY offer_clean, payment_method
HAVING COUNT(*) >= 25
ORDER BY churn_rate_pct DESC;


-- ============================================================================
-- QUERY 6: ACTIONABLE RETENTION TARGET LIST (WINDOW FUNCTIONS)
-- Business Question: Who are the top 10% highest-spending active Month-to-Month
--                    customers in their first 12 months with 0 protection 
--                    add-ons (highest flight risk + highest revenue value)?
-- ============================================================================
WITH active_at_risk AS (
    SELECT
        customer_id,
        city,
        tenure_in_months,
        internet_type_clean,
        offer_clean,
        payment_method,
        monthly_charge,
        total_revenue,
        NTILE(10) OVER(ORDER BY monthly_charge DESC) AS spend_decile,
        PERCENT_RANK() OVER(ORDER BY monthly_charge ASC) AS spend_percentile
    FROM vw_telecom_churn_clean
    WHERE customer_status IN ('Stayed', 'Joined')
      AND contract = 'Month-to-Month'
      AND tenure_in_months <= 12
      AND protection_addon_count = 0
)
SELECT
    customer_id,
    city,
    tenure_in_months,
    internet_type_clean,
    offer_clean,
    payment_method,
    monthly_charge,
    ROUND((spend_percentile * 100)::NUMERIC, 1) AS monthly_spend_pct_rank
FROM active_at_risk
WHERE spend_decile = 1
ORDER BY monthly_charge DESC, tenure_in_months ASC;
