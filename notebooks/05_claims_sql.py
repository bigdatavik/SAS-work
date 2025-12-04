# Databricks notebook source
# MAGIC %md
# MAGIC # Claims Analytics: SAS to SQL Demo
# MAGIC 
# MAGIC **Purpose**: Demonstrate conversion of SAS logic to Databricks SQL
# MAGIC 
# MAGIC **Pattern**: DATA step + PROC SQL → Pure SQL with CASE WHEN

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
# MAGIC **SAS Pattern**: DATA step IF/THEN + PROC SQL  
# MAGIC **SQL Pattern**: Single CREATE TABLE with CASE WHEN + GROUP BY
# MAGIC 
# MAGIC **Key Changes**:
# MAGIC - SAS `IF...THEN DO...END` → SQL `CASE WHEN...THEN...END`
# MAGIC - Two-step process (DATA + PROC SQL) → Single SQL statement
# MAGIC - More concise, SQL-native approach
# MAGIC - Same business logic, cleaner syntax

# COMMAND ----------

# MAGIC %sql
# MAGIC CREATE OR REPLACE TABLE viksas_payer_analyst_dev.claims_analytics.cost_analysis_sql AS
# MAGIC SELECT 
# MAGIC     CASE 
# MAGIC         WHEN claim_amount < 1000 THEN 'LOW_COST'
# MAGIC         WHEN claim_amount >= 1000 AND claim_amount < 10000 THEN 'STANDARD_COST'
# MAGIC         WHEN claim_amount >= 10000 AND claim_amount < 50000 THEN 'HIGH_COST'
# MAGIC         ELSE 'VERY_HIGH_COST'
# MAGIC     END AS cost_flag,
# MAGIC     COUNT(*) AS claim_count,
# MAGIC     SUM(claim_amount) AS total_amount,
# MAGIC     AVG(claim_amount) AS avg_amount
# MAGIC FROM viksas_payer_dev.analytics_gold.claims_summary
# MAGIC GROUP BY cost_flag
# MAGIC ORDER BY cost_flag;

# COMMAND ----------

# MAGIC %sql
# MAGIC SELECT * FROM viksas_payer_analyst_dev.claims_analytics.cost_analysis_sql;
