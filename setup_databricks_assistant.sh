#!/bin/bash

# SAS to Databricks Payer Migration Demo
# One-Command Clean, Deploy & Setup Script

set -e  # Exit on error

#=============================================================================
# Utility Functions
#=============================================================================
# Extract user prefix from email (e.g., vik.malhotra@databricks.com -> vik)
extract_user_prefix() {
    local email="$1"
    local username="${email%%@*}"
    local prefix="${username%%.*}"
    if [ ${#prefix} -lt 3 ]; then
        prefix="${username:0:3}"
    fi
    prefix=$(echo "$prefix" | tr -d '._' | tr '[:upper:]' '[:lower:]')
    echo "$prefix"
}

# Backup workspace file before overwriting
backup_workspace_file() {
    local workspace_path="$1"
    local timestamp=$(date +%Y%m%d_%H%M%S)
    
    if databricks workspace get-status "$workspace_path" --profile $PROFILE &>/dev/null; then
        echo "📦 Backing up existing file: $workspace_path"
        databricks workspace export "$workspace_path" "${workspace_path}.backup_${timestamp}" --profile $PROFILE 2>/dev/null || true
        echo "✅ Backup created: ${workspace_path}.backup_${timestamp}"
    else
        echo "ℹ️  No existing file to backup at $workspace_path"
    fi
}

#=============================================================================
# Configuration - Auto-detects current user
#=============================================================================
# Override profile by setting: export DATABRICKS_PROFILE="your_profile"
PROFILE=${DATABRICKS_PROFILE:-DEFAULT_azure}

echo "🔧 Using Databricks profile: $PROFILE"
echo ""

# Auto-detect current Databricks user
echo "🔍 Detecting current Databricks user..."
if command -v jq &> /dev/null; then
    DATABRICKS_USER=$(databricks current-user me --profile $PROFILE --output json 2>/dev/null | jq -r .userName)
else
    # Fallback without jq (parse JSON manually)
    DATABRICKS_USER=$(databricks current-user me --profile $PROFILE 2>/dev/null | grep -o '"userName":"[^"]*"' | cut -d'"' -f4)
fi

# Verify user was detected
if [ -z "$DATABRICKS_USER" ]; then
    echo "❌ ERROR: Could not detect Databricks user."
    echo ""
    echo "Please ensure:"
    echo "  1. Databricks CLI is installed and configured"
    echo "  2. Profile '$PROFILE' exists in ~/.databrickscfg"
    echo "  3. You can run: databricks current-user me --profile $PROFILE"
    echo ""
    exit 1
fi

echo "✅ Detected user: $DATABRICKS_USER"

# Extract user prefix and add "sas" suffix for SAS
USER_PREFIX=$(extract_user_prefix "$DATABRICKS_USER")
USER_PREFIX="${USER_PREFIX}sas"  # Add sas suffix (e.g., vik -> viksas)

echo "✅ User prefix (SAS): $USER_PREFIX"
echo ""

# Build catalog names with sas prefix
SOURCE_CATALOG="${USER_PREFIX}_payer_dev"
TARGET_CATALOG="${USER_PREFIX}_payer_analyst_dev"

echo "✅ Source catalog: $SOURCE_CATALOG"
echo "✅ Target catalog: $TARGET_CATALOG"
echo ""
#=============================================================================

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║  SAS to Databricks Payer Migration Demo - Reset & Deploy      ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# Change to project directory
cd "$(dirname "$0")"

echo "📁 Project directory: $(pwd)"
echo ""

# Step 1: Validate bundle
echo "🔍 Step 1/5: Validating bundle configuration..."
if databricks bundle validate --var="user_prefix=$USER_PREFIX" --profile $PROFILE; then
    echo "✅ Bundle validation passed"
else
    echo "❌ Bundle validation failed"
    exit 1
fi
echo ""

# Step 2: Deploy bundle
echo "📦 Step 2/5: Deploying bundle to Databricks..."
if databricks bundle deploy --var="user_prefix=$USER_PREFIX" --profile $PROFILE; then
    echo "✅ Bundle deployed successfully"
else
    echo "❌ Bundle deployment failed"
    exit 1
fi
echo ""

# Step 3: Deploy assistant instructions to user home directory
echo "📋 Step 3/5: Deploying assistant instructions to user home directory..."
backup_workspace_file "/Workspace/Users/$DATABRICKS_USER/.assistant_instructions.md"

if databricks workspace import --profile $PROFILE \
    --overwrite \
    --format AUTO \
    --file config/.assistant_instructions.md \
    /Workspace/Users/$DATABRICKS_USER/.assistant_instructions.md; then
    echo "✅ Assistant instructions deployed from config/ to /Workspace/Users/$DATABRICKS_USER/.assistant_instructions.md"
else
    echo "⚠️  Warning: Failed to deploy assistant instructions"
    echo "   You may need to manually upload config/.assistant_instructions.md"
fi
echo ""

# Step 4: Run setup (drops catalogs and recreates with data)
echo "🚀 Step 4/5: Running setup (DROP CASCADE + CREATE + LOAD DATA)..."
echo "   This will:"
echo "   - 🗑️  Drop existing $SOURCE_CATALOG and $TARGET_CATALOG catalogs"
echo "   - 📦 Create fresh catalogs and schemas"
echo "   - 📊 Load 29,000 rows of sample data"
echo ""

if databricks bundle run setup_payer_demo --var="user_prefix=$USER_PREFIX" --profile $PROFILE; then
    echo ""
    
    # Upload SAS files to volume
    echo "📦 Step 5/5: Uploading SAS files to volume..."
    cd "$(dirname "$0")/legacy_sas"
    UPLOAD_COUNT=0
    for file in *.sas; do
        if databricks fs cp "$file" "dbfs:/Volumes/${SOURCE_CATALOG}/sas_migration/legacy_sas/$file" --profile $PROFILE --overwrite 2>/dev/null; then
            UPLOAD_COUNT=$((UPLOAD_COUNT + 1))
        fi
    done
    echo "✅ Uploaded $UPLOAD_COUNT SAS files to volume"
    cd -  > /dev/null
    echo ""
    
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║                    ✅ SUCCESS!                                 ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo ""
    echo "📊 Catalogs created:"
    echo "   ✅ ${SOURCE_CATALOG} (source - with 29,000 rows)"
    echo "   ✅ ${TARGET_CATALOG} (target)"
    echo ""
    echo "📂 Schemas created:"
    echo "   Source: claims_bronze, claims_silver, analytics_gold, sas_migration"
    echo "   Target: hedis_reports, risk_adjustment, claims_analytics,"
    echo "           provider_analytics, member_analytics, prior_auth_analytics"
    echo ""
    echo "📦 Volume created:"
    echo "   ✅ ${SOURCE_CATALOG}.sas_migration.legacy_sas (with $UPLOAD_COUNT SAS files)"
    echo ""
    echo "🎬 Ready to demo!"
    echo ""
    echo "🔗 Quick links:"
    echo "   Workspace: https://adb-984752964297111.11.azuredatabricks.net"
    echo "   Demo notebooks: /.bundle/${USER_PREFIX}-sas-payer-migration-demo/dev/files/notebooks/"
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

