-- Flattens the nested ClinicalTrials.gov JSON into typed columns. This is
-- the first real SQL layer in the pipeline - everything upstream of here
-- is either an unmodified copy of the API response (GCS) or a direct view
-- over it (the external table).
--
-- Known data quality nuance, left as SAFE_CAST rather than "fixed": some
-- trials report month-only precision dates (e.g. "2024-01" with no day),
-- which SAFE_CAST to DATE turns into NULL rather than erroring the whole
-- model. Worth knowing about, not worth a workaround for a portfolio-scale
-- project - flagged here rather than silently swallowed.

with source as (

    select data
    from {{ source('raw', 'clinical_trials_raw') }}

),

flattened as (

    select
        json_value(data, '$.protocolSection.identificationModule.nctId') as nct_id,
        json_value(data, '$.protocolSection.identificationModule.briefTitle') as brief_title,
        json_value(data, '$.protocolSection.statusModule.overallStatus') as overall_status,
        json_value(data, '$.protocolSection.statusModule.startDateStruct.date') as start_date_raw,
        json_value(data, '$.protocolSection.statusModule.completionDateStruct.date') as completion_date_raw,
        json_value(data, '$.protocolSection.sponsorCollaboratorsModule.leadSponsor.name') as lead_sponsor_name,
        json_value(data, '$.protocolSection.sponsorCollaboratorsModule.leadSponsor.class') as lead_sponsor_class,
        json_value(data, '$.protocolSection.designModule.studyType') as study_type,
        json_value(data, '$.protocolSection.designModule.enrollmentInfo.count') as enrollment_count_raw,
        json_value(data, '$.protocolSection.eligibilityModule.minimumAge') as minimum_age,
        json_value(data, '$.protocolSection.eligibilityModule.sex') as eligible_sex,
        json_value_array(data, '$.protocolSection.designModule.phases') as phases,
        json_value_array(data, '$.protocolSection.conditionsModule.conditions') as conditions

    from source

)

select
    nct_id,
    brief_title,
    overall_status,
    safe_cast(start_date_raw as date) as start_date,
    safe_cast(completion_date_raw as date) as completion_date,
    lead_sponsor_name,
    lead_sponsor_class,
    study_type,
    safe_cast(enrollment_count_raw as int64) as enrollment_count,
    minimum_age,
    eligible_sex,
    phases,
    conditions
from flattened
where nct_id is not null
