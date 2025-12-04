# Databricks notebook source
# MAGIC %md
# MAGIC # Risk Adjustment: SAS to PySpark Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate HCC risk score calculation conversion using Databricks Assistant
# MAGIC 
# MAGIC **Scenario**: Calculate member risk scores from HCC codes

# COMMAND ----------

# Configuration widgets with viksas defaults
dbutils.widgets.text("source_catalog", "viksas_payer_dev")
dbutils.widgets.text("target_catalog", "viksas_payer_analyst_dev")

SOURCE_CATALOG = dbutils.widgets.get("source_catalog")
TARGET_CATALOG = dbutils.widgets.get("target_catalog")

print(f"✅ Source: {SOURCE_CATALOG}.analytics_gold")
print(f"✅ Target: {TARGET_CATALOG}.risk_adjustment")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Legacy SAS Code
# MAGIC 
# MAGIC From `legacy_sas/risk_adjustment.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /* Calculate member risk scores */
# MAGIC DATA risk_scores;
# MAGIC     SET payer_dev.analytics_gold.risk_scores;
# MAGIC     
# MAGIC     /* Apply hierarchical logic */
# MAGIC     IF hcc_code IN ('HCC19', 'HCC20') THEN risk_weight = 1.5;
# MAGIC     ELSE IF hcc_code IN ('HCC85', 'HCC86') THEN risk_weight = 0.8;
# MAGIC     ELSE risk_weight = 1.0;
# MAGIC     
# MAGIC     /* Calculate total score */
# MAGIC     total_risk_score = risk_score * risk_weight;
# MAGIC RUN;
# MAGIC 
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE member_risk_summary AS
# MAGIC     SELECT 
# MAGIC         member_id,
# MAGIC         risk_year,
# MAGIC         COUNT(DISTINCT hcc_code) AS hcc_count,
# MAGIC         SUM(total_risk_score) AS total_risk,
# MAGIC         MAX(hierarchical_flag) AS has_hierarchy
# MAGIC     FROM risk_scores
# MAGIC     GROUP BY member_id, risk_year;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# 🎯 LIVE DEMO CELL - Use Databricks Assistant Here
#
# Instructions:
# 1. Copy the SAS code above
# 2. Paste below and add: "Convert to PySpark using viksas_payer_dev catalogs"
# 3. Invoke Assistant (Cmd+I)
#
# Expected conversion:
# - DATA step → .withColumn() with F.when()
# - PROC SQL → .groupBy().agg()
# - Reads from: viksas_payer_dev.analytics_gold.risk_scores
# - Writes to: viksas_payer_analyst_dev.risk_adjustment.member_summary

# Your converted PySpark code will appear here

