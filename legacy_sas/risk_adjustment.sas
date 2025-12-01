/***************************************************************************
 * Program: risk_adjustment.sas
 * Purpose: RAF (Risk Adjustment Factor) Score Calculation
 * Author: Payer Actuarial Team
 * Date: 2024
 *
 * Description:
 * Calculates member-level and plan-level RAF scores using CMS-HCC v24 model.
 * RAF scores determine Medicare Advantage capitation payments.
 * Reads from: payer_dev.analytics_gold.risk_adjustment_scores
 * Produces: RAF summary by plan type
 *
 * Business Rules:
 * - Uses CMS-HCC v24 hierarchical condition categories
 * - Member-level RAF = sum of HCC weights + demographics
 * - Plan-level RAF = average of member RAFs
 * - Score year: 2023
 *
 ***************************************************************************/

/* Set up library reference */
LIBNAME goldlib 'payer_dev.analytics_gold';

/* Define score year */
%LET score_year = 2023;

/***************************************************************************
 * STEP 1: Read risk adjustment scores from gold table
 ***************************************************************************/
DATA risk_scores_input;
    SET goldlib.risk_adjustment_scores;
    
    /* Filter for current score year */
    WHERE score_year = &score_year;
    
    /* Parse HCC codes array (stored as comma-separated string) */
    ARRAY hcc_array{10} $ hcc1-hcc10;
    
    /* Split HCC codes into array */
    hcc_count = 0;
    DO i = 1 TO 10;
        hcc_code = SCAN(hcc_codes, i, ',');
        IF hcc_code NE '' THEN DO;
            hcc_array{i} = hcc_code;
            hcc_count + 1;
        END;
    END;
    
    DROP i hcc_code;
RUN;

/***************************************************************************
 * STEP 2: Apply HCC weights using CMS-HCC v24 model
 * (Simplified example - production would use full HCC hierarchy)
 ***************************************************************************/
DATA risk_scores_weighted;
    SET risk_scores_input;
    
    ARRAY hcc_array{10} $ hcc1-hcc10;
    ARRAY hcc_weights{10} hcc_weight1-hcc_weight10;
    
    /* Initialize weights to 0 */
    DO i = 1 TO 10;
        hcc_weights{i} = 0;
    END;
    
    /* Apply CMS-HCC v24 weights (simplified subset) */
    DO i = 1 TO 10;
        /* Diabetes with complications */
        IF hcc_array{i} = 'HCC18' THEN hcc_weights{i} = 0.302;
        ELSE IF hcc_array{i} = 'HCC19' THEN hcc_weights{i} = 0.302;
        
        /* Congestive Heart Failure */
        ELSE IF hcc_array{i} = 'HCC85' THEN hcc_weights{i} = 0.323;
        
        /* Acute Myocardial Infarction */
        ELSE IF hcc_array{i} = 'HCC86' THEN hcc_weights{i} = 0.184;
        
        /* Unstable Angina */
        ELSE IF hcc_array{i} = 'HCC87' THEN hcc_weights{i} = 0.184;
        
        /* COPD */
        ELSE IF hcc_array{i} = 'HCC111' THEN hcc_weights{i} = 0.328;
        
        /* Chronic Kidney Disease Stage 3-4 */
        ELSE IF hcc_array{i} = 'HCC136' THEN hcc_weights{i} = 0.237;
        
        /* Chronic Kidney Disease Stage 5 */
        ELSE IF hcc_array{i} = 'HCC137' THEN hcc_weights{i} = 0.451;
        
        /* Diabetes without complication */
        ELSE IF hcc_array{i} = 'HCC17' THEN hcc_weights{i} = 0.104;
        
        /* Hypertension */
        ELSE IF hcc_array{i} = 'HCC59' THEN hcc_weights{i} = 0.000;
    END;
    
    /* Calculate total HCC score */
    hcc_score_sum = SUM(OF hcc_weight1-hcc_weight10);
    
    /* Add demographic factors (age, gender - simplified) */
    demographic_score = 0.3;  /* Base demographic weight */
    
    /* Calculate final RAF score */
    calculated_raf_score = demographic_score + hcc_score_sum;
    
    DROP i;
RUN;

/***************************************************************************
 * STEP 3: Member-level RAF summary
 ***************************************************************************/
PROC SQL;
    CREATE TABLE member_raf_summary AS
    SELECT 
        member_id,
        plan_type,
        hcc_count,
        hcc_score_sum,
        demographic_score,
        calculated_raf_score,
        raf_score AS original_raf_score,
        ABS(calculated_raf_score - raf_score) AS score_diff,
        &score_year AS score_year
    FROM risk_scores_weighted
    ORDER BY calculated_raf_score DESC;
QUIT;

/***************************************************************************
 * STEP 4: Plan-level RAF aggregation
 ***************************************************************************/
