# Databricks notebook source
# MAGIC %md
# MAGIC # Member Analytics: Both PySpark & SQL Side-by-Side

# COMMAND ----------

# MAGIC %md
# MAGIC ## PySpark Version

# COMMAND ----------

from pyspark.sql import functions as F

members_df = spark.read.table("payer_dev.analytics_gold.member_metrics")

churn_summary_df = members_df.groupBy("churn_risk_flag").agg(
    F.count("*").alias("member_count"),
    F.avg("enrollment_months").alias("avg_enrollment"),
    F.avg("total_cost").alias("avg_cost")
)

churn_summary_df.write.mode("overwrite").saveAsTable(
    "payer_analyst_dev.member_analytics.churn_summary_pyspark"
)

display(churn_summary_df)

# COMMAND ----------

# MAGIC %md
# MAGIC ## SQL Version

# COMMAND ----------

# MAGIC %sql
# MAGIC CREATE OR REPLACE TABLE payer_analyst_dev.member_analytics.churn_summary_sql AS
# MAGIC SELECT 
# MAGIC     churn_risk_flag,
# MAGIC     COUNT(*) AS member_count,
# MAGIC     AVG(enrollment_months) AS avg_enrollment,
# MAGIC     AVG(total_cost) AS avg_cost
# MAGIC FROM payer_dev.analytics_gold.member_metrics
# MAGIC GROUP BY churn_risk_flag;

# COMMAND ----------

# MAGIC %sql
# MAGIC SELECT * FROM payer_analyst_dev.member_analytics.churn_summary_sql;
