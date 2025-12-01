# Databricks notebook source
# MAGIC %md
# MAGIC # Prior Auth: Both PySpark & SQL Side-by-Side

# COMMAND ----------

from pyspark.sql import functions as F

auth_df = spark.read.table("payer_dev.analytics_gold.prior_auth_summary")

# PySpark version
auth_summary_df = auth_df.groupBy("auth_type", "status").agg(
    F.count("*").alias("auth_count"),
    F.avg("turnaround_days").alias("avg_turnaround")
)

auth_summary_df.write.mode("overwrite").saveAsTable(
    "payer_analyst_dev.prior_auth_analytics.auth_summary_pyspark"
)

display(auth_summary_df)

# COMMAND ----------

# MAGIC %sql
# MAGIC -- SQL version
# MAGIC CREATE OR REPLACE TABLE payer_analyst_dev.prior_auth_analytics.auth_summary_sql AS
# MAGIC SELECT 
# MAGIC     auth_type,
# MAGIC     status,
# MAGIC     COUNT(*) AS auth_count,
# MAGIC     AVG(turnaround_days) AS avg_turnaround
# MAGIC FROM payer_dev.analytics_gold.prior_auth_summary
# MAGIC GROUP BY auth_type, status;
