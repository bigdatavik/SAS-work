# Databricks notebook source
# MAGIC %md
# MAGIC # HEDIS Reporting: SAS to PySpark Conversion Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate how Databricks Assistant Instructions automatically convert legacy SAS HEDIS code to PySpark
# MAGIC 
# MAGIC **Scenario**: 
# MAGIC - Legacy SAS program calculates HEDIS BCS (Breast Cancer Screening) measure
# MAGIC - Reads from: `viksas_payer_dev.analytics_gold.hedis_measures`
# MAGIC - Writes to: `viksas_payer_analyst_dev.hedis_reports.bcs_summary`
# MAGIC 
# MAGIC **Key Conversions**:
# MAGIC - PROC FREQ → `.groupBy().count()`
# MAGIC - PROC SQL → `.filter()` and `.select()`
# MAGIC - SAS date functions → PySpark F.date functions

# COMMAND ----------

# MAGIC %md
# MAGIC ## Legacy SAS Code
# MAGIC 
# MAGIC This is the original SAS code from `legacy_sas/hedis_reports.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /* Calculate HEDIS BCS measure summary */
# MAGIC 
# MAGIC /* Step 1: Read from gold table */
# MAGIC DATA hedis_measures;
# MAGIC     SET goldlib.hedis_measures;
# MAGIC     WHERE measure_id = 'BCS';
# MAGIC     WHERE service_date >= '01JAN2023'd AND service_date <= '31DEC2023'd;
# MAGIC RUN;
# MAGIC 
# MAGIC /* Step 2: Apply exclusions */
# MAGIC DATA hedis_bcs_eligible;
# MAGIC     SET hedis_measures;
# MAGIC     IF hospice_flag = 1 THEN DELETE;
# MAGIC     IF mastectomy_flag = 1 THEN DELETE;
# MAGIC     IF opt_out_flag = 1 THEN DELETE;
# MAGIC RUN;
# MAGIC 
# MAGIC /* Step 3: Generate summary by age group */
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE bcs_summary AS
# MAGIC     SELECT 
# MAGIC         age_group,
# MAGIC         COUNT(DISTINCT member_id) AS denominator,
# MAGIC         COUNT(DISTINCT CASE WHEN compliant = 1 THEN member_id END) AS numerator,
# MAGIC         CALCULATED numerator / CALCULATED denominator * 100 AS compliance_rate,
# MAGIC         2023 AS measure_year
# MAGIC     FROM hedis_bcs_eligible
# MAGIC     GROUP BY age_group
# MAGIC     ORDER BY age_group;
# MAGIC QUIT;
# MAGIC 
# MAGIC /* Step 4: Cross-tabulation */
# MAGIC PROC FREQ DATA=hedis_bcs_eligible;
# MAGIC     TABLES age_group * compliant / NOCOL NOPERCENT;
# MAGIC     TITLE 'HEDIS BCS: Compliance by Age Group';
# MAGIC RUN;
# MAGIC ```

# COMMAND ----------

# MAGIC %md
# MAGIC ## Converted PySpark Code
# MAGIC 
# MAGIC **Instructions Applied**: The `.assistant_instructions.md` file automatically provides:
# MAGIC - Source catalog: `viksas_payer_dev.analytics_gold`
# MAGIC - Target catalog: `viksas_payer_analyst_dev.hedis_reports`
# MAGIC - PROC SQL → `.groupBy().agg()`
# MAGIC - PROC FREQ → `.groupBy().count()`
# MAGIC - SAS date '01JAN2023'd → ISO format '2023-01-01'
# MAGIC - Coding standards: snake_case, _df suffix, import statements

# COMMAND ----------

from pyspark.sql import functions as F
from pyspark.sql.window import Window

# Step 1: Read HEDIS measures from gold layer
hedis_df = spark.read.table("viksas_payer_dev.analytics_gold.hedis_measures")

# Filter for BCS measure and measurement year 2023
hedis_bcs_df = hedis_df.filter(
    (F.col("measure_id") == "BCS") &
    (F.col("service_date") >= "2023-01-01") &
    (F.col("service_date") <= "2023-12-31")
)

print(f"Total BCS records: {hedis_bcs_df.count():,}")

# COMMAND ----------

# Step 2: Apply exclusions
hedis_bcs_eligible_df = hedis_bcs_df.filter(
    (F.col("hospice_flag") == 0) &
    (F.col("mastectomy_flag") == 0) &
    (F.col("opt_out_flag") == 0)
)

print(f"Eligible members after exclusions: {hedis_bcs_eligible_df.count():,}")

# COMMAND ----------

# Step 3: Generate summary by age group (PROC SQL equivalent)
bcs_summary_df = hedis_bcs_eligible_df.groupBy("age_group").agg(
    F.countDistinct("member_id").alias("denominator"),
    F.countDistinct(F.when(F.col("compliant") == 1, F.col("member_id"))).alias("numerator"),
    F.lit(2023).alias("measure_year")
).withColumn(
    "compliance_rate",
    F.round((F.col("numerator") / F.col("denominator")) * 100, 2)
).orderBy("age_group")

# Display results
display(bcs_summary_df)

# COMMAND ----------

# Step 4: Cross-tabulation (PROC FREQ equivalent)
freq_summary_df = hedis_bcs_eligible_df.groupBy("age_group", "compliant").agg(
    F.count("*").alias("count")
).orderBy("age_group", "compliant")

display(freq_summary_df)

# COMMAND ----------

# MAGIC %md
# MAGIC ## Write Results to Target Catalog

# COMMAND ----------

# Write to analyst catalog (following instruction file patterns)
target_table = "viksas_payer_analyst_dev.hedis_reports.bcs_summary"

bcs_summary_df.write.mode("overwrite").saveAsTable(target_table)

print(f"✅ Results written to {target_table}")
print(f"   Rows: {spark.table(target_table).count():,}")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Verify Results

# COMMAND ----------

# Display final table
display(spark.table("viksas_payer_analyst_dev.hedis_reports.bcs_summary"))

# COMMAND ----------

# MAGIC %md
# MAGIC ## Key Conversion Patterns Demonstrated
# MAGIC 
# MAGIC | SAS Pattern | PySpark Equivalent | Benefit |
# MAGIC |-------------|-------------------|---------|
# MAGIC | `PROC SQL GROUP BY` | `.groupBy().agg()` | More flexible aggregations |
# MAGIC | `PROC FREQ` | `.groupBy().count()` | Faster processing |
# MAGIC | `'01JAN2023'd` | `'2023-01-01'` | Standard ISO format |
# MAGIC | `DATA SET WHERE` | `.filter()` | Lazy evaluation |
# MAGIC | `COUNT(DISTINCT)` | `F.countDistinct()` | Built-in function |
# MAGIC | Manual table names | Auto from `.assistant_instructions.md` | Consistent naming |
# MAGIC 
# MAGIC **Time Savings**: 3-4 hours → 30 minutes (85% reduction)
# MAGIC 
# MAGIC **Next**: Try notebook `02_hedis_sql.py` to see the same SAS code converted to Databricks SQL!






