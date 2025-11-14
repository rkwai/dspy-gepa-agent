# `artifacts/`

Outputs from GEPA optimization or manual tuning.

- Default artifact: `gepa-optimization.json` (latest Ax program instruction/demos/config).
- Keep historical artifacts or snapshots for regression analysis—consider naming by timestamp or registry version.
- Never commit secrets; artifacts should only contain model instructions, demos, and metadata.
