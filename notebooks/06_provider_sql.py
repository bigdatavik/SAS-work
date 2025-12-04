# Databricks notebook source
# MAGIC %md
# MAGIC # Provider Analytics: SAS to SQL Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate PROC SQL to Databricks SQL conversion
# MAGIC 
# MAGIC **Pattern**: PROC SQL → CREATE TABLE AS SELECT

# COMMAND ----------

# MAGIC %md
# MAGIC ## Original SAS Code
# MAGIC 
# MAGIC From `legacy_sas/provider_analytics.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /***************************************************************************
# MAGIC  * STEP 3: Provider specialty summary
# MAGIC  ***************************************************************************/
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE specialty_summary AS
# MAGIC     SELECT 
# MAGIC         specialty,
# MAGIC         COUNT(DISTINCT provider_npi) AS provider_count,
# MAGIC         SUM(patient_count) AS total_patients,
# MAGIC         AVG(patient_count) AS avg_patients_per_provider,
# MAGIC         AVG(quality_score) AS avg_quality_score,
# MAGIC         MIN(quality_score) AS min_quality_score,
# MAGIC         MAX(quality_score) AS max_quality_score,
# MAGIC         SUM(CASE WHEN high_performer_flag = 1 THEN 1 ELSE 0 END) AS high_performers
# MAGIC     FROM provider_categorized
# MAGIC     GROUP BY specialty
# MAGIC     ORDER BY total_patients DESC;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# MAGIC %md
# MAGIC ## Conversion Pattern
# MAGIC 
# MAGIC **SAS Pattern**: PROC SQL with aggregations  
# MAGIC **SQL Pattern**: CREATE OR REPLACE TABLE (Databricks enhancement)
# MAGIC 
# MAGIC **Key Changes**:
# MAGIC - SAS `PROC SQL; ... QUIT;` → Databricks SQL (no wrapper needed)
# MAGIC - `CREATE TABLE` → `CREATE OR REPLACE TABLE` (idempotent)
# MAGIC - Nearly identical syntax - PROC SQL maps directly!
# MAGIC - SAS `CALCULATED` keyword not needed in Databricks SQL

# COMMAND ----------

# MAGIC %sql
# MAGIC CREATE OR REPLACE TABLE viksas_payer_analyst_dev.provider_analytics.performance_summary AS
# MAGIC SELECT 
# MAGIC     specialty,
# MAGIC     network_tier,
# MAGIC     COUNT(*) AS provider_count,
# MAGIC     SUM(patient_count) AS total_patients,
# MAGIC     AVG(quality_score) AS avg_quality_score
# MAGIC FROM viksas_payer_dev.analytics_gold.provider_performance
# MAGIC GROUP BY specialty, network_tier
# MAGIC ORDER BY total_patients DESC;

# COMMAND ----------

# MAGIC %sql
# MAGIC SELECT * FROM viksas_payer_analyst_dev.provider_analytics.performance_summary
# MAGIC LIMIT 20;
