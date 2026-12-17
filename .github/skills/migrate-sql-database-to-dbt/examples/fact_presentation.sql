-- Presentation fact: explicit aliases mapping snake_case → original pbi.* column names
-- File: presentation/FactPurchase.sql
-- Source for column names: legacy-db/views/pbi.FactPurchase.View.sql

SELECT
    key_company                     AS [Key_Company],
    key_calendar                    AS [Key_Calendar],
    key_order                       AS [Key_Order],
    key_vendor                      AS [Key_Vendor],
    key_warehouse                   AS [Key_Warehouse],
    key_item                        AS [Key_Item],
    key_item_category               AS [Key_ItemCategory],
    key_currency                    AS [Key_Currency],
    key_fixed_asset                 AS [Key_FixedAsset],
    key_gen_business_posting_group  AS [Key_GenBusinessPostingGroup],
    key_gen_product_posting_group   AS [Key_GenProductPostingGroup],
    key_purchase_type               AS [Key_PurchaseType],
    key_account_hierarchy           AS [Key_AccountHierarchy],
    key_department                  AS [Key_Department],
    key_place                       AS [Key_Place],
    order_date                      AS [OrderDate],
    posting_date_header             AS [PostingDateHeader],
    posting_date                    AS [PostingDate],
    document_number                 AS [DocumentNumber],
    description                     AS [Description],
    source                          AS [Source],
    m_amount_tcy                    AS [M_Amount_TCY],
    m_amount_lcy                    AS [M_Amount_LCY],
    m_amount_dkk                    AS [M_Amount_DKK],
    m_amount_eur                    AS [M_Amount_EUR],
    m_amount_sek                    AS [M_Amount_SEK],
    m_quantity                      AS [M_Quantity]
FROM {{ ref('modelled_FactPurchase') }}
