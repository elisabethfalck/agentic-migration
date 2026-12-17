-- Modelled dimension: translates legacy transform view logic into dbt
-- File: modelled/modelled_DimVendor.sql
-- Source: legacy views/transform.DimVendor.View.sql

-- One CTE per source table, using ref() to existing base/prep models
WITH vendtable AS (
   SELECT *
    FROM {{ ref('base_fo_vendtable') }}
),
dirpartytable AS (
   SELECT *
    FROM {{ ref('base_fo_dirpartytable') }}
),
dirpartypostaladdress AS (
   SELECT *
    FROM {{ ref('prep_DirPartyPostalAddress') }}
),
hcmworker AS (
   SELECT *
    FROM {{ ref('base_fo_hcmworker') }}
),
dirpersonname AS (
   SELECT *
    FROM {{ ref('base_fo_dirpersonname') }}
),
pa_country AS (
   SELECT *
    FROM {{ ref('base_dynamics365_ce_pa_country') }}
)

SELECT
    -- Surrogate key via macro 
    {{ generate_surrogate_key(['LOWER(vtb.dataareaid)', 'vtb.accountnum']) }} AS key_vendor,
    
    -- Business key 
    CONCAT(LOWER([vtb].[dataareaid]), '||', [vtb].[accountnum]) AS DWH_bk_vendor,

    -- Attributes (translated from transform view)
    [vtb].[accountnum]                                                     AS vendor_number,
    [dpt].[namealias]                                                      AS vendor_name,
    CONCAT([vtb].[accountnum], ' - ', [dpt].[namealias])                   AS vendor_label,
    [dppa].[street]                                                        AS vendor_address,
    [dppa].[city]                                                          AS vendor_city,
    [dppa].[countryregionid]                                               AS vendor_country,
    [dppa].[zipcode]                                                       AS vendor_post_code,
    [vtb].[blocked]                                                        AS vendor_blocked,
    [vtb].[paymtermid]                                                     AS vendor_payment_terms_code,
    [vtb].[vendgroup]                                                      AS vendor_posting_group,
    CASE
        WHEN [vtb].[vendgroup] LIKE '%IC%' THEN 'Internal'
        ELSE 'External'
    END                                                                    AS vendor_posting_group_allocation,
    NULLIF(TRIM(CONCAT(
        ISNULL([dpn].[firstname], ''), ' ',
        ISNULL([dpn].[middlename] + ' ', ''),
        ISNULL([dpn].[lastname], '')
    )), '')                                                                AS employee_responsible,
    [dpt].[namealias]                                                      AS vendor_search_name,
    [vtb].[dlvterm]                                                        AS vendor_delivery_terms,
    [pac].[itr_region]                                                     AS vendor_region,
    [vtb].[pao_deliverytimeexcltransport]                                  AS vendor_delivery_time_excl_transport,
    [vtb].[pao_transporttime]                                              AS vendor_transport_time

FROM vendtable AS [vtb]
    LEFT JOIN dirpartytable AS [dpt]
        ON [vtb].[party] = [dpt].[recid]
           AND [vtb].[partition] = [dpt].[partition]
    LEFT JOIN dirpartypostaladdress AS [dppa]
        ON [dppa].[isprimary] = 1
           AND [dppa].[validto] >= GETDATE()
           AND [dppa].[validfrom] <= GETDATE()
           AND [dpt].[recid] = [dppa].[party]
           AND [dpt].[partition] = [dppa].[partition]
    LEFT JOIN pa_country AS [pac]
        ON [dppa].[countryregionid] = [pac].[pa_countrycode]
    LEFT JOIN hcmworker AS [wrk]
        ON [vtb].[maincontactworker] = [wrk].[recid]
    LEFT JOIN dirpersonname AS [dpn]
        ON [wrk].[person] = [dpn].[person]
           AND [wrk].[partition] = [dpn].[partition]
           AND GETDATE() >= [dpn].[validfrom]
           AND GETDATE() <= [dpn].[validto]

