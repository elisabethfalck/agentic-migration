CREATE TABLE [edw].[DimItem] (
    [Key_Item]                  INT             NOT NULL,
    [DWH_bk_item]              NVARCHAR(200)   NOT NULL,
    [ItemNumber]               NVARCHAR(20)    NULL,
    [ItemName]                 NVARCHAR(100)   NULL,
    [ItemLabel]                NVARCHAR(130)   NULL,
    [ItemCategoryCode]         NVARCHAR(20)    NULL,
    [ItemCategoryName]         NVARCHAR(100)   NULL,
    [BaseUnitOfMeasure]        NVARCHAR(10)    NULL,
    [InventoryPostingGroup]    NVARCHAR(20)    NULL,
    [GenProdPostingGroup]      NVARCHAR(20)    NULL,
    [VendorNumber]             NVARCHAR(20)    NULL,
    [UnitCost]                 DECIMAL(18,5)   NULL,
    [UnitPrice]                DECIMAL(18,5)   NULL,
    [NetWeight]                DECIMAL(18,5)   NULL,
    [GrossWeight]              DECIMAL(18,5)   NULL,
    [Blocked]                  NVARCHAR(10)    NULL,
    [SourceSystem]             NVARCHAR(10)    NULL,
    CONSTRAINT [PK_edw_DimItem] PRIMARY KEY CLUSTERED ([Key_Item])
);
GO
