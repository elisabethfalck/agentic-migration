"""Batch-validate migrated dbt models against legacy pbi.* tables.

Reads migration_manifest.csv, runs all validation checks per model,
and logs results to agent.LogValidation in the Fabric warehouse.

Usage:
    python .github/scripts/validate_models.py                    # all models with a validation_target
    python .github/scripts/validate_models.py --phase 2a         # only phase 2a
    python .github/scripts/validate_models.py --phase 2a,2b,3    # multiple phases
    python .github/scripts/validate_models.py --model DimVendor   # single model
"""

import argparse
import csv
import os
import re
import struct
import sys
import uuid
from datetime import datetime
from pathlib import Path

import yaml
import pyodbc
from azure.identity import AzureCliCredential, ClientSecretCredential, ChainedTokenCredential

# ---------------------------------------------------------------------------
# Thresholds (match SKILL.md)
# ---------------------------------------------------------------------------
PASS_THRESHOLD = 0.10   # ≤ 10% → PASS
WARN_THRESHOLD = 0.30   # ≤ 30% → WARN, > 30% → FAIL

PASS_PP = 10.0   # null_pct: ≤ 10pp → PASS
WARN_PP = 30.0   # null_pct: ≤ 30pp → WARN, > 30pp → FAIL

SOURCE_SCHEMA = "legacy"
TARGET_SCHEMA = "agent"

KEY_PATTERN = re.compile(r"(^Key_|Key$|ID$|No$|Code$)", re.IGNORECASE)
NUMERIC_TYPES = {"int", "bigint", "decimal", "numeric", "float", "money", "smallmoney", "real", "smallint", "tinyint"}
DATE_TYPES = {"date", "datetime", "datetime2", "smalldatetime"}


# ---------------------------------------------------------------------------
# Validation exceptions
# ---------------------------------------------------------------------------

def load_exceptions():
    """Load validation_exceptions.yml with global rules."""
    config_path = Path(__file__).resolve().parents[1] / "config" / "validation_exceptions.yml"
    if not config_path.exists():
        return {}
    with open(config_path) as f:
        data = yaml.safe_load(f)
    return data or {}


def _compile_skip_patterns(exceptions):
    """Compile global_skip_columns patterns into regex list."""
    patterns = []
    for p in exceptions.get("global_skip_columns", []):
        patterns.append(re.compile(p, re.IGNORECASE))
    return patterns


def should_skip_column(column, skip_patterns):
    """Return True if column matches any global skip pattern."""
    if not column:
        return False
    return any(p.search(column) for p in skip_patterns)


def get_absolute_tolerance(check_name, exceptions):
    """Return absolute tolerance for a check, or None if not configured."""
    tolerances = exceptions.get("absolute_tolerance", {})
    return tolerances.get(check_name)

# ---------------------------------------------------------------------------
# Database connection (same logic as query_warehouse_sp.py)
# ---------------------------------------------------------------------------

def connect():
    host = os.environ.get(
        "DBT_HOST",
        "",
    )
    database = os.environ.get("DBT_DATABASE", "")
    credentials = []
    tenant_id = os.environ.get("FABRIC_TENANT_ID")
    client_id = os.environ.get("FABRIC_CLIENT_ID")
    client_secret = os.environ.get("FABRIC_CLIENT_SECRET")
    if tenant_id and client_id and client_secret:
        credentials.append(ClientSecretCredential(tenant_id, client_id, client_secret))
    credentials.append(AzureCliCredential())
    credential = ChainedTokenCredential(*credentials)
    token = credential.get_token("https://database.windows.net/.default").token
    token_bytes = token.encode("utf-16-le")
    token_struct = struct.pack(f"<I{len(token_bytes)}s", len(token_bytes), token_bytes)
    return pyodbc.connect(
        f"Driver={{ODBC Driver 18 for SQL Server}};"
        f"Server={host},1433;"
        f"Database={database};"
        "Encrypt=yes;",
        attrs_before={1256: token_struct},
    )


def fetch_scalar(cursor, sql):
    """Execute SQL and return the first column of the first row."""
    cursor.execute(sql)
    row = cursor.fetchone()
    return row[0] if row else None


def fetch_rows(cursor, sql):
    """Execute SQL and return list of tuples."""
    cursor.execute(sql)
    return cursor.fetchall()


