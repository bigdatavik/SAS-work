# Databricks notebook source
# MAGIC %md
# MAGIC # Provider Analytics: SAS to SQL Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate live conversion of PROC SQL to Databricks SQL using Databricks Assistant
# MAGIC 
# MAGIC **Scenario**: Provider specialty performance summary

# COMMAND ----------

# Configuration widgets with viksas defaults
dbutils.widgets.text("source_catalog", "viksas_payer_dev")
dbutils.widgets.text("target_catalog", "viksas_payer_analyst_dev")

SOURCE_CATALOG = dbutils.widgets.get("source_catalog")
TARGET_CATALOG = dbutils.widgets.get("target_catalog")

print(f"✅ Source: {SOURCE_CATALOG}.analytics_gold")
print(f"✅ Target: {TARGET_CATALOG}.provider_analytics")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Legacy SAS Code
# MAGIC 
# MAGIC From `legacy_sas/provider_analytics.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /* Provider specialty summary */
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE specialty_summary AS
# MAGIC     SELECT 
# MAGIC         specialty,
# MAGIC         network_tier,
# MAGIC         COUNT(DISTINCT provider_npi) AS provider_count,
# MAGIC         SUM(patient_count) AS total_patients,
# MAGIC         AVG(patient_count) AS avg_patients_per_provider,
# MAGIC         AVG(quality_score) AS avg_quality_score,
# MAGIC         MIN(quality_score) AS min_quality_score,
# MAGIC         MAX(quality_score) AS max_quality_score,
# MAGIC         SUM(CASE WHEN high_performer_flag = 1 THEN 1 ELSE 0 END) AS high_performers
# MAGIC     FROM payer_dev.analytics_gold.provider_performance
# MAGIC     GROUP BY specialty, network_tier
# MAGIC     ORDER BY total_patients DESC;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# MAGIC %md
# MAGIC ## 🎯 LIVE DEMO - Use Databricks Assistant
# MAGIC 
# MAGIC **Instructions**:
# MAGIC 1. Copy the SAS PROC SQL code above
# MAGIC 2. Paste into the SQL cell below
# MAGIC 3. Add prompt: "Convert to Databricks SQL using viksas_payer_dev and viksas_payer_analyst_dev"
# MAGIC 4. Invoke Assistant (Cmd+I or Ctrl+I)
# MAGIC 5. Assistant will convert PROC SQL to CREATE OR REPLACE TABLE with correct catalogs

# COMMAND ----------

# MAGIC %sql
# MAGIC -- Your converted SQL will appear here after using Databricks Assistant
# MAGIC -- Expected output:
# MAGIC -- CREATE OR REPLACE TABLE viksas_payer_analyst_dev.provider_analytics.performance_summary AS
# MAGIC -- SELECT ... FROM viksas_payer_dev.analytics_gold.provider_performance ...

# COMMAND ----------

# MAGIC %md
# MAGIC ## Conversion Notes
# MAGIC 
# MAGIC PROC SQL → Databricks SQL is nearly 1:1:
# MAGIC - `CREATE TABLE` → `CREATE OR REPLACE TABLE` (idempotent)
# MAGIC - Same aggregation functions (COUNT, SUM, AVG, MIN, MAX)
# MAGIC - CASE statements work identically
# MAGIC - No `QUIT;` needed in Databricks
# MAGIC - Use proper catalog names: `viksas_payer_dev`, `viksas_payer_analyst_dev`
