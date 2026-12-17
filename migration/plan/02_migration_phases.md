# Migration Phases

> Target: dbt project at `target-dbt/models/` (standardized → modelled → presentation)
> Validation target schema: `pbi.*` views

---

## Phase 1 — Sources (standardized layer)

Migrate `merge_staging.*` UNION ALL logic into dbt `standardized/` source models.

| # | Task | Legacy Object(s) | dbt Layer | Dependencies | Status |
|---|------|------------------|-----------|--------------|--------|
| 1.1 | Standardize core master data | `merge_staging.Vendor`, `Customer`, `Item`, `Currency`, `Location` | standardized | None | `Vendor` ✅ Done |
| 1.2 | Standardize financial sources | `merge_staging.GLAccount`, `GLEntry`, `GLBudgetEntry`, `CurrencyExchangeRate` | standardized | None | |
| 1.3 | Standardize sales sources | `merge_staging.SalesInvoiceLine`, `SalesCrMemoLine`, `SalesLine`, `ItemBudgetEntry` | standardized | None | |
| 1.4 | Standardize purchase sources | `merge_staging.PurchInvLine`, `PurchCrMemoLine` | standardized | None | |
| 1.5 | Standardize receivable/payable sources | `merge_staging.CustLedgerEntry`, `VendorLedgerEntry` | standardized | None | |
| 1.6 | Standardize inventory sources | `merge_staging.ValueEntry`, `ItemLedgerEntry` | standardized | None | |
| 1.7 | Standardize reference/input tables | `input.AgingInterval`, `input.PurchaseType`, `input.ItemLedgerEntryType` | standardized (seeds) | None | |
| 1.8 | Standardize calendar/time prep | `prep.BaseCalendar`, `prep.BaseTimeOfDay` | standardized | None | |
| 1.9 | Standardize metadata sources | `meta.Companies`, `meta.SourceSystems` | standardized | None | |

---

## Phase 2 — Dimensions (modelled + presentation layers)

All dimensions depend only on Phase 1 outputs. Can be migrated in parallel.

### Phase 2a — Foundational Dimensions

Required before Phase 4 (facts reference these via `edw.*` lookups).

| # | Task | Legacy Object(s) | dbt Layer | Dependencies | Validation Target | Status |
|---|------|------------------|-----------|--------------|-------------------|--------|
| 2.1 | Migrate DimCalendar | `transform.DimCalendar` → `edw.DimCalendar` → `pbi.DimCalendar` | modelled + presentation | Phase 1.8 | `pbi.DimCalendar` | |
| 2.2 | Migrate DimCompany | `transform.DimCompany` → `edw.DimCompany` → `pbi.DimCompany` | modelled + presentation | Phase 1.9 | `pbi.DimCompany` | |
| 2.3 | Migrate DimItem | `transform.DimItem` → `edw.DimItem` → `pbi.DimItem` | modelled + presentation | Phase 1.1 | `pbi.DimItem` | |

### Phase 2b — All Other Dimensions

