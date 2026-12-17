CREATE VIEW [transform].[DimItem]
AS
/*
    Transform view: DimItem
    Sources: merge_staging.Item, merge_staging.ItemCategory
    Business logic: Builds item dimension with product group hierarchy from ItemCategory pivot
*/
WITH ItemCategory AS (
    SELECT
        [Code],
        [Description],
        [DWH_NavisionCompany]
    FROM [merge_staging].[dbo_Item Category]
)

SELECT
    CONCAT(CAST([i].[DWH_NavisionCompany] AS VARCHAR), '||', [i].[No_])    AS [DWH_bk_item],
    [i].[No_]                                                               AS [ItemNumber],
    [i].[Description]                                                       AS [ItemName],
    CONCAT([i].[No_], ' - ', [i].[Description])                            AS [ItemLabel],
    [i].[Item Category Code]                                                AS [ItemCategoryCode],
    [ic].[Description]                                                      AS [ItemCategoryName],
    [i].[Base Unit of Measure]                                              AS [BaseUnitOfMeasure],
    [i].[Inventory Posting Group]                                           AS [InventoryPostingGroup],
    [i].[Gen_ Prod_ Posting Group]                                         AS [GenProdPostingGroup],
    [i].[Vendor No_]                                                        AS [VendorNumber],
    [i].[Unit Cost]                                                         AS [UnitCost],
    [i].[Unit Price]                                                        AS [UnitPrice],
    [i].[Net Weight]                                                        AS [NetWeight],
    [i].[Gross Weight]                                                      AS [GrossWeight],
    CASE
        WHEN [i].[Blocked] = 1 THEN 'Yes'
        ELSE 'No'
    END                                                                     AS [Blocked],
    [i].[source_system]                                                     AS [SourceSystem]
FROM [merge_staging].[dbo_Item] AS [i]
LEFT OUTER JOIN ItemCategory AS [ic]
    ON [i].[Item Category Code] = [ic].[Code]
    AND [i].[DWH_NavisionCompany] = [ic].[DWH_NavisionCompany]
GO
