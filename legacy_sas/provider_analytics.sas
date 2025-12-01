/***************************************************************************
 * Program: provider_analytics.sas
 * Purpose: Provider Performance Scorecard and Network Analysis
 * Author: Payer Network Management Team
 * Date: 2024
 *
 * Description:
 * Analyzes provider performance metrics including quality scores,
 * patient volume, network utilization, and cost efficiency.
 * Reads from: payer_dev.analytics_gold.provider_performance
 * Produces: Provider scorecards and network analysis
 *
 * Business Rules:
 * - Quality score: 1-5 stars (5 = highest)
 * - Network tiers: Tier 1 (preferred), Tier 2 (standard), Tier 3 (out-of-network)
 * - High-volume threshold: >= 100 patients
 * - Analysis period: Year 2023
 *
 ***************************************************************************/

/* Set up library reference */
LIBNAME goldlib 'payer_dev.analytics_gold';

/* Define analysis parameters */
%LET analysis_year = 2023;
%LET high_volume_threshold = 100;
%LET quality_threshold = 4.0;

/***************************************************************************
 * STEP 1: Read provider performance from gold table
 ***************************************************************************/
DATA provider_input;
    SET goldlib.provider_performance;
    
    /* Data quality checks */
    IF provider_npi = '' THEN DELETE;
    IF patient_count < 0 THEN patient_count = 0;
    IF quality_score < 1 OR quality_score > 5 THEN quality_score = .;
RUN;

/***************************************************************************
 * STEP 2: Calculate provider performance categories
 ***************************************************************************/
DATA provider_categorized;
    SET provider_input;
    
    /* Volume category */
    IF patient_count < 25 THEN volume_category = 'LOW_VOLUME';
    ELSE IF patient_count >= 25 AND patient_count < 100 THEN volume_category = 'MEDIUM_VOLUME';
    ELSE volume_category = 'HIGH_VOLUME';
    
    /* Quality category */
    IF quality_score >= 4.5 THEN quality_category = '5_STAR';
    ELSE IF quality_score >= 4.0 THEN quality_category = '4_STAR';
    ELSE IF quality_score >= 3.0 THEN quality_category = '3_STAR';
    ELSE IF quality_score >= 2.0 THEN quality_category = '2_STAR';
    ELSE quality_category = '1_STAR';
    
    /* High performer flag (high quality + high volume) */
    IF quality_score >= &quality_threshold AND patient_count >= &high_volume_threshold THEN
        high_performer_flag = 1;
    ELSE high_performer_flag = 0;
    
    /* Network tier value (for sorting) */
    IF network_tier = 'Tier 1' THEN tier_order = 1;
    ELSE IF network_tier = 'Tier 2' THEN tier_order = 2;
    ELSE IF network_tier = 'Tier 3' THEN tier_order = 3;
    ELSE tier_order = 9;
RUN;

/***************************************************************************
 * STEP 3: Provider specialty summary
 ***************************************************************************/
PROC SQL;
    CREATE TABLE specialty_summary AS
    SELECT 
        specialty,
        COUNT(DISTINCT provider_npi) AS provider_count,
        SUM(patient_count) AS total_patients,
        AVG(patient_count) AS avg_patients_per_provider,
        AVG(quality_score) AS avg_quality_score,
        MIN(quality_score) AS min_quality_score,
        MAX(quality_score) AS max_quality_score,
        SUM(CASE WHEN high_performer_flag = 1 THEN 1 ELSE 0 END) AS high_performers
    FROM provider_categorized
    GROUP BY specialty
    ORDER BY total_patients DESC;
QUIT;

PROC PRINT DATA=specialty_summary NOOBS;
    TITLE 'Provider Performance by Specialty';
    VAR specialty provider_count total_patients avg_patients_per_provider 
        avg_quality_score high_performers;
    FORMAT avg_patients_per_provider 8.1 avg_quality_score 5.2;
RUN;

/***************************************************************************
 * STEP 4: Network tier analysis
 ***************************************************************************/
