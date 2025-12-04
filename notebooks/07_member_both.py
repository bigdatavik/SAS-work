# Databricks notebook source
# MAGIC %md
# MAGIC # Member Analytics: Both PySpark & SQL Side-by-Side
# MAGIC 
# MAGIC **Purpose**: Compare PySpark vs SQL for same business logic
# MAGIC 
# MAGIC **Pattern**: PROC SQL → Both PySpark DataFrame API AND SQL

# COMMAND ----------

# MAGIC %md
# MAGIC ## Original SAS Code
# MAGIC 
# MAGIC From `legacy_sas/member_analytics.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /***************************************************************************
# MAGIC  * STEP 4: Churn risk summary
# MAGIC  ***************************************************************************/
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE churn_risk_summary AS
# MAGIC     SELECT 
# MAGIC         churn_risk_category,
# MAGIC         COUNT(DISTINCT member_id) AS member_count,
# MAGIC         AVG(enrollment_months) AS avg_enrollment_months,
# MAGIC         AVG(total_cost) AS avg_total_cost,
# MAGIC         AVG(churn_risk_score) AS avg_churn_score,
# MAGIC         SUM(total_cost) AS total_member_cost
# MAGIC     FROM member_segmentation
# MAGIC     GROUP BY churn_risk_category
# MAGIC     ORDER BY 
# MAGIC         CASE churn_risk_category
# MAGIC             WHEN 'HIGH_RISK' THEN 1
# MAGIC             WHEN 'MEDIUM_RISK' THEN 2
# MAGIC             WHEN 'LOW_RISK' THEN 3
# MAGIC         END;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# MAGIC %md
# MAGIC ## Conversion Pattern
# MAGIC 
# MAGIC **SAS Pattern**: PROC SQL with GROUP BY  
# MAGIC **Choice**: Can convert to EITHER PySpark OR SQL (both shown below!)
# MAGIC 
# MAGIC **When to use PySpark**:
# MAGIC - Complex transformations with UDFs
# MAGIC - Programmatic control flow
# MAGIC - Data engineering workflows
# MAGIC 
# MAGIC **When to use SQL**:
# MAGIC - Analyst-friendly syntax
# MAGIC - Simple aggregations/joins
# MAGIC - Business users read the code
# MAGIC 
# MAGIC **Performance**: Both are equally fast - choose based on team preference!

# COMMAND ----------

# MAGIC %md
# MAGIC ## PySpark Version

# COMMAND ----------

from pyspark.sql import functions as F

members_df = spark.read.table("viksas_payer_dev.analytics_gold.member_metrics")

churn_summary_df = members_df.groupBy("churn_risk_flag").agg(
    F.count("*").alias("member_count"),
    F.avg("enrollment_months").alias("avg_enrollment"),
    F.avg("total_cost").alias("avg_cost")
)

churn_summary_df.write.mode("overwrite").saveAsTable(
    "viksas_payer_analyst_dev.member_analytics.churn_summary_pyspark"
)

display(churn_summary_df)

# COMMAND ----------

# MAGIC %md
# MAGIC ## SQL Version

# COMMAND ----------

# MAGIC %sql
# MAGIC CREATE OR REPLACE TABLE viksas_payer_analyst_dev.member_analytics.churn_summary_sql AS
# MAGIC SELECT 
# MAGIC     churn_risk_flag,
# MAGIC     COUNT(*) AS member_count,
# MAGIC     AVG(enrollment_months) AS avg_enrollment,
# MAGIC     AVG(total_cost) AS avg_cost
# MAGIC FROM viksas_payer_dev.analytics_gold.member_metrics
# MAGIC GROUP BY churn_risk_flag;

# COMMAND ----------

# MAGIC %sql
# MAGIC SELECT * FROM viksas_payer_analyst_dev.member_analytics.churn_summary_sql;