# ---------------------------------------------------------------------------
# Status helpers
# ---------------------------------------------------------------------------

def pct_diff(a, b):
    """Return relative percentage difference. Returns 0 if both are 0/None."""
    if a is None or b is None:
        return 1.0 if (a or b) else 0.0
    a, b = float(a), float(b)
    if a == 0 and b == 0:
        return 0.0
    denom = max(abs(a), abs(b))
    if denom == 0:
        return 0.0
    return abs(a - b) / denom


def status_from_pct(diff_ratio, abs_diff=None, abs_tolerance=None):
    """Determine status. If absolute diff is within tolerance, always PASS."""
    if abs_tolerance is not None and abs_diff is not None and abs_diff <= abs_tolerance:
        return "PASS"
    if diff_ratio <= PASS_THRESHOLD:
        return "PASS"
    elif diff_ratio <= WARN_THRESHOLD:
        return "WARN"
    return "FAIL"


def status_from_pp(diff_pp):
    if diff_pp <= PASS_PP:
        return "PASS"
    elif diff_pp <= WARN_PP:
        return "WARN"
    return "FAIL"


# ---------------------------------------------------------------------------
# Schema discovery
# ---------------------------------------------------------------------------

def get_columns(cursor, schema, table):
    """Return dict of {COLUMN_NAME: DATA_TYPE} ordered by ordinal."""
    rows = fetch_rows(cursor, f"""
        SELECT COLUMN_NAME, DATA_TYPE
        FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = '{schema}' AND TABLE_NAME = '{table}'
        ORDER BY ORDINAL_POSITION
    """)
    return {r[0]: r[1] for r in rows}


# ---------------------------------------------------------------------------
# Check implementations
# ---------------------------------------------------------------------------

def check_row_count(cursor, table, check_name, where_clause="", abs_tolerance=None):
    src_sql = f"SELECT COUNT(*) FROM {SOURCE_SCHEMA}.{table}"
    tgt_sql = f"SELECT COUNT(*) FROM {TARGET_SCHEMA}.{table}"
    if where_clause:
        src_sql += f" WHERE {where_clause}"
        tgt_sql += f" WHERE {where_clause}"
    src = fetch_scalar(cursor, src_sql)
    tgt = fetch_scalar(cursor, tgt_sql)
    diff = pct_diff(src, tgt)
    abs_diff = abs((src or 0) - (tgt or 0))
    return {
        "check": check_name,
        "source_col": None,
        "target_col": None,
        "source_val": str(src),
        "target_val": str(tgt),
        "status": status_from_pct(diff, abs_diff, abs_tolerance),
        "details": None,
    }


def check_null_pct(cursor, table, col):
    sql_template = """
        SELECT CAST(SUM(CASE WHEN [{col}] IS NULL THEN 1.0 ELSE 0.0 END)
               / COUNT(*) * 100 AS DECIMAL(5,2))
        FROM {schema}.{table}
    """
    src = fetch_scalar(cursor, sql_template.format(col=col, schema=SOURCE_SCHEMA, table=table))
    tgt = fetch_scalar(cursor, sql_template.format(col=col, schema=TARGET_SCHEMA, table=table))
    src_f = float(src) if src is not None else 0.0
    tgt_f = float(tgt) if tgt is not None else 0.0
    diff_pp = abs(tgt_f - src_f)
    return {
        "check": "null_pct",
        "source_col": col,
        "target_col": col,
        "source_val": f"{src_f:.2f}%",
        "target_val": f"{tgt_f:.2f}%",
        "status": status_from_pp(diff_pp),
        "details": None,
    }


def check_schema_diff(source_cols, target_cols):
    results = []
    src_names = set(source_cols.keys())
    tgt_names = set(target_cols.keys())

    for col in sorted(src_names - tgt_names):
        results.append({
            "check": "schema_diff",
            "source_col": col,
            "target_col": None,
            "source_val": "present",
            "target_val": "missing",
            "status": "WARN",
            "details": "column present in legacy but missing in target",
        })

    for col in sorted(tgt_names - src_names):
        results.append({
            "check": "schema_diff",
            "source_col": None,
            "target_col": col,
            "source_val": "missing",
            "target_val": "present",
            "status": "WARN",
            "details": "column present in target but missing in legacy",
        })

    for col in sorted(src_names & tgt_names):
        if source_cols[col] != target_cols[col]:
            if KEY_PATTERN.search(col):
                results.append({
                    "check": "schema_diff",
                    "source_col": col,
                    "target_col": col,
                    "source_val": source_cols[col],
                    "target_val": target_cols[col],
                    "status": "PASS",
                    "details": "key column data type differs (expected)",
                })
            else:
                results.append({
                    "check": "schema_diff",
                    "source_col": col,
                    "target_col": col,
                    "source_val": source_cols[col],
                    "target_val": target_cols[col],
                    "status": "WARN",
                    "details": f"column data type differs: {source_cols[col]} in legacy vs {target_cols[col]} in target",
                })
    return results


