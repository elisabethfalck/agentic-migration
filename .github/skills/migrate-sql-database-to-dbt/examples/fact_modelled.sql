-- Modelled fact: dimension key lookups + measures
-- File: modelled/modelled_FactPurchase.sql
-- Source: legacy views/transform.FactPurchase.View.sql

WITH purchaseline AS (
    SELECT * FROM {{ ref('base_fo_vendinvoicetrans') }}
),


SELECT
    -- Surrogate keys
    {{ generate_surrogate_key(['LOWER(pl.dataareaid)', 'pl.invoiceaccount']) }}  AS key_vendor,
    {{ generate_surrogate_key(['LOWER(pl.dataareaid)', 'pl.itemid']) }}          AS key_item,
    {{ generate_surrogate_key(['CAST(pl.invoicedate AS VARCHAR)']) }}             AS key_calendar,

    -- Role-playing dimension keys (multiple dates referencing same dimension)
    {{ generate_surrogate_key(['CAST(pl.documentdate AS VARCHAR)']) }}            AS key_document_date,

    -- Business key 
    CONCAT(LOWER(pl.dataareaid), '||', pl.invoiceid, '||', pl.linenum)           AS DWH_bk_purchase,

    -- Attributes
    pl.invoiceid                                                                  AS invoice_number,
    pl.linenum                                                                    AS line_number,
    LOWER(pl.dataareaid)                                                          AS company,

    -- Measures
    pl.qty                                                                        AS quantity,
    pl.lineamount                                                                 AS amount_lcy,
    pl.lineamounttax                                                              AS tax_amount_lcy,
    pl.lineamount + pl.lineamounttax                                              AS total_amount_lcy

FROM purchaseline AS pl

