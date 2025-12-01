# Deployment Guide: When to Use Which Script

## 🎯 Two Deployment Options

### Option 1: `./reset_and_deploy.sh` (Full Reset)
**⏱️ Time:** ~10 minutes  
**Use when:**
- ✅ First time setup
- ✅ Changed catalogs/schemas
- ✅ Changed sample data generation
- ✅ Changed setup notebooks
- ✅ Want to test from scratch

**What it does:**
1. ✅ Validates bundle
2. ✅ Deploys bundle
3. ✅ Copies instructions to user home (NOT used by app!)
4. ✅ **Drops catalogs** (payer_dev, payer_analyst_dev)
5. ✅ **Recreates catalogs/schemas**
6. ✅ **Loads 29,000 rows of sample data**
7. ❌ Does NOT redeploy app (need to do separately)

---

### Option 2: `./update_instructions.sh` (Quick Update) ⚡
**⏱️ Time:** ~30 seconds  
**Use when:**
- ✅ **Only changed `.assistant_instructions.md`**
- ✅ Testing conversion patterns
- ✅ Fixing conversion errors
- ✅ Adding new SAS function mappings

**What it does:**
1. ✅ Deploys bundle (updates `dashboard/config/.assistant_instructions.md`)
2. ✅ Redeploys app (picks up new instructions)
3. ⏩ **Skips catalog/data recreation** (20x faster!)

---

## 📋 Quick Decision Tree

```
Did you change ONLY .assistant_instructions.md?
├─ YES → Use ./update_instructions.sh  (30 seconds)
└─ NO
   └─ Did you change catalogs, schemas, or data?
      ├─ YES → Use ./reset_and_deploy.sh  (10 minutes)
      └─ NO → Use ./update_instructions.sh  (30 seconds)
```

---

## 🔍 What Changed in This Session

**Before:** We used `./reset_and_deploy.sh` for every change
- ❌ Unnecessarily dropped/recreated catalogs
- ❌ Reloaded 29,000 rows each time
- ❌ Waited 10 minutes per update
- ❌ Step 3 (copy to user home) wasn't even used by app!

**After:** Use `./update_instructions.sh` for instructions changes
- ✅ Only updates what changed
- ✅ Keeps existing data
- ✅ Takes 30 seconds
- ✅ App picks up new instructions immediately

---

## 💡 Architecture Clarification

### Where Instructions Are Stored

**Location 1: `/Workspace/Users/{user}/.assistant_instructions.md`**
- Created by: `reset_and_deploy.sh` (Step 3)
- Used by: Databricks Assistant (in notebooks)
- Purpose: Auto-complete in notebook cells

**Location 2: `dashboard/config/.assistant_instructions.md`**
- Created by: Bundle deployment
- Used by: **Streamlit app** (our converter)
- Purpose: **This is what the app actually reads!**

**Key Insight:** The app reads from Location 2 (its own bundle), NOT from Location 1!

---

## 📝 Examples

### Example 1: Adding Date Casting Pattern (Today's Change)
```bash
# Edit config/.assistant_instructions.md
vim config/.assistant_instructions.md

# Quick update (30 seconds)
./update_instructions.sh

# Refresh app in browser - done!
```

### Example 2: Adding New Sample Data Table
```bash
# Edit notebooks/00c_setup_with_inline_data.py
vim notebooks/00c_setup_with_inline_data.py

# Full reset needed (10 minutes)
./reset_and_deploy.sh

# Then deploy app
databricks apps deploy sas-converter ...
```

### Example 3: Changing App UI
```bash
# Edit dashboard/sas_converter_app.py
vim dashboard/sas_converter_app.py

# Just redeploy app (skip bundle deploy if no config changes)
databricks apps deploy sas-converter \
  --source-code-path /Workspace/Users/.../dashboard \
  --profile DEFAULT
```

---

## 🚀 Recommended Workflow

**During development (iterating on instructions):**
```bash
# 1. Edit instructions
vim config/.assistant_instructions.md

# 2. Quick update
./update_instructions.sh

# 3. Test in app
# 4. Repeat steps 1-3 as needed
```

**For production deployment:**
```bash
# Full reset to ensure clean environment
./reset_and_deploy.sh

# Then deploy app
databricks apps deploy sas-converter ...
```

---

## ⚠️ Common Mistakes

**Mistake 1:** Using full reset for instructions changes
```bash
# ❌ SLOW - Takes 10 minutes
./reset_and_deploy.sh

# ✅ FAST - Takes 30 seconds
./update_instructions.sh
```

**Mistake 2:** Thinking user home instructions affect the app
```
# ❌ WRONG ASSUMPTION
"I need to copy instructions to /Workspace/Users/{user}/ for the app"

# ✅ CORRECT
"The app reads from dashboard/config/.assistant_instructions.md"
```

**Mistake 3:** Not redeploying app after instructions change
```bash
# ❌ INCOMPLETE - Bundle deployed but app not updated
databricks bundle deploy

# ✅ COMPLETE - Both bundle and app deployed
./update_instructions.sh
```

---

## 📊 Performance Comparison

| Task | Full Reset | Quick Update | Savings |
|------|-----------|-------------|---------|
| Bundle deploy | 10s | 10s | 0s |
| Copy instructions | 5s | ⏩ Skipped | 5s |
| Drop catalogs | 20s | ⏩ Skipped | 20s |
| Create catalogs | 30s | ⏩ Skipped | 30s |
| Load data | 500s | ⏩ Skipped | 500s |
| App deploy | Manual | 10s | -10s |
| **TOTAL** | **~10 min** | **~30 sec** | **~9.5 min** |

**Result:** Quick update is **20x faster** for instructions-only changes! 🚀

---

## 🎯 Summary

- Use `./update_instructions.sh` for 95% of your work (instructions iteration)
- Use `./reset_and_deploy.sh` for initial setup or data changes
- The app reads from `dashboard/config/.assistant_instructions.md` (not user home)
- Always redeploy the app after changing instructions!