def check_distinct_count(cursor, table, col, abs_tolerance=None):
    src = fetch_scalar(cursor, f"SELECT COUNT(DISTINCT [{col}]) FROM {SOURCE_SCHEMA}.{table}")
    tgt = fetch_scalar(cursor, f"SELECT COUNT(DISTINCT [{col}]) FROM {TARGET_SCHEMA}.{table}")
    diff = pct_diff(src, tgt)
    abs_diff = abs((src or 0) - (tgt or 0))
    return {
        "check": "distinct_count",
        "source_col": col,
        "target_col": col,
        "source_val": str(src),
        "target_val": str(tgt),
        "status": status_from_pct(diff, abs_diff, abs_tolerance),
        "details": None,
    }


def check_sum(cursor, table, col):
    sql_template = "SELECT SUM(CAST([{col}] AS DECIMAL(18,4))) FROM {schema}.{table}"
    src = fetch_scalar(cursor, sql_template.format(col=col, schema=SOURCE_SCHEMA, table=table))
    tgt = fetch_scalar(cursor, sql_template.format(col=col, schema=TARGET_SCHEMA, table=table))
    diff = pct_diff(src, tgt)
    return {
        "check": "sum_check",
        "source_col": col,
        "target_col": col,
        "source_val": str(src),
        "target_val": str(tgt),
        "status": status_from_pct(diff),
        "details": None,
    }


# ---------------------------------------------------------------------------
# Infer helper columns
# ---------------------------------------------------------------------------

def find_name_column(cols):
    """First column containing 'Name', fallback to second column."""
    ordered = list(cols.keys())
    for c in ordered:
        if "name" in c.lower():
            return c
    return ordered[1] if len(ordered) > 1 else None


def find_date_column(cols):
    for c, dtype in cols.items():
        if dtype.lower() in DATE_TYPES:
            return c
    return None


def find_measure_columns(cols, limit=2):
    measures = []
    for c, dtype in cols.items():
        if dtype.lower() in NUMERIC_TYPES and not KEY_PATTERN.search(c):
            measures.append(c)
            if len(measures) >= limit:
                break
    return measures


# ---------------------------------------------------------------------------
# Validate a single model
# ---------------------------------------------------------------------------

