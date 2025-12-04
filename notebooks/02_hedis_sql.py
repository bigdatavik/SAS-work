# Databricks notebook source
# MAGIC %md
# MAGIC # HEDIS Reporting: SAS to Databricks SQL Conversion Demo
# MAGIC 
# MAGIC **Purpose**: Same SAS code as notebook 01, but converted to Databricks SQL
# MAGIC 
# MAGIC **Key Difference**: SQL is analyst-friendly and maps directly from PROC SQL
# MAGIC 
# MAGIC **Key Conversions**:
# MAGIC - PROC SQL → Databricks SQL
# MAGIC - Implicit joins → Explicit JOIN keywords
# MAGIC - SAS date '01JAN2023'd → ISO '2023-01-01'

# COMMAND ----------

# MAGIC %md
# MAGIC ## Legacy SAS Code (Same as Notebook 01)
# MAGIC 
# MAGIC ```sas
# MAGIC PROC SQL;
# MAGIC     CREATE TABLE bcs_summary AS
# MAGIC     SELECT 
# MAGIC         age_group,
# MAGIC         COUNT(DISTINCT member_id) AS denominator,
# MAGIC         COUNT(DISTINCT CASE WHEN compliant = 1 THEN member_id END) AS numerator,
# MAGIC         CALCULATED numerator / CALCULATED denominator * 100 AS compliance_rate
# MAGIC     FROM hedis_measures
# MAGIC     WHERE measure_id = 'BCS'
# MAGIC       AND service_date >= '01JAN2023'd 
# MAGIC       AND service_date <= '31DEC2023'd
# MAGIC       AND hospice_flag = 0
# MAGIC       AND mastectomy_flag = 0
# MAGIC       AND opt_out_flag = 0
# MAGIC     GROUP BY age_group
# MAGIC     ORDER BY age_group;
# MAGIC QUIT;
# MAGIC ```

# COMMAND ----------

# MAGIC %sql
# MAGIC -- Converted Databricks SQL
# MAGIC -- Instructions applied: Three-level namespace, ISO dates, explicit aggregations
# MAGIC 
# MAGIC CREATE OR REPLACE TABLE viksas_payer_analyst_dev.hedis_reports.bcs_summary_sql AS
# MAGIC SELECT 
# MAGIC     age_group,
# MAGIC     COUNT(DISTINCT member_id) AS denominator,
# MAGIC     COUNT(DISTINCT CASE WHEN compliant = 1 THEN member_id END) AS numerator,
# MAGIC     ROUND((COUNT(DISTINCT CASE WHEN compliant = 1 THEN member_id END) * 100.0 / COUNT(DISTINCT member_id)), 2) AS compliance_rate,
# MAGIC     2023 AS measure_year
# MAGIC FROM viksas_payer_dev.analytics_gold.hedis_measures
# MAGIC WHERE measure_id = 'BCS'
# MAGIC   AND service_date >= '2023-01-01'  -- ISO format
# MAGIC   AND service_date <= '2023-12-31'  -- ISO format
# MAGIC   AND hospice_flag = 0
# MAGIC   AND mastectomy_flag = 0
# MAGIC   AND opt_out_flag = 0
# MAGIC GROUP BY age_group
# MAGIC ORDER BY age_group;

# COMMAND ----------

# MAGIC %sql
# MAGIC -- Verify results
# MAGIC SELECT * FROM viksas_payer_analyst_dev.hedis_reports.bcs_summary_sql;

# COMMAND ----------

# MAGIC %md
# MAGIC ## Compare PySpark vs SQL Outputs

# COMMAND ----------

# MAGIC %sql
# MAGIC SELECT 'PySpark' as method, * FROM viksas_payer_analyst_dev.hedis_reports.bcs_summary
# MAGIC UNION ALL
# MAGIC SELECT 'SQL' as method, * FROM viksas_payer_analyst_dev.hedis_reports.bcs_summary_sql
# MAGIC ORDER BY method, age_group;

# COMMAND ----------

# MAGIC %md
# MAGIC ## Key Points
# MAGIC 
# MAGIC **When to Use SQL**:
# MAGIC - PROC SQL maps directly to Databricks SQL
# MAGIC - Analysts with SQL background
# MAGIC - Simple aggregations and joins
# MAGIC - Business users need to read the code
# MAGIC 
# MAGIC **When to Use PySpark**:
# MAGIC - Complex transformations requiring UDFs
# MAGIC - Array/list processing
# MAGIC - Data engineering workflows
# MAGIC - Need programmatic control
# MAGIC 
# MAGIC **Both produce identical results!**






