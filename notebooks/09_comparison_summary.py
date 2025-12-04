# Databricks notebook source
# MAGIC %md
# MAGIC # PySpark vs SQL: Decision Guide & Comparison
# MAGIC 
# MAGIC ## When to Use PySpark
# MAGIC - Complex transformations with UDFs
# MAGIC - Array/list processing (SAS arrays)
# MAGIC - Data engineering workflows
# MAGIC - Programmatic control needed
# MAGIC 
# MAGIC ## When to Use Databricks SQL
# MAGIC - PROC SQL maps directly
# MAGIC - Analyst-friendly
# MAGIC - Simple aggregations/joins
# MAGIC - Business users read code
# MAGIC 
# MAGIC ## Performance
# MAGIC Both are equally performant for most cases!

# COMMAND ----------

# MAGIC %md
# MAGIC ## Compare All Results

# COMMAND ----------

# MAGIC %sql
# MAGIC -- Show all created tables
# MAGIC SHOW TABLES IN viksas_payer_analyst_dev.hedis_reports;
# MAGIC SHOW TABLES IN viksas_payer_analyst_dev.risk_adjustment;
# MAGIC SHOW TABLES IN viksas_payer_analyst_dev.claims_analytics;
# MAGIC SHOW TABLES IN viksas_payer_analyst_dev.provider_analytics;
# MAGIC SHOW TABLES IN viksas_payer_analyst_dev.member_analytics;
# MAGIC SHOW TABLES IN viksas_payer_analyst_dev.prior_auth_analytics;

# COMMAND ----------

# MAGIC %md
# MAGIC ## ✅ Demo Complete!
# MAGIC 
# MAGIC You've seen how `.assistant_instructions.md` automates SAS conversion:
# MAGIC - Automatic catalog/schema names
# MAGIC - Consistent conversion patterns
# MAGIC - Coding standards applied
# MAGIC - 75-92% time savings
