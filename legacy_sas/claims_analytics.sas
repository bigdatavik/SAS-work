/***************************************************************************
 * Program: claims_analytics.sas
 * Purpose: Claims Cost Analysis and High-Cost Member Identification
 * Author: Payer Claims Analytics Team
 * Date: 2024
 *
 * Description:
 * Analyzes claims costs, identifies high-cost members, and flags outliers.
 * Reads from: payer_dev.analytics_gold.claims_summary
 * Produces: Cost analysis by threshold categories
 *
 * Business Rules:
 * - Low cost: < $1,000
 * - Standard cost: $1,000 - $10,000
 * - High cost: $10,000 - $50,000
 * - Very high cost: >= $50,000
 * - Analysis period: Calendar year 2023
 *
 ***************************************************************************/

/* Set up library reference */
LIBNAME goldlib 'payer_dev.analytics_gold';

/* Define analysis parameters */
%LET analysis_year = 2023;
%LET low_threshold = 1000;
%LET high_threshold = 10000;
%LET very_high_threshold = 50000;

/***************************************************************************
 * STEP 1: Read claims summary from gold table
 ***************************************************************************/
DATA claims_input;
    SET goldlib.claims_summary;
    
    /* Filter for analysis year */
    WHERE YEAR(service_date) = &analysis_year;
    
    /* Data quality checks */
    IF claim_amount < 0 THEN DELETE;  /* Remove negative amounts */
    IF member_id = '' THEN DELETE;    /* Remove missing members */
RUN;

/***************************************************************************
 * STEP 2: Apply cost threshold flags
 ***************************************************************************/
DATA claims_categorized;
    SET claims_input;
    
    /* Assign cost category */
    IF claim_amount < &low_threshold THEN DO;
        cost_category = 'LOW_COST';
        category_order = 1;
    END;
    ELSE IF claim_amount >= &low_threshold AND claim_amount < &high_threshold THEN DO;
        cost_category = 'STANDARD_COST';
        category_order = 2;
    END;
    ELSE IF claim_amount >= &high_threshold AND claim_amount < &very_high_threshold THEN DO;
        cost_category = 'HIGH_COST';
        category_order = 3;
    END;
    ELSE DO;
        cost_category = 'VERY_HIGH_COST';
        category_order = 4;
    END;
    
    /* Flag high-cost claims for review */
    IF claim_amount >= &high_threshold THEN high_cost_flag = 1;
    ELSE high_cost_flag = 0;
    
    /* Calculate claim age (days since service) */
    claim_age_days = INTCK('day', service_date, TODAY());
    
    /* Format service date components */
    service_year = YEAR(service_date);
    service_month = MONTH(service_date);
    service_quarter = CEIL(service_month / 3);
RUN;

/***************************************************************************
 * STEP 3: Cost category summary
 ***************************************************************************/
PROC SQL;
    CREATE TABLE cost_category_summary AS
    SELECT 
        cost_category,
        category_order,
        COUNT(*) AS claim_count,
        COUNT(DISTINCT member_id) AS unique_members,
        SUM(claim_amount) AS total_cost,
        AVG(claim_amount) AS avg_cost,
        MIN(claim_amount) AS min_cost,
        MAX(claim_amount) AS max_cost,
        STD(claim_amount) AS stddev_cost
    FROM claims_categorized
    GROUP BY cost_category, category_order
    ORDER BY category_order;
QUIT;

/* Calculate percentage distribution */
PROC SQL;
    SELECT SUM(claim_count) INTO :total_claims
    FROM cost_category_summary;
QUIT;

DATA cost_category_summary_pct;
    SET cost_category_summary;
    
    pct_of_claims = (claim_count / &total_claims) * 100;
    
    FORMAT total_cost avg_cost min_cost max_cost stddev_cost DOLLAR12.2;
    FORMAT pct_of_claims 5.1;
RUN;

/***************************************************************************
 * STEP 4: Display cost category results
 ***************************************************************************/
PROC PRINT DATA=cost_category_summary_pct NOOBS;
    TITLE "Claims Cost Analysis by Category - Year &analysis_year";
    VAR cost_category claim_count unique_members pct_of_claims total_cost avg_cost min_cost max_cost;
RUN;

/***************************************************************************
 * STEP 5: High-cost member analysis
 ***************************************************************************/
PROC SQL;
    CREATE TABLE high_cost_members AS
    SELECT 
        member_id,
        COUNT(*) AS high_cost_claim_count,
        SUM(claim_amount) AS total_high_cost,
        AVG(claim_amount) AS avg_high_cost,
        MAX(claim_amount) AS max_claim_amount,
        MIN(service_date) AS first_high_cost_date,
        MAX(service_date) AS last_high_cost_date
    FROM claims_categorized
    WHERE high_cost_flag = 1
    GROUP BY member_id
    HAVING COUNT(*) >= 1
    ORDER BY total_high_cost DESC;
QUIT;

PROC PRINT DATA=high_cost_members (OBS=50) NOOBS;
    TITLE 'Top 50 High-Cost Members';
    TITLE2 'Members with claims >= $10,000';
    VAR member_id high_cost_claim_count total_high_cost avg_high_cost max_claim_amount;
    FORMAT total_high_cost avg_high_cost max_claim_amount DOLLAR12.2;
RUN;

/***************************************************************************
 * STEP 6: Monthly trend analysis
 ***************************************************************************/
PROC SQL;
    CREATE TABLE monthly_trends AS
    SELECT 
        service_year,
        service_month,
        COUNT(*) AS claim_count,
        COUNT(DISTINCT member_id) AS member_count,
        SUM(claim_amount) AS total_cost,
        AVG(claim_amount) AS avg_cost_per_claim,
        SUM(claim_amount) / CALCULATED member_count AS avg_cost_per_member
    FROM claims_categorized
    GROUP BY service_year, service_month
    ORDER BY service_year, service_month;
