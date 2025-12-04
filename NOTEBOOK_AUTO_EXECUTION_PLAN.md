# Notebook Auto-Execution with LLM Self-Correction

**Branch:** `animesh_autoexecute`  
**Date:** December 1, 2025  
**Status:** Ready to implement

---

## Overview

Add smart notebook execution that automatically fixes PySpark errors using LLM. After user saves notebooks to workspace, they can click "Execute Notebook" which will:
1. Run notebook via Python SDK
2. If fails, capture error and send to LLM for fix
3. Save corrected version with version number (v1, v2, v3)
4. Retry execution (max 3 attempts)
5. Display iteration history in UI

---

## User Flow

### Step 1: User Saves Notebooks
- Convert SAS to notebook
- Click "Save All Converted Files"
- Notebooks saved to: `/Workspace/Shared/sas_conversions/{timestamp}/`

### Step 2: User Executes (All automatic after this)
- Click "Execute Notebook" button
- App handles everything:
  - **Attempt 1:** Run → Fails (PySpark error)
  - **Auto-fix:** LLM corrects error → Save as `_v1`
  - **Attempt 2:** Run v1 → Fails (another error)
  - **Auto-fix:** LLM corrects → Save as `_v2`
  - **Attempt 3:** Run v2 → Success! ✅

### Result File Structure
```
/Workspace/Shared/sas_conversions/20251201_235357/
├── risk_adjustment_converted     ← Original
├── risk_adjustment_converted_v1  ← Fix attempt 1
├── risk_adjustment_converted_v2  ← Fix attempt 2  
└── risk_adjustment_converted_v3  ← Working version ✅
```

---

## Implementation Tasks

### 1. Create Notebook Executor Module

**File:** `dashboard/notebook_executor.py`

**Key Methods:**
- `create_job(notebook_path, cluster_id)` - Create Databricks job
- `run_job(job_id)` - Execute and wait for completion
- `read_notebook(notebook_path)` - Get notebook content
- `save_notebook_version(notebook_path, content, version)` - Save versioned fix
- `fix_with_llm(notebook_content, error_message, instructions)` - Use LLM to fix code
- `execute_with_retry(notebook_path, cluster_id, instructions)` - Main retry loop

**Features:**
- Extracts errors from failed job runs
- Sends error + code to LLM for fix
- Saves each fix attempt with version number
- Retries up to 3 times
- Returns full iteration history

### 2. Update Streamlit App UI

**File:** `dashboard/sas_converter_app.py`

**Changes:**
- Add `last_saved_folder` to session state
- Add "Execute & Auto-Correct Notebooks" section after save
- Display:
  - Notebook selector dropdown
  - Execute button
  - Iteration history with expandable attempts
  - Error messages and fixes applied
  - Links to job runs and final notebook

### 3. Configuration

**Cluster:** `0304-162117-qgsi1x04` (Field Eng Shared UC LTS Cluster)  
**Execution:** As app service principal (no user delegation)  
**Max Attempts:** 3  
**Timeout:** 10 minutes per attempt  
**LLM Model:** `databricks-meta-llama-3-1-70b-instruct`

---

## Key Features

### Smart Auto-Correction
- LLM analyzes actual runtime errors (not just static code)
- Applies fixes based on 1,700+ lines of custom instructions
- Learns from common patterns:
  - Missing imports (`from pyspark.sql import Window`)
  - Type casting (`.cast("double")`)
  - Column name issues
  - NULL handling

### Version Control
- Original notebook preserved
- Each fix attempt saved with version number
- Easy to compare versions and see what changed

### Transparent Execution
- Shows every attempt in UI
- Displays actual errors encountered
- Links to Databricks job runs for debugging
- Full iteration history with expand/collapse

### User Experience
- One-click execution
- No manual debugging needed
- Clear success/failure indication
- Shows exactly what was fixed

---

## Testing Checklist

- [ ] Convert SAS file to notebook format
- [ ] Save to workspace using "Save All Converted Files"
- [ ] Click "Execute with Auto-Correction"
- [ ] Verify execution starts (may fail on attempt 1)
- [ ] Check if LLM detects and fixes errors
- [ ] Verify versioned notebooks (_v1, _v2, _v3) are saved
- [ ] Confirm final notebook runs successfully
- [ ] Review iteration history display
- [ ] Check links to job runs work
- [ ] Verify error messages are clear

---

## Technical Notes

### Why Python SDK instead of Asset Bundles?
- Direct control over job creation and execution
- Can capture structured error messages
- Easy to call LLM and update notebooks programmatically
- No subprocess/CLI overhead
- Runs as app service principal (permissions already granted)

### Error Extraction
Captures errors from:
- Run state messages
- Task-level failures
- Exception stack traces

### LLM Prompt Strategy
```
Prompt includes:
1. Actual error message from runtime
2. Full notebook code
3. Common fix patterns
4. Custom instructions (1,700+ lines)
5. Request for code-only response
```

---

## Files to Create/Modify

**New Files:**
- `dashboard/notebook_executor.py` (~200 lines)

**Modified Files:**
- `dashboard/sas_converter_app.py` (~100 lines added)

**No changes needed:**
- `dashboard/requirements.txt` (databricks-sdk already included)

---

## Next Steps (Tomorrow)

1. Implement `notebook_executor.py`
2. Add UI section to Streamlit app
3. Test with simple notebook (should work)
4. Test with buggy notebook (verify auto-correction)
5. Verify version numbering works
6. Polish UI and error messages
7. Test end-to-end flow
8. Commit to `animesh_autoexecute` branch

---

## Questions/Decisions Made

✅ **Execute as:** App service principal (not user)  
✅ **Execution method:** Python SDK (not Asset Bundles)  
✅ **File versioning:** Save as v1, v2, v3 (not overwrite)  
✅ **Max retries:** 3 attempts  
✅ **Error handling:** Capture and display full errors  
✅ **UI display:** Show iteration history with expand/collapse  

---

**Ready to implement!** 🚀

