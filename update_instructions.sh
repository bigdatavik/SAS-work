#!/bin/bash

# Quick update script for assistant instructions only
# Use this when you've ONLY changed .assistant_instructions.md
# This skips catalog/data recreation (much faster!)

set -e

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║  Quick Instructions Update - No Data Reload                   ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# Get project directory
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "📁 Project directory: $PROJECT_DIR"
echo ""

# Step 0: Sync instructions from source to dashboard (CRITICAL!)
echo "🔄 Step 0/3: Syncing instructions from source to dashboard..."
cd "$PROJECT_DIR"
cp config/.assistant_instructions.md dashboard/config/.assistant_instructions.md
echo "✅ Synced: config/.assistant_instructions.md → dashboard/config/.assistant_instructions.md"
echo ""

# Step 1: Deploy bundle (uploads dashboard folder with synced instructions)
echo "📦 Step 1/3: Deploying bundle (uploads app with new instructions)..."
databricks bundle deploy --profile DEFAULT_azure
echo "✅ Bundle deployed"
echo ""

# Step 2: Redeploy app (picks up new instructions)
echo "🚀 Step 2/3: Redeploying app..."
databricks apps deploy sas-converter \
  --source-code-path /Workspace/Users/vik.malhotra@databricks.com/.bundle/sas-payer-migration-demo/dev/files/dashboard \
  --profile DEFAULT_azure
echo "✅ App redeployed"
echo ""

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║                    ✅ UPDATE COMPLETE!                         ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""
echo "📝 Instructions file updated:"
echo "   Source: config/.assistant_instructions.md (1,704 lines)"
echo "   Deployed: dashboard/config/.assistant_instructions.md (synced)"
echo ""
echo "🔄 Refresh your Databricks App to use new instructions!"
echo ""
echo "⏱️  Total time: ~30 seconds (vs ~10 minutes for full reset)"
echo ""

