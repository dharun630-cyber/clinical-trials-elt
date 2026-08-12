-- The core fact table: one row per trial, typed and cleaned, with a couple
-- of small derived fields that are awkward to compute at query time from a
-- BI tool but trivial here.

select
    nct_id,
    brief_title,
    overall_status,
    start_date,
    completion_date,
    lead_sponsor_name,
    lead_sponsor_class,
    study_type,
    enrollment_count,
    minimum_age,
    eligible_sex,
    array_length(conditions) as condition_count,
    array_length(phases) as phase_count,
    date_diff(completion_date, start_date, day) as planned_duration_days
from {{ ref('stg_clinical_trials') }}