PROC SQL;
    CREATE TABLE network_tier_analysis AS
    SELECT 
        network_tier,
        tier_order,
        COUNT(DISTINCT provider_npi) AS provider_count,
        SUM(patient_count) AS total_patients,
        AVG(patient_count) AS avg_patients,
        AVG(quality_score) AS avg_quality,
        (SUM(patient_count) / (SELECT SUM(patient_count) FROM provider_categorized)) * 100 
            AS pct_of_patients
    FROM provider_categorized
    GROUP BY network_tier, tier_order
    ORDER BY tier_order;
QUIT;

PROC PRINT DATA=network_tier_analysis NOOBS;
    TITLE 'Network Utilization by Tier';
    VAR network_tier provider_count total_patients avg_patients avg_quality pct_of_patients;
    FORMAT avg_patients 8.1 avg_quality 5.2 pct_of_patients 5.1;
RUN;

/***************************************************************************
 * STEP 5: High performer identification
 ***************************************************************************/
DATA high_performers;
    SET provider_categorized;
    WHERE high_performer_flag = 1;
RUN;

PROC SORT DATA=high_performers;
    BY DESCENDING quality_score DESCENDING patient_count;
RUN;

PROC PRINT DATA=high_performers (OBS=25) NOOBS;
    TITLE 'Top 25 High-Performing Providers';
    TITLE2 'Quality Score >= 4.0 AND Patient Count >= 100';
    VAR provider_npi specialty network_tier patient_count quality_score;
    FORMAT quality_score 5.2;
RUN;

/***************************************************************************
 * STEP 6: Quality score distribution by specialty
 ***************************************************************************/
PROC FREQ DATA=provider_categorized;
    TABLES specialty * quality_category / NOCOL NOPERCENT;
    TITLE 'Quality Score Distribution by Specialty';
RUN;

/***************************************************************************
 * STEP 7: Volume distribution analysis
 ***************************************************************************/
PROC FREQ DATA=provider_categorized;
    TABLES specialty * volume_category / NOCOL NOPERCENT;
    TITLE 'Patient Volume Distribution by Specialty';
RUN;

/***************************************************************************
 * STEP 8: Specialty and network tier cross-analysis
 ***************************************************************************/
PROC SQL;
    CREATE TABLE specialty_network_matrix AS
    SELECT 
        specialty,
        network_tier,
        COUNT(DISTINCT provider_npi) AS provider_count,
        SUM(patient_count) AS total_patients,
        AVG(quality_score) AS avg_quality_score
    FROM provider_categorized
    GROUP BY specialty, network_tier
    ORDER BY specialty, network_tier;
QUIT;

PROC FREQ DATA=provider_categorized;
    TABLES specialty * network_tier / NOCOL NOROW;
    TITLE 'Provider Distribution: Specialty x Network Tier';
RUN;

/***************************************************************************
 * STEP 9: Identify providers needing improvement
 ***************************************************************************/
DATA improvement_opportunities;
    SET provider_categorized;
    
    /* Low quality, high volume (priority for intervention) */
    IF quality_score < 3.0 AND patient_count >= 50 THEN DO;
        improvement_priority = 'HIGH';
        reason = 'Low quality with high patient volume';
    END;
    
    /* Medium quality, high volume (improvement potential) */
    ELSE IF quality_score >= 3.0 AND quality_score < 4.0 AND patient_count >= 50 THEN DO;
        improvement_priority = 'MEDIUM';
        reason = 'Medium quality with improvement potential';
    END;
    
    /* Low volume providers in Tier 1 (underutilized) */
    ELSE IF network_tier = 'Tier 1' AND patient_count < 25 THEN DO;
        improvement_priority = 'MEDIUM';
        reason = 'Tier 1 provider underutilized';
    END;
    
    ELSE DO;
        improvement_priority = 'LOW';
        reason = 'Acceptable performance';
    END;
RUN;

PROC FREQ DATA=improvement_opportunities;
    TABLES improvement_priority / NOCUM;
    TITLE 'Provider Improvement Priority Distribution';
