# Databricks notebook source
# MAGIC %md
# MAGIC # Comparison Summary: SAS vs PySpark Performance
# MAGIC 
# MAGIC **Purpose**: Compare execution metrics between legacy SAS and converted PySpark code
# MAGIC 
# MAGIC **Note**: This is a demonstration notebook showing how to measure conversion quality

# COMMAND ----------

# Configuration widgets with viksas defaults
dbutils.widgets.text("source_catalog", "viksas_payer_dev")
dbutils.widgets.text("target_catalog", "viksas_payer_analyst_dev")

SOURCE_CATALOG = dbutils.widgets.get("source_catalog")
TARGET_CATALOG = dbutils.widgets.get("target_catalog")

print(f"✅ Comparing conversions across catalogs:")
print(f"   Source: {SOURCE_CATALOG}")
print(f"   Target: {TARGET_CATALOG}")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Comparison Framework
# MAGIC 
# MAGIC After converting SAS code with Databricks Assistant, validate:
# MAGIC 
# MAGIC 1. **Record Counts**: Do output tables match?
# MAGIC 2. **Key Metrics**: Are aggregations consistent?
# MAGIC 3. **Data Quality**: No unexpected nulls or transformations?
# MAGIC 4. **Performance**: Execution time improvements?

# COMMAND ----------

# MAGIC %md
# MAGIC ## Example: Validate HEDIS Conversion
# MAGIC 
# MAGIC ```python
# MAGIC # Read output from converted notebook
# MAGIC converted_df = spark.table(f"{TARGET_CATALOG}.hedis_reports.bcs_summary")
# MAGIC 
# MAGIC # Validate record counts
# MAGIC print(f"Total records: {converted_df.count()}")
# MAGIC 
# MAGIC # Validate key metrics
# MAGIC converted_df.select("age_group", "denominator", "numerator", "compliance_rate").show()
# MAGIC 
# MAGIC # Check for data quality issues
# MAGIC null_check = converted_df.select([count(when(col(c).isNull(), c)).alias(c) for c in converted_df.columns])
# MAGIC null_check.show()
# MAGIC ```

# COMMAND ----------

# MAGIC %md
# MAGIC ## 🎯 Live Comparison Demo
# MAGIC 
# MAGIC After you've converted and run notebooks 01-08:
# MAGIC 
# MAGIC 1. Query each target table
# MAGIC 2. Verify row counts match expectations
# MAGIC 3. Compare key metrics against legacy SAS outputs (if available)
# MAGIC 4. Document any discrepancies
# MAGIC 
# MAGIC **Note**: Full validation requires access to legacy SAS outputs for comparison.
# MAGIC This notebook demonstrates the validation approach.

# COMMAND ----------

# Example validation queries (run after conversions)

# MAGIC %sql
# MAGIC -- Check HEDIS conversions
# MAGIC SELECT COUNT(*) as row_count FROM viksas_payer_analyst_dev.hedis_reports.bcs_summary;
# MAGIC 
# MAGIC -- Check Claims conversions
# MAGIC SELECT COUNT(*) as row_count FROM viksas_payer_analyst_dev.claims_analytics.denial_analysis;
# MAGIC 
# MAGIC -- Check Risk Adjustment
# MAGIC SELECT COUNT(*) as row_count FROM viksas_payer_analyst_dev.risk_adjustment.member_summary;
