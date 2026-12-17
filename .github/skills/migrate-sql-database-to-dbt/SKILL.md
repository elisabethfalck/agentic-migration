---
name: migrate-sql-database-to-dbt
description: "Migrate SQL Server objects (dimensions, facts, bridges) to dbt models. Reads legacy database project, analyzes transform/SP logic, and writes standardized + modelled + presentation layers with tests. Compile and fix until green. Use when: 'migrate DimX', 'migrate FactX', 'convert SQL to dbt', 'move stored procedure to dbt', 'migrate dimension', 'migrate fact table', even when the user just names an entity like 'DimVendor' in a migration context."
---

# Migrate SQL Server to dbt

Migrate a SQL Server entity (dimension, fact, or bridge) from a legacy database project into dbt models across three layers. Raw source tables are assumed to be already ingested.

## Supporting Skills

- Use `fetching-dbt-docs` to look up dbt documentation when unsure how to translate a SQL Server pattern to dbt (e.g., incremental models, snapshots, macros, Jinja syntax).
- Use `using-dbt-for-analytics-engineering` for dbt modelling best practices.
- Use `running-dbt-commands` for all CLI execution.


## 1. Discover Legacy Logic

Search the legacy database project for all files related to the entity:

| File Pattern | Contains |
|---|---|
| `views/transform.<Entity>.View.sql` | **Primary business logic** — main source to migrate |
| `stored procedures/edw.Generate<Entity>_Full.*.sql` | Load procedure — check for logic not in the transform view |
| `views/pbi.<Entity>.View.sql` | Final output columns — validation target |

Read the transform view first. Extract all referenced source tables and trace upstream dependencies.

## 2. Analyze & Map

Read existing dbt models and macros to learn project conventions. See `examples/` in this skill for reference patterns.

| Legacy | dbt Layer | Action |
|---|---|---|
| Source tables in transform view | `standardized/` | Create `base_<source>_<table>.sql` + source YAML |
| `transform.<Entity>` view logic | `modelled/modelled_<Entity>.sql` | Translate SQL: `ref()`, CTEs, snake_case column names |
| `pbi.<Entity>` view | `presentation/<Entity>.sql` | Explicit SELECT with aliases mapping snake_case → original legacy column names |

**Before creating any model:** check if a `base_*` or `prep_*` model already exists. Reuse via `ref()`.

## 3. Implement

### Standardized Layer
For each source table not already in the project, add to source YAML and create a `base_` model. See `examples/base_standardized.sql`.

### Modelled Layer
Create `modelled/modelled_<Entity>.sql`:
- One CTE per source using `{{ ref('base_...') }}` or `{{ ref('prep_...') }}`
- Business key as the only key column: `CONCAT(col1, '||', col2) AS key_<entity>` — no surrogate key macro
- Translate all business logic from the transform view
- All attribute columns in **snake_case**
- Filter NULL/blank business key components
- **Facts:** add key lookups to dimensions by reproducing the same CONCAT business key logic as the dimension's `key_<dim>` column, cast consistently

### Presentation Layer
Read `legacy-db/views/pbi.<Entity>.View.sql` to get the **exact original column names**.

Write an explicit SELECT that aliases each snake_case modelled column to its original legacy name:

```sql
-- presentation/<Entity>.sql
SELECT
    key_<entity>        AS [Key_<Entity>],
    some_attribute      AS [SomeAttribute],
    another_attribute   AS [AnotherAttribute],
    ...
FROM {{ ref('modelled_<Entity>') }}
```

Rules:
- Column order must match the `pbi.*` view column order
- Use `[BracketedNames]` as aliases to match legacy exactly
- Do **not** use any macro for column renaming — aliases are explicit
- `key_*` columns → `Key_<Name>` (e.g. `key_vendor` → `Key_Vendor`)
- `m_*` columns → keep original casing from `pbi.*` (e.g. `m_amount_lcy` → `M_Amount_LCY`)
- `f_*` columns → keep original casing from `pbi.*` (e.g. `f_is_intercompany` → `F_IsIntercompany`)

### Tests
Add to the appropriate schema YAML in `presentation/schema/`:
- **Dimensions:** `unique` + `not_null` on the key column
- **Facts:** `not_null` on all key columns, `relationships` to parent dimensions

## 4. Compile & Fix

Run `dbt build --select +<Entity>` to compile and test full lineage. Read errors, fix, retry until green.


## Examples

See `examples/` in this skill directory for complete reference implementations:
- `base_standardized.sql` — Standardized base model
- `dim_modelled.sql` — Modelled dimension with business key, joins, business logic
- `dim_presentation.sql` — Presentation dimension with explicit legacy column aliases
- `fact_modelled.sql` — Modelled fact with dimension key lookups and measures
- `fact_presentation.sql` — Presentation fact with explicit legacy column aliases
