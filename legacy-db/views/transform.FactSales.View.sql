CREATE VIEW [transform].[FactSales]
AS
/*
    Transform view: FactSales
    Sources: merge_staging.SalesInvoiceLine, merge_staging.SalesCrMemoLine, merge_staging.SalesLine
    Dependencies: edw.DimItem (key_item lookup), edw.FactExchangeRates (currency conversion)
    Business logic: UNION ALL of posted invoices, credit memos, and open orders with currency conversion to DKK
*/

-- Posted Sales Invoices
SELECT
    CONCAT(CAST([sil].[DWH_NavisionCompany] AS VARCHAR), '||', [sil].[Document No_], '||', CAST([sil].[Line No_] AS VARCHAR))  AS [DWH_bk_sales],
    [sil].[Posting Date]                                                    AS [PostingDate],
    [sil].[Document No_]                                                    AS [DocumentNumber],
    [sil].[Line No_]                                                        AS [LineNumber],
    'Invoice'                                                               AS [DocumentType],
    CONCAT(CAST([sil].[DWH_NavisionCompany] AS VARCHAR), '||', [sil].[Sell-to Customer No_])  AS [DWH_bk_customer],
    CONCAT(CAST([sil].[DWH_NavisionCompany] AS VARCHAR), '||', [sil].[No_])                   AS [DWH_bk_item],
    [di].[Key_Item]                                                         AS [Key_Item],
    [sil].[Quantity]                                                        AS [Quantity],
    [sil].[Unit Price]                                                      AS [UnitPrice],
    [sil].[Amount]                                                          AS [Amount_LCY],
    [sil].[Amount] * ISNULL([fx].[ExchangeRate], 1)                         AS [Amount_DKK],
    [sil].[Unit Cost (LCY)]                                                 AS [UnitCost_LCY],
    [sil].[Unit Cost (LCY)] * [sil].[Quantity] * ISNULL([fx].[ExchangeRate], 1)  AS [CostAmount_DKK],
    ([sil].[Amount] - [sil].[Unit Cost (LCY)] * [sil].[Quantity]) * ISNULL([fx].[ExchangeRate], 1) AS [Margin_DKK],
    [sil].[source_system]                                                   AS [SourceSystem]
FROM [merge_staging].[dbo_Sales Invoice Line] AS [sil]
LEFT OUTER JOIN [edw].[DimItem] AS [di]
    ON CONCAT(CAST([sil].[DWH_NavisionCompany] AS VARCHAR), '||', [sil].[No_]) = [di].[DWH_bk_item]
LEFT OUTER JOIN [edw].[FactExchangeRates] AS [fx]
    ON [sil].[DWH_NavisionCompany] = [fx].[Company]
    AND [sil].[Posting Date] = [fx].[Date]

UNION ALL

-- Posted Credit Memos (negative amounts)
SELECT
    CONCAT(CAST([scm].[DWH_NavisionCompany] AS VARCHAR), '||', [scm].[Document No_], '||', CAST([scm].[Line No_] AS VARCHAR))  AS [DWH_bk_sales],
    [scm].[Posting Date]                                                    AS [PostingDate],
    [scm].[Document No_]                                                    AS [DocumentNumber],
    [scm].[Line No_]                                                        AS [LineNumber],
    'Credit Memo'                                                           AS [DocumentType],
    CONCAT(CAST([scm].[DWH_NavisionCompany] AS VARCHAR), '||', [scm].[Sell-to Customer No_])  AS [DWH_bk_customer],
    CONCAT(CAST([scm].[DWH_NavisionCompany] AS VARCHAR), '||', [scm].[No_])                   AS [DWH_bk_item],
    [di].[Key_Item]                                                         AS [Key_Item],
    -[scm].[Quantity]                                                       AS [Quantity],
    [scm].[Unit Price]                                                      AS [UnitPrice],
    -[scm].[Amount]                                                         AS [Amount_LCY],
    -[scm].[Amount] * ISNULL([fx].[ExchangeRate], 1)                        AS [Amount_DKK],
    [scm].[Unit Cost (LCY)]                                                 AS [UnitCost_LCY],
    -[scm].[Unit Cost (LCY)] * [scm].[Quantity] * ISNULL([fx].[ExchangeRate], 1)  AS [CostAmount_DKK],
    -([scm].[Amount] - [scm].[Unit Cost (LCY)] * [scm].[Quantity]) * ISNULL([fx].[ExchangeRate], 1) AS [Margin_DKK],
    [scm].[source_system]                                                   AS [SourceSystem]
FROM [merge_staging].[dbo_Sales Cr_Memo Line] AS [scm]
LEFT OUTER JOIN [edw].[DimItem] AS [di]
    ON CONCAT(CAST([scm].[DWH_NavisionCompany] AS VARCHAR), '||', [scm].[No_]) = [di].[DWH_bk_item]
LEFT OUTER JOIN [edw].[FactExchangeRates] AS [fx]
    ON [scm].[DWH_NavisionCompany] = [fx].[Company]
    AND [scm].[Posting Date] = [fx].[Date]

UNION ALL

-- Open Sales Orders (not yet posted)
SELECT
    CONCAT(CAST([sl].[DWH_NavisionCompany] AS VARCHAR), '||', [sl].[Document No_], '||', CAST([sl].[Line No_] AS VARCHAR))  AS [DWH_bk_sales],
    [sl].[Shipment Date]                                                    AS [PostingDate],
    [sl].[Document No_]                                                     AS [DocumentNumber],
    [sl].[Line No_]                                                         AS [LineNumber],
    'Order'                                                                 AS [DocumentType],
    CONCAT(CAST([sl].[DWH_NavisionCompany] AS VARCHAR), '||', [sl].[Sell-to Customer No_])  AS [DWH_bk_customer],
    CONCAT(CAST([sl].[DWH_NavisionCompany] AS VARCHAR), '||', [sl].[No_])                   AS [DWH_bk_item],
    [di].[Key_Item]                                                         AS [Key_Item],
    [sl].[Outstanding Quantity]                                             AS [Quantity],
    [sl].[Unit Price]                                                       AS [UnitPrice],
    [sl].[Outstanding Amount]                                               AS [Amount_LCY],
    [sl].[Outstanding Amount] * ISNULL([fx].[ExchangeRate], 1)              AS [Amount_DKK],
    [sl].[Unit Cost (LCY)]                                                  AS [UnitCost_LCY],
    [sl].[Unit Cost (LCY)] * [sl].[Outstanding Quantity] * ISNULL([fx].[ExchangeRate], 1) AS [CostAmount_DKK],
    ([sl].[Outstanding Amount] - [sl].[Unit Cost (LCY)] * [sl].[Outstanding Quantity]) * ISNULL([fx].[ExchangeRate], 1) AS [Margin_DKK],
    [sl].[source_system]                                                    AS [SourceSystem]
FROM [merge_staging].[dbo_Sales Line] AS [sl]
LEFT OUTER JOIN [edw].[DimItem] AS [di]
    ON CONCAT(CAST([sl].[DWH_NavisionCompany] AS VARCHAR), '||', [sl].[No_]) = [di].[DWH_bk_item]
LEFT OUTER JOIN [edw].[FactExchangeRates] AS [fx]
    ON [sl].[DWH_NavisionCompany] = [fx].[Company]
    AND [sl].[Shipment Date] = [fx].[Date]
GO
