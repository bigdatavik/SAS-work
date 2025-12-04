# Databricks notebook source
# MAGIC %md
# MAGIC # Claims Analytics: SAS to PySpark Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate claims processing conversion using Databricks Assistant
# MAGIC 
# MAGIC **Scenario**: Analyze claims by service type and payment status

# COMMAND ----------

# Configuration widgets with viksas defaults
dbutils.widgets.text("source_catalog", "viksas_payer_dev")
dbutils.widgets.text("target_catalog", "viksas_payer_analyst_dev")

SOURCE_CATALOG = dbutils.widgets.get("source_catalog")
TARGET_CATALOG = dbutils.widgets.get("target_catalog")

print(f"✅ Source: {SOURCE_CATALOG}.analytics_gold")
print(f"✅ Target: {TARGET_CATALOG}.claims_analytics")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Legacy SAS Code
# MAGIC 
# MAGIC From `legacy_sas/claims_analytics.sas`:
# MAGIC 
# MAGIC ```sas
# MAGIC /* Claims summary by service type */
# MAGIC PROC MEANS DATA=payer_dev.analytics_gold.claims 
# MAGIC            NWAY NOPRINT;
# MAGIC     CLASS service_type payment_status;
# MAGIC     VAR billed_amount paid_amount;
# MAGIC     OUTPUT OUT=claims_summary
# MAGIC         N=claim_count
# MAGIC         SUM=total_billed total_paid
# MAGIC         MEAN=avg_billed avg_paid;
# MAGIC RUN;
# MAGIC 
# MAGIC /* Calculate payment rates */
# MAGIC DATA claims_with_rates;
# MAGIC     SET claims_summary;
# MAGIC     payment_rate = total_paid / total_billed;
# MAGIC     avg_payment_rate = avg_paid / avg_billed;
# MAGIC     
# MAGIC     /* Flag high-cost claims */
# MAGIC     IF avg_billed > 10000 THEN cost_category = 'High';
# MAGIC     ELSE IF avg_billed > 5000 THEN cost_category = 'Medium';
# MAGIC     ELSE cost_category = 'Low';
# MAGIC RUN;
# MAGIC ```

# COMMAND ----------

# 🎯 LIVE DEMO CELL - Use Databricks Assistant Here
#
# Instructions:
# 1. Copy the SAS code above
# 2. Paste below with prompt: "Convert to PySpark using viksas_payer_dev"
# 3. Invoke Assistant (Cmd+I)
#
# Expected patterns:
# - PROC MEANS → .groupBy().agg()
# - DATA step → .withColumn()
# - IF/THEN/ELSE → F.when().otherwise()

# Your converted code here

