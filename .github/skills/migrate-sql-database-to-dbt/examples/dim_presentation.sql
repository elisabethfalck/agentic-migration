-- Presentation dimension: explicit aliases mapping snake_case → original pbi.* column names
-- File: presentation/DimVendor.sql
-- Source for column names: legacy-db/views/pbi.DimVendor.View.sql

SELECT
    key_vendor          AS [Key_Vendor],
    vendor_name         AS [VendorName],
    vendor_number       AS [VendorNumber],
    vendor_label        AS [VendorLabel],
    vendor_group        AS [VendorGroup],
    vendor_address      AS [VendorAddress],
    vendor_city         AS [VendorCity],
    vendor_zip_code     AS [VendorZipCode],
    source_system       AS [SourceSystem],
    f_is_intercompany   AS [F_IsIntercompany]
FROM {{ ref('modelled_DimVendor') }}
