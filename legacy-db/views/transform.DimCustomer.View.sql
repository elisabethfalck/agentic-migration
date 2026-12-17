CREATE VIEW [transform].[DimCustomer]
AS
/*
    Transform view: DimCustomer
    Sources: merge_staging.Customer, merge_staging.DimensionValue
    Business logic: Builds customer dimension with channel allocation from default dimension
*/
WITH Channel AS (
    SELECT
        [dv].[Code]                     AS [ChannelCode],
        [dv].[Name]                     AS [ChannelName],
        [dv].[DWH_NavisionCompany]
    FROM [merge_staging].[dbo_Dimension Value] AS [dv]
    WHERE [dv].[Dimension Code] = 'CHANNEL'
)

SELECT
    CONCAT(CAST([c].[DWH_NavisionCompany] AS VARCHAR), '||', [c].[No_])    AS [DWH_bk_customer],
    [c].[No_]                                                               AS [CustomerNumber],
    [c].[Name]                                                              AS [CustomerName],
    CONCAT([c].[No_], ' - ', [c].[Name])                                   AS [CustomerLabel],
    [c].[Customer Posting Group]                                            AS [CustomerPostingGroup],
    [c].[Customer Price Group]                                              AS [CustomerPriceGroup],
    [c].[Country_Region Code]                                               AS [CountryRegionCode],
    [c].[City]                                                              AS [City],
    [c].[Post Code]                                                         AS [PostCode],
    [c].[Address]                                                           AS [Address],
    [c].[Salesperson Code]                                                  AS [SalespersonCode],
    [ch].[ChannelCode]                                                      AS [ChannelCode],
    [ch].[ChannelName]                                                      AS [ChannelName],
    CASE
        WHEN [c].[Customer Posting Group] LIKE 'IC%' THEN 1
        ELSE 0
    END                                                                     AS [F_IsIntercompany],
    CASE
        WHEN [c].[Blocked] = 0 THEN 'No'
        WHEN [c].[Blocked] = 1 THEN 'Ship'
        WHEN [c].[Blocked] = 2 THEN 'Invoice'
        WHEN [c].[Blocked] = 3 THEN 'All'
        ELSE 'Unknown'
    END                                                                     AS [Blocked],
    [c].[source_system]                                                     AS [SourceSystem]
FROM [merge_staging].[dbo_Customer] AS [c]
LEFT OUTER JOIN [merge_staging].[dbo_Default Dimension] AS [dd]
    ON [c].[No_] = [dd].[No_]
    AND [dd].[Table ID] = 18  -- Customer table
    AND [dd].[Dimension Code] = 'CHANNEL'
    AND [c].[DWH_NavisionCompany] = [dd].[DWH_NavisionCompany]
LEFT OUTER JOIN Channel AS [ch]
    ON [dd].[Dimension Value Code] = [ch].[ChannelCode]
    AND [dd].[DWH_NavisionCompany] = [ch].[DWH_NavisionCompany]
GO
