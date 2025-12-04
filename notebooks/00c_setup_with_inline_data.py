# Databricks notebook source
# MAGIC %md
# MAGIC # Setup: Create Catalogs and Generate Sample Data (Self-Contained)

# COMMAND ----------

from pyspark.sql import functions as F
from pyspark.sql.types import *
from datetime import datetime, timedelta
import random

# Get catalog names from job parameters (with viksas defaults)
dbutils.widgets.text("source_catalog", "viksas_payer_dev")
dbutils.widgets.text("target_catalog", "viksas_payer_analyst_dev")

SOURCE_CATALOG = dbutils.widgets.get("source_catalog")
TARGET_CATALOG = dbutils.widgets.get("target_catalog")

print(f"✅ Source Catalog: {SOURCE_CATALOG}")
print(f"✅ Target Catalog: {TARGET_CATALOG}")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 1: Clean Up Existing Catalogs (Idempotent Setup)

# COMMAND ----------

print("="*80)
print("🧹 CLEANING UP EXISTING CATALOGS (if any)")
print("="*80)

# Drop existing catalogs with CASCADE to remove all schemas and tables
try:
    spark.sql(f"DROP CATALOG IF EXISTS {SOURCE_CATALOG} CASCADE")
    print(f"🗑️  Dropped catalog: {SOURCE_CATALOG}")
except Exception as e:
    print(f"ℹ️  Catalog {SOURCE_CATALOG} doesn't exist or already dropped: {e}")

try:
    spark.sql(f"DROP CATALOG IF EXISTS {TARGET_CATALOG} CASCADE")
    print(f"🗑️  Dropped catalog: {TARGET_CATALOG}")
except Exception as e:
    print(f"ℹ️  Catalog {TARGET_CATALOG} doesn't exist or already dropped: {e}")

print("✅ Cleanup complete - ready for fresh setup\n")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 2: Create Catalogs

# COMMAND ----------

print(f"📦 Creating catalog: {SOURCE_CATALOG}")
spark.sql(f"CREATE CATALOG {SOURCE_CATALOG}")
print(f"✅ {SOURCE_CATALOG} created")

print(f"📦 Creating catalog: {TARGET_CATALOG}")
spark.sql(f"CREATE CATALOG {TARGET_CATALOG}")
print(f"✅ {TARGET_CATALOG} created")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 2.5: Verify Catalog Ownership

# COMMAND ----------

# Get current user - they are automatically the owner of catalogs they create
current_user = spark.sql("SELECT current_user() as user").collect()[0]["user"]

print(f"👤 Current user: {current_user}")
print(f"✅ {current_user} is the owner of newly created catalogs")
print(f"   - {SOURCE_CATALOG}")
print(f"   - {TARGET_CATALOG}")
print()
print("📝 As catalog owner, you can grant permissions to other principals via:")
print("   - SQL: GRANT USE CATALOG ON CATALOG ... TO `principal`")
print("   - SDK: w.grants.update(...)")
print("   - Automated: deploy_streamlit_app.sh runs permission grant automatically")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 3: Create Schemas

# COMMAND ----------

print("📂 Creating schemas in source catalog...")
# Source schemas
for schema in ["claims_bronze", "claims_silver", "analytics_gold"]:
    spark.sql(f"CREATE SCHEMA {SOURCE_CATALOG}.{schema}")
    print(f"✅ {SOURCE_CATALOG}.{schema}")

print("\n📂 Creating schemas in target catalog...")
# Target schemas
for schema in ["hedis_reports", "risk_adjustment", "claims_analytics", "provider_analytics", "member_analytics", "prior_auth_analytics"]:
    spark.sql(f"CREATE SCHEMA {TARGET_CATALOG}.{schema}")
    print(f"✅ {TARGET_CATALOG}.{schema}")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 3.5: Create Volume Schema and Volume for SAS Files

# COMMAND ----------

VOLUME_SCHEMA = "sas_migration"
VOLUME_NAME = "legacy_sas"

