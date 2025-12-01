# Databricks notebook source
# MAGIC %md
# MAGIC # Claims Analytics: SAS to SQL Demo

# COMMAND ----------

# MAGIC %sql
# MAGIC CREATE OR REPLACE TABLE payer_analyst_dev.claims_analytics.cost_analysis_sql AS
# MAGIC SELECT 
# MAGIC     CASE 
# MAGIC         WHEN claim_amount < 1000 THEN 'LOW_COST'
# MAGIC         WHEN claim_amount >= 1000 AND claim_amount < 10000 THEN 'STANDARD_COST'
# MAGIC         WHEN claim_amount >= 10000 AND claim_amount < 50000 THEN 'HIGH_COST'
# MAGIC         ELSE 'VERY_HIGH_COST'
# MAGIC     END AS cost_flag,
# MAGIC     COUNT(*) AS claim_count,
# MAGIC     SUM(claim_amount) AS total_amount,
# MAGIC     AVG(claim_amount) AS avg_amount
# MAGIC FROM payer_dev.analytics_gold.claims_summary
# MAGIC GROUP BY cost_flag
# MAGIC ORDER BY cost_flag;

# COMMAND ----------

# MAGIC %sql
# MAGIC SELECT * FROM payer_analyst_dev.claims_analytics.cost_analysis_sql;