def validate_model(cursor, table_name, table_type, run_id, exceptions=None):
    """Run all checks for one model. Returns list of result dicts."""
    if exceptions is None:
        exceptions = {}
    results = []

    # Compile global skip patterns and tolerances
    skip_patterns = _compile_skip_patterns(exceptions)

    def _tol(check_name):
        return get_absolute_tolerance(check_name, exceptions)

    # Schema discovery
    try:
        src_cols = get_columns(cursor, SOURCE_SCHEMA, table_name)
        tgt_cols = get_columns(cursor, TARGET_SCHEMA, table_name)
    except Exception as e:
        return [{
            "check": "schema_discovery",
            "source_col": None, "target_col": None,
            "source_val": None, "target_val": None,
            "status": "FAIL",
            "details": f"Error discovering schema: {str(e)[:200]}",
        }]

    if not src_cols:
        return [{
            "check": "schema_discovery",
            "source_col": None, "target_col": None,
            "source_val": None, "target_val": None,
            "status": "FAIL",
            "details": f"Source table {SOURCE_SCHEMA}.{table_name} not found or has no columns",
        }]
    if not tgt_cols:
        return [{
            "check": "schema_discovery",
            "source_col": None, "target_col": None,
            "source_val": None, "target_val": None,
            "status": "FAIL",
            "details": f"Target table {TARGET_SCHEMA}.{table_name} not found or has no columns",
        }]

    shared_cols = sorted(set(src_cols) & set(tgt_cols))

    def safe_check(fn, *args, **kwargs):
        try:
            result = fn(*args, **kwargs)
            if isinstance(result, list):
                return result
            return [result]
        except Exception as e:
            return [{
                "check": fn.__name__,
                "source_col": None, "target_col": None,
                "source_val": None, "target_val": None,
                "status": "FAIL",
                "details": str(e)[:200],
            }]

    if table_type == "dim":
        # D1: Row count
        results += safe_check(check_row_count, cursor, table_name, "row_count", "", _tol("row_count"))

        # D2: Null % for shared columns
        for col in shared_cols:
            if not should_skip_column(col, skip_patterns):
                results += safe_check(check_null_pct, cursor, table_name, col)

        # D3: Schema diff
        results += check_schema_diff(src_cols, tgt_cols)

        # D4: Distinct count on name column
        name_col = find_name_column({c: src_cols[c] for c in shared_cols if c in src_cols})
        if name_col:
            results += safe_check(check_distinct_count, cursor, table_name, name_col, _tol("distinct_count"))

    elif table_type == "fact":
        # F1: Row count total
        results += safe_check(check_row_count, cursor, table_name, "row_count_total", "", _tol("row_count_total"))

        # F2: Row count period
        date_col = find_date_column({c: src_cols[c] for c in shared_cols if c in src_cols})
        if date_col:
            year = datetime.now().year
            where = f"[{date_col}] >= '{year}-01-01' AND [{date_col}] < '{year}-02-01'"
            results += safe_check(check_row_count, cursor, table_name, "row_count_period", where, _tol("row_count_period"))
        else:
            results.append({
                "check": "row_count_period",
                "source_col": None, "target_col": None,
                "source_val": None, "target_val": None,
                "status": "WARN",
                "details": "no date column found, check skipped",
            })

        # F3: Schema diff
        results += check_schema_diff(src_cols, tgt_cols)

        # F4: Null % for shared columns
        for col in shared_cols:
            if not should_skip_column(col, skip_patterns):
                results += safe_check(check_null_pct, cursor, table_name, col)

        # F5: SUM for measure columns
        measure_cols = find_measure_columns(
            {c: src_cols[c] for c in shared_cols if c in src_cols}
        )
        for col in measure_cols:
            results += safe_check(check_sum, cursor, table_name, col)

    # Filter out results for globally skipped columns
    filtered = []
    for r in results:
        col = r.get("source_col") or r.get("target_col")
        if should_skip_column(col, skip_patterns):
            continue
        filtered.append(r)

    return filtered


# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------

def log_results(cursor, conn, run_id, table_name, model_key, results):
    """Insert all results into agent.LogValidation. Marks previous runs as not current."""
    # Clear IsCurrent for this model's previous results
    cursor.execute(
        f"UPDATE agent.LogValidation SET IsCurrent = 0 WHERE ModelKey = '{model_key}' AND IsCurrent = 1"
    )

    for r in results:
        src_col = f"'{r['source_col']}'" if r["source_col"] else "NULL"
        tgt_col = f"'{r['target_col']}'" if r["target_col"] else "NULL"
        src_val = f"'{str(r['source_val']).replace(chr(39), chr(39)+chr(39))}'" if r["source_val"] is not None else "NULL"
        tgt_val = f"'{str(r['target_val']).replace(chr(39), chr(39)+chr(39))}'" if r["target_val"] is not None else "NULL"
        details = f"'{r['details'].replace(chr(39), chr(39)+chr(39))}'" if r["details"] else "NULL"

        sql = (
            f"INSERT INTO agent.LogValidation "
            f"(ValidationRunId, RunTimestamp, ModelKey, SourceTable, TargetTable, "
            f"ValidationStart, ValidationEnd, CheckName, SourceColumn, TargetColumn, "
            f"SourceValue, TargetValue, Status, Details, IsCurrent, ManualApproval) VALUES ("
            f"'{run_id}', GETDATE(), '{model_key}', "
            f"'{SOURCE_SCHEMA}.{table_name}', '{TARGET_SCHEMA}.{table_name}', "
            f"NULL, NULL, '{r['check']}', {src_col}, {tgt_col}, "
            f"{src_val}, {tgt_val}, '{r['status']}', {details}, 1, 0)"
        )
        cursor.execute(sql)
    conn.commit()


