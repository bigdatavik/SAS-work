# Databricks notebook source
# MAGIC %md
# MAGIC # Claims Analytics: SAS to PySpark Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate conversion of SAS DATA step logic to PySpark DataFrame API
# MAGIC 
# MAGIC **Pattern**: DATA step IF/THEN → F.when().otherwise()

# COMMAND ----------

# MAGIC %md
# MAGIC ## Original SAS Code
# MAGIC 
# MAGIC From `legacy_sas/claims_analytics.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /***************************************************************************
# MAGIC  * STEP 2: Apply cost threshold flags
# MAGIC  ***************************************************************************/
# MAGIC DATA claims_categorized;
# MAGIC     SET claims_input;
# MAGIC     
# MAGIC     /* Assign cost category */
# MAGIC     IF claim_amount < &low_threshold THEN DO;
# MAGIC         cost_category = 'LOW_COST';
# MAGIC         category_order = 1;
# MAGIC     END;
# MAGIC     ELSE IF claim_amount >= &low_threshold AND claim_amount < &high_threshold THEN DO;
# MAGIC         cost_category = 'STANDARD_COST';
# MAGIC         category_order = 2;
# MAGIC     END;
# MAGIC     ELSE IF claim_amount >= &high_threshold AND claim_amount < &very_high_threshold THEN DO;
# MAGIC         cost_category = 'HIGH_COST';
# MAGIC         category_order = 3;
# MAGIC     END;
# MAGIC     ELSE DO;
# MAGIC         cost_category = 'VERY_HIGH_COST';
# MAGIC         category_order = 4;
# MAGIC     END;
# MAGIC     
# MAGIC     /* Flag high-cost claims for review */
# MAGIC     IF claim_amount >= &high_threshold THEN high_cost_flag = 1;
# MAGIC     ELSE high_cost_flag = 0;
# MAGIC RUN;
# MAGIC 
# MAGIC /***************************************************************************
# MAGIC  * STEP 3: Cost category summary
# MAGIC  ***************************************************************************/
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE cost_category_summary AS
# MAGIC     SELECT 
# MAGIC         cost_category,
# MAGIC         COUNT(*) AS claim_count,
# MAGIC         SUM(claim_amount) AS total_amount,
# MAGIC         AVG(claim_amount) AS avg_amount
# MAGIC     FROM claims_categorized
# MAGIC     GROUP BY cost_category
# MAGIC     ORDER BY cost_category;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# MAGIC %md
# MAGIC ## Conversion Pattern
# MAGIC 
# MAGIC **SAS Pattern**: Nested IF/THEN/ELSE in DATA step  
# MAGIC **PySpark Pattern**: Chained `.withColumn()` with `F.when().otherwise()`
# MAGIC 
# MAGIC **Key Changes**:
# MAGIC - SAS `IF...THEN DO...END` → PySpark `F.when(...)`
# MAGIC - Multiple conditions chained with `.when()` 
# MAGIC - Final `ELSE` → `.otherwise()`
# MAGIC - SAS aggregation (PROC SQL) → PySpark `.groupBy().agg()`

# COMMAND ----------

from pyspark.sql import functions as F

claims_df = spark.read.table("viksas_payer_dev.analytics_gold.claims_summary")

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
    "viksas_payer_analyst_dev.claims_analytics.cost_analysis"
)
print("✅ Written to viksas_payer_analyst_dev.claims_analytics.cost_analysis")
