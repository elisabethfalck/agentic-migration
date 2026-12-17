CREATE TABLE [edw].[FactSales] (
    [DWH_bk_sales]             NVARCHAR(250)   NOT NULL,
    [PostingDate]              DATE            NULL,
    [DocumentNumber]           NVARCHAR(20)    NULL,
    [LineNumber]               INT             NULL,
    [DocumentType]             NVARCHAR(20)    NULL,
    [DWH_bk_customer]          NVARCHAR(200)   NULL,
    [DWH_bk_item]              NVARCHAR(200)   NULL,
    [Key_Item]                 INT             NULL,
    [Quantity]                 DECIMAL(18,5)   NULL,
    [UnitPrice]                DECIMAL(18,5)   NULL,
    [Amount_LCY]               DECIMAL(18,5)   NULL,
    [Amount_DKK]               DECIMAL(18,5)   NULL,
    [UnitCost_LCY]             DECIMAL(18,5)   NULL,
    [CostAmount_DKK]           DECIMAL(18,5)   NULL,
    [Margin_DKK]               DECIMAL(18,5)   NULL,
    [SourceSystem]             NVARCHAR(10)    NULL,
    CONSTRAINT [PK_edw_FactSales] PRIMARY KEY CLUSTERED ([DWH_bk_sales])
);
GO
