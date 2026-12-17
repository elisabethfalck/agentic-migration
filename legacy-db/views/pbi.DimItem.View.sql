CREATE VIEW [pbi].[DimItem]
AS
/*
    Presentation view: pbi.DimItem
    Purpose: Thin wrapper over edw.DimItem for Power BI consumption
*/
SELECT
    [Key_Item],
    [DWH_bk_item],
    [ItemNumber],
    [ItemName],
    [ItemLabel],
    [ItemCategoryCode],
    [ItemCategoryName],
    [BaseUnitOfMeasure],
    [InventoryPostingGroup],
    [GenProdPostingGroup],
    [VendorNumber],
    [UnitCost],
    [UnitPrice],
    [NetWeight],
    [GrossWeight],
    [Blocked],
    [SourceSystem]
FROM [edw].[DimItem]
GO
