# SAS to Databricks Converter

A production-ready Streamlit application that converts legacy SAS code to PySpark or Databricks SQL using Databricks Foundation Models (Claude Sonnet 4.5 / Llama 3.3 70B).

![Version](https://img.shields.io/badge/version-2.4-blue)
![Python](https://img.shields.io/badge/python-3.10+-green)
![Databricks](https://img.shields.io/badge/databricks-apps-orange)

---

## Features

- **Multi-format Output**: Generate PySpark DataFrame API or pure Databricks SQL
- **Smart Conversion**: 12 production-validated rules prevent common migration errors
- **Interactive UI**: Streamlit-based interface with real-time previews
- **Configurable Models**: Switch between Claude Sonnet 4.5 and Llama 3.3 70B
- **Healthcare Focused**: Optimized for healthcare payer analytics (HEDIS, risk adjustment, claims)
- **Production Ready**: Includes comprehensive instructions for LLM (1,700+ lines)

---

## Quick Start

### Prerequisites

- Databricks workspace with Unity Catalog
- Databricks CLI configured
- Python 3.10+

### Deploy to Databricks

```bash
# Quick update (app only, ~30 seconds)
./update_instructions.sh

# Full reset (includes data setup, ~10 minutes)
./reset_and_deploy.sh
```

### Local Development

```bash
# Install dependencies
pip install -r dashboard/requirements.txt

# Run locally
cd dashboard
streamlit run sas_converter_app.py
```

---

## Project Structure

```
SAS-work/
├── dashboard/                           # Main application
│   ├── sas_converter_app.py            # Entry point (1,318 lines)
│   ├── file_handler.py                 # File I/O utilities
│   ├── utils.py                        # Validation & formatting
│   ├── app.yaml                        # Databricks app config
│   └── config/
│       └── .assistant_instructions.md  # LLM instructions (1,706 lines)
│
├── config/
│   └── .assistant_instructions.md      # Source of truth (edit here!)
│
├── notebooks/                          # Demo notebooks
│   ├── 00c_setup_with_inline_data.py  # Setup script
│   ├── 01-09_*.py                     # Example conversions
│   └── README.md
│
├── legacy_sas/                        # Sample SAS files
│   └── *.sas
│
├── databricks.yml                     # Databricks Asset Bundle config
├── reset_and_deploy.sh               # Full deployment script
└── update_instructions.sh            # Quick update script

```

---

## Key Features

### 1. Intelligent Code Conversion

The converter follows 12 critical rules validated over 3 days of production testing:

- Always cast aggregations (`.cast("double")` / `.cast("long")`)
- Always use `overwriteSchema=true` on table writes
- Always import both `F` and `Window` for PySpark
- Never use `SELECT *, col` pattern (causes `COLUMN_ALREADY_EXISTS` errors)
- Always check for division by zero
- Always use 3-level namespace (`catalog.schema.table`)
- Plus 6 more...

### 2. Two Output Modes

**PySpark Mode:**
- Pure DataFrame API
- Best for complex transformations
- Auto-overwrites duplicate columns

**SQL Mode:**
- Pure Databricks SQL
- Familiar syntax for SQL users
- Includes warnings about common pitfalls

### 3. Configurable Foundation Models

Switch between models in `dashboard/app.yaml`:

```yaml
- databricks-claude-sonnet-4-5         # Best quality
- databricks-meta-llama-3-3-70b-instruct  # Good balance, higher rate limits
```

---

## Documentation

- **[ARCHITECTURE.md](ARCHITECTURE.md)** - System design and data flow
- **[DEMO_SCRIPT.md](DEMO_SCRIPT.md)** - Demo walkthrough
- **[DEPLOYMENT_GUIDE.md](DEPLOYMENT_GUIDE.md)** - Detailed deployment instructions
- **[AUTOMATED_TESTING_GUIDE.md](AUTOMATED_TESTING_GUIDE.md)** - Testing procedures

---

## Usage Example

1. **Upload SAS File**: Click "Browse files" or paste code
2. **Configure**: Set source/target catalogs and schemas
3. **Select Mode**: Choose PySpark or SQL output
4. **Convert**: Click "Convert to Databricks"
5. **Download**: Save as `.py` notebook file
6. **Deploy**: Upload to Databricks workspace

---

## File Update Workflow

**Critical:** Always edit the source file, then sync!

```bash
# 1. Edit source
vim config/.assistant_instructions.md

# 2. Deploy (auto-syncs to dashboard/config/)
./update_instructions.sh

# Done! Both files synced and app deployed
```

---

## Production Deployment

### Via Databricks CLI

```bash
# Deploy bundle
databricks bundle deploy --profile DEFAULT_azure

# Deploy app
databricks apps deploy sas-converter --profile DEFAULT_azure
```

### Via Script (Recommended)

```bash
# Updates app only (~30 seconds)
./update_instructions.sh

# Full reset with data (~10 minutes)
./reset_and_deploy.sh
```

---

## Configuration

### Environment Variables (dashboard/app.yaml)

```yaml
env:
  - name: "DATABRICKS_HOST"
    value: "your-workspace.azuredatabricks.net"
  
  - name: "SERVING_ENDPOINT_NAME"
    value: "databricks-claude-sonnet-4-5"  # or llama-3-3-70b
  
  - name: "MAX_TOKENS"
    value: "8000"
```

### Customization

See `config/.assistant_instructions.md` for:
- Conversion patterns
- Healthcare payer-specific rules
- SAS function mappings
- Error handling strategies

---

## Testing

After deployment:

1. Test PySpark conversion (should include `overwriteSchema=true`)
2. Test SQL conversion (should show warning about duplicate columns)
3. Verify imports work (`from file_handler import ...`)
4. Check notebooks run successfully

---

## Troubleshooting

### Common Issues

1. **Import errors after restructure**: Verify `file_handler.py` and `utils.py` are in `dashboard/` root
2. **Rate limit errors**: Switch from Claude to Llama 3.3 70B in `app.yaml`
3. **COLUMN_ALREADY_EXISTS errors**: Read SQL notebook warning, use `SELECT * REPLACE`
4. **DELTA_FAILED_TO_MERGE_FIELDS**: Add `overwriteSchema=true` to table writes

### Logs

```bash
# Check app logs
databricks apps logs sas-converter --profile DEFAULT_azure

# Check bundle status
databricks bundle validate
```

---

## Personal Setup (Optional)

This project uses comprehensive instruction files for optimal LLM conversion. You can:

1. **Use as-is**: The included `.assistant_instructions.md` files work out of the box
2. **Customize**: Copy `.assistant_instructions.md` to your own environment tracking
3. **Extend**: Add your own industry-specific rules and patterns

Note: The authors use centralized configuration management for personal development, but this is optional.

---

## Contributing

This is production code from a 3-day development sprint with comprehensive lessons learned. Key improvements validated:

- 12 critical conversion rules
- Dual-model support (Claude/Llama)
- Comprehensive error prevention
- Healthcare payer-specific patterns

Contributions welcome! Please test thoroughly before submitting PRs.

---

## License

MIT License - See LICENSE file for details

---

## Support

For issues or questions:
1. Review the comprehensive `.assistant_instructions.md` for conversion patterns
2. Check troubleshooting section above for common issues
3. Test with `./update_instructions.sh` for quick iterations
4. Open an issue on GitHub with details and error logs

---

## Version History

- **v2.4** (Current): Pure SQL mode with warnings, Claude/Llama dual support
- **v2.3**: Hybrid mode implementation
- **v2.2**: Comprehensive validation rules
- **v2.1**: Initial production release

---

**Built with Databricks Foundation Models | Optimized for Healthcare Payers**
