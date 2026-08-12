select
    lead_sponsor_name as sponsor_name,
    lead_sponsor_class as sponsor_class,
    count(*) as trial_count,
    sum(enrollment_count) as total_enrollment
from {{ ref('stg_clinical_trials') }}
where lead_sponsor_name is not null
group by 1, 2