RUN;

PROC SQL;
    CREATE TABLE high_priority_improvements AS
    SELECT 
        provider_npi,
        specialty,
        network_tier,
        patient_count,
        quality_score,
        reason
    FROM improvement_opportunities
    WHERE improvement_priority = 'HIGH'
    ORDER BY patient_count DESC;
QUIT;

PROC PRINT DATA=high_priority_improvements NOOBS;
    TITLE 'High-Priority Providers for Quality Improvement';
    VAR provider_npi specialty network_tier patient_count quality_score reason;
RUN;

/***************************************************************************
 * STEP 10: Calculate provider efficiency metrics
 ***************************************************************************/
PROC SQL;
    CREATE TABLE provider_efficiency AS
    SELECT 
        p.provider_npi,
        p.specialty,
        p.network_tier,
        p.patient_count,
        p.quality_score,
        /* Quality-adjusted patient volume */
        p.patient_count * p.quality_score AS quality_adjusted_volume,
        /* Efficiency score (quality per patient) */
        CASE 
            WHEN p.patient_count > 0 THEN p.quality_score / (p.patient_count / 100)
            ELSE 0
        END AS efficiency_score,
        /* Rank providers by specialty */
        CASE 
            WHEN p.quality_score >= 4.0 AND p.patient_count >= 100 THEN 'STAR_PERFORMER'
            WHEN p.quality_score >= 3.5 AND p.patient_count >= 50 THEN 'STRONG_PERFORMER'
            WHEN p.quality_score >= 3.0 THEN 'AVERAGE_PERFORMER'
            ELSE 'NEEDS_IMPROVEMENT'
        END AS performance_tier
    FROM provider_categorized p
    ORDER BY performance_tier, quality_adjusted_volume DESC;
QUIT;

/***************************************************************************
 * STEP 11: Summary statistics by performance tier
 ***************************************************************************/
PROC MEANS DATA=provider_efficiency N MEAN STD MIN MAX;
    CLASS performance_tier;
    VAR patient_count quality_score quality_adjusted_volume;
    TITLE 'Performance Statistics by Provider Tier';
RUN;

/***************************************************************************
 * STEP 12: Generate executive summary
 ***************************************************************************/
PROC SQL;
    CREATE TABLE executive_summary AS
    SELECT 
        COUNT(DISTINCT provider_npi) AS total_providers,
        SUM(patient_count) AS total_patients,
        AVG(patient_count) AS avg_patients_per_provider,
        AVG(quality_score) AS overall_avg_quality,
        SUM(CASE WHEN high_performer_flag = 1 THEN 1 ELSE 0 END) AS high_performers,
        (CALCULATED high_performers / CALCULATED total_providers) * 100 AS pct_high_performers,
        SUM(CASE WHEN quality_score < 3.0 THEN 1 ELSE 0 END) AS low_quality_providers,
        (CALCULATED low_quality_providers / CALCULATED total_providers) * 100 AS pct_low_quality
    FROM provider_categorized;
QUIT;

PROC PRINT DATA=executive_summary NOOBS;
    TITLE 'Provider Network Executive Summary';
    TITLE2 "Analysis Year: &analysis_year";
    FORMAT avg_patients_per_provider 8.1 overall_avg_quality 5.2 
           pct_high_performers pct_low_quality 5.1;
RUN;

/***************************************************************************
 * END OF PROGRAM
 *
 * Expected Output:
 * - specialty_summary: Performance by specialty
 * - network_tier_analysis: Utilization by network tier
 * - high_performers: Top performing providers
 * - improvement_opportunities: Providers needing intervention
 * - executive_summary: Overall network metrics
 *
 * Typical Results:
 * - 1,000 providers in network
 * - Average 50 patients per provider
 * - Average quality score: 3.8/5.0
 * - 15-20% high performers
 * - 60% Tier 1, 30% Tier 2, 10% Tier 3 utilization
 *
 ***************************************************************************/






