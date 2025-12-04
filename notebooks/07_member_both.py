# Databricks notebook source
# MAGIC %md
# MAGIC # Member Analytics: SAS Mixed Code Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate conversion of mixed SAS code (DATA steps + PROC SQL) using Databricks Assistant
# MAGIC 
# MAGIC **Scenario**: Member enrollment and churn analysis

# COMMAND ----------

# Configuration widgets with viksas defaults
dbutils.widgets.text("source_catalog", "viksas_payer_dev")
dbutils.widgets.text("target_catalog", "viksas_payer_analyst_dev")

SOURCE_CATALOG = dbutils.widgets.get("source_catalog")
TARGET_CATALOG = dbutils.widgets.get("target_catalog")

print(f"✅ Source: {SOURCE_CATALOG}.analytics_gold")
print(f"✅ Target: {TARGET_CATALOG}.member_analytics")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Legacy SAS Code
# MAGIC 
# MAGIC From `legacy_sas/member_analytics.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /* Member enrollment analysis */
# MAGIC DATA member_enriched;
# MAGIC     SET payer_dev.analytics_gold.members;
# MAGIC     
# MAGIC     /* Calculate enrollment months */
# MAGIC     enrollment_months = INTCK('MONTH', enrollment_date, '31DEC2023'd);
# MAGIC     
# MAGIC     /* Categorize by tenure */
# MAGIC     IF enrollment_months >= 60 THEN tenure_group = '5+ Years';
# MAGIC     ELSE IF enrollment_months >= 36 THEN tenure_group = '3-5 Years';
# MAGIC     ELSE IF enrollment_months >= 12 THEN tenure_group = '1-3 Years';
# MAGIC     ELSE tenure_group = '< 1 Year';
# MAGIC     
# MAGIC     /* Flag active members */
# MAGIC     active_flag = (enrollment_status = 'ACTIVE');
# MAGIC RUN;
# MAGIC 
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE member_summary AS
# MAGIC     SELECT 
# MAGIC         plan_id,
# MAGIC         tenure_group,
# MAGIC         COUNT(*) AS member_count,
# MAGIC         SUM(active_flag) AS active_count,
# MAGIC         AVG(enrollment_months) AS avg_months,
# MAGIC         SUM(premium_amount) AS total_premium
# MAGIC     FROM member_enriched
# MAGIC     GROUP BY plan_id, tenure_group;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# 🎯 LIVE DEMO CELL - Use Databricks Assistant Here
#
# This demonstrates converting both:
# - DATA step transformations → PySpark withColumn
# - PROC SQL aggregations → PySpark groupBy
#
# Instructions:
# 1. Copy the mixed SAS code above
# 2. Add prompt: "Convert to PySpark using viksas_payer_dev catalogs"
# 3. Invoke Assistant (Cmd+I)

# Your converted PySpark code here

