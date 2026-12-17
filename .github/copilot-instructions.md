# Copilot Coding Agent – Demo Data Platform Migration

You are GitHub Copilot, acting as a coding agent for a Data Platform migration. Your task is to migrate legacy SQL logic into dbt models on Microsoft Fabric.

You only edit code inside the `target-dbt/models/` directory. Do not concern yourself with files outside that directory.

When editing a model you always run the dbt model to verify the model builds.

## Project Context

- **Platform:** Microsoft Fabric (Fabric Warehouse) via `dbt-fabric` adapter
- **Legacy source:** Azure SQL Database (raw tables already staged into Fabric and will be added as base models in phase 1)
- **Legacy metadata:** Available in `legacy-db/` (stored procedures, views, functions)
- **Validation targets:** The `pbi.*` views in the legacy solution are the ground truth. Your dbt models must produce the same results as these tables. In the Fabric warehouse, copies of these views live in the `legacy` schema (e.g. `legacy.DimCustomer`), and validation compares against those.

## Agent Schema

- **Write schema:** `agent` (models materialize as `agent.standardized_*`, `agent.modelled_*`, `agent.Dim*`, `agent.Fact*`)
- The agent schema is isolated so builds don't interfere with dev/prod schemas

## Running dbt

The dbt profile is pre-configured in `~/.dbt/profiles.yml` by the setup steps. The dbt project lives in the `target-dbt/` subdirectory — **always `cd target-dbt` before running dbt commands**.

**Standard sequence for every task:**

```bash
# 1. Verify connection
cd target-dbt && dbt debug

# 2. Build the model and run its tests
dbt build --select +<ModelName>
```

- Use `+<ModelName>` to include full upstream lineage

## dbt Project Structure

```
target-dbt/models/
├── standardized/   — source models
├── modelled/       — dimensional models (Dim*, Fact*, prep_*), business logic lives here
└── presentation/   — final views exposed to Power BI, thin wrappers over modelled
```

## Migration Workflow

1. **Migrate** — Use the `migrate-sql-database-to-dbt` skill to convert legacy SQL into dbt models
2. **Build** — ALWAYS Run `dbt build --select +<ModelName>` to compile and test
3. **Validate** — Use the `validate-migration` skill to compare output against the legacy `pbi.*` tables
4. **Iterate** — Refine models based on validation results, repeat build + validate until outputs match and model PASS validation tests