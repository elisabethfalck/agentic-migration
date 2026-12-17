CREATE PROCEDURE [edw].[Load_FactSales]
AS
BEGIN
    SET NOCOUNT ON;

    /*
        Stored Procedure: edw.Load_FactSales
        Purpose: Truncate and reload edw.FactSales from transform.FactSales
        Pattern: Direct load (no surrogate key — fact uses dimension business keys + key_item from edw.DimItem)
        Dependencies: edw.DimItem must be loaded first, edw.FactExchangeRates must be loaded first
    */

    -- Step 1: Truncate target
    TRUNCATE TABLE [edw].[FactSales];

    -- Step 2: Load from transform view
    INSERT INTO [edw].[FactSales] (
        [DWH_bk_sales], [PostingDate], [DocumentNumber], [LineNumber],
        [DocumentType], [DWH_bk_customer], [DWH_bk_item], [Key_Item],
        [Quantity], [UnitPrice], [Amount_LCY], [Amount_DKK],
        [UnitCost_LCY], [CostAmount_DKK], [Margin_DKK], [SourceSystem]
    )
    SELECT
        [t].[DWH_bk_sales],
        [t].[PostingDate],
        [t].[DocumentNumber],
        [t].[LineNumber],
        [t].[DocumentType],
        [t].[DWH_bk_customer],
        [t].[DWH_bk_item],
        [t].[Key_Item],
        [t].[Quantity],
        [t].[UnitPrice],
        [t].[Amount_LCY],
        [t].[Amount_DKK],
        [t].[UnitCost_LCY],
        [t].[CostAmount_DKK],
        [t].[Margin_DKK],
        [t].[SourceSystem]
    FROM [transform].[FactSales] AS [t];

END
GO
