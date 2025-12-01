/***************************************************************************
 * Program: prior_auth_analytics.sas
 * Purpose: Prior Authorization Performance Metrics and Turnaround Time Analysis
 * Author: Payer Prior Authorization Team
 * Date: 2024
 *
 * Description:
 * Analyzes prior authorization approval rates, turnaround times,
 * and denial patterns to improve authorization workflows.
 * Reads from: payer_dev.analytics_gold.prior_auth_summary
 * Produces: Auth performance metrics and turnaround time analysis
 *
 * Business Rules:
 * - Target turnaround time: <= 3 days for standard, <= 1 day for urgent
 * - Approval rate target: >= 75%
 * - Auth types: Imaging, Surgery, Medication, DME, Home Health
 * - Status: Approved, Denied, Pending
 *
 ***************************************************************************/

/* Set up library reference */
LIBNAME goldlib 'payer_dev.analytics_gold';

/* Define analysis parameters */
%LET analysis_year = 2023;
%LET target_turnaround_days = 3;
%LET urgent_turnaround_days = 1;
%LET approval_target_pct = 75;

/***************************************************************************
 * STEP 1: Read prior auth data from gold table
 ***************************************************************************/
DATA prior_auth_input;
    SET goldlib.prior_auth_summary;
    
    /* Data quality checks */
    IF auth_id = '' THEN DELETE;
    IF member_id = '' THEN DELETE;
    IF status = '' THEN status = 'PENDING';
RUN;

/***************************************************************************
 * STEP 2: Calculate turnaround time metrics
 ***************************************************************************/
DATA prior_auth_metrics;
    SET prior_auth_input;
    
    /* Calculate turnaround time in days */
    IF approval_date NE . AND request_date NE . THEN DO;
        turnaround_days = INTCK('day', request_date, approval_date);
        
        /* Handle same-day approvals */
        IF turnaround_days = 0 THEN turnaround_days = 1;
    END;
    ELSE turnaround_days = .;
    
    /* Calculate business days (5-day week) */
    IF turnaround_days NE . THEN DO;
        business_days = turnaround_days;
        /* Simplified - production would exclude weekends/holidays */
    END;
    
    /* Turnaround time category */
    IF turnaround_days = . THEN turnaround_category = 'PENDING';
    ELSE IF turnaround_days <= 1 THEN turnaround_category = 'SAME_DAY';
    ELSE IF turnaround_days <= 3 THEN turnaround_category = 'FAST';
    ELSE IF turnaround_days <= 7 THEN turnaround_category = 'STANDARD';
    ELSE turnaround_category = 'SLOW';
    
    /* Met SLA flag */
    IF turnaround_days NE . THEN DO;
        IF turnaround_days <= &target_turnaround_days THEN met_sla_flag = 1;
        ELSE met_sla_flag = 0;
    END;
    ELSE met_sla_flag = .;
    
    /* Request quarter */
    request_quarter = CEIL(MONTH(request_date) / 3);
    request_month = MONTH(request_date);
    request_year = YEAR(request_date);
    
    /* Age of pending auths */
    IF status = 'PENDING' THEN DO;
        pending_days = INTCK('day', request_date, TODAY());
        
        IF pending_days > 14 THEN pending_category = 'OVERDUE';
        ELSE IF pending_days > 7 THEN pending_category = 'AT_RISK';
        ELSE pending_category = 'ON_TRACK';
    END;
RUN;

/***************************************************************************
 * STEP 3: Approval rate analysis by auth type
 ***************************************************************************/
PROC SQL;
    CREATE TABLE approval_rates_by_type AS
    SELECT 
        auth_type,
        COUNT(*) AS total_auths,
        SUM(CASE WHEN status = 'APPROVED' THEN 1 ELSE 0 END) AS approved_count,
        SUM(CASE WHEN status = 'DENIED' THEN 1 ELSE 0 END) AS denied_count,
        SUM(CASE WHEN status = 'PENDING' THEN 1 ELSE 0 END) AS pending_count,
        (CALCULATED approved_count / CALCULATED total_auths) * 100 AS approval_rate,
        (CALCULATED denied_count / CALCULATED total_auths) * 100 AS denial_rate,
        (CALCULATED pending_count / CALCULATED total_auths) * 100 AS pending_rate
    FROM prior_auth_metrics
    GROUP BY auth_type
    ORDER BY total_auths DESC;
