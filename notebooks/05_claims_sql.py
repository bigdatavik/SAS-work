# Databricks notebook source
# MAGIC %md
# MAGIC # Claims Analytics: SAS to SQL Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate PROC SQL claims analysis conversion using Databricks Assistant
# MAGIC 
# MAGIC **Scenario**: Claims adjudication and denial analysis

# COMMAND ----------

# Configuration widgets with viksas defaults
dbutils.widgets.text("source_catalog", "viksas_payer_dev")
dbutils.widgets.text("target_catalog", "viksas_payer_analyst_dev")

SOURCE_CATALOG = dbutils.widgets.get("source_catalog")
TARGET_CATALOG = dbutils.widgets.get("target_catalog")

print(f"✅ Source: {SOURCE_CATALOG}.analytics_gold")
print(f"✅ Target: {TARGET_CATALOG}.claims_analytics")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Legacy SAS Code
# MAGIC 
# MAGIC From `legacy_sas/claims_analytics.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /* Denial rate analysis */
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE denial_analysis AS
# MAGIC     SELECT 
# MAGIC         service_type,
# MAGIC         provider_specialty,
# MAGIC         COUNT(*) AS total_claims,
# MAGIC         SUM(CASE WHEN payment_status = 'DENIED' THEN 1 ELSE 0 END) AS denied_claims,
# MAGIC         CALCULATED denied_claims / CALCULATED total_claims * 100 AS denial_rate,
# MAGIC         SUM(billed_amount) AS total_billed,
# MAGIC         SUM(paid_amount) AS total_paid,
# MAGIC         (SUM(billed_amount) - SUM(paid_amount)) AS variance
# MAGIC     FROM payer_dev.analytics_gold.claims
# MAGIC     WHERE service_date >= '2023-01-01'
# MAGIC     GROUP BY service_type, provider_specialty
# MAGIC     HAVING COUNT(*) >= 100
# MAGIC     ORDER BY denial_rate DESC;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# MAGIC %md
# MAGIC ## 🎯 LIVE DEMO - Use Databricks Assistant
# MAGIC 
# MAGIC **Instructions**:
# MAGIC 1. Copy the PROC SQL code above
# MAGIC 2. Paste below with prompt: "Convert to Databricks SQL with viksas catalogs"
# MAGIC 3. Invoke Assistant (Cmd+I)

# COMMAND ----------

# MAGIC %sql
# MAGIC -- Your converted SQL here
# MAGIC -- Expected: CREATE OR REPLACE TABLE viksas_payer_analyst_dev.claims_analytics.denial_analysis
