---
name: validate-migration
description: >
  Validate a migrated dbt model against its legacy counterpart in the Fabric warehouse.
  ALWAYS use this skill when the user says "validate <TableName>", "check migration",
  "compare old and new", "did the migration work", or asks about data quality after a
  dbt migration. Works for dimensions and facts.
---

# Validate Migration Skill

Compare a legacy table against the newly migrated dbt model and log all results to `agent.LogValidation`.

> **Schema mapping for this project:** `legacy` = `legacy`, `target` = `agent`

---

## Inputs

| Parameter | Required | Description |
|---|---|---|
| `TableName` | Yes | Table to validate, e.g. `DimVendor` or `FactSales` |
| `TableType` | No | `dim` or `fact` — infer from name if not given (Dim prefix = dim, Fact prefix = fact) |
| `measure_columns` | No | For facts: 2 measure columns to SUM. If not given, infer from schema. |

---

## Step 0 — Ensure LogValidation table exists

```sql
IF NOT EXISTS (
    SELECT 1 FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = 'agent' AND TABLE_NAME = 'LogValidation'
)
CREATE TABLE agent.LogValidation (
    ValidationRunId   VARCHAR(36)   NOT NULL,
    RunTimestamp      DATE          NOT NULL,
    ModelKey          VARCHAR(100)  NOT NULL,
    SourceTable       VARCHAR(100)  NOT NULL,
    TargetTable       VARCHAR(100)  NOT NULL,
    ValidationStart   DATE          NULL,
    ValidationEnd     DATE          NULL,
    CheckName         VARCHAR(200)  NOT NULL,
    SourceColumn      VARCHAR(200)  NULL,
    TargetColumn      VARCHAR(200)  NULL,
    SourceValue       VARCHAR(500)  NULL,
    TargetValue       VARCHAR(500)  NULL,
    Status            VARCHAR(10)   NOT NULL,
    Details           VARCHAR(MAX)  NULL
)
```

> **Note:** Fabric Warehouse does not support `DATETIME` or column `DEFAULT` constraints. Use `DATE` for `RunTimestamp` and pass `GETDATE()` explicitly in each INSERT.

> **ModelKey derivation:** Take the `<TableName>` (e.g. `DimCustomer`) and lowercase it → `dimcustomer`. This is the schema-free name used to join with `migration_manifest.model_key` in Power BI.

Generate a `ValidationRunId` by running `SELECT CAST(NEWID() AS VARCHAR(36)) AS run_id` — capture the result and reuse for all inserts in this run.

---

## Step 1 — Discover schema

Query columns for both tables:

```sql
SELECT COLUMN_NAME, DATA_TYPE, ORDINAL_POSITION
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'legacy' AND TABLE_NAME = '<TableName>'
ORDER BY ORDINAL_POSITION
```

```sql
SELECT COLUMN_NAME, DATA_TYPE, ORDINAL_POSITION
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'agent' AND TABLE_NAME = '<TableName>'
ORDER BY ORDINAL_POSITION
```

From the results determine:
- **Shared columns**: present in both — used for null % and other column-level checks
- **Source-only columns**: only in legacy → schema_diff WARN
- **Target-only columns**: only in agent → schema_diff WARN
- **Date column** (facts): first column with DATA_TYPE in (`date`, `datetime`, `datetime2`, `smalldatetime`)
- **Name column** (dims): first column where name contains `Name` (case-insensitive); fallback: second column
- **Measure columns** (facts): shared columns with DATA_TYPE in (`int`, `bigint`, `decimal`, `numeric`, `float`, `money`) excluding columns whose name ends with `Key`, `ID`, `No`, `Code`. Pick 2, or use user-specified ones.

---

## Step 2 — Run checks

All queries run against the full tables — **no row limit, no date filter** (except F2 which uses a fixed date window).

---

### Checks for DIMENSIONS

#### D1: Row Count (total)

```sql
SELECT COUNT(*) FROM legacy.<TableName>
SELECT COUNT(*) FROM agent.<TableName>
```

`CheckName = 'row_count'` | `SourceColumn = NULL` | `TargetColumn = NULL`

**Status:** diff ≤ 10% → PASS | diff > 10% AND ≤ 30% → WARN | diff > 30% → FAIL

---

#### D2: Null % — all shared columns

For each shared column:

```sql
SELECT CAST(SUM(CASE WHEN <col> IS NULL THEN 1.0 ELSE 0.0 END) / COUNT(*) * 100 AS DECIMAL(5,2))
FROM legacy.<TableName>
-- and same for agent.<TableName>
```

`CheckName = 'null_pct'` | `SourceColumn = '<col>'` | `TargetColumn = '<col>'`

**Status:** absolute diff ≤ 10 percentage points → PASS | diff > 10pp AND ≤ 30pp → WARN | diff > 30pp → FAIL

---

#### D3: Schema Diff

For each source-only column: `CheckName = 'schema_diff'`, `SourceColumn = '<col>'`, `TargetColumn = NULL`, Status = WARN, Details = `'column present in legacy but missing in target'`

For each target-only column: `CheckName = 'schema_diff'`, `SourceColumn = NULL`, `TargetColumn = '<col>'`, Status = WARN, Details = `'column present in target but missing in legacy'`

For columns present in both but with a **differing data type**: if the column name ends with `Key`, `ID`, `No`, or `Code` (case-insensitive), Status = PASS, Details = `'key column data type differs (expected)'`; otherwise Status = WARN, Details = `'column data type differs: <source_type> in legacy vs <target_type> in target'`

---

