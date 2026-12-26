create database UnitedHealthCare_Analysis;
use UnitedHealthCare_Analysis;
select* from beneficiarydata;
describe beneficiarydata;

CREATE OR REPLACE VIEW all_claims AS
SELECT
    'IP' AS ClaimType,
    ClaimID,
    BeneID,
    Provider,
    ClaimStartDt,
    ClaimEndDt,
    AdmissionDt,
    DischargeDt,
    InscClaimAmtReimbursed,
    DeductibleAmtPaid,
    AttendingPhysician,
    OperatingPhysician,
    OtherPhysician,
    DiagnosisGroupCode,
    ClmAdmitDiagnosisCode,
    ClmDiagnosisCode_1,
    ClmDiagnosisCode_2,
    ClmDiagnosisCode_3,
    ClmDiagnosisCode_4,
    ClmDiagnosisCode_5,
    ClmDiagnosisCode_6,
    ClmDiagnosisCode_7,
    ClmDiagnosisCode_8,
    ClmDiagnosisCode_9,
    ClmDiagnosisCode_10,
    ClmProcedureCode_1,
    ClmProcedureCode_2,
    ClmProcedureCode_3,
    ClmProcedureCode_4,
    ClmProcedureCode_5,
    ClmProcedureCode_6
FROM Inpatientdata

UNION ALL

SELECT
    'OP' AS ClaimType,
    ClaimID,
    BeneID,
    Provider,
    ClaimStartDt,
    ClaimEndDt,
    CAST(NULL AS DATE) AS AdmissionDt,
    CAST(NULL AS DATE) AS DischargeDt,
    InscClaimAmtReimbursed,
    DeductibleAmtPaid,
    AttendingPhysician,
    OperatingPhysician,
    OtherPhysician,
    CAST(NULL AS CHAR(10)) AS DiagnosisGroupCode,
    ClmAdmitDiagnosisCode,
    ClmDiagnosisCode_1,
    ClmDiagnosisCode_2,
    ClmDiagnosisCode_3,
    ClmDiagnosisCode_4,
    ClmDiagnosisCode_5,
    ClmDiagnosisCode_6,
    ClmDiagnosisCode_7,
    ClmDiagnosisCode_8,
    ClmDiagnosisCode_9,
    ClmDiagnosisCode_10,
    ClmProcedureCode_1,
    ClmProcedureCode_2,
    ClmProcedureCode_3,
    ClmProcedureCode_4,
    ClmProcedureCode_5,
    ClmProcedureCode_6
FROM Outpatientdata;

select * from all_claims;

/* ============================================================
   Q1. PATIENT DEMOGRAPHICS BY STATE
   Patients, average age, % female, % ESRD, % with 4+ conditions.
   Rank states by patient count.
   ============================================================ */

WITH patient_features AS (
    SELECT
        BeneID,
        State,
        Gender,
        RenalDiseaseIndicator,
        TIMESTAMPDIFF(
            YEAR,
            DOB,
            COALESCE(DOD, '2009-12-01')
        ) AS age_years,
        (
            (ChronicCond_Alzheimer = 1) +
            (ChronicCond_Heartfailure = 1) +
            (ChronicCond_KidneyDisease = 1) +
            (ChronicCond_Cancer = 1) +
            (ChronicCond_ObstrPulmonary = 1) +
            (ChronicCond_Depression = 1) +
            (ChronicCond_Diabetes = 1) +
            (ChronicCond_IschemicHeart = 1) +
            (ChronicCond_Osteoporasis = 1) +
            (ChronicCond_rheumatoidarthritis = 1) +
            (ChronicCond_stroke = 1)
        ) AS chronic_condition_count
    FROM Beneficiarydata
)
SELECT
    State AS state_code,
    COUNT(*) AS patient_count,
    ROUND(AVG(age_years), 2) AS average_age,
    ROUND(100.0 * SUM(Gender = 2) / COUNT(*), 2) AS pct_female,
    ROUND(
        100.0 * SUM(RenalDiseaseIndicator = 'Y') / COUNT(*), 2
    ) AS pct_esrd,
    ROUND(
        100.0 * SUM(chronic_condition_count >= 4) / COUNT(*), 2
    ) AS pct_with_4plus_conditions,
    RANK() OVER (ORDER BY COUNT(*) DESC) AS state_patient_rank
FROM patient_features
GROUP BY State
ORDER BY patient_count DESC;

