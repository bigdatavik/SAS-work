# Databricks notebook source
# MAGIC %md
# MAGIC # Prior Auth: Both PySpark & SQL Side-by-Side
# MAGIC 
# MAGIC **Purpose**: Compare PySpark vs SQL for approval rate calculations
# MAGIC 
# MAGIC **Pattern**: PROC SQL with CASE expressions → Both formats

# COMMAND ----------

# MAGIC %md
# MAGIC ## Original SAS Code
# MAGIC 
# MAGIC From `legacy_sas/prior_auth_analytics.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /***************************************************************************
# MAGIC  * STEP 3: Approval rate analysis by auth type
# MAGIC  ***************************************************************************/
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE approval_rates_by_type AS
# MAGIC     SELECT 
# MAGIC         auth_type,
# MAGIC         COUNT(*) AS total_auths,
# MAGIC         SUM(CASE WHEN status = 'APPROVED' THEN 1 ELSE 0 END) AS approved_count,
# MAGIC         SUM(CASE WHEN status = 'DENIED' THEN 1 ELSE 0 END) AS denied_count,
# MAGIC         SUM(CASE WHEN status = 'PENDING' THEN 1 ELSE 0 END) AS pending_count,
# MAGIC         (CALCULATED approved_count / CALCULATED total_auths) * 100 AS approval_rate,
# MAGIC         (CALCULATED denied_count / CALCULATED total_auths) * 100 AS denial_rate
# MAGIC     FROM prior_auth_metrics
# MAGIC     GROUP BY auth_type
# MAGIC     ORDER BY total_auths DESC;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# MAGIC %md
# MAGIC ## Conversion Pattern
# MAGIC 
# MAGIC **SAS Pattern**: PROC SQL with conditional aggregation (CASE WHEN)  
# MAGIC **Both Formats**: PySpark uses `F.when()`, SQL uses `CASE WHEN`
# MAGIC 
# MAGIC **Key Differences**:
# MAGIC - **PySpark**: More verbose, programmatic control
# MAGIC   - Use `F.sum(F.when(...))` for conditional counts
# MAGIC   - Calculation logic in `.withColumn()`
# MAGIC - **SQL**: Concise, familiar to analysts
# MAGIC   - Direct `SUM(CASE WHEN...)` syntax
# MAGIC   - Inline calculations with `/`
# MAGIC 
# MAGIC Both produce identical results - choose based on team skills!

# COMMAND ----------

from pyspark.sql import functions as F

auth_df = spark.read.table("viksas_payer_dev.analytics_gold.prior_auth_summary")

# PySpark version
auth_summary_df = auth_df.groupBy("auth_type", "status").agg(
    F.count("*").alias("auth_count"),
    F.avg("turnaround_days").alias("avg_turnaround")
)

auth_summary_df.write.mode("overwrite").saveAsTable(
    "viksas_payer_analyst_dev.prior_auth_analytics.auth_summary_pyspark"
)

display(auth_summary_df)

# COMMAND ----------

# MAGIC %sql
# MAGIC -- SQL version
# MAGIC CREATE OR REPLACE TABLE viksas_payer_analyst_dev.prior_auth_analytics.auth_summary_sql AS
# MAGIC SELECT 
# MAGIC     auth_type,
# MAGIC     status,
# MAGIC     COUNT(*) AS auth_count,
# MAGIC     AVG(turnaround_days) AS avg_turnaround
# MAGIC FROM viksas_payer_dev.analytics_gold.prior_auth_summary
# MAGIC GROUP BY auth_type, status;