# ---------------------------------------------------------------------------
# Ensure LogValidation table
# ---------------------------------------------------------------------------

def ensure_log_table(cursor, conn):
    cursor.execute("""
        IF NOT EXISTS (
            SELECT 1 FROM INFORMATION_SCHEMA.TABLES
            WHERE TABLE_SCHEMA = 'agent' AND TABLE_NAME = 'LogValidation'
        )
        CREATE TABLE agent.LogValidation (
            ValidationRunId   VARCHAR(36)   NOT NULL,
            RunTimestamp      DATETIME2(3)  NOT NULL,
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
            Status            VARCHAR(MAX)  NULL,
            Details           VARCHAR(MAX)  NULL,
            IsCurrent         BIT           NOT NULL,
            ManualApproval    BIT           NOT NULL
        )
    """)
    conn.commit()


# ---------------------------------------------------------------------------
# Load manifest
# ---------------------------------------------------------------------------

def load_manifest(phases=None, model_filter=None):
    """Load migration_manifest.csv and filter to validatable models."""
    manifest_path = Path(__file__).resolve().parents[2] / "dbt" / "seeds" / "migration_manifest.csv"
    models = []
    with open(manifest_path, newline="") as f:
        reader = csv.DictReader(f)
        for row in reader:
            if not row.get("validation_target"):
                continue
            if model_filter and row["model_name"] != model_filter:
                continue
            if phases:
                # Match by phase_gate (1,2,3,4)
                gate = row.get("phase_gate", "")
                if gate not in phases:
                    continue
            table_type = row.get("model_type", "")
            if table_type not in ("dim", "fact", "bridge"):
                continue
            # Extract table name from validation_target (e.g. pbi.DimVendor → DimVendor)
            target = row["validation_target"]
            table_name = target.split(".")[-1] if "." in target else target
            models.append({
                "table_name": table_name,
                "table_type": "dim" if table_type in ("dim", "bridge") else "fact",
                "model_key": row.get("model_key", table_name.lower()),
                "phase": row["phase"],
            })
    return models


# ---------------------------------------------------------------------------
# Report
# ---------------------------------------------------------------------------

STATUS_ORDER = {"PASS": 0, "WARN": 1, "FAIL": 2}


def worst_status(results):
    return max((r["status"] for r in results), key=lambda s: STATUS_ORDER.get(s, 0))


def print_report(model_results):
    """Print a summary table to stdout."""
    total_pass = 0
    total_warn = 0
    total_fail = 0

    for table_name, results in model_results.items():
        verdict = worst_status(results)
        counts = {"PASS": 0, "WARN": 0, "FAIL": 0}
        for r in results:
            counts[r["status"]] = counts.get(r["status"], 0) + 1
        total_pass += counts["PASS"]
        total_warn += counts["WARN"]
        total_fail += counts["FAIL"]
        icon = {"PASS": "✅", "WARN": "⚠️", "FAIL": "❌"}.get(verdict, "?")
        print(f"  {icon} {table_name}: {counts['PASS']} pass, {counts['WARN']} warn, {counts['FAIL']} fail → {verdict}")

    print(f"\nTotal checks: {total_pass + total_warn + total_fail} | "
          f"PASS: {total_pass} | WARN: {total_warn} | FAIL: {total_fail}")

    overall = "PASS"
    if total_fail > 0:
        overall = "FAIL"
    elif total_warn > 0:
        overall = "WARN"
    print(f"Overall verdict: {overall}")
    return overall


def write_github_summary(run_id, model_results, summary_file):
    """Write markdown summary for GitHub Actions."""
    with open(summary_file, "a") as f:
        overall = "PASS"
        total_fail = sum(1 for results in model_results.values() for r in results if r["status"] == "FAIL")
        total_warn = sum(1 for results in model_results.values() for r in results if r["status"] == "WARN")
        if total_fail > 0:
            overall = "FAIL"
        elif total_warn > 0:
            overall = "WARN"
        icon = {"PASS": "✅", "WARN": "⚠️", "FAIL": "❌"}[overall]

        f.write(f"## {icon} Validation Run `{run_id}`\n\n")
        f.write("| Model | Type | PASS | WARN | FAIL | Verdict |\n")
        f.write("|---|---|---|---|---|---|\n")

        for table_name, results in model_results.items():
            verdict = worst_status(results)
            v_icon = {"PASS": "✅", "WARN": "⚠️", "FAIL": "❌"}[verdict]
            counts = {"PASS": 0, "WARN": 0, "FAIL": 0}
            for r in results:
                counts[r["status"]] = counts.get(r["status"], 0) + 1
            model_type = "dim" if table_name.startswith("Dim") or table_name.startswith("Bridge") else "fact"
            f.write(f"| {table_name} | {model_type} | {counts['PASS']} | {counts['WARN']} | {counts['FAIL']} | {v_icon} {verdict} |\n")

        f.write(f"\n**Overall: {icon} {overall}**\n")