/* ============================================================
   Q2A. CLAIMS VOLUME AND COST BY CLAIM TYPE
   Number of claims, total reimbursement, average per claim,
   and share of total spend.
   ============================================================ */

WITH type_totals AS (
    SELECT
        ClaimType,
        COUNT(*) AS claim_count,
        SUM(InscClaimAmtReimbursed) AS total_reimbursed
    FROM all_claims
    GROUP BY ClaimType
)
SELECT
    ClaimType,
    claim_count,
    ROUND(total_reimbursed, 2) AS total_reimbursed,
    ROUND(total_reimbursed / NULLIF(claim_count, 0), 2)
        AS avg_reimbursement_per_claim,
    ROUND(
        100.0 * total_reimbursed /
        NULLIF(SUM(total_reimbursed) OVER (), 0), 2
    ) AS pct_of_total_spend
FROM type_totals
ORDER BY total_reimbursed DESC;

/* ============================================================
   Q2B. MONTHLY CLAIM COUNTS AND REIMBURSEMENT FOR 2009
   LAG calculates month-over-month change.
   ============================================================ */

WITH monthly AS (
    SELECT
        YEAR(ClaimStartDt) AS claim_year,
        MONTH(ClaimStartDt) AS claim_month,
        COUNT(*) AS claim_count,
        SUM(InscClaimAmtReimbursed) AS total_reimbursed
    FROM all_claims
    WHERE ClaimStartDt >= '2009-01-01'
      AND ClaimStartDt <  '2010-01-01'
    GROUP BY YEAR(ClaimStartDt), MONTH(ClaimStartDt)
),
with_previous AS (
    SELECT
        *,
        LAG(claim_count) OVER (
            ORDER BY claim_year, claim_month
        ) AS previous_month_claims,
        LAG(total_reimbursed) OVER (
            ORDER BY claim_year, claim_month
        ) AS previous_month_reimbursement
    FROM monthly
)
SELECT
    claim_year,
    claim_month,
    claim_count,
    ROUND(total_reimbursed, 2) AS total_reimbursed,
    claim_count - previous_month_claims AS claim_count_change,
    ROUND(
        100.0 * (claim_count - previous_month_claims) /
        NULLIF(previous_month_claims, 0), 2
    ) AS claim_count_mom_pct,
    ROUND(
        total_reimbursed - previous_month_reimbursement, 2
    ) AS reimbursement_change,
    ROUND(
        100.0 * (total_reimbursed - previous_month_reimbursement) /
        NULLIF(previous_month_reimbursement, 0), 2
    ) AS reimbursement_mom_pct
FROM with_previous
ORDER BY claim_year, claim_month;

   /* Q3. CHRONIC CONDITION BURDEN
   Number and % of patients with each condition; average claim
   reimbursement per patient with and without the condition;
   rank by reimbursement cost gap.
   ============================================================ */

WITH patient_conditions AS (
    SELECT BeneID, 'Alzheimer' AS condition_name,
           (ChronicCond_Alzheimer = 1) AS has_condition
    FROM Beneficiarydata
    UNION ALL
    SELECT BeneID, 'Heart failure', (ChronicCond_Heartfailure = 1)
    FROM Beneficiarydata
    UNION ALL
    SELECT BeneID, 'Kidney disease', (ChronicCond_KidneyDisease = 1)
    FROM Beneficiarydata
    UNION ALL
    SELECT BeneID, 'Cancer', (ChronicCond_Cancer = 1)
    FROM Beneficiarydata
    UNION ALL
    SELECT BeneID, 'Obstructive pulmonary disease',
           (ChronicCond_ObstrPulmonary = 1)
    FROM Beneficiarydata
    UNION ALL
    SELECT BeneID, 'Depression', (ChronicCond_Depression = 1)
    FROM Beneficiarydata
    UNION ALL
    SELECT BeneID, 'Diabetes', (ChronicCond_Diabetes = 1)
    FROM Beneficiarydata
    UNION ALL
    SELECT BeneID, 'Ischemic heart disease',
           (ChronicCond_IschemicHeart = 1)
    FROM Beneficiarydata
    UNION ALL
    SELECT BeneID, 'Osteoporosis', (ChronicCond_Osteoporasis = 1)
    FROM Beneficiarydata
    UNION ALL
    SELECT BeneID, 'Rheumatoid arthritis',
           (ChronicCond_rheumatoidarthritis = 1)
    FROM Beneficiarydata
    UNION ALL
    SELECT BeneID, 'Stroke', (ChronicCond_stroke = 1)
    FROM Beneficiarydata
),
patient_spend AS (
    SELECT
        BeneID,
        SUM(InscClaimAmtReimbursed) AS total_reimbursed
    FROM all_claims
    GROUP BY BeneID
),
condition_costs AS (
    SELECT
        pc.condition_name,
        COUNT(*) AS total_patients,
        SUM(pc.has_condition) AS patients_with_condition,
        AVG(CASE WHEN pc.has_condition = 1
                 THEN COALESCE(ps.total_reimbursed, 0) END)
            AS avg_spend_with_condition,
        AVG(CASE WHEN pc.has_condition = 0
                 THEN COALESCE(ps.total_reimbursed, 0) END)
            AS avg_spend_without_condition
    FROM patient_conditions pc
    LEFT JOIN patient_spend ps
        ON pc.BeneID = ps.BeneID
    GROUP BY pc.condition_name
)
SELECT
    condition_name,
    patients_with_condition,
    ROUND(
        100.0 * patients_with_condition /
        NULLIF(total_patients, 0), 2
    ) AS pct_patients_with_condition,
    ROUND(avg_spend_with_condition, 2)
        AS avg_reimbursed_per_patient_with,
    ROUND(avg_spend_without_condition, 2)
        AS avg_reimbursed_per_patient_without,
    ROUND(
        avg_spend_with_condition - avg_spend_without_condition, 2
    ) AS cost_gap,
    RANK() OVER (
        ORDER BY
            avg_spend_with_condition - avg_spend_without_condition DESC
    ) AS cost_gap_rank