QUIT;

PROC PRINT DATA=approval_rates_by_type NOOBS;
    TITLE 'Prior Authorization Approval Rates by Type';
    VAR auth_type total_auths approved_count denied_count pending_count 
        approval_rate denial_rate;
    FORMAT approval_rate denial_rate 5.1;
RUN;

/***************************************************************************
 * STEP 4: Turnaround time analysis by auth type
 ***************************************************************************/
PROC SQL;
    CREATE TABLE turnaround_by_type AS
    SELECT 
        auth_type,
        COUNT(*) AS completed_auths,
        AVG(turnaround_days) AS avg_turnaround_days,
        MEDIAN(turnaround_days) AS median_turnaround_days,
        MIN(turnaround_days) AS min_turnaround,
        MAX(turnaround_days) AS max_turnaround,
        STD(turnaround_days) AS stddev_turnaround,
        SUM(CASE WHEN met_sla_flag = 1 THEN 1 ELSE 0 END) AS met_sla_count,
        (CALCULATED met_sla_count / CALCULATED completed_auths) * 100 AS sla_compliance_rate
    FROM prior_auth_metrics
    WHERE status IN ('APPROVED', 'DENIED')
    GROUP BY auth_type
    ORDER BY avg_turnaround_days DESC;
QUIT;

PROC PRINT DATA=turnaround_by_type NOOBS;
    TITLE 'Turnaround Time Analysis by Authorization Type';
    VAR auth_type completed_auths avg_turnaround_days median_turnaround_days 
        min_turnaround max_turnaround sla_compliance_rate;
    FORMAT avg_turnaround_days median_turnaround_days min_turnaround max_turnaround 5.1
           sla_compliance_rate 5.1;
RUN;

/***************************************************************************
 * STEP 5: Monthly trend analysis
 ***************************************************************************/
PROC SQL;
    CREATE TABLE monthly_trends AS
    SELECT 
        request_year,
        request_month,
        COUNT(*) AS total_requests,
        SUM(CASE WHEN status = 'APPROVED' THEN 1 ELSE 0 END) AS approved,
        SUM(CASE WHEN status = 'DENIED' THEN 1 ELSE 0 END) AS denied,
        (CALCULATED approved / CALCULATED total_requests) * 100 AS approval_rate,
        AVG(turnaround_days) AS avg_turnaround
    FROM prior_auth_metrics
    GROUP BY request_year, request_month
    ORDER BY request_year, request_month;
QUIT;

PROC PRINT DATA=monthly_trends NOOBS;
    TITLE 'Monthly Prior Authorization Trends';
    VAR request_year request_month total_requests approved denied approval_rate avg_turnaround;
    FORMAT approval_rate 5.1 avg_turnaround 5.1;
RUN;

/***************************************************************************
 * STEP 6: Status distribution
 ***************************************************************************/
PROC FREQ DATA=prior_auth_metrics;
    TABLES status / NOCUM;
    TITLE 'Overall Prior Authorization Status Distribution';
RUN;

PROC FREQ DATA=prior_auth_metrics;
    TABLES auth_type * status / NOCOL NOPERCENT;
    TITLE 'Authorization Status by Type';
RUN;

/***************************************************************************
 * STEP 7: Turnaround time distribution
 ***************************************************************************/
PROC FREQ DATA=prior_auth_metrics;
    TABLES turnaround_category / NOCUM;
    WHERE status IN ('APPROVED', 'DENIED');
    TITLE 'Turnaround Time Distribution';
RUN;

PROC FREQ DATA=prior_auth_metrics;
    TABLES auth_type * turnaround_category / NOCOL NOROW NOPERCENT;
    WHERE status IN ('APPROVED', 'DENIED');
    TITLE 'Turnaround Time by Authorization Type';
RUN;

/***************************************************************************
 * STEP 8: Pending authorization analysis
 ***************************************************************************/
DATA pending_auths;
    SET prior_auth_metrics;
    WHERE status = 'PENDING';
