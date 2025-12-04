#!/bin/bash

# Quick update script for SAS assistant instructions only
# Use this when you've ONLY changed .assistant_instructions.md
# This skips catalog/data recreation (much faster!)

set -e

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
VOLUME_CATALOG="$SOURCE_CATALOG"
VOLUME_SCHEMA="sas_migration"
VOLUME_NAME="legacy_sas"

echo "✅ Source catalog: $SOURCE_CATALOG"
echo "✅ Target catalog: $TARGET_CATALOG"
echo "✅ Volume: $VOLUME_CATALOG.$VOLUME_SCHEMA.$VOLUME_NAME"
echo ""
#=============================================================================

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║  Quick Instructions Update - No Data Reload                   ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# Get project directory
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "📁 Project directory: $PROJECT_DIR"
echo ""

# Step 0: Sync instructions from source to dashboard (CRITICAL!)
echo "🔄 Step 0/4: Syncing instructions from source to dashboard..."
cd "$PROJECT_DIR"
cp config/.assistant_instructions.md dashboard/config/.assistant_instructions.md
echo "✅ Synced: config/.assistant_instructions.md → dashboard/config/.assistant_instructions.md"
echo ""

# Step 1: Deploy bundle (uploads dashboard folder with synced instructions)
echo "📦 Step 1/4: Deploying bundle (uploads app with new instructions)..."
databricks bundle deploy --var="user_prefix=$USER_PREFIX" --profile $PROFILE
echo "✅ Bundle deployed"
echo ""

# Step 2: Redeploy app (picks up new instructions)
echo "🚀 Step 2/4: Redeploying app..."

# Check if there's a deployment in progress and wait if needed
APP_NAME="${USER_PREFIX}-sas-converter"
MAX_RETRIES=12
RETRY_DELAY=10

for i in $(seq 1 $MAX_RETRIES); do
    echo "   Attempt $i/$MAX_RETRIES..."
    
    # Try to deploy
    if databricks apps deploy $APP_NAME \
        --source-code-path /Workspace/Users/$DATABRICKS_USER/.bundle/${USER_PREFIX}-sas-payer-migration-demo/dev/files/dashboard \
        --profile $PROFILE 2>&1; then
        echo "✅ App redeployed successfully"
        break
    else
        if [ $i -lt $MAX_RETRIES ]; then
            echo "   ⏳ Deployment in progress or failed. Waiting ${RETRY_DELAY}s before retry..."
            sleep $RETRY_DELAY
        else
            echo "❌ App deployment failed after $MAX_RETRIES attempts"
            echo "   You can manually deploy with:"
            echo "   databricks apps deploy $APP_NAME --source-code-path /Workspace/Users/$DATABRICKS_USER/.bundle/${USER_PREFIX}-sas-payer-migration-demo/dev/files/dashboard --profile $PROFILE"
            exit 1
        fi
    fi
done
echo ""

echo "🔐 Step 3/4: App permissions setup required..."

# Get app service principal UUID (client_id)
APP_NAME="${USER_PREFIX}-sas-converter"
APP_JSON=$(databricks apps get $APP_NAME --profile $PROFILE --output json 2>/dev/null)

if [ $? -eq 0 ] && [ -n "$APP_JSON" ]; then
    APP_SP_UUID=$(echo "$APP_JSON" | jq -r .service_principal_client_id 2>/dev/null || echo "$APP_JSON" | grep -o '"service_principal_client_id":"[^"]*"' | cut -d'"' -f4)
    APP_SP_NAME=$(echo "$APP_JSON" | jq -r .service_principal_name 2>/dev/null || echo "$APP_JSON" | grep -o '"service_principal_name":"[^"]*"' | cut -d'"' -f4)
    
    echo "   App SP Name: $APP_SP_NAME"
    echo "   App SP UUID: $APP_SP_UUID"
    echo ""
    echo "   ⚠️  Run these SQL commands in Databricks SQL Editor:"
    echo ""
    echo "   -- Volume access (required for browsing SAS files)"
    echo "   GRANT USE CATALOG ON CATALOG $SOURCE_CATALOG TO \`$APP_SP_UUID\`;"
    echo "   GRANT USE SCHEMA ON SCHEMA $SOURCE_CATALOG.$VOLUME_SCHEMA TO \`$APP_SP_UUID\`;"
    echo "   GRANT READ VOLUME ON VOLUME $SOURCE_CATALOG.$VOLUME_SCHEMA.$VOLUME_NAME TO \`$APP_SP_UUID\`;"
    echo ""
    echo "   -- Data access (optional - for preview features)"
    echo "   GRANT SELECT ON CATALOG $SOURCE_CATALOG TO \`$APP_SP_UUID\`;"
    echo "   GRANT USE CATALOG ON CATALOG $TARGET_CATALOG TO \`$APP_SP_UUID\`;"
    echo "   GRANT SELECT ON CATALOG $TARGET_CATALOG TO \`$APP_SP_UUID\`;"
    echo ""
else
    echo "⚠️  Could not retrieve app service principal."
    echo "   You may need to grant permissions manually."
fi

# Step 4: Deploy instructions to user home directory
echo ""
echo "📋 Step 4/4: Deploying assistant instructions to user home directory..."
backup_workspace_file "/Workspace/Users/$DATABRICKS_USER/.assistant_instructions.md"

if databricks workspace import --profile $PROFILE \
    --overwrite \
    --format AUTO \
    --file config/.assistant_instructions.md \
    /Workspace/Users/$DATABRICKS_USER/.assistant_instructions.md; then
    echo "✅ Assistant instructions deployed to /Workspace/Users/$DATABRICKS_USER/.assistant_instructions.md"
else
    echo "⚠️  Warning: Failed to deploy assistant instructions"
fi
echo ""

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║                    ✅ UPDATE COMPLETE!                         ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""
echo "🔗 App URL:"
databricks apps get $APP_NAME --profile $PROFILE --output json 2>/dev/null | jq -r .url || echo "   (Could not retrieve URL - check Databricks Apps UI)"
echo ""
echo "📖 Test your changes:"
echo "   1. Open the app URL above"
echo "   2. Upload a SAS file or browse volume"
echo "   3. Test conversion with Databricks Assistant"
echo ""
