-- One row per (trial, condition) pair, unnested from the array on the
-- staging model. Kept as its own model rather than inlined into the marts
-- that need it, so both fct_trials and the rollup mart can join against
-- the same unnested shape instead of repeating the UNNEST.

select
    nct_id,
    condition
from {{ ref('stg_clinical_trials') }},
unnest(conditions) as condition
