# Databricks notebook source
# MAGIC %md
# MAGIC # Claims Analytics: SAS to PySpark Demo
# MAGIC **Pattern**: DATA step IF/THEN → F.when().otherwise()

# COMMAND ----------

from pyspark.sql import functions as F

claims_df = spark.read.table("payer_dev.analytics_gold.claims_summary")

# Apply cost threshold flags (DATA step equivalent)
claims_categorized_df = claims_df.withColumn(
    "cost_flag",
    F.when(F.col("claim_amount") < 1000, "LOW_COST")
     .when((F.col("claim_amount") >= 1000) & (F.col("claim_amount") < 10000), "STANDARD_COST")
     .when((F.col("claim_amount") >= 10000) & (F.col("claim_amount") < 50000), "HIGH_COST")
     .otherwise("VERY_HIGH_COST")
)

# Aggregate by cost category
cost_summary_df = claims_categorized_df.groupBy("cost_flag").agg(
    F.count("*").alias("claim_count"),
    F.sum("claim_amount").alias("total_amount"),
    F.avg("claim_amount").alias("avg_amount")
).orderBy("cost_flag")

display(cost_summary_df)

# COMMAND ----------

cost_summary_df.write.mode("overwrite").saveAsTable(
    "payer_analyst_dev.claims_analytics.cost_analysis"
)
print("✅ Written to payer_analyst_dev.claims_analytics.cost_analysis")
