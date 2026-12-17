CREATE PROCEDURE [edw].[Load_DimCustomer]
AS
BEGIN
    SET NOCOUNT ON;

    /*
        Stored Procedure: edw.Load_DimCustomer
        Purpose: Truncate and reload edw.DimCustomer from transform.DimCustomer
        Pattern: Surrogate key assignment via key.DimCustomer lookup table
    */

    -- Step 1: Assign surrogate keys for new business keys
    INSERT INTO [key].[DimCustomer] ([DWH_bk_customer])
    SELECT DISTINCT [t].[DWH_bk_customer]
    FROM [transform].[DimCustomer] AS [t]
    WHERE NOT EXISTS (
        SELECT 1 FROM [key].[DimCustomer] AS [k]
        WHERE [k].[DWH_bk_customer] = [t].[DWH_bk_customer]
    );

    -- Step 2: Truncate target
    TRUNCATE TABLE [edw].[DimCustomer];

    -- Step 3: Insert unknown member row
    INSERT INTO [edw].[DimCustomer] (
        [Key_Customer], [DWH_bk_customer], [CustomerNumber], [CustomerName], [CustomerLabel],
        [CustomerPostingGroup], [CustomerPriceGroup], [CountryRegionCode],
        [City], [PostCode], [Address], [SalespersonCode],
        [ChannelCode], [ChannelName], [F_IsIntercompany], [Blocked], [SourceSystem]
    )
    VALUES (
        -1, 'Unknown', 'Unknown', 'Unknown', 'Unknown',
        'Unknown', 'Unknown', 'Unknown',
        'Unknown', 'Unknown', 'Unknown', 'Unknown',
        'Unknown', 'Unknown', 0, 'Unknown', 'Unknown'
    );

    -- Step 4: Load from transform view with surrogate key
    INSERT INTO [edw].[DimCustomer] (
        [Key_Customer], [DWH_bk_customer], [CustomerNumber], [CustomerName], [CustomerLabel],
        [CustomerPostingGroup], [CustomerPriceGroup], [CountryRegionCode],
        [City], [PostCode], [Address], [SalespersonCode],
        [ChannelCode], [ChannelName], [F_IsIntercompany], [Blocked], [SourceSystem]
    )
    SELECT
        [k].[Key_Customer],
        [t].[DWH_bk_customer],
        [t].[CustomerNumber],
        [t].[CustomerName],
        [t].[CustomerLabel],
        [t].[CustomerPostingGroup],
        [t].[CustomerPriceGroup],
        [t].[CountryRegionCode],
        [t].[City],
        [t].[PostCode],
        [t].[Address],
        [t].[SalespersonCode],
        [t].[ChannelCode],
        [t].[ChannelName],
        [t].[F_IsIntercompany],
        [t].[Blocked],
        [t].[SourceSystem]
    FROM [transform].[DimCustomer] AS [t]
    INNER JOIN [key].[DimCustomer] AS [k]
        ON [t].[DWH_bk_customer] = [k].[DWH_bk_customer];

END
GO
