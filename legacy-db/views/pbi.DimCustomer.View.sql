CREATE VIEW [pbi].[DimCustomer]
AS
/*
    Presentation view: pbi.DimCustomer
    Purpose: Thin wrapper over edw.DimCustomer for Power BI consumption
*/
SELECT
    [Key_Customer],
    [DWH_bk_customer],
    [CustomerNumber],
    [CustomerName],
    [CustomerLabel],
    [CustomerPostingGroup],
    [CustomerPriceGroup],
    [CountryRegionCode],
    [City],
    [PostCode],
    [Address],
    [SalespersonCode],
    [ChannelCode],
    [ChannelName],
    [F_IsIntercompany],
    [Blocked],
    [SourceSystem]
FROM [edw].[DimCustomer]
GO