FROM condition_costs
ORDER BY cost_gap_rank;

/* ============================================================
   Q4A. COMORBIDITY AND COST
   Group patients by chronic condition count:
   0, 1-2, 3-4, 5-6, 7+.
   ============================================================ */

WITH patient_condition_count AS (
    SELECT
        BeneID,
        (
            (ChronicCond_Alzheimer = 1) +
            (ChronicCond_Heartfailure = 1) +
            (ChronicCond_KidneyDisease = 1) +
            (ChronicCond_Cancer = 1) +
            (ChronicCond_ObstrPulmonary = 1) +
            (ChronicCond_Depression = 1) +
            (ChronicCond_Diabetes = 1) +
            (ChronicCond_IschemicHeart = 1) +
            (ChronicCond_Osteoporasis = 1) +
            (ChronicCond_rheumatoidarthritis = 1) +
            (ChronicCond_stroke = 1)
        ) AS chronic_count
    FROM Beneficiarydata
),
patient_claim_metrics AS (
    SELECT
        BeneID,
        COUNT(*) AS claim_count,
        SUM(InscClaimAmtReimbursed) AS total_reimbursed
    FROM all_claims
    GROUP BY BeneID
),
patient_summary AS (
    SELECT
        pcc.BeneID,
        pcc.chronic_count,
        COALESCE(pcm.claim_count, 0) AS claim_count,
        COALESCE(pcm.total_reimbursed, 0) AS total_reimbursed,
        CASE
            WHEN pcc.chronic_count = 0 THEN '0'
            WHEN pcc.chronic_count BETWEEN 1 AND 2 THEN '1-2'
            WHEN pcc.chronic_count BETWEEN 3 AND 4 THEN '3-4'
            WHEN pcc.chronic_count BETWEEN 5 AND 6 THEN '5-6'
            ELSE '7+'
        END AS chronic_group
    FROM patient_condition_count pcc
    LEFT JOIN patient_claim_metrics pcm
        ON pcc.BeneID = pcm.BeneID
)
SELECT
    chronic_group,
    COUNT(*) AS patients,
    ROUND(AVG(claim_count), 2) AS avg_claims_per_patient,
    ROUND(AVG(total_reimbursed), 2)
        AS avg_reimbursed_per_patient
FROM patient_summary
GROUP BY chronic_group
ORDER BY
    CASE chronic_group
        WHEN '0' THEN 1
        WHEN '1-2' THEN 2
        WHEN '3-4' THEN 3
        WHEN '5-6' THEN 4
        ELSE 5
    END;

    /* ============================================================
   Q4B. SHARE OF TOTAL SPEND FROM TOP 10% OF PATIENTS
   NTILE(10) places the highest-spend patients in decile 1.
   ============================================================ */

