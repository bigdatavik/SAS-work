/***************************************************************************
 * Program: member_analytics.sas
 * Purpose: Member Churn Prediction and Segmentation Analysis
 * Author: Payer Member Services Team
 * Date: 2024
 *
 * Description:
 * Analyzes member enrollment patterns, identifies churn risk indicators,
 * and segments members for targeted retention strategies.
 * Reads from: payer_dev.analytics_gold.member_metrics
 * Produces: Member churn indicators and segmentation
 *
 * Business Rules:
 * - Churn risk: High if enrollment_months < 6 OR total_cost = 0
 * - High-value member: enrollment_months >= 12 AND total_cost > $5,000
 * - Analysis period: 2023
 *
 ***************************************************************************/

/* Set up library reference */
LIBNAME goldlib 'payer_dev.analytics_gold';

/* Define analysis parameters */
%LET analysis_year = 2023;
%LET short_enrollment_threshold = 6;  /* months */
%LET high_value_cost_threshold = 5000;  /* dollars */
%LET long_enrollment_threshold = 12;  /* months */

/***************************************************************************
 * STEP 1: Read member metrics from gold table
 ***************************************************************************/
DATA member_input;
    SET goldlib.member_metrics;
    
    /* Data quality checks */
    IF member_id = '' THEN DELETE;
    IF enrollment_months < 0 THEN enrollment_months = 0;
    IF total_cost < 0 THEN total_cost = 0;
RUN;

/***************************************************************************
 * STEP 2: Calculate churn risk indicators
 ***************************************************************************/
DATA member_churn_analysis;
    SET member_input;
    
    /* Initialize churn risk score (0-100) */
    churn_risk_score = 0;
    
    /* Factor 1: Short enrollment (higher risk) */
    IF enrollment_months < 3 THEN churn_risk_score + 40;
    ELSE IF enrollment_months < 6 THEN churn_risk_score + 25;
    ELSE IF enrollment_months < 12 THEN churn_risk_score + 10;
    
    /* Factor 2: Low utilization (zero cost) */
    IF total_cost = 0 THEN churn_risk_score + 30;
    ELSE IF total_cost < 500 THEN churn_risk_score + 15;
    
    /* Factor 3: Existing churn flag from data */
    IF churn_risk_flag = 1 THEN churn_risk_score + 20;
    
    /* Cap at 100 */
    IF churn_risk_score > 100 THEN churn_risk_score = 100;
    
    /* Assign churn risk category */
    IF churn_risk_score >= 70 THEN churn_risk_category = 'HIGH_RISK';
    ELSE IF churn_risk_score >= 40 THEN churn_risk_category = 'MEDIUM_RISK';
    ELSE churn_risk_category = 'LOW_RISK';
    
    /* Calculate average monthly cost */
    IF enrollment_months > 0 THEN avg_monthly_cost = total_cost / enrollment_months;
    ELSE avg_monthly_cost = 0;
    
    /* Tenure category */
    IF enrollment_months < 6 THEN tenure_category = 'NEW_MEMBER';
    ELSE IF enrollment_months < 12 THEN tenure_category = 'INTERMEDIATE';
    ELSE IF enrollment_months < 24 THEN tenure_category = 'ESTABLISHED';
    ELSE tenure_category = 'LONG_TERM';
    
    /* Format for reporting */
    FORMAT total_cost avg_monthly_cost DOLLAR10.2;
RUN;

/***************************************************************************
 * STEP 3: Member segmentation
 ***************************************************************************/
DATA member_segmentation;
    SET member_churn_analysis;
    
    /* Segment based on enrollment and cost */
    IF enrollment_months >= &long_enrollment_threshold 
       AND total_cost >= &high_value_cost_threshold THEN DO;
        member_segment = 'HIGH_VALUE';
        segment_priority = 1;
    END;
    
    ELSE IF enrollment_months >= &long_enrollment_threshold 
            AND total_cost > 0 AND total_cost < &high_value_cost_threshold THEN DO;
        member_segment = 'STABLE_MODERATE';
        segment_priority = 2;
    END;
    
    ELSE IF enrollment_months >= &long_enrollment_threshold AND total_cost = 0 THEN DO;
        member_segment = 'INACTIVE_LONG_TERM';
        segment_priority = 4;
    END;
    
    ELSE IF enrollment_months < &long_enrollment_threshold 
            AND total_cost >= &high_value_cost_threshold THEN DO;
        member_segment = 'NEW_HIGH_COST';
        segment_priority = 3;
    END;
    
    ELSE IF enrollment_months < &short_enrollment_threshold THEN DO;
        member_segment = 'AT_RISK_NEW';
        segment_priority = 5;
    END;
    
    ELSE DO;
        member_segment = 'STANDARD';
        segment_priority = 6;
    END;