PROC MEANS DATA=member_raf_summary NOPRINT;
    CLASS plan_type;
    VAR calculated_raf_score hcc_count;
    OUTPUT OUT=plan_raf_stats
        N=member_count member_count
        MEAN=avg_raf_score avg_hcc_count
        STD=stddev_raf stddev_hcc
        MIN=min_raf min_hcc
        MAX=max_raf max_hcc
        MEDIAN=median_raf median_hcc;
RUN;

/* Clean up output dataset */
DATA plan_raf_summary;
    SET plan_raf_stats;
    WHERE _TYPE_ = 1;  /* Keep only plan_type grouping */
    
    /* Format for readability */
    avg_raf_score = ROUND(avg_raf_score, 0.001);
    stddev_raf = ROUND(stddev_raf, 0.001);
    min_raf = ROUND(min_raf, 0.001);
    max_raf = ROUND(max_raf, 0.001);
    median_raf = ROUND(median_raf, 0.001);
    
    KEEP plan_type member_count avg_raf_score stddev_raf min_raf max_raf median_raf
         avg_hcc_count stddev_hcc;
RUN;

/***************************************************************************
 * STEP 5: Display plan-level results
 ***************************************************************************/
PROC PRINT DATA=plan_raf_summary NOOBS;
    TITLE "RAF Score Summary by Plan Type - Score Year &score_year";
    TITLE2 "CMS-HCC v24 Model";
    VAR plan_type member_count avg_raf_score stddev_raf min_raf max_raf median_raf;
    FORMAT avg_raf_score stddev_raf min_raf max_raf median_raf 6.3;
RUN;

/***************************************************************************
 * STEP 6: Distribution analysis
 ***************************************************************************/
PROC FREQ DATA=member_raf_summary;
    TABLES plan_type * hcc_count / NOCOL NOROW NOPERCENT;
    TITLE 'Distribution of HCC Count by Plan Type';
RUN;

/***************************************************************************
 * STEP 7: High-risk member identification (RAF > 2.0)
 ***************************************************************************/
DATA high_risk_members;
    SET member_raf_summary;
    WHERE calculated_raf_score >= 2.0;
RUN;

PROC SQL;
    CREATE TABLE high_risk_summary AS
    SELECT 
        plan_type,
        COUNT(DISTINCT member_id) AS high_risk_count,
        AVG(calculated_raf_score) AS avg_high_risk_raf,
        MIN(calculated_raf_score) AS min_high_risk_raf,
        MAX(calculated_raf_score) AS max_high_risk_raf
    FROM high_risk_members
    GROUP BY plan_type
    ORDER BY avg_high_risk_raf DESC;
QUIT;

PROC PRINT DATA=high_risk_summary NOOBS;
    TITLE 'High-Risk Members (RAF >= 2.0) by Plan Type';
RUN;

/***************************************************************************
 * STEP 8: HCC prevalence analysis
 ***************************************************************************/
DATA hcc_prevalence;
    SET risk_scores_weighted;
    ARRAY hcc_array{10} $ hcc1-hcc10;
    
    /* Transpose HCC codes to long format */
    DO i = 1 TO 10;
        IF hcc_array{i} NE '' THEN DO;
            hcc_code = hcc_array{i};
            OUTPUT;
        END;
    END;
    
    KEEP member_id plan_type hcc_code;
RUN;

PROC FREQ DATA=hcc_prevalence ORDER=FREQ;
    TABLES hcc_code / NOCUM;
    TITLE 'Most Common HCC Codes - All Plans';
RUN;

PROC FREQ DATA=hcc_prevalence;
    TABLES plan_type * hcc_code / NOCOL NOROW NOPERCENT;
    TITLE 'HCC Code Distribution by Plan Type';
RUN;

/***************************************************************************
 * STEP 9: Financial impact calculation
 * (Typical Medicare Advantage payment: $1,000 per month * RAF score)
 ***************************************************************************/
DATA financial_impact;
    SET plan_raf_summary;
    
    /* Assume base payment of $1,000 per member per month */
    base_payment = 1000;
    months = 12;  /* Annual calculation */
    
    /* Calculate average annual payment per member */
    avg_annual_payment = base_payment * months * avg_raf_score;
    
    /* Calculate total plan payment */
    total_plan_payment = avg_annual_payment * member_count;
    
    FORMAT avg_annual_payment total_plan_payment DOLLAR12.2;
RUN;

PROC PRINT DATA=financial_impact NOOBS;
    TITLE 'Financial Impact Analysis by Plan Type';
    VAR plan_type member_count avg_raf_score avg_annual_payment total_plan_payment;
RUN;

/***************************************************************************
 * END OF PROGRAM
 *
 * Expected Output:
 * - plan_raf_summary: Plan-level RAF statistics
 * - high_risk_summary: Members with RAF >= 2.0
 * - hcc_prevalence: Most common HCC codes
 * - financial_impact: Revenue implications
 *
 * Typical Results:
 * - Medicare Advantage: Average RAF = 1.2-1.5
 * - Medicaid: Average RAF = 0.9-1.2
 * - Commercial: Average RAF = 0.3-0.5
 *
 ***************************************************************************/






