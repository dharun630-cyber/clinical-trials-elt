-- The actual analytical payoff of the whole pipeline: how many trials,
-- and how much planned enrollment, by condition x phase x status. This is
-- the kind of table someone in HEOR or trial operations would genuinely
-- query - "how many Phase 3 breast cancer trials are currently recruiting,
-- and what's the total planned enrollment" is a real question, not a
-- demo one.

select
    c.condition,
    p.phase,
    t.overall_status,
    count(distinct t.nct_id) as trial_count,
    sum(t.enrollment_count) as total_enrollment
from {{ ref('fct_trials') }} t
join {{ ref('int_trial_conditions') }} c on t.nct_id = c.nct_id
join {{ ref('int_trial_phases') }} p on t.nct_id = p.nct_id
group by 1, 2, 3