RUN;

/***************************************************************************
 * STEP 4: Churn risk summary
 ***************************************************************************/
PROC SQL;
    CREATE TABLE churn_risk_summary AS
    SELECT 
        churn_risk_category,
        COUNT(DISTINCT member_id) AS member_count,
        AVG(enrollment_months) AS avg_enrollment_months,
        AVG(total_cost) AS avg_total_cost,
        AVG(churn_risk_score) AS avg_churn_score,
        SUM(total_cost) AS total_member_cost
    FROM member_segmentation
    GROUP BY churn_risk_category
    ORDER BY 
        CASE churn_risk_category
            WHEN 'HIGH_RISK' THEN 1
            WHEN 'MEDIUM_RISK' THEN 2
            WHEN 'LOW_RISK' THEN 3
        END;
QUIT;

PROC PRINT DATA=churn_risk_summary NOOBS;
    TITLE 'Member Churn Risk Summary';
    VAR churn_risk_category member_count avg_enrollment_months avg_total_cost 
        avg_churn_score total_member_cost;
    FORMAT avg_total_cost total_member_cost DOLLAR12.2 avg_churn_score 5.1;
RUN;

/***************************************************************************
 * STEP 5: Member segmentation summary
 ***************************************************************************/
PROC SQL;
    CREATE TABLE segment_summary AS
    SELECT 
        member_segment,
        segment_priority,
        COUNT(DISTINCT member_id) AS member_count,
        AVG(enrollment_months) AS avg_enrollment,
        AVG(total_cost) AS avg_cost,
        SUM(total_cost) AS segment_total_cost,
        AVG(churn_risk_score) AS avg_churn_risk
    FROM member_segmentation
    GROUP BY member_segment, segment_priority
    ORDER BY segment_priority;
QUIT;

/* Calculate percentage of total members */
PROC SQL;
    SELECT SUM(member_count) INTO :total_members
    FROM segment_summary;
QUIT;

DATA segment_summary_pct;
    SET segment_summary;
    pct_of_members = (member_count / &total_members) * 100;
    FORMAT avg_cost segment_total_cost DOLLAR12.2 pct_of_members 5.1;
RUN;

PROC PRINT DATA=segment_summary_pct NOOBS;
    TITLE 'Member Segmentation Analysis';
    VAR member_segment member_count pct_of_members avg_enrollment avg_cost 
        segment_total_cost avg_churn_risk;
RUN;

/***************************************************************************
 * STEP 6: Tenure distribution analysis
 ***************************************************************************/
PROC FREQ DATA=member_segmentation;
    TABLES tenure_category / NOCUM;
    TITLE 'Member Distribution by Tenure';
RUN;

PROC SQL;
    CREATE TABLE tenure_analysis AS
    SELECT 
        tenure_category,
        COUNT(DISTINCT member_id) AS member_count,
        AVG(total_cost) AS avg_cost,
        AVG(churn_risk_score) AS avg_churn_risk,
        SUM(CASE WHEN churn_risk_category = 'HIGH_RISK' THEN 1 ELSE 0 END) AS high_risk_count
    FROM member_segmentation
    GROUP BY tenure_category
    ORDER BY 
        CASE tenure_category
            WHEN 'NEW_MEMBER' THEN 1
            WHEN 'INTERMEDIATE' THEN 2
            WHEN 'ESTABLISHED' THEN 3
            WHEN 'LONG_TERM' THEN 4
        END;
QUIT;

PROC PRINT DATA=tenure_analysis NOOBS;
    TITLE 'Tenure Analysis with Churn Risk';
    VAR tenure_category member_count avg_cost avg_churn_risk high_risk_count;
    FORMAT avg_cost DOLLAR10.2 avg_churn_risk 5.1;
RUN;

/***************************************************************************
 * STEP 7: High-risk member identification
 ***************************************************************************/
DATA high_risk_members;
    SET member_segmentation;
    WHERE churn_risk_category = 'HIGH_RISK';
RUN;

PROC SORT DATA=high_risk_members;
    BY DESCENDING churn_risk_score DESCENDING total_cost;
RUN;

PROC PRINT DATA=high_risk_members (OBS=50) NOOBS;
    TITLE 'Top 50 High-Risk Members for Retention';
    VAR member_id enrollment_months total_cost churn_risk_score member_segment;
RUN;

/***************************************************************************
 * STEP 8: High-value member analysis
 ***************************************************************************/
DATA high_value_members;
    SET member_segmentation;
    WHERE member_segment = 'HIGH_VALUE';
RUN;

PROC SORT DATA=high_value_members;
    BY DESCENDING total_cost;
RUN;

PROC PRINT DATA=high_value_members (OBS=30) NOOBS;
    TITLE 'Top 30 High-Value Members';
    VAR member_id enrollment_months total_cost avg_monthly_cost churn_risk_score;
