# Databricks notebook source
# MAGIC %md
# MAGIC # Prior Authorization Analytics: Mixed SAS Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate prior auth workflow conversion using Databricks Assistant
# MAGIC 
# MAGIC **Scenario**: PA approval rates and turnaround time analysis

# COMMAND ----------

# Configuration widgets with viksas defaults
dbutils.widgets.text("source_catalog", "viksas_payer_dev")
dbutils.widgets.text("target_catalog", "viksas_payer_analyst_dev")

SOURCE_CATALOG = dbutils.widgets.get("source_catalog")
TARGET_CATALOG = dbutils.widgets.get("target_catalog")

print(f"✅ Source: {SOURCE_CATALOG}.analytics_gold")
print(f"✅ Target: {TARGET_CATALOG}.prior_auth_analytics")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Legacy SAS Code
# MAGIC 
# MAGIC From `legacy_sas/prior_auth_analytics.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /* Prior auth turnaround analysis */
# MAGIC DATA pa_with_metrics;
# MAGIC     SET payer_dev.analytics_gold.prior_authorizations;
# MAGIC     
# MAGIC     /* Calculate turnaround days */
# MAGIC     turnaround_days = approval_date - request_date;
# MAGIC     
# MAGIC     /* Categorize urgency */
# MAGIC     IF turnaround_days <= 1 THEN urgency = 'Urgent';
# MAGIC     ELSE IF turnaround_days <= 3 THEN urgency = 'Standard';
# MAGIC     ELSE urgency = 'Extended';
# MAGIC     
# MAGIC     /* Flag approvals */
# MAGIC     approved = (auth_status = 'APPROVED');
# MAGIC RUN;
# MAGIC 
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE pa_summary AS
# MAGIC     SELECT 
# MAGIC         procedure_code,
# MAGIC         urgency,
# MAGIC         COUNT(*) AS total_requests,
# MAGIC         SUM(approved) AS approved_count,
# MAGIC         CALCULATED approved_count / CALCULATED total_requests * 100 AS approval_rate,
# MAGIC         AVG(turnaround_days) AS avg_turnaround,
# MAGIC         MEDIAN(turnaround_days) AS median_turnaround
# MAGIC     FROM pa_with_metrics
# MAGIC     GROUP BY procedure_code, urgency;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# 🎯 LIVE DEMO CELL - Use Databricks Assistant Here
#
# Instructions:
# 1. Copy the SAS code (DATA step + PROC SQL)
# 2. Add prompt: "Convert to PySpark with viksas_payer_dev catalogs"
# 3. Invoke Assistant (Cmd+I)
#
# Expected patterns:
# - Date calculations → F.datediff()
# - IF/THEN/ELSE → F.when().otherwise()
# - PROC SQL → .groupBy().agg()

# Your converted code here

