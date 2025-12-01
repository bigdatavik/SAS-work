#!/bin/bash

# SAS to Databricks Payer Migration Demo
# One-Command Clean, Deploy & Setup Script

set -e  # Exit on error

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║  SAS to Databricks Payer Migration Demo - Reset & Deploy      ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# Change to project directory
cd "$(dirname "$0")"

echo "📁 Project directory: $(pwd)"
echo ""

# Step 1: Validate bundle
echo "🔍 Step 1/4: Validating bundle configuration..."
if databricks bundle validate --profile DEFAULT; then
    echo "✅ Bundle validation passed"
else
    echo "❌ Bundle validation failed"
    exit 1
fi
echo ""

# Step 2: Deploy bundle
echo "📦 Step 2/4: Deploying bundle to Databricks..."
if databricks bundle deploy --profile DEFAULT; then
    echo "✅ Bundle deployed successfully"
else
    echo "❌ Bundle deployment failed"
    exit 1
fi
echo ""

# Step 3: Deploy assistant instructions to user home directory
echo "📋 Step 3/4: Deploying assistant instructions to user home directory..."
if databricks workspace import --profile DEFAULT \
    --overwrite \
    --format AUTO \
    --file config/.assistant_instructions.md \
    /Workspace/Users/vik.malhotra@databricks.com/.assistant_instructions.md; then
    echo "✅ Assistant instructions deployed from config/ to /Workspace/Users/vik.malhotra@databricks.com/.assistant_instructions.md"
else
    echo "⚠️  Warning: Failed to deploy assistant instructions"
    echo "   You may need to manually upload config/.assistant_instructions.md"
fi
echo ""

# Step 4: Run setup (drops catalogs and recreates with data)
echo "🚀 Step 4/4: Running setup (DROP CASCADE + CREATE + LOAD DATA)..."
echo "   This will:"
echo "   - 🗑️  Drop existing payer_dev and payer_analyst_dev catalogs"
echo "   - 📦 Create fresh catalogs and schemas"
echo "   - 📊 Load 29,000 rows of sample data"
echo ""

if databricks bundle run setup_payer_demo --profile DEFAULT; then
    echo ""
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║                    ✅ SUCCESS!                                 ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    echo "📊 Catalogs created:"
    echo "   ✅ payer_dev (source - with 29,000 rows)"
    echo "   ✅ payer_analyst_dev (target)"
    echo ""
    echo "📂 Schemas created:"
    echo "   Source: claims_bronze, claims_silver, analytics_gold"
    echo "   Target: hedis_reports, risk_adjustment, claims_analytics,"
    echo "           provider_analytics, member_analytics, prior_auth_analytics"
    echo ""
    echo "🎬 Ready to demo!"
    echo ""
    echo "🔗 Quick links:"
    echo "   Workspace: https://adb-984752964297111.11.azuredatabricks.net"
    echo "   Demo notebooks: /.bundle/sas-payer-migration-demo/dev/files/notebooks/"
    echo ""
    echo "📖 Next steps:"
    echo "   1. Open demo notebook: 01_hedis_pyspark"
    echo "   2. Test Assistant conversion with SAS code"
    echo "   3. See DEMO_SCRIPT.md for full presentation guide"
    echo ""
else
    echo ""
    echo "❌ Setup failed"
    echo ""
    echo "🔍 Troubleshooting:"
    echo "   1. Check cluster is running (Field Eng Shared UC LTS Cluster)"
    echo "   2. Verify Unity Catalog is enabled"
    echo "   3. Check job logs in Databricks UI"
    echo ""
    exit 1
fi

