-- One row per (trial, phase) pair. A trial can span multiple phases (e.g.
-- ["PHASE1", "PHASE2"]), so this is a genuine many-to-many unnest, not
-- just a formality.

select
    nct_id,
    phase
from {{ ref('stg_clinical_trials') }},
unnest(phases) as phase
