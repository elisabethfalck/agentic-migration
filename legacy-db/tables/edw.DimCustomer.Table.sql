CREATE TABLE [edw].[DimCustomer] (
    [Key_Customer]             INT             NOT NULL,
    [DWH_bk_customer]          NVARCHAR(200)   NOT NULL,
    [CustomerNumber]           NVARCHAR(20)    NULL,
    [CustomerName]             NVARCHAR(100)   NULL,
    [CustomerLabel]            NVARCHAR(130)   NULL,
    [CustomerPostingGroup]     NVARCHAR(20)    NULL,
    [CustomerPriceGroup]       NVARCHAR(20)    NULL,
    [CountryRegionCode]        NVARCHAR(10)    NULL,
    [City]                     NVARCHAR(50)    NULL,
    [PostCode]                 NVARCHAR(20)    NULL,
    [Address]                  NVARCHAR(100)   NULL,
    [SalespersonCode]          NVARCHAR(20)    NULL,
    [ChannelCode]              NVARCHAR(20)    NULL,
    [ChannelName]              NVARCHAR(50)    NULL,
    [F_IsIntercompany]         INT             NULL,
    [Blocked]                  NVARCHAR(10)    NULL,
    [SourceSystem]             NVARCHAR(10)    NULL,
    CONSTRAINT [PK_edw_DimCustomer] PRIMARY KEY CLUSTERED ([Key_Customer])
);
GO
