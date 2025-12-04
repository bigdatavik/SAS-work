# Databricks notebook source
# MAGIC %md
# MAGIC # HEDIS Reporting: SAS to PySpark Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate live conversion of SAS HEDIS code to PySpark using Databricks Assistant
# MAGIC 
# MAGIC **Scenario**: Calculate HEDIS BCS (Breast Cancer Screening) measure summary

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
# MAGIC /* Calculate HEDIS BCS measure summary */
# MAGIC PROC FREQ DATA=hedis_measures;
# MAGIC     WHERE measure_id = 'BCS' AND age BETWEEN 50 AND 74;
# MAGIC     TABLES age_group / OUT=bcs_summary;
# MAGIC RUN;
# MAGIC 
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE payer_analyst_dev.hedis_reports.bcs_summary AS
# MAGIC     SELECT 
# MAGIC         age_group,
# MAGIC         COUNT(*) AS denominator,
# MAGIC         SUM(CASE WHEN numerator = 1 THEN 1 ELSE 0 END) AS numerator,
# MAGIC         CALCULATED numerator / CALCULATED denominator AS compliance_rate
# MAGIC     FROM payer_dev.analytics_gold.hedis_measures
# MAGIC     WHERE measure_id = 'BCS'
# MAGIC     GROUP BY age_group;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# 🎯 LIVE DEMO CELL - Use Databricks Assistant Here
#
# Instructions:
# 1. Copy the SAS code from the markdown cell above
# 2. Paste it below as a comment or in a multiline string
# 3. Add a prompt: "Convert this SAS code to PySpark using viksas_payer_dev catalogs"
# 4. Invoke Databricks Assistant (Cmd+I or Ctrl+I)
# 5. Watch it generate PySpark code that reads from viksas_payer_dev.analytics_gold.hedis_measures
#    and writes to viksas_payer_analyst_dev.hedis_reports.bcs_summary

# Your converted code will appear here after using Assistant


# COMMAND ----------

# MAGIC %md
# MAGIC ## Expected Patterns in Conversion
# MAGIC 
# MAGIC The Assistant should convert:
# MAGIC - `PROC FREQ` → `.groupBy().count()`
# MAGIC - `PROC SQL` → PySpark DataFrame operations
# MAGIC - `WHERE` → `.filter()`
# MAGIC - `SUM(CASE...)` → `F.when().otherwise()`
# MAGIC - `CALCULATED` → Direct column references
# MAGIC - Catalog references: `viksas_payer_dev` and `viksas_payer_analyst_dev`