WITH patient_spend AS (
    SELECT
        BeneID,
        SUM(InscClaimAmtReimbursed) AS total_reimbursed
    FROM all_claims
    GROUP BY BeneID
),
patient_deciles AS (
    SELECT
        BeneID,
        total_reimbursed,
        NTILE(10) OVER (
            ORDER BY total_reimbursed DESC, BeneID
        ) AS spend_decile
    FROM patient_spend
)
SELECT
    ROUND(
        100.0 * SUM(
            CASE WHEN spend_decile = 1
                 THEN total_reimbursed ELSE 0 END
        ) / NULLIF(SUM(total_reimbursed), 0), 2
    ) AS top_10pct_patient_share_of_spend,
    COUNT(CASE WHEN spend_decile = 1 THEN 1 END)
        AS patients_in_top_decile,
    COUNT(*) AS patients_with_claims
FROM patient_deciles;

/* ============================================================
   Q5A. HOSPITAL STAYS: TOP 10 MOST FREQUENT DRGs
   LOS = DischargeDt - AdmissionDt.
   A zero-day stay counts as one day for cost-per-day.
   ============================================================ */

WITH inpatient_stays AS (
    SELECT
        ClaimID,
        Provider,
        BeneID,
        DiagnosisGroupCode,
        InscClaimAmtReimbursed,
        DATEDIFF(DischargeDt, AdmissionDt) AS los_days,
        GREATEST(DATEDIFF(DischargeDt, AdmissionDt), 1)
            AS los_days_for_cost
    FROM Inpatientdata
    WHERE AdmissionDt IS NOT NULL
      AND DischargeDt IS NOT NULL
),
drg_summary AS (
    SELECT
        DiagnosisGroupCode,
        COUNT(*) AS admission_count,
        AVG(los_days) AS avg_los,
        AVG(InscClaimAmtReimbursed) AS avg_reimbursed,
        SUM(InscClaimAmtReimbursed) /
            NULLIF(SUM(los_days_for_cost), 0) AS cost_per_inpatient_day
    FROM inpatient_stays
    GROUP BY DiagnosisGroupCode
),
ranked_drgs AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            ORDER BY admission_count DESC, DiagnosisGroupCode
        ) AS drg_frequency_rank
    FROM drg_summary
)
SELECT
    DiagnosisGroupCode,
    admission_count,
    ROUND(avg_los, 2) AS avg_los_days,
    ROUND(avg_reimbursed, 2) AS avg_reimbursed,
    ROUND(cost_per_inpatient_day, 2) AS cost_per_inpatient_day
FROM ranked_drgs
WHERE drg_frequency_rank <= 10
ORDER BY drg_frequency_rank;

/* ============================================================
   Q5B. AVERAGE REIMBURSEMENT BY LENGTH-OF-STAY BAND
   ============================================================ */

WITH inpatient_stays AS (
    SELECT
        ClaimID,
        InscClaimAmtReimbursed,
        DATEDIFF(DischargeDt, AdmissionDt) AS los_days
    FROM Inpatientdata
    WHERE AdmissionDt IS NOT NULL
      AND DischargeDt IS NOT NULL
)
SELECT
    CASE
        WHEN los_days = 0 THEN '0 days'
        WHEN los_days BETWEEN 1 AND 3 THEN '1-3 days'
        WHEN los_days BETWEEN 4 AND 7 THEN '4-7 days'
        WHEN los_days BETWEEN 8 AND 14 THEN '8-14 days'
        ELSE '15+ days'
    END AS los_band,
    COUNT(*) AS admissions,
    ROUND(AVG(InscClaimAmtReimbursed), 2)
        AS avg_reimbursed_per_admission
FROM inpatient_stays
GROUP BY
    CASE
        WHEN los_days = 0 THEN '0 days'
        WHEN los_days BETWEEN 1 AND 3 THEN '1-3 days'
        WHEN los_days BETWEEN 4 AND 7 THEN '4-7 days'
        WHEN los_days BETWEEN 8 AND 14 THEN '8-14 days'
        ELSE '15+ days'
    END
ORDER BY
    CASE los_band
        WHEN '0 days' THEN 1
        WHEN '1-3 days' THEN 2
        WHEN '4-7 days' THEN 3
        WHEN '8-14 days' THEN 4
        ELSE 5
    END;

    /* ============================================================
   Q6. 30-DAY READMISSIONS
   Readmission = admission starting 0-30 days after the same
   patient's previous discharge.
   Provider ranking is limited to providers with >=20 admissions.
   ============================================================ */