RUN;

/***************************************************************************
 * STEP 9: Cross-analysis: Segment vs Churn Risk
 ***************************************************************************/
PROC FREQ DATA=member_segmentation;
    TABLES member_segment * churn_risk_category / NOCOL NOROW;
    TITLE 'Member Segment vs Churn Risk Cross-Tabulation';
RUN;

/***************************************************************************
 * STEP 10: Cost distribution by segment
 ***************************************************************************/
PROC MEANS DATA=member_segmentation N MEAN MEDIAN STD MIN MAX;
    CLASS member_segment;
    VAR total_cost;
    TITLE 'Cost Distribution by Member Segment';
RUN;

/***************************************************************************
 * STEP 11: Retention priority scoring
 ***************************************************************************/
DATA retention_priority;
    SET member_segmentation;
    
    /* Calculate retention priority score (0-100) */
    retention_priority_score = 0;
    
    /* High value members get high priority */
    IF member_segment = 'HIGH_VALUE' THEN retention_priority_score + 40;
    
    /* High churn risk adds to priority */
    IF churn_risk_category = 'HIGH_RISK' THEN retention_priority_score + 30;
    ELSE IF churn_risk_category = 'MEDIUM_RISK' THEN retention_priority_score + 15;
    
    /* New high-cost members need attention */
    IF member_segment = 'NEW_HIGH_COST' THEN retention_priority_score + 20;
    
    /* Long-term members get loyalty bonus */
    IF enrollment_months >= 24 THEN retention_priority_score + 10;
    
    /* Assign priority tier */
    IF retention_priority_score >= 70 THEN retention_tier = 'PRIORITY_1';
    ELSE IF retention_priority_score >= 50 THEN retention_tier = 'PRIORITY_2';
    ELSE IF retention_priority_score >= 30 THEN retention_tier = 'PRIORITY_3';
    ELSE retention_tier = 'STANDARD';
RUN;

PROC FREQ DATA=retention_priority;
    TABLES retention_tier / NOCUM;
    TITLE 'Retention Priority Distribution';
RUN;

/***************************************************************************
 * STEP 12: Generate action lists for member services
 ***************************************************************************/
/* Priority 1: High-value members at risk */
PROC SQL;
    CREATE TABLE action_list_priority1 AS
    SELECT 
        member_id,
        member_segment,
        churn_risk_category,
        enrollment_months,
        total_cost,
        churn_risk_score,
        retention_priority_score,
        'Immediate outreach - High value at risk' AS recommended_action
    FROM retention_priority
    WHERE retention_tier = 'PRIORITY_1'
    ORDER BY retention_priority_score DESC;
QUIT;

PROC PRINT DATA=action_list_priority1 (OBS=25) NOOBS;
    TITLE 'Priority 1 Action List - Immediate Attention';
    VAR member_id member_segment enrollment_months total_cost churn_risk_score recommended_action;
RUN;

/***************************************************************************
 * STEP 13: Executive summary
 ***************************************************************************/
PROC SQL;
    CREATE TABLE member_executive_summary AS
    SELECT 
        COUNT(DISTINCT member_id) AS total_members,
        AVG(enrollment_months) AS avg_enrollment_months,
        AVG(total_cost) AS avg_cost_per_member,
        SUM(total_cost) AS total_member_cost,
        SUM(CASE WHEN churn_risk_category = 'HIGH_RISK' THEN 1 ELSE 0 END) AS high_risk_count,
        (CALCULATED high_risk_count / CALCULATED total_members) * 100 AS pct_high_risk,
        SUM(CASE WHEN member_segment = 'HIGH_VALUE' THEN 1 ELSE 0 END) AS high_value_count,
        (CALCULATED high_value_count / CALCULATED total_members) * 100 AS pct_high_value
    FROM retention_priority;
QUIT;

PROC PRINT DATA=member_executive_summary NOOBS;
    TITLE 'Member Analytics Executive Summary';
    TITLE2 "Analysis Year: &analysis_year";
    FORMAT avg_cost_per_member total_member_cost DOLLAR12.2 pct_high_risk pct_high_value 5.1;
RUN;

/***************************************************************************
 * END OF PROGRAM
 *
 * Expected Output:
 * - churn_risk_summary: Members by churn risk category
 * - segment_summary: Members by segment with metrics
 * - high_risk_members: Members needing retention efforts
 * - high_value_members: Most valuable members
 * - action_list_priority1: Immediate action items
 * - member_executive_summary: Overall member metrics
 *
 * Typical Results:
 * - 5,000 active members
 * - 15-20% high churn risk
 * - 10-15% high-value members
 * - Average enrollment: 15 months
 * - Average cost per member: $8,000-$12,000
 *
 ***************************************************************************/






