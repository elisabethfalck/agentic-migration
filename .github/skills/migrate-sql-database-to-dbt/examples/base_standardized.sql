-- Standardized base model: simple passthrough from source
-- File: standardized/<source>/base_<source>_<tablename>.sql

with source as (
    select * from {{ source('fo', 'vendtable') }}
),

renamed as (
    select
        *
    from source
)

select * from renamed