| # | Task | Legacy Object(s) | dbt Layer | Dependencies | Validation Target | Status |
|---|------|------------------|-----------|--------------|-------------------|--------|
| 2.4 | Migrate DimVendor | `transform.DimVendor` → `edw.DimVendor` → `pbi.DimVendor` | modelled + presentation | Phase 1.1 | `pbi.DimVendor` | |
| 2.5 | Migrate DimCustomer | `transform.DimCustomer` → `edw.DimCustomer` → `pbi.DimCustomer` | modelled + presentation | Phase 1.1 | `pbi.DimCustomer` | |
| 2.6 | Migrate DimCurrency | `transform.DimCurrency` → `edw.DimCurrency` → `pbi.DimCurrency` | modelled + presentation | Phase 1.1 | `pbi.DimCurrency` | |
| 2.7 | Migrate DimWarehouse | `transform.DimWarehouse` → `edw.DimWarehouse` → `pbi.DimWarehouse` | modelled + presentation | Phase 1.1 | `pbi.DimWarehouse` | |
| 2.8 | Migrate DimDepartment | `transform.DimDepartment` → `edw.DimDepartment` → `pbi.DimDepartment` | modelled + presentation | Phase 1.1 | `pbi.DimDepartment` | |
| 2.9 | Migrate DimAccountHierarchy | `transform.DimAccountHierarchy` → `edw.DimAccountHierarchy` → `pbi.DimAccountHierarchy` | modelled + presentation | Phase 1.2 | `pbi.DimAccountHierarchy` | |
| 2.10 | Migrate DimAgingInterval | `transform.DimAgingInterval` → `edw.DimAgingInterval` → `pbi.DimAgingInterval` | modelled + presentation | Phase 1.7 | `pbi.DimAgingInterval` | |
| 2.11 | Migrate BridgeAccounts | `transform.BridgeAccounts` → `edw.BridgeAccounts` → `pbi.BridgeAccounts` | modelled + presentation | Phase 1.2 | `pbi.BridgeAccounts` | |

---

## Phase 3 — Foundational Fact: FactExchangeRates

No dimension or fact dependencies, but all other facts depend on it. Must complete before Phase 4.

| # | Task | Legacy Object(s) | dbt Layer | Dependencies | Validation Target | Status |
|---|------|------------------|-----------|--------------|-------------------|--------|
| 3.1 | Migrate FactExchangeRates | `transform.FactExchangeRates` → `edw.FactExchangeRates` → `pbi.FactExchangeRates` | modelled + presentation | Phase 1.2, 1.8, 1.9 | `pbi.FactExchangeRates` | |

---

## Phase 4 — Facts (modelled + presentation layers)

All facts depend on Phase 1 (sources), Phase 2 (dimensions), and Phase 3 (exchange rates). Can be migrated in parallel within this phase.

| # | Task | Legacy Object(s) | dbt Layer | Dependencies | Validation Target | Status |
|---|------|------------------|-----------|--------------|-------------------|--------|
| 4.1 | Migrate FactSales | `transform.FactSales` → `edw.FactSales` → `pbi.FactSales` | modelled + presentation | Phase 1.3, 2.3 (DimItem), 3.1 | `pbi.FactSales` | |
| 4.2 | Migrate FactPurchase | `transform.FactPurchase` → `edw.FactPurchase` → `pbi.FactPurchase` | modelled + presentation | Phase 1.4, 2.3 (DimItem), 3.1 | `pbi.FactPurchase` | |
| 4.3 | Migrate FactAccountsReceivable | `transform.FactAccountsReceivable` → `edw.FactAccountsReceivable` → `pbi.FactAccountsReceivable` | modelled + presentation | Phase 1.5, 2.2 (DimCompany), 3.1 | `pbi.FactAccountsReceivable` | |
| 4.4 | Migrate FactAccountsPayable | `transform.FactAccountsPayable` → `edw.FactAccountsPayable` → `pbi.FactAccountsPayable` | modelled + presentation | Phase 1.5, 2.2 (DimCompany), 3.1 | `pbi.FactAccountsPayable` | |
| 4.5 | Migrate FactInventory | `transform.FactInventory` → `edw.FactInventory` → `pbi.FactInventory` | modelled + presentation | Phase 1.6, 3.1 | `pbi.FactInventory` | |
| 4.6 | Migrate FactFinance | `transform.FactFinance` → `edw.FactFinance` → `pbi.FactFinance` | modelled + presentation | Phase 1.2, 2.2 (DimCompany), 3.1 | `pbi.FactFinance` | |
| 4.7 | Migrate FactBudget | `transform.FactBudget` → `edw.FactBudget` → `pbi.FactBudget` | modelled + presentation | Phase 1.2, 1.3, 3.1 | `pbi.FactBudget` | |

---
