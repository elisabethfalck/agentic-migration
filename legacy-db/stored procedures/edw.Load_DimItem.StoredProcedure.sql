CREATE PROCEDURE [edw].[Load_DimItem]
AS
BEGIN
    SET NOCOUNT ON;

    /*
        Stored Procedure: edw.Load_DimItem
        Purpose: Truncate and reload edw.DimItem from transform.DimItem
        Pattern: Surrogate key assignment via key.DimItem lookup table
    */

    -- Step 1: Assign surrogate keys for new business keys
    INSERT INTO [key].[DimItem] ([DWH_bk_item])
    SELECT DISTINCT [t].[DWH_bk_item]
    FROM [transform].[DimItem] AS [t]
    WHERE NOT EXISTS (
        SELECT 1 FROM [key].[DimItem] AS [k]
        WHERE [k].[DWH_bk_item] = [t].[DWH_bk_item]
    );

    -- Step 2: Truncate target
    TRUNCATE TABLE [edw].[DimItem];

    -- Step 3: Insert unknown member row
    INSERT INTO [edw].[DimItem] (
        [Key_Item], [DWH_bk_item], [ItemNumber], [ItemName], [ItemLabel],
        [ItemCategoryCode], [ItemCategoryName], [BaseUnitOfMeasure],
        [InventoryPostingGroup], [GenProdPostingGroup], [VendorNumber],
        [UnitCost], [UnitPrice], [NetWeight], [GrossWeight],
        [Blocked], [SourceSystem]
    )
    VALUES (
        -1, 'Unknown', 'Unknown', 'Unknown', 'Unknown',
        'Unknown', 'Unknown', 'Unknown',
        'Unknown', 'Unknown', 'Unknown',
        0, 0, 0, 0,
        'Unknown', 'Unknown'
    );

    -- Step 4: Load from transform view with surrogate key
    INSERT INTO [edw].[DimItem] (
        [Key_Item], [DWH_bk_item], [ItemNumber], [ItemName], [ItemLabel],
        [ItemCategoryCode], [ItemCategoryName], [BaseUnitOfMeasure],
        [InventoryPostingGroup], [GenProdPostingGroup], [VendorNumber],
        [UnitCost], [UnitPrice], [NetWeight], [GrossWeight],
        [Blocked], [SourceSystem]
    )
    SELECT
        [k].[Key_Item],
        [t].[DWH_bk_item],
        [t].[ItemNumber],
        [t].[ItemName],
        [t].[ItemLabel],
        [t].[ItemCategoryCode],
        [t].[ItemCategoryName],
        [t].[BaseUnitOfMeasure],
        [t].[InventoryPostingGroup],
        [t].[GenProdPostingGroup],
        [t].[VendorNumber],
        [t].[UnitCost],
        [t].[UnitPrice],
        [t].[NetWeight],
        [t].[GrossWeight],
        [t].[Blocked],
        [t].[SourceSystem]
    FROM [transform].[DimItem] AS [t]
    INNER JOIN [key].[DimItem] AS [k]
        ON [t].[DWH_bk_item] = [k].[DWH_bk_item];

END
GO
