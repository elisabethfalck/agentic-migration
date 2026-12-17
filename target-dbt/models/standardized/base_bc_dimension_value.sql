-- Standardized base model: dbo_Dimension Value from merge_staging
with source as (
    select * from {{ source('merge_staging', 'dbo_Dimension Value') }}
)

select * from source