print(f"📂 Creating volume schema: {SOURCE_CATALOG}.{VOLUME_SCHEMA}")
spark.sql(f"CREATE SCHEMA IF NOT EXISTS {SOURCE_CATALOG}.{VOLUME_SCHEMA}")
print(f"✅ {SOURCE_CATALOG}.{VOLUME_SCHEMA} created")

print(f"📦 Creating volume: {SOURCE_CATALOG}.{VOLUME_SCHEMA}.{VOLUME_NAME}")
spark.sql(f"CREATE VOLUME IF NOT EXISTS {SOURCE_CATALOG}.{VOLUME_SCHEMA}.{VOLUME_NAME}")
print(f"✅ Volume created: {SOURCE_CATALOG}.{VOLUME_SCHEMA}.{VOLUME_NAME}")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 3.6: Verify Volume Created

# COMMAND ----------

# Volume created successfully - SAS files will be uploaded by the setup script
volume_path = f"/Volumes/{SOURCE_CATALOG}/{VOLUME_SCHEMA}/{VOLUME_NAME}"
print(f"✅ Volume ready at: {volume_path}")
print(f"📝 Note: SAS files are uploaded by the setup_databricks_assistant.sh script")
print(f"   after this notebook completes.")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 4: Generate HEDIS Data

# COMMAND ----------

# Generate HEDIS measures data
hedis_data = []
for i in range(5000):
    member_id = f"M{str(i).zfill(7)}"
    age = 50 + (i % 25)
    compliant = 1 if (i % 4) != 0 else 0
    service_date = (datetime(2023, 1, 1) + timedelta(days=(i % 365))).strftime('%Y-%m-%d') if compliant else ""
    
    hedis_data.append({
        "member_id": member_id,
        "measure_id": "BCS",
        "measure_name": "Breast Cancer Screening",
        "age_group": ["50-54", "55-59", "60-64", "65-69", "70-74"][i % 5],
        "age": age,
        "birth_date": (datetime.now() - timedelta(days=age*365)).strftime('%Y-%m-%d'),
        "compliant": compliant,
        "service_date": service_date,
        "measurement_year": 2023,
        "hospice_flag": 0,
        "mastectomy_flag": 0,
        "opt_out_flag": 0,
        "cpt_code": "77067" if compliant else "",
        "created_date": datetime.now()
    })

hedis_df = spark.createDataFrame(hedis_data)
hedis_df.write.mode("overwrite").saveAsTable(f"{SOURCE_CATALOG}.analytics_gold.hedis_measures")
print(f"✅ Created {SOURCE_CATALOG}.analytics_gold.hedis_measures: {len(hedis_data)} rows")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 5: Generate Risk Adjustment Data

# COMMAND ----------

# Generate risk adjustment data
risk_data = []
for i in range(5000):
    member_id = f"M{str(i).zfill(7)}"
    plan_type = ["Medicare Advantage", "Medicaid", "Commercial"][i % 3]
    hcc_codes = ["HCC18,HCC85", "HCC17", "HCC59"][i % 3]
    hcc_count = [2, 1, 1][i % 3]
    
    risk_data.append({
        "member_id": member_id,
        "plan_type": plan_type,
        "raf_score": round(0.5 + (i % 10) * 0.3, 3),
        "hcc_codes": hcc_codes,
        "hcc_count": hcc_count,
        "score_year": 2023,
        "demographic_score": 0.3,
        "hcc_score": round((i % 10) * 0.3, 3),
        "created_date": datetime.now()
    })

risk_df = spark.createDataFrame(risk_data)
risk_df.write.mode("overwrite").saveAsTable(f"{SOURCE_CATALOG}.analytics_gold.risk_adjustment_scores")
print(f"✅ Created {SOURCE_CATALOG}.analytics_gold.risk_adjustment_scores: {len(risk_data)} rows")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 6: Generate Claims Data

# COMMAND ----------

