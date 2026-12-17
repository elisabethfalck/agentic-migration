CREATE VIEW [pbi].[FactSales]
AS
/*
    Presentation view: pbi.FactSales
    Purpose: Thin wrapper over edw.FactSales for Power BI consumption
*/
SELECT
    [DWH_bk_sales],
    [PostingDate],
    [DocumentNumber],
    [LineNumber],
    [DocumentType],
    [DWH_bk_customer],
    [DWH_bk_item],
    [Key_Item],
    [Quantity],
    [UnitPrice],
    [Amount_LCY],
    [Amount_DKK],
    [UnitCost_LCY],
    [CostAmount_DKK],
    [Margin_DKK],
    [SourceSystem]
FROM [edw].[FactSales]
GO