QUIT;

PROC PRINT DATA=monthly_trends NOOBS;
    TITLE 'Monthly Claims Trends';
    VAR service_year service_month claim_count member_count total_cost 
        avg_cost_per_claim avg_cost_per_member;
    FORMAT total_cost avg_cost_per_claim avg_cost_per_member DOLLAR12.2;
RUN;

/***************************************************************************
 * STEP 7: Quarterly summary
 ***************************************************************************/
PROC SQL;
    CREATE TABLE quarterly_summary AS
    SELECT 
        service_quarter,
        COUNT(*) AS claim_count,
        SUM(claim_amount) AS total_cost,
        AVG(claim_amount) AS avg_cost,
        COUNT(DISTINCT member_id) AS unique_members
    FROM claims_categorized
    GROUP BY service_quarter
    ORDER BY service_quarter;
QUIT;

PROC PRINT DATA=quarterly_summary NOOBS;
    TITLE 'Quarterly Claims Summary';
    VAR service_quarter claim_count unique_members total_cost avg_cost;
    FORMAT total_cost avg_cost DOLLAR12.2;
RUN;

/***************************************************************************
 * STEP 8: Provider-level analysis (top providers by cost)
 ***************************************************************************/
PROC SQL;
    CREATE TABLE provider_cost_analysis AS
    SELECT 
        provider_npi,
        COUNT(*) AS claim_count,
        COUNT(DISTINCT member_id) AS member_count,
        SUM(claim_amount) AS total_billed,
        AVG(claim_amount) AS avg_claim_amount,
        SUM(CASE WHEN high_cost_flag = 1 THEN 1 ELSE 0 END) AS high_cost_claims,
        (CALCULATED high_cost_claims / CALCULATED claim_count) * 100 AS pct_high_cost
    FROM claims_categorized
    GROUP BY provider_npi
    HAVING COUNT(*) >= 10  /* Providers with at least 10 claims */
    ORDER BY total_billed DESC;
QUIT;

PROC PRINT DATA=provider_cost_analysis (OBS=25) NOOBS;
    TITLE 'Top 25 Providers by Total Billed Amount';
    VAR provider_npi claim_count member_count total_billed avg_claim_amount 
        high_cost_claims pct_high_cost;
    FORMAT total_billed avg_claim_amount DOLLAR12.2 pct_high_cost 5.1;
RUN;

/***************************************************************************
 * STEP 9: Cost distribution analysis
 ***************************************************************************/
PROC UNIVARIATE DATA=claims_categorized NOPRINT;
    VAR claim_amount;
    OUTPUT OUT=cost_distribution
        N=count
        MEAN=mean_cost
        MEDIAN=median_cost
        STD=stddev_cost
        P25=p25_cost
        P75=p75_cost
        P90=p90_cost
        P95=p95_cost
        P99=p99_cost;
RUN;

DATA cost_distribution_formatted;
    SET cost_distribution;
    FORMAT mean_cost median_cost stddev_cost p25_cost p75_cost 
           p90_cost p95_cost p99_cost DOLLAR12.2;
RUN;

PROC PRINT DATA=cost_distribution_formatted NOOBS;
    TITLE 'Claims Cost Distribution Statistics';
RUN;

/***************************************************************************
 * STEP 10: Outlier detection using IQR method
 ***************************************************************************/
DATA outliers;
    SET claims_categorized;
    
    /* Get percentiles from cost_distribution */
    IF _N_ = 1 THEN SET cost_distribution;
    
    /* Calculate IQR */
    iqr = p75_cost - p25_cost;
    lower_fence = p25_cost - (1.5 * iqr);
    upper_fence = p75_cost + (1.5 * iqr);
    
    /* Flag outliers */
    IF claim_amount > upper_fence THEN DO;
        outlier_flag = 1;
        outlier_type = 'HIGH_OUTLIER';
    END;
    ELSE IF claim_amount < lower_fence AND claim_amount > 0 THEN DO;
        outlier_flag = 1;
        outlier_type = 'LOW_OUTLIER';
    END;
    ELSE DO;
        outlier_flag = 0;
        outlier_type = 'NORMAL';
    END;
    
    KEEP claim_id member_id provider_npi claim_amount service_date 
         cost_category outlier_flag outlier_type upper_fence;
RUN;

PROC FREQ DATA=outliers;
    TABLES outlier_type / NOCUM;
    TITLE 'Outlier Detection Summary';
RUN;

/***************************************************************************
 * STEP 11: Export final summary for reporting
 ***************************************************************************/
DATA claims_cost_analysis_final;
    SET cost_category_summary_pct;
    
    analysis_year = &analysis_year;
    report_date = TODAY();
    
    FORMAT report_date DATE9.;
RUN;

/***************************************************************************
 * END OF PROGRAM
 *
 * Expected Output:
 * - cost_category_summary: Claims by cost threshold
 * - high_cost_members: Members with claims >= $10,000
 * - monthly_trends: Cost trends by month
 * - provider_cost_analysis: Top providers by total cost
 * - outliers: Statistical outliers for review
 *
 * Typical Results:
 * - Low cost (<$1K): 60% of claims, 10% of cost
 * - Standard ($1K-$10K): 35% of claims, 40% of cost
 * - High cost ($10K-$50K): 4% of claims, 30% of cost
 * - Very high cost (>$50K): 1% of claims, 20% of cost
 *
 ***************************************************************************/