WITH admission_history AS (
    SELECT
        ClaimID,
        BeneID,
        Provider,
        AdmissionDt,
        DischargeDt,
        LAG(DischargeDt) OVER (
            PARTITION BY BeneID
            ORDER BY AdmissionDt, ClaimID
        ) AS previous_discharge
    FROM Inpatientdata
    WHERE AdmissionDt IS NOT NULL
      AND DischargeDt IS NOT NULL
),
readmission_flags AS (
    SELECT
        *,
        DATEDIFF(AdmissionDt, previous_discharge)
            AS days_since_previous_discharge,
        CASE
            WHEN previous_discharge IS NOT NULL
             AND DATEDIFF(AdmissionDt, previous_discharge)
                 BETWEEN 0 AND 30
            THEN 1 ELSE 0
        END AS is_30_day_readmission
    FROM admission_history
),
overall_rate AS (
    SELECT
        SUM(is_30_day_readmission) AS readmissions,
        COUNT(*) AS admissions,
        100.0 * SUM(is_30_day_readmission) /
            NULLIF(COUNT(*), 0) AS overall_readmission_rate
    FROM readmission_flags
),
provider_rates AS (
    SELECT
        Provider,
        COUNT(*) AS admissions,
        SUM(is_30_day_readmission) AS readmissions,
        100.0 * SUM(is_30_day_readmission) /
            NULLIF(COUNT(*), 0) AS readmission_rate
    FROM readmission_flags
    GROUP BY Provider
)
SELECT
    pr.Provider,
    pr.admissions,
    pr.readmissions,
    ROUND(pr.readmission_rate, 2) AS readmission_rate_pct,
    ROUND(orate.overall_readmission_rate, 2)
        AS overall_readmission_rate_pct,
    RANK() OVER (
        ORDER BY pr.readmission_rate DESC
    ) AS provider_readmission_rank
FROM provider_rates pr
CROSS JOIN overall_rate orate
WHERE pr.admissions >= 20
ORDER BY pr.readmission_rate DESC, pr.Provider;

/* ============================================================
   Q7A. PROVIDER CONCENTRATION
   Rank providers by reimbursement and calculate cumulative
   spend share. Identify the minimum number reaching 80%.
   ============================================================ */

