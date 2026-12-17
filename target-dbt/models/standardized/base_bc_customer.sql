-- Standardized base model: dbo_Customer from merge_staging
with source as (
    select * from {{ source('merge_staging', 'dbo_Customer') }}
)

select * from source
