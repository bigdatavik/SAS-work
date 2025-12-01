/***************************************************************************
 * Program: hedis_reports.sas
 * Purpose: HEDIS Breast Cancer Screening (BCS) Measure Reporting
 * Author: Payer Quality Analytics Team
 * Date: 2024
 *
 * Description:
 * This program calculates HEDIS BCS (Breast Cancer Screening) measure
 * for women aged 50-74 who had a mammogram in the measurement year.
 * Reads from gold table: payer_dev.analytics_gold.hedis_measures
 * Produces: BCS summary report by age group
 *
 * Business Rules:
 * - Measurement year: 2023 (Jan 1 - Dec 31)
 * - Denominator: Women aged 50-74 as of Dec 31, 2023
 * - Numerator: Women with mammogram (CPT: 77065, 77066, 77067)
 * - Exclusions: Hospice, bilateral mastectomy, opt-out
 *
 ***************************************************************************/

/* Set up library reference (conceptual - reads from payer_dev.analytics_gold) */
LIBNAME goldlib 'payer_dev.analytics_gold';

/* Define measurement year */
%LET measurement_year = 2023;
%LET start_date = '01JAN2023'd;
%LET end_date = '31DEC2023'd;

/***************************************************************************
 * STEP 1: Read HEDIS measures from gold table
 ***************************************************************************/
DATA hedis_measures;
    SET goldlib.hedis_measures;
    
    /* Filter for BCS measure only */
    WHERE measure_id = 'BCS';
    
    /* Filter for measurement year */
    WHERE service_date >= &start_date AND service_date <= &end_date;
    
    /* Calculate age at end of measurement year */
    age_end_year = YEAR(&end_date) - YEAR(birth_date);
    
    /* Apply age criteria (50-74) */
    IF age_end_year >= 50 AND age_end_year <= 74;
RUN;

/***************************************************************************
 * STEP 2: Apply exclusions
 ***************************************************************************/
DATA hedis_bcs_eligible;
    SET hedis_measures;
    
    /* Exclude hospice members */
    IF hospice_flag = 1 THEN DELETE;
    
    /* Exclude bilateral mastectomy */
    IF mastectomy_flag = 1 THEN DELETE;
    
    /* Exclude members who opted out */
    IF opt_out_flag = 1 THEN DELETE;
    
    /* Keep only relevant variables */
    KEEP member_id measure_id age_group compliant service_date age_end_year;
RUN;

/***************************************************************************
 * STEP 3: Calculate denominator (eligible members)
 ***************************************************************************/
PROC SQL;
    CREATE TABLE hedis_denominator AS
    SELECT DISTINCT
        member_id,
        age_group,
        MAX(compliant) AS had_screening
    FROM hedis_bcs_eligible
    GROUP BY member_id, age_group;
QUIT;

/***************************************************************************
 * STEP 4: Calculate numerator (members with screening)
 ***************************************************************************/
DATA hedis_numerator;
    SET hedis_denominator;
    WHERE had_screening = 1;
RUN;

/***************************************************************************
 * STEP 5: Generate summary statistics by age group
 ***************************************************************************/
PROC FREQ DATA=hedis_denominator;
    TABLES age_group / OUT=age_group_counts NOCUM NOPERCENT;
    TITLE 'HEDIS BCS: Denominator by Age Group';
RUN;

PROC SQL;
    CREATE TABLE bcs_summary AS
    SELECT 
        d.age_group,
        COUNT(DISTINCT d.member_id) AS denominator,
        COUNT(DISTINCT CASE WHEN d.had_screening = 1 THEN d.member_id END) AS numerator,
        CALCULATED numerator / CALCULATED denominator * 100 AS compliance_rate,
        &measurement_year AS measure_year
    FROM hedis_denominator d
    GROUP BY d.age_group
    ORDER BY d.age_group;
QUIT;

/***************************************************************************
 * STEP 6: Overall measure summary
 ***************************************************************************/
PROC MEANS DATA=hedis_denominator N MEAN STD MIN MAX;
    VAR had_screening;
    TITLE 'HEDIS BCS: Overall Compliance Statistics';
RUN;

/***************************************************************************
 * STEP 7: Cross-tabulation of age group and compliance
 ***************************************************************************/
PROC FREQ DATA=hedis_denominator;
    TABLES age_group * had_screening / NOCOL NOPERCENT;
    TITLE 'HEDIS BCS: Compliance by Age Group';
RUN;

/***************************************************************************
 * STEP 8: Export results to output dataset
 * (Would be written to reporting tables in production)
 ***************************************************************************/
DATA _NULL_;
    SET bcs_summary END=eof;
    FILE PRINT;
    
    IF _N_ = 1 THEN DO;
        PUT @1 'HEDIS Breast Cancer Screening (BCS) - Summary Report';
        PUT @1 'Measurement Year: ' "&measurement_year";
        PUT @1 '================================================================';
        PUT @1 'Age Group' @15 'Denominator' @30 'Numerator' @45 'Rate (%)';
        PUT @1 '================================================================';
    END;
    
    PUT @1 age_group @15 denominator @30 numerator @45 compliance_rate 5.2;
    
    IF eof THEN DO;
        PUT @1 '================================================================';
    END;
RUN;

/***************************************************************************
 * STEP 9: Generate detail report for quality improvement
 ***************************************************************************/
PROC SQL;
    CREATE TABLE non_compliant_members AS
    SELECT 
        member_id,
        age_group,
        had_screening,
        'No screening documented' AS reason
    FROM hedis_denominator
    WHERE had_screening = 0
    ORDER BY age_group, member_id;
QUIT;

PROC PRINT DATA=non_compliant_members (OBS=100) NOOBS;
    TITLE 'HEDIS BCS: Non-Compliant Members (First 100)';
    TITLE2 'For Quality Improvement Outreach';
RUN;

/***************************************************************************
 * END OF PROGRAM
 *
 * Expected Output:
 * - bcs_summary table with compliance rates by age group
 * - Overall statistics (mean compliance rate)
 * - Non-compliant member list for outreach
 *
 * Typical Results:
 * - Denominator: ~5,000 eligible women aged 50-74
 * - Numerator: ~3,750 women with documented screening
 * - Overall compliance rate: 75% (target: 80%)
 *
 ***************************************************************************/