# ---------------------------------------------------------------------------
# Manual approval
# ---------------------------------------------------------------------------

def approve_model(table_name, reason):
    """Set ManualApproval = 1 on all current rows for a model."""
    model_key = table_name.lower()

    conn = connect()
    cursor = conn.cursor()

    # Check if there are current rows to approve
    count = fetch_scalar(cursor,
        f"SELECT COUNT(*) FROM agent.LogValidation WHERE ModelKey = '{model_key}' AND IsCurrent = 1"
    )
    if not count:
        print(f"❌ No current validation rows found for {table_name}. Run validation first.")
        conn.close()
        sys.exit(1)

    escaped_reason = reason.replace("'", "''")
    cursor.execute(
        f"UPDATE agent.LogValidation SET ManualApproval = 1, Details = '{escaped_reason}' "
        f"WHERE ModelKey = '{model_key}' AND IsCurrent = 1"
    )
    conn.commit()
    conn.close()

    print(f"✅ Approved {table_name} (model_key: {model_key}) — {count} rows updated")
    print(f"   Reason: {reason}")


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

def main():
    parser = argparse.ArgumentParser(description="Validate migrated dbt models against legacy tables")
    parser.add_argument("--phase", help="Comma-separated major phases to validate (e.g. '2' or '1,2'). Matches all sub-phases.")
    parser.add_argument("--model", help="Validate a single model by table name (e.g. 'DimVendor')")
    parser.add_argument("--approve", help="Manually approve a model (e.g. 'DimCalendar'). Adds a manual_approval PASS row.")
    parser.add_argument("--approve-reason", help="Reason for manual approval", default="Manually approved after review")
    args = parser.parse_args()

    # --- Approve mode ---
    if args.approve:
        approve_model(args.approve, args.approve_reason)
        return

    phases = [p.strip() for p in args.phase.split(",")] if args.phase else None
    models = load_manifest(phases=phases, model_filter=args.model)

    if not models:
        print("No models found matching the filter criteria.")
        print("  Ensure migration_manifest.csv has entries with a validation_target set.")
        if phases:
            print(f"  Requested phases: {phases}")
        sys.exit(0)

    phase_label = args.phase if args.phase else "all"
    print(f"Validating {len(models)} model(s) (phase: {phase_label})")

    # Load validation exceptions
    exceptions = load_exceptions()
    if exceptions:
        print(f"Loaded exceptions for: {', '.join(exceptions.keys())}")
    print()

    conn = connect()
    cursor = conn.cursor()

    # Ensure log table
    ensure_log_table(cursor, conn)

    # Generate run ID
    run_id = str(uuid.uuid4())
    print(f"Run ID: {run_id}\n")

    model_results = {}
    for m in models:
        table_name = m["table_name"]
        print(f"Validating {table_name} ({m['table_type']})...")
        results = validate_model(cursor, table_name, m["table_type"], run_id, exceptions)

        # Skip logging if model doesn't exist yet (schema_discovery FAIL)
        if len(results) == 1 and results[0]["check"] == "schema_discovery" and results[0]["status"] == "FAIL":
            print(f"  ⏭️  Skipped (not found): {results[0]['details']}")
            continue

        model_results[table_name] = results

        # Log to warehouse
        try:
            log_results(cursor, conn, run_id, table_name, m["model_key"], results)
        except Exception as e:
            print(f"  ⚠️  Failed to log results for {table_name}: {e}")

    print("\n" + "=" * 60)
    overall = print_report(model_results)

    # Write GitHub Actions step summary if available
    summary_file = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary_file:
        write_github_summary(run_id, model_results, summary_file)

    conn.close()


if __name__ == "__main__":
    main()