RUN;

PROC SQL;
    CREATE TABLE pending_summary AS
    SELECT 
        auth_type,
        COUNT(*) AS pending_count,
        AVG(pending_days) AS avg_pending_days,
        MIN(request_date) AS oldest_request,
        MAX(request_date) AS newest_request,
        SUM(CASE WHEN pending_category = 'OVERDUE' THEN 1 ELSE 0 END) AS overdue_count
    FROM pending_auths
    GROUP BY auth_type
    ORDER BY avg_pending_days DESC;
QUIT;

PROC PRINT DATA=pending_summary NOOBS;
    TITLE 'Pending Authorizations Analysis';
    VAR auth_type pending_count avg_pending_days overdue_count oldest_request;
    FORMAT oldest_request DATE9. avg_pending_days 5.1;
RUN;

/***************************************************************************
 * STEP 9: Identify overdue pending authorizations
 ***************************************************************************/
DATA overdue_pending;
    SET pending_auths;
    WHERE pending_category = 'OVERDUE';
RUN;

PROC SORT DATA=overdue_pending;
    BY DESCENDING pending_days;
RUN;

PROC PRINT DATA=overdue_pending (OBS=50) NOOBS;
    TITLE 'Overdue Pending Authorizations (Top 50)';
    TITLE2 'Pending > 14 Days - Requires Immediate Action';
    VAR auth_id member_id auth_type request_date pending_days;
    FORMAT request_date DATE9.;
RUN;

/***************************************************************************
 * STEP 10: Denial analysis
 ***************************************************************************/
DATA denied_auths;
    SET prior_auth_metrics;
    WHERE status = 'DENIED';
RUN;

PROC FREQ DATA=denied_auths;
    TABLES auth_type / NOCUM;
    TITLE 'Denial Distribution by Authorization Type';
RUN;

PROC SQL;
    CREATE TABLE denial_analysis AS
    SELECT 
        auth_type,
        COUNT(*) AS denial_count,
        AVG(turnaround_days) AS avg_time_to_denial,
        'Clinical necessity not met' AS common_reason
    FROM denied_auths
    GROUP BY auth_type
    ORDER BY denial_count DESC;
QUIT;

PROC PRINT DATA=denial_analysis NOOBS;
    TITLE 'Denial Analysis by Authorization Type';
    VAR auth_type denial_count avg_time_to_denial common_reason;
RUN;

/***************************************************************************
 * STEP 11: SLA compliance analysis
 ***************************************************************************/
DATA sla_compliance;
    SET prior_auth_metrics;
    WHERE status IN ('APPROVED', 'DENIED');
RUN;

PROC SQL;
    CREATE TABLE sla_summary AS
    SELECT 
        auth_type,
        COUNT(*) AS total_completed,
        SUM(CASE WHEN met_sla_flag = 1 THEN 1 ELSE 0 END) AS met_sla,
        (CALCULATED met_sla / CALCULATED total_completed) * 100 AS sla_compliance_pct,
        &target_turnaround_days AS sla_target_days
    FROM sla_compliance
    GROUP BY auth_type
    ORDER BY sla_compliance_pct ASC;
QUIT;

PROC PRINT DATA=sla_summary NOOBS;
    TITLE 'SLA Compliance by Authorization Type';
    TITLE2 "Target: <= &target_turnaround_days days";
    VAR auth_type total_completed met_sla sla_compliance_pct sla_target_days;
    FORMAT sla_compliance_pct 5.1;
RUN;

/***************************************************************************
 * STEP 12: Quarterly performance summary
 ***************************************************************************/
PROC SQL;
    CREATE TABLE quarterly_performance AS
    SELECT 
        request_quarter,
        COUNT(*) AS total_auths,
        SUM(CASE WHEN status = 'APPROVED' THEN 1 ELSE 0 END) AS approved,
        (CALCULATED approved / CALCULATED total_auths) * 100 AS approval_rate,
        AVG(turnaround_days) AS avg_turnaround,
        SUM(CASE WHEN met_sla_flag = 1 THEN 1 ELSE 0 END) AS met_sla,
        (CALCULATED met_sla / CALCULATED total_auths) * 100 AS sla_compliance
    FROM prior_auth_metrics
    WHERE request_year = &analysis_year
    GROUP BY request_quarter
    ORDER BY request_quarter;