# Generate claims data
claims_data = []
for i in range(10000):
    claim_id = f"CLM{str(i).zfill(10)}"
    member_id = f"M{str(i % 5000).zfill(7)}"
    provider_npi = str(1000000000 + (i % 1000))
    
    # Cost tiers
    if i % 10 < 6:
        claim_amount = round(50 + random.random() * 950, 2)
        cost_category = "low"
    elif i % 10 < 9:
        claim_amount = round(1000 + random.random() * 9000, 2)
        cost_category = "standard"
    else:
        claim_amount = round(10000 + random.random() * 40000, 2)
        cost_category = "high"
    
    service_date = datetime(2023, 1, 1) + timedelta(days=(i % 365))
    
    claims_data.append({
        "claim_id": claim_id,
        "member_id": member_id,
        "provider_npi": provider_npi,
        "claim_amount": claim_amount,
        "service_date": service_date.strftime('%Y-%m-%d'),
        "paid_date": (service_date + timedelta(days=30)).strftime('%Y-%m-%d'),
        "claim_type": "Medical",
        "claim_status": "Paid",
        "primary_diagnosis": "E11.9",
        "secondary_diagnosis": "",
        "cpt_code": "99213",
        "cost_category": cost_category,
        "service_year": 2023,
        "service_month": (service_date.month),
        "service_quarter": ((service_date.month - 1) // 3) + 1,
        "created_date": datetime.now()
    })

claims_df = spark.createDataFrame(claims_data)
claims_df.write.mode("overwrite").saveAsTable(f"{SOURCE_CATALOG}.analytics_gold.claims_summary")
print(f"✅ Created {SOURCE_CATALOG}.analytics_gold.claims_summary: {len(claims_data)} rows")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 7: Generate Provider Data

# COMMAND ----------

# Generate provider data
provider_data = []
for i in range(1000):
    provider_npi = str(1000000000 + i)
    specialty = ["Primary Care", "Cardiology", "Orthopedics", "Oncology"][i % 4]
    network_tier = ["Tier 1", "Tier 2", "Tier 3"][i % 3]
    
    provider_data.append({
        "provider_npi": provider_npi,
        "specialty": specialty,
        "network_tier": network_tier,
        "patient_count": 50 + (i * 10) % 200,
        "quality_score": round(2.0 + (i % 30) * 0.1, 2),
        "avg_cost_per_patient": round(2000 + (i % 50) * 100, 2),
        "utilization_rate": round(50 + (i % 45), 1),
        "board_certified": 1 if i % 10 != 0 else 0,
        "years_in_practice": 10 + (i % 25),
        "performance_year": 2023,
        "created_date": datetime.now()
    })

provider_df = spark.createDataFrame(provider_data)
provider_df.write.mode("overwrite").saveAsTable(f"{SOURCE_CATALOG}.analytics_gold.provider_performance")
print(f"✅ Created {SOURCE_CATALOG}.analytics_gold.provider_performance: {len(provider_data)} rows")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 8: Generate Member Data

# COMMAND ----------

# Generate member data
member_data = []
for i in range(5000):
    member_id = f"M{str(i).zfill(7)}"
    enrollment_months = 6 + (i % 30)
    total_cost = round(1000 + (i * 500) % 30000, 2)
    
    member_data.append({
        "member_id": member_id,
        "enrollment_months": enrollment_months,
        "total_cost": total_cost,
        "avg_monthly_cost": round(total_cost / enrollment_months, 2),
        "churn_risk_flag": 1 if i % 5 == 0 else 0,
        "churn_risk_score": 70 if i % 5 == 0 else 30,
        "age": 30 + (i % 55),
        "gender": "F" if i % 2 == 0 else "M",
        "plan_type": ["Medicare Advantage", "Medicaid", "Commercial"][i % 3],
        "member_status": "Active",
        "engagement_score": 60 + (i % 40),
        "analysis_year": 2023,
        "created_date": datetime.now()
    })

member_df = spark.createDataFrame(member_data)
member_df.write.mode("overwrite").saveAsTable(f"{SOURCE_CATALOG}.analytics_gold.member_metrics")
print(f"✅ Created {SOURCE_CATALOG}.analytics_gold.member_metrics: {len(member_data)} rows")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 9: Generate Prior Auth Data

# COMMAND ----------

# Generate prior auth data
auth_data = []
for i in range(3000):
    auth_id = f"AUTH{str(i).zfill(8)}"
    member_id = f"M{str(i % 5000).zfill(7)}"
    auth_type = ["Imaging", "Surgery", "Medication", "DME", "Home Health"][i % 5]
    
    if i % 10 < 7:
        status = "Approved"
    elif i % 10 < 9:
        status = "Denied"
    else:
        status = "Pending"
    
    request_date = datetime(2023, 1, 1) + timedelta(days=(i % 365))
    turnaround_days = i % 7 if status != "Pending" else 0
    approval_date = (request_date + timedelta(days=turnaround_days)).strftime('%Y-%m-%d') if status != "Pending" else ""
    
    denial_reason = ""
    if status == "Denied":
        denial_reason = "Clinical necessity not met" if i % 10 == 7 else "Incomplete documentation"
    
    auth_data.append({
        "auth_id": auth_id,
        "member_id": member_id,
        "auth_type": auth_type,
        "status": status,
        "priority": "Standard",
        "request_date": request_date.strftime('%Y-%m-%d'),
        "approval_date": approval_date,
        "turnaround_days": turnaround_days,
        "estimated_cost": round(1000 + (i * 1000) % 50000, 2),
        "denial_reason": denial_reason,
        "auth_year": 2023,
        "request_quarter": ((request_date.month - 1) // 3) + 1,
        "request_month": request_date.month,
        "created_date": datetime.now()
    })

auth_df = spark.createDataFrame(auth_data)
auth_df.write.mode("overwrite").saveAsTable(f"{SOURCE_CATALOG}.analytics_gold.prior_auth_summary")
print(f"✅ Created {SOURCE_CATALOG}.analytics_gold.prior_auth_summary: {len(auth_data)} rows")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 10: Verify All Tables

# COMMAND ----------

print("\n" + "="*80)
print("DATA GENERATION COMPLETE!")
print("="*80)

tables = [
    "hedis_measures",
    "risk_adjustment_scores",
    "claims_summary",
    "provider_performance",
    "member_metrics",
    "prior_auth_summary"
]

for table in tables:
    count = spark.table(f"{SOURCE_CATALOG}.analytics_gold.{table}").count()
    print(f"✅ {SOURCE_CATALOG}.analytics_gold.{table}: {count:,} rows")

# COMMAND ----------

# MAGIC %md
# MAGIC ## Step 11: Show Sample Data

# COMMAND ----------

print("\n📊 Sample: HEDIS Measures")
spark.table(f"{SOURCE_CATALOG}.analytics_gold.hedis_measures").limit(5).display()

print("\n📊 Sample: Risk Adjustment Scores")
spark.table(f"{SOURCE_CATALOG}.analytics_gold.risk_adjustment_scores").limit(5).display()

print("\n📊 Sample: Claims Summary")
spark.table(f"{SOURCE_CATALOG}.analytics_gold.claims_summary").limit(5).display()

# COMMAND ----------

print("\n" + "="*80)
print("✅ SETUP COMPLETE!")
print("="*80)
print(f"\nSource Catalog: {SOURCE_CATALOG}")
print(f"  - analytics_gold.hedis_measures")
print(f"  - analytics_gold.risk_adjustment_scores")
print(f"  - analytics_gold.claims_summary")
print(f"  - analytics_gold.provider_performance")
print(f"  - analytics_gold.member_metrics")
print(f"  - analytics_gold.prior_auth_summary")
print(f"\nTarget Catalog: {TARGET_CATALOG}")
print(f"  - hedis_reports")
print(f"  - risk_adjustment")
print(f"  - claims_analytics")
print(f"  - provider_analytics")
print(f"  - member_analytics")
print(f"  - prior_auth_analytics")
print(f"\n🎉 Ready to run demo notebooks!")