WITH provider_spend AS (
    SELECT
        Provider,
        COUNT(*) AS claims,
        SUM(InscClaimAmtReimbursed) AS total_reimbursed
    FROM all_claims
    GROUP BY Provider
),
provider_running AS (
    SELECT
        Provider,
        claims,
        total_reimbursed,
        RANK() OVER (
            ORDER BY total_reimbursed DESC
        ) AS provider_rank,
        SUM(total_reimbursed) OVER (
            ORDER BY total_reimbursed DESC, Provider
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS cumulative_reimbursed,
        SUM(total_reimbursed) OVER () AS overall_reimbursed
    FROM provider_spend
),
provider_shares AS (
    SELECT
        *,
        100.0 * cumulative_reimbursed /
            NULLIF(overall_reimbursed, 0) AS cumulative_spend_pct
    FROM provider_running
)
SELECT
    MIN(provider_rank) AS providers_needed_to_reach_80pct_spend
FROM provider_shares
WHERE cumulative_spend_pct >= 80;

/* ============================================================
   Q7B. TOP 10 PROVIDERS
   Claims, unique patients, unique attending physicians,
   and average reimbursement per claim.
   ============================================================ */

SELECT
    Provider,
    COUNT(*) AS claims,
    COUNT(DISTINCT BeneID) AS unique_patients,
    COUNT(DISTINCT AttendingPhysician)
        AS unique_attending_physicians,
    ROUND(SUM(InscClaimAmtReimbursed), 2) AS total_reimbursed,
    ROUND(AVG(InscClaimAmtReimbursed), 2)
        AS avg_reimbursement_per_claim
FROM all_claims
GROUP BY Provider
ORDER BY total_reimbursed DESC
LIMIT 10;

/* ============================================================
   Q8A. PHYSICIAN NETWORK
   Attending physicians billing through more than one provider.
   ============================================================ */

SELECT
    AttendingPhysician,
    COUNT(DISTINCT Provider) AS number_of_providers,
    COUNT(*) AS claims,
    ROUND(SUM(InscClaimAmtReimbursed), 2) AS total_reimbursed
FROM all_claims
WHERE AttendingPhysician IS NOT NULL
  AND AttendingPhysician <> ''
GROUP BY AttendingPhysician
HAVING COUNT(DISTINCT Provider) > 1
ORDER BY number_of_providers DESC, total_reimbursed DESC;

/* ============================================================
   Q8B. CLAIMS WHERE ATTENDING AND OPERATING PHYSICIAN MATCH
   Split by claim type.
   ============================================================ */

SELECT
    ClaimType,
    COUNT(*) AS claims_same_attending_and_operating
FROM all_claims
WHERE AttendingPhysician IS NOT NULL
  AND OperatingPhysician IS NOT NULL
  AND AttendingPhysician = OperatingPhysician
GROUP BY ClaimType
ORDER BY ClaimType;

/* ============================================================
   Q9A. BILLING ANOMALY CLAIM DETAILS: F1
   Outpatient claim starts strictly after admission and strictly
   before discharge for the same patient.
   ============================================================ */

SELECT
    'F1' AS flag_code,
    'Outpatient claim during hospital stay' AS flag_description,
    op.ClaimID,
    op.BeneID,
    op.Provider,
    op.ClaimStartDt AS flagged_claim_date,
    op.InscClaimAmtReimbursed AS amount_involved,
    ip.ClaimID AS related_inpatient_claim
FROM Outpatientdata op
JOIN Inpatientdata ip
    ON op.BeneID = ip.BeneID
   AND op.ClaimStartDt > ip.AdmissionDt
   AND op.ClaimStartDt < ip.DischargeDt
ORDER BY op.Provider, op.BeneID, op.ClaimStartDt;

/* ============================================================
   Q9B. BILLING ANOMALY CLAIM DETAILS: F2
   IP admission starts before the same patient's previous
   discharge. LAG identifies the immediately previous discharge.
   ============================================================ */

WITH ip_history AS (
    SELECT
        ClaimID,
        BeneID,
        Provider,
        AdmissionDt,
        DischargeDt,
        InscClaimAmtReimbursed,
        LAG(DischargeDt) OVER (
            PARTITION BY BeneID
            ORDER BY AdmissionDt, ClaimID
        ) AS previous_discharge
    FROM Inpatientdata
)
SELECT
    'F2' AS flag_code,
    'Overlapping hospital stay' AS flag_description,
    ClaimID,
    BeneID,
    Provider,
    AdmissionDt AS flagged_claim_date,
    InscClaimAmtReimbursed AS amount_involved,
    previous_discharge
FROM ip_history
WHERE previous_discharge IS NOT NULL
  AND AdmissionDt < previous_discharge
ORDER BY Provider, BeneID, AdmissionDt;

/* ============================================================
   Q9C. BILLING ANOMALY CLAIM DETAILS: F3
   Zero reimbursement claims.
   ============================================================ */

SELECT
    'F3' AS flag_code,
    'Zero-amount claim' AS flag_description,
    ClaimID,
    BeneID,
    Provider,
    ClaimStartDt AS flagged_claim_date,
    InscClaimAmtReimbursed AS amount_involved
FROM all_claims
WHERE InscClaimAmtReimbursed = 0
ORDER BY Provider, ClaimStartDt;


/* ============================================================
   Q9D. BILLING ANOMALIES TOTALLED BY PROVIDER
   Counts distinct flagged claims and sums their claim amounts.
   A claim meeting multiple flags is counted once in the total.
   ============================================================ */

WITH ip_history AS (
    SELECT
        ClaimID,
        BeneID,
        Provider,
        AdmissionDt,
        DischargeDt,
        InscClaimAmtReimbursed,
        LAG(DischargeDt) OVER (
            PARTITION BY BeneID
            ORDER BY AdmissionDt, ClaimID
        ) AS previous_discharge
    FROM Inpatientdata
),
flagged_claims AS (
    -- F1: OP claim during an inpatient stay.
    -- DISTINCT prevents duplicate claim rows if multiple stays match.
    SELECT DISTINCT
        op.ClaimID,
        op.Provider,
        op.InscClaimAmtReimbursed
    FROM Outpatientdata op
    JOIN Inpatientdata ip
        ON op.BeneID = ip.BeneID
       AND op.ClaimStartDt > ip.AdmissionDt
       AND op.ClaimStartDt < ip.DischargeDt

    UNION

    -- F2: overlapping inpatient stay.
    SELECT
        ClaimID,
        Provider,
        InscClaimAmtReimbursed
    FROM ip_history
    WHERE previous_discharge IS NOT NULL
      AND AdmissionDt < previous_discharge

    UNION

    -- F3: zero reimbursement.
    SELECT
        ClaimID,
        Provider,
        InscClaimAmtReimbursed
    FROM all_claims
    WHERE InscClaimAmtReimbursed = 0
)
SELECT
    Provider,
    COUNT(DISTINCT ClaimID) AS flagged_claims,
    ROUND(SUM(InscClaimAmtReimbursed), 2)
        AS flagged_claim_amount
FROM flagged_claims
GROUP BY Provider
ORDER BY flagged_claims DESC, flagged_claim_amount DESC;

/* ============================================================
   Q10. PROVIDER AUDIT WATCHLIST: FLAGS F1-F6
   Risk score = number of flags present for provider.
   Ranking: risk score DESC, reimbursed amount DESC.

   F1: At least one OP claim during an inpatient stay.
   F2: At least one overlapping IP stay.
   F3: At least one zero-amount claim.
   F4: Provider avg IP claim > 2 x median provider avg IP claim.
   F5: >=20 IP admissions and readmission rate > 2 x overall rate.
   F6: Provider has an attending physician who bills through
       at least two other providers (3+ providers in total).
   ============================================================ */




WITH

/* =====================================================
   1. TOTAL CLAIMS AND REIMBURSEMENT BY PROVIDER
   ===================================================== */
provider_totals AS (
    SELECT
        Provider,
        COUNT(*) AS total_claims,
        SUM(InscClaimAmtReimbursed) AS total_reimbursed
    FROM all_claims
    GROUP BY Provider
),

/* =====================================================
   2. F1: OUTPATIENT CLAIM DURING AN INPATIENT STAY
   ===================================================== */
f1 AS (
    SELECT DISTINCT
        op.Provider,
        1 AS F1
    FROM Outpatientdata op
    JOIN Inpatientdata ip
        ON op.BeneID = ip.BeneID
       AND op.ClaimStartDt > ip.AdmissionDt
       AND op.ClaimStartDt < ip.DischargeDt
),

/* =====================================================
   3. F2: OVERLAPPING INPATIENT STAYS
   ===================================================== */
ip_lag AS (
    SELECT
        ClaimID,
        Provider,
        BeneID,
        AdmissionDt,
        DischargeDt,
        LAG(DischargeDt) OVER (
            PARTITION BY BeneID
            ORDER BY AdmissionDt, ClaimID
        ) AS previous_discharge
    FROM Inpatientdata
    WHERE AdmissionDt IS NOT NULL
      AND DischargeDt IS NOT NULL
),

f2 AS (
    SELECT DISTINCT
        Provider,
        1 AS F2
    FROM ip_lag
    WHERE previous_discharge IS NOT NULL
      AND AdmissionDt < previous_discharge
),

/* =====================================================
   4. F3: ZERO REIMBURSEMENT CLAIMS
   ===================================================== */
f3 AS (
    SELECT DISTINCT
        Provider,
        1 AS F3
    FROM all_claims
    WHERE InscClaimAmtReimbursed = 0
),

/* =====================================================
   5. PROVIDER AVERAGE INPATIENT REIMBURSEMENT
   ===================================================== */
provider_ip_avg AS (
    SELECT
        Provider,
        AVG(InscClaimAmtReimbursed) AS avg_ip_claim
    FROM Inpatientdata
    GROUP BY Provider
),

/* =====================================================
   6. MEDIAN OF PROVIDER AVERAGE REIMBURSEMENT
   ===================================================== */
provider_ip_median AS (
    SELECT
        AVG(avg_ip_claim) AS median_avg_ip
    FROM (
        SELECT
            avg_ip_claim,
            ROW_NUMBER() OVER (
                ORDER BY avg_ip_claim
            ) AS rn,
            COUNT(*) OVER () AS total_rows
        FROM provider_ip_avg
    ) ranked
    WHERE rn IN (
        FLOOR((total_rows + 1) / 2),
        FLOOR((total_rows + 2) / 2)
    )
),

/* =====================================================
   7. F4: PROVIDER AVERAGE IP CLAIM > 2X MEDIAN
   ===================================================== */
f4 AS (
    SELECT
        pia.Provider,
        1 AS F4
    FROM provider_ip_avg pia
    CROSS JOIN provider_ip_median pim
    WHERE pia.avg_ip_claim > 2 * pim.median_avg_ip
),

/* =====================================================
   8. INPATIENT ADMISSION HISTORY FOR READMISSIONS
   ===================================================== */
ip_readmission_history AS (
    SELECT
        ClaimID,
        BeneID,
        Provider,
        AdmissionDt,
        DischargeDt,
        LAG(DischargeDt) OVER (
            PARTITION BY BeneID
            ORDER BY AdmissionDt, ClaimID
        ) AS previous_discharge
    FROM Inpatientdata
    WHERE AdmissionDt IS NOT NULL
      AND DischargeDt IS NOT NULL
),

/* =====================================================
   9. IDENTIFY 30-DAY READMISSIONS
   ===================================================== */
ip_readmission_flags AS (
    SELECT
        *,
        CASE
            WHEN previous_discharge IS NOT NULL
             AND DATEDIFF(
                 AdmissionDt,
                 previous_discharge
             ) BETWEEN 0 AND 30
            THEN 1
            ELSE 0
        END AS is_readmission
    FROM ip_readmission_history
),

/* =====================================================
   10. OVERALL INPATIENT READMISSION RATE
   ===================================================== */
overall_ip_rate AS (
    SELECT
        SUM(is_readmission) / NULLIF(COUNT(*), 0)
            AS overall_readmission_rate
    FROM ip_readmission_flags
),

/* =====================================================
   11. PROVIDER-SPECIFIC READMISSION RATE
   ===================================================== */
provider_ip_rates AS (
    SELECT
        Provider,
        COUNT(*) AS admissions,
        SUM(is_readmission) / NULLIF(COUNT(*), 0)
            AS provider_readmission_rate
    FROM ip_readmission_flags
    GROUP BY Provider
),

/* =====================================================
   12. F5: HIGH PROVIDER READMISSION RATE
   At least 20 admissions and rate > 2x overall rate
   ===================================================== */
f5 AS (
    SELECT
        pir.Provider,
        1 AS F5
    FROM provider_ip_rates pir
    CROSS JOIN overall_ip_rate oir
    WHERE pir.admissions >= 20
      AND pir.provider_readmission_rate >
          2 * oir.overall_readmission_rate
),

/* =====================================================
   13. F6: ATTENDING PHYSICIAN BILLS THROUGH
       THREE OR MORE DIFFERENT PROVIDERS
   ===================================================== */
physician_provider_counts AS (
    SELECT
        AttendingPhysician,
        COUNT(DISTINCT Provider) AS provider_count
    FROM all_claims
    WHERE AttendingPhysician IS NOT NULL
      AND AttendingPhysician <> ''
    GROUP BY AttendingPhysician
    HAVING COUNT(DISTINCT Provider) >= 3
),

f6 AS (
    SELECT DISTINCT
        ac.Provider,
        1 AS F6
    FROM all_claims ac
    JOIN physician_provider_counts ppc
        ON ac.AttendingPhysician = ppc.AttendingPhysician
),

/* =====================================================
   14. COMBINE ALL SIX FLAGS
   ===================================================== */
combined_flags AS (
    SELECT
        pt.Provider,
        pt.total_claims,
        pt.total_reimbursed,

        COALESCE(f1.F1, 0) AS F1,
        COALESCE(f2.F2, 0) AS F2,
        COALESCE(f3.F3, 0) AS F3,
        COALESCE(f4.F4, 0) AS F4,
        COALESCE(f5.F5, 0) AS F5,
        COALESCE(f6.F6, 0) AS F6

    FROM provider_totals pt

    LEFT JOIN f1
        ON pt.Provider = f1.Provider

    LEFT JOIN f2
        ON pt.Provider = f2.Provider

    LEFT JOIN f3
        ON pt.Provider = f3.Provider

    LEFT JOIN f4
        ON pt.Provider = f4.Provider

    LEFT JOIN f5
        ON pt.Provider = f5.Provider

    LEFT JOIN f6
        ON pt.Provider = f6.Provider
),

/* =====================================================
   15. CALCULATE PROVIDER RISK SCORE
   ===================================================== */
scored AS (
    SELECT
        *,
        (F1 + F2 + F3 + F4 + F5 + F6) AS risk_score
    FROM combined_flags
)

/* =====================================================
   16. FINAL PROVIDER AUDIT WATCHLIST: TOP 20
   ===================================================== */
SELECT
    Provider,
    total_claims,
    ROUND(total_reimbursed, 2) AS total_reimbursed,

    F1,
    F2,
    F3,
    F4,
    F5,
    F6,

    risk_score,

    RANK() OVER (
        ORDER BY
            risk_score DESC,
            total_reimbursed DESC
    ) AS audit_rank

FROM scored

ORDER BY
    risk_score DESC,
    total_reimbursed DESC

LIMIT 20;