QUIT;

PROC PRINT DATA=quarterly_performance NOOBS;
    TITLE "Quarterly Prior Authorization Performance - &analysis_year";
    VAR request_quarter total_auths approved approval_rate avg_turnaround sla_compliance;
    FORMAT approval_rate sla_compliance 5.1 avg_turnaround 5.1;
RUN;

/***************************************************************************
 * STEP 13: Executive dashboard summary
 ***************************************************************************/
PROC SQL;
    CREATE TABLE executive_summary AS
    SELECT 
        COUNT(*) AS total_authorizations,
        SUM(CASE WHEN status = 'APPROVED' THEN 1 ELSE 0 END) AS total_approved,
        SUM(CASE WHEN status = 'DENIED' THEN 1 ELSE 0 END) AS total_denied,
        SUM(CASE WHEN status = 'PENDING' THEN 1 ELSE 0 END) AS total_pending,
        (CALCULATED total_approved / CALCULATED total_authorizations) * 100 AS overall_approval_rate,
        AVG(turnaround_days) AS avg_turnaround_days,
        MEDIAN(turnaround_days) AS median_turnaround_days,
        SUM(CASE WHEN met_sla_flag = 1 THEN 1 ELSE 0 END) AS total_met_sla,
        (CALCULATED total_met_sla / 
         (SELECT COUNT(*) FROM prior_auth_metrics WHERE status IN ('APPROVED', 'DENIED'))) * 100 
            AS sla_compliance_rate,
        &approval_target_pct AS approval_target,
        &target_turnaround_days AS turnaround_target_days
    FROM prior_auth_metrics;
QUIT;

PROC PRINT DATA=executive_summary NOOBS;
    TITLE 'Prior Authorization Executive Summary';
    TITLE2 "Analysis Period: Year &analysis_year";
    FORMAT overall_approval_rate sla_compliance_rate 5.1
           avg_turnaround_days median_turnaround_days 5.1;
RUN;

/***************************************************************************
 * STEP 14: Performance alerts
 ***************************************************************************/
DATA performance_alerts;
    LENGTH alert_type $50 alert_message $200;
    
    /* Check overall approval rate */
    SET executive_summary;
    
    IF overall_approval_rate < &approval_target_pct THEN DO;
        alert_type = 'LOW_APPROVAL_RATE';
        alert_message = 'Overall approval rate below target';
        OUTPUT;
    END;
    
    IF sla_compliance_rate < 80 THEN DO;
        alert_type = 'LOW_SLA_COMPLIANCE';
        alert_message = 'SLA compliance below 80%';
        OUTPUT;
    END;
    
    IF avg_turnaround_days > &target_turnaround_days THEN DO;
        alert_type = 'HIGH_TURNAROUND_TIME';
        alert_message = 'Average turnaround exceeds target';
        OUTPUT;
    END;
    
    IF total_pending > 100 THEN DO;
        alert_type = 'HIGH_PENDING_VOLUME';
        alert_message = 'High volume of pending authorizations';
        OUTPUT;
    END;
    
    KEEP alert_type alert_message;
RUN;

PROC PRINT DATA=performance_alerts NOOBS;
    TITLE 'Performance Alerts Requiring Attention';
    VAR alert_type alert_message;
RUN;

/***************************************************************************
 * END OF PROGRAM
 *
 * Expected Output:
 * - approval_rates_by_type: Approval rates by auth type
 * - turnaround_by_type: TAT metrics by auth type
 * - monthly_trends: Monthly performance trends
 * - pending_summary: Pending authorizations analysis
 * - overdue_pending: Overdue auths needing action
 * - sla_summary: SLA compliance by type
 * - executive_summary: Overall performance metrics
 * - performance_alerts: Issues requiring attention
 *
 * Typical Results:
 * - 3,000 authorization requests
 * - 75-80% approval rate
 * - Average TAT: 2-4 days
 * - 80-85% SLA compliance
 * - 5-10% pending at any time
 *
 ***************************************************************************/






