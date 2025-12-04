# Databricks notebook source
# MAGIC %md
# MAGIC # HEDIS Reporting: SAS to SQL Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate live conversion of PROC SQL to Databricks SQL using Databricks Assistant
# MAGIC 
# MAGIC **Scenario**: HEDIS measure calculations with SQL

# COMMAND ----------

# Configuration widgets with viksas defaults
dbutils.widgets.text("source_catalog", "viksas_payer_dev")
dbutils.widgets.text("target_catalog", "viksas_payer_analyst_dev")

SOURCE_CATALOG = dbutils.widgets.get("source_catalog")
TARGET_CATALOG = dbutils.widgets.get("target_catalog")

print(f"✅ Source: {SOURCE_CATALOG}.analytics_gold")
print(f"✅ Target: {TARGET_CATALOG}.hedis_reports")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Legacy SAS Code
# MAGIC 
# MAGIC From `legacy_sas/hedis_reports.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /* HEDIS BCS compliance by age group */
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE hedis_bcs_by_age AS
# MAGIC     SELECT 
# MAGIC         age_group,
# MAGIC         measure_year,
# MAGIC         COUNT(*) AS total_members,
# MAGIC         SUM(CASE WHEN numerator = 1 THEN 1 ELSE 0 END) AS compliant,
# MAGIC         CALCULATED compliant / CALCULATED total_members * 100 AS compliance_pct
# MAGIC     FROM payer_dev.analytics_gold.hedis_measures
# MAGIC     WHERE measure_id = 'BCS' 
# MAGIC       AND age BETWEEN 50 AND 74
# MAGIC     GROUP BY age_group, measure_year
# MAGIC     ORDER BY measure_year DESC, age_group;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# MAGIC %md
# MAGIC ## 🎯 LIVE DEMO - Use Databricks Assistant
# MAGIC 
# MAGIC **Instructions**:
# MAGIC 1. Copy the SAS code above
# MAGIC 2. Paste into the SQL cell below
# MAGIC 3. Add prompt: "Convert to Databricks SQL using viksas catalogs"
# MAGIC 4. Invoke Assistant (Cmd+I)

# COMMAND ----------

# MAGIC %sql
# MAGIC -- Your converted SQL will appear here
# MAGIC -- Expected: CREATE OR REPLACE TABLE viksas_payer_analyst_dev.hedis_reports...
# MAGIC -- Reading from: viksas_payer_dev.analytics_gold.hedis_measures
