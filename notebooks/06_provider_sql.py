# Databricks notebook source
# MAGIC %md
# MAGIC # Provider Analytics: SAS to SQL Demo

# COMMAND ----------

# MAGIC %sql
# MAGIC CREATE OR REPLACE TABLE payer_analyst_dev.provider_analytics.performance_summary AS
# MAGIC SELECT 
# MAGIC     specialty,
# MAGIC     network_tier,
# MAGIC     COUNT(*) AS provider_count,
# MAGIC     SUM(patient_count) AS total_patients,
# MAGIC     AVG(quality_score) AS avg_quality_score
# MAGIC FROM payer_dev.analytics_gold.provider_performance
# MAGIC GROUP BY specialty, network_tier
# MAGIC ORDER BY total_patients DESC;

# COMMAND ----------

# MAGIC %sql
# MAGIC SELECT * FROM payer_analyst_dev.provider_analytics.performance_summary
# MAGIC LIMIT 20;