#### D4: Distinct Value Count — sample name column

```sql
SELECT COUNT(DISTINCT <name_col>) FROM legacy.<TableName>
SELECT COUNT(DISTINCT <name_col>) FROM agent.<TableName>
```

`CheckName = 'distinct_count'` | `SourceColumn = '<name_col>'` | `TargetColumn = '<name_col>'`

**Status:** diff ≤ 10% → PASS | diff > 10% AND ≤ 30% → WARN | diff > 30% → FAIL

---

### Checks for FACTS

#### F1: Row Count — total

```sql
SELECT COUNT(*) FROM legacy.<TableName>
SELECT COUNT(*) FROM agent.<TableName>
```

`CheckName = 'row_count_total'` | `SourceColumn = NULL` | `TargetColumn = NULL`

**Status:** diff ≤ 10% → PASS | diff > 10% AND ≤ 30% → WARN | diff > 30% → FAIL

---

#### F2: Row Count — 1 month period

Use the inferred date column. Always use January of the current year. Apply the **same** date column on both sides.

If no date column found: skip and log `CheckName = 'row_count_period'`, Status = WARN, Details = `'no date column found, check skipped'`.

```sql
SELECT COUNT(*) FROM legacy.<TableName>
WHERE <date_col> >= '2026-01-01' AND <date_col> < '2026-02-01'

SELECT COUNT(*) FROM agent.<TableName>
WHERE <date_col> >= '2026-01-01' AND <date_col> < '2026-02-01'
```

`CheckName = 'row_count_period'` | `SourceColumn = '<date_col>'` | `TargetColumn = '<date_col>'`

**Status:** diff ≤ 10% → PASS | diff > 10% AND ≤ 30% → WARN | diff > 30% → FAIL

---

#### F3: Schema Diff

Same logic as D3 (including the key column data type exception).

---

#### F4: Null % — all shared columns

Same logic as D2.

---

#### F5: SUM comparison — 2 sample measure columns

For each of the 2 selected measure columns:

```sql
SELECT SUM(CAST(<measure_col> AS DECIMAL(18,4))) FROM legacy.<TableName>
SELECT SUM(CAST(<measure_col> AS DECIMAL(18,4))) FROM agent.<TableName>
```

`CheckName = 'sum_check'` | `SourceColumn = '<measure_col>'` | `TargetColumn = '<measure_col>'`

**Status:** relative diff ≤ 10% → PASS | diff > 10% AND ≤ 30% → WARN | diff > 30% → FAIL

---

## Step 3 — Log all results

Build all INSERT statements as a single multi-line string and pipe them to the query script using `--stdin`. This avoids creating any local files.

```bash
printf "\
INSERT INTO agent.LogValidation (ValidationRunId, RunTimestamp, ModelKey, SourceTable, TargetTable, ValidationStart, ValidationEnd, CheckName, SourceColumn, TargetColumn, SourceValue, TargetValue, Status, Details) VALUES ('<run_id>', CAST(GETDATE() AS DATE), '<tablename_lowercase>', 'legacy.<TableName>', 'agent.<TableName>', NULL, NULL, '<CheckName>', '<source_col_or_NULL_unquoted>', '<target_col_or_NULL_unquoted>', '<source_value>', '<target_value>', '<PASS|WARN|FAIL>', <details_or_NULL>)\n\
<...one line per check...>\n\
" | python3 /workspaces/demo-agentic-migration/.github/skills/query-warehouse/scripts/query_warehouse.py --stdin
```

Rules for the printf string:
- Each INSERT is a **single line** (no line breaks inside a statement)
- Separate statements with `\n`
- Wrap all string column values in single quotes; use bare `NULL` (no quotes) for NULL values
- For `SourceColumn`/`TargetColumn`: use `'VendorName'` when a column name applies, `NULL` when it is a table-level check
- `Details` containing single quotes must have them escaped as `''`
- All statements are committed together in one transaction — if any fails, none are logged
- If a SELECT check in Step 2 fails with an error, include it as a row with Status = `'FAIL'` and the error message in Details; it will be committed with the rest of the batch

---

## Step 4 — Report to user

```
## Validation: <TableName>  (<dim|fact>)
Run ID: <ValidationRunId>

| Check | Column | Source | Target | Status |
|---|---|---|---|---|
| row_count | — | 10,500 | 10,499 | WARN |
| null_pct | VendorName | 0.00% | 0.00% | PASS |
| distinct_count | VendorName | 950 | 950 | PASS |
| schema_diff | CreatedBy | present | missing | WARN |
```

End with a single verdict: **PASS**, **WARN**, or **FAIL** (worst status wins).

---

## How to run queries

**Single statement** (SELECT, CREATE, single INSERT):
```bash
python3 /workspaces/demo-agentic-migration/.github/skills/query-warehouse/scripts/query_warehouse.py "<SQL>"
```

**Batch INSERTs** (Step 3 logging — no local files created or left behind):
```bash
printf "INSERT ...\nINSERT ...\n" | python3 /workspaces/demo-agentic-migration/.github/skills/query-warehouse/scripts/query_warehouse.py --stdin
```
All lines are executed in a single connection and committed together.

---

## Notes

- If a SELECT check (Step 2) fails with an error, add it to the batch as a FAIL row with the error message in Details — do not skip it.
- The Step 3 batch is all-or-nothing: all rows commit together or none do. Build the full batch before piping.
- Re-running validation adds a new run with a new `ValidationRunId` — logs are never overwritten.
- `SourceColumn` / `TargetColumn` are `NULL` for table-level checks (row count).
