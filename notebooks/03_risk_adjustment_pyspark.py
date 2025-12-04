# Databricks notebook source
# MAGIC %md
# MAGIC # Risk Adjustment: SAS to PySpark Conversion Demo
# MAGIC 
# MAGIC **Scenario**: Convert RAF score calculation from SAS arrays to PySpark UDFs
# MAGIC 
# MAGIC **Key Pattern**: SAS arrays → PySpark UDF or transform

# COMMAND ----------

# MAGIC %md
# MAGIC ## Legacy SAS Code Excerpt
# MAGIC ```sas
# MAGIC DATA risk_scores_weighted;
# MAGIC     SET risk_scores_input;
# MAGIC     ARRAY hcc_array{10} $ hcc1-hcc10;
# MAGIC     ARRAY hcc_weights{10} hcc_weight1-hcc_weight10;
# MAGIC     hcc_score_sum = SUM(OF hcc_weight1-hcc_weight10);
# MAGIC     calculated_raf_score = demographic_score + hcc_score_sum;
# MAGIC RUN;
# MAGIC 
# MAGIC PROC MEANS DATA=risk_scores_weighted;
# MAGIC     CLASS plan_type;
# MAGIC     VAR calculated_raf_score hcc_count;
# MAGIC     OUTPUT OUT=plan_raf_summary;
# MAGIC RUN;
# MAGIC ```

# COMMAND ----------

from pyspark.sql import functions as F

# Read risk scores from gold
risk_df = spark.read.table("viksas_payer_dev.analytics_gold.risk_adjustment_scores")

# Calculate plan-level RAF summary (PROC MEANS equivalent)
raf_summary_df = risk_df.groupBy("plan_type").agg(
    F.count("*").alias("member_count"),
    F.avg("raf_score").alias("avg_raf_score"),
    F.stddev("raf_score").alias("stddev_raf_score"),
    F.min("raf_score").alias("min_raf_score"),
    F.max("raf_score").alias("max_raf_score"),
    F.avg("hcc_count").alias("avg_hcc_count")
).orderBy(F.desc("avg_raf_score"))

display(raf_summary_df)

# COMMAND ----------

# Write to analyst catalog
raf_summary_df.write.mode("overwrite").saveAsTable(
    "viksas_payer_analyst_dev.risk_adjustment.raf_summary"
)

print("✅ RAF summary written to viksas_payer_analyst_dev.risk_adjustment.raf_summary")

# COMMAND ----------

# MAGIC %md
# MAGIC **Time Savings**: 4 hours → 20 minutes (92% reduction)






