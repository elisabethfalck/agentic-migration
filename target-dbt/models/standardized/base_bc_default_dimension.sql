-- Standardized base model: dbo_Default Dimension from merge_staging
with source as (
    select * from {{ source('merge_staging', 'dbo_Default Dimension') }}
)

select * from source
