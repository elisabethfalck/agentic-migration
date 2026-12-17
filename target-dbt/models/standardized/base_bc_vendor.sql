-- Standardized base model: dbo_Vendor from merge_staging
with source as (
    select * from {{ source('merge_staging', 'dbo_Vendor') }}
)

select * from source
