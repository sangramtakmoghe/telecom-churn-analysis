=======================================================================
-- file: 01_Database_Setup.sql
-- purpose: create database, staging table, and analytical customer table
-- dialect: mysql 8.0+
-- ============================================================================

create database if not exists telecom_churn_db
    character set utf8mb4
    collate utf8mb4_0900_ai_ci;

use telecom_churn_db;

drop table if exists telco_customers;
drop table if exists stg_telco_customers;

-- staging table: mirrors cleaned csv structure for safe import & audit
create table stg_telco_customers (
    customerID       varchar(25),
    gender           varchar(15),
    SeniorCitizen    varchar(10),
    Partner          varchar(10),
    Dependents       varchar(10),
    tenure           int,
    PhoneService     varchar(15),
    MultipleLines    varchar(25),
    InternetService  varchar(20),
    OnlineSecurity   varchar(25),
    OnlineBackup     varchar(25),
    DeviceProtection varchar(25),
    TechSupport      varchar(25),
    StreamingTV      varchar(25),
    StreamingMovies  varchar(25),
    Contract         varchar(25),
    PaperlessBilling varchar(10),
    PaymentMethod    varchar(40),
    MonthlyCharges   decimal(10, 2),
    TotalCharges     decimal(10, 2),
    Churn            varchar(10)
) engine = innodb default charset = utf8mb4 collate = utf8mb4_0900_ai_ci;

-- primary analytical table with primary key and domain checks
create table telco_customers (
    customer_id        varchar(25)    not null,
    gender             varchar(15)    not null,
    senior_citizen     varchar(10)    not null,
    partner            varchar(10)    not null,
    dependents         varchar(10)    not null,
    tenure_months      int            not null,
    phone_service      varchar(15)    not null,
    multiple_lines     varchar(25)    not null,
    internet_service   varchar(20)    not null,
    online_security    varchar(25)    not null,
    online_backup      varchar(25)    not null,
    device_protection  varchar(25)    not null,
    tech_support       varchar(25)    not null,
    streaming_tv       varchar(25)    not null,
    streaming_movies   varchar(25)    not null,
    contract_type      varchar(25)    not null,
    paperless_billing  varchar(10)    not null,
    payment_method     varchar(40)    not null,
    monthly_charges    decimal(10, 2) not null,
    total_charges      decimal(10, 2) not null,
    churn_status       varchar(10)    not null,
    churn_flag         tinyint        not null,
    constraint pk_telco_customers primary key (customer_id),
    constraint chk_tenure_nonneg check (tenure_months >= 0),
    constraint chk_monthly_nonneg check (monthly_charges >= 0),
    constraint chk_total_nonneg check (total_charges >= 0),
    constraint chk_churn_flag check (churn_flag in (0, 1))
) engine = innodb default charset = utf8mb4 collate = utf8mb4_0900_ai_ci;

create index idx_telco_contract_churn on telco_customers (contract_type, churn_status);
create index idx_telco_tenure_churn on telco_customers (tenure_months, churn_status);
create index idx_telco_internet_churn on telco_customers (internet_service, churn_status);


-- ============================================================================
-- file: 02_Data_Quality_Checks.sql
-- purpose: inspect staged rows, nulls, duplicates, bounds, and logic checks
-- ============================================================================

use telecom_churn_db;

-- 1. row count & primary key uniqueness check
select
    count(*) as total_rows,
    count(distinct trim(customerID)) as unique_customer_ids,
    count(*) - count(distinct trim(customerID)) as duplicate_id_count
from stg_telco_customers;

-- 2. null or empty check across key fields
select
    sum(case when customerID is null or trim(customerID) = '' then 1 else 0 end) as null_customer_id,
    sum(case when tenure is null then 1 else 0 end) as null_tenure,
    sum(case when MonthlyCharges is null then 1 else 0 end) as null_monthly_charges,
    sum(case when TotalCharges is null then 1 else 0 end) as null_total_charges,
    sum(case when Churn is null or trim(Churn) = '' then 1 else 0 end) as null_churn
from stg_telco_customers;

-- 3. numeric range & zero-tenure billing check
select
    min(tenure) as min_tenure,
    max(tenure) as max_tenure,
    min(MonthlyCharges) as min_monthly_charge,
    max(MonthlyCharges) as max_monthly_charge,
    min(TotalCharges) as min_total_charge,
    max(TotalCharges) as max_total_charge,
    sum(case when tenure = 0 then 1 else 0 end) as zero_tenure_rows,
    sum(case when tenure = 0 and coalesce(TotalCharges, 0) <> 0 then 1 else 0 end) as nonzero_zero_tenure_charges
from stg_telco_customers;

-- 4. structural dependency checks (phone & internet add-ons)
select
    sum(case when PhoneService = 'No' and MultipleLines <> 'No phone service' then 1 else 0 end) as phone_service_mismatch,
    sum(
        case
            when InternetService = 'No' and (
                OnlineSecurity <> 'No internet service' or
                OnlineBackup <> 'No internet service' or
                DeviceProtection <> 'No internet service' or
                TechSupport <> 'No internet service' or
                StreamingTV <> 'No internet service' or
                StreamingMovies <> 'No internet service'
            ) then 1
            else 0
        end
    ) as internet_addon_mismatch
from stg_telco_customers;

-- 5. target distribution check
select
    Churn as churn_status,
    count(*) as customer_count,
    round(count(*) * 100.0 / sum(count(*)) over (), 2) as pct_share
from stg_telco_customers
group by Churn;


-- ============================================================================
-- file: 03_Data_Cleaning.sql
-- purpose: standardize fields and load clean records into telco_customers
-- ============================================================================

use telecom_churn_db;

truncate table telco_customers;

insert into telco_customers (
    customer_id,
    gender,
    senior_citizen,
    partner,
    dependents,
    tenure_months,
    phone_service,
    multiple_lines,
    internet_service,
    online_security,
    online_backup,
    device_protection,
    tech_support,
    streaming_tv,
    streaming_movies,
    contract_type,
    paperless_billing,
    payment_method,
    monthly_charges,
    total_charges,
    churn_status,
    churn_flag
)
select
    trim(customerID) as customer_id,
    trim(gender) as gender,
    case
        when trim(SeniorCitizen) in ('1', 'Yes', 'yes') then 'Yes'
        else 'No'
    end as senior_citizen,
    trim(Partner) as partner,
    trim(Dependents) as dependents,
    greatest(coalesce(tenure, 0), 0) as tenure_months,
    trim(PhoneService) as phone_service,
    trim(MultipleLines) as multiple_lines,
    trim(InternetService) as internet_service,
    trim(OnlineSecurity) as online_security,
    trim(OnlineBackup) as online_backup,
    trim(DeviceProtection) as device_protection,
    trim(TechSupport) as tech_support,
    trim(StreamingTV) as streaming_tv,
    trim(StreamingMovies) as streaming_movies,
    trim(Contract) as contract_type,
    trim(PaperlessBilling) as paperless_billing,
    trim(PaymentMethod) as payment_method,
    greatest(coalesce(MonthlyCharges, 0.00), 0.00) as monthly_charges,
    case
        when coalesce(tenure, 0) = 0 then 0.00
        else greatest(coalesce(TotalCharges, 0.00), 0.00)
    end as total_charges,
    trim(Churn) as churn_status,
    case
        when trim(Churn) = 'Yes' then 1
        else 0
    end as churn_flag
from stg_telco_customers
where customerID is not null
  and trim(customerID) <> '';

-- post-load row count verification
select
    count(*) as loaded_customers
from telco_customers;


-- ============================================================================
-- file: 04_Exploratory_Analysis.sql
-- purpose: baseline churn counts, demographics, and payment/billing profiles
-- ============================================================================

use telecom_churn_db;

-- 1. overall subscriber, churned, and retained totals
select
    count(*) as total_customers,
    sum(churn_flag) as churned_customers,
    count(*) - sum(churn_flag) as active_customers,
    round(avg(churn_flag) * 100, 2) as churn_rate_pct,
    round((1 - avg(churn_flag)) * 100, 2) as retention_rate_pct,
    round(avg(monthly_charges), 2) as avg_monthly_charges_all,
    round(sum(case when churn_flag = 1 then monthly_charges else 0 end), 2) as churned_mrr_exposure
from telco_customers;

-- 2. churn by gender & senior citizen status
select
    gender,
    senior_citizen,
    count(*) as total_customers,
    sum(churn_flag) as churned_customers,
    round(avg(churn_flag) * 100, 2) as churn_rate_pct,
    round(avg(monthly_charges), 2) as avg_monthly_charges
from telco_customers
group by
    gender,
    senior_citizen
order by churn_rate_pct desc;

-- 3. churn by household structure (partner & dependents)
select
    partner,
    dependents,
    count(*) as total_customers,
    sum(churn_flag) as churned_customers,
    round(avg(churn_flag) * 100, 2) as churn_rate_pct
from telco_customers
group by
    partner,
    dependents
order by churn_rate_pct desc;

-- 4. churn by contract type, paperless billing, and payment method
select
    contract_type,
    paperless_billing,
    payment_method,
    count(*) as total_customers,
    sum(churn_flag) as churned_customers,
    round(avg(churn_flag) * 100, 2) as churn_rate_pct,
    round(avg(monthly_charges), 2) as avg_monthly_charges
from telco_customers
group by
    contract_type,
    paperless_billing,
    payment_method
having count(*) >= 20
order by
    churn_rate_pct desc,
    churned_customers desc;


-- ============================================================================
-- file: 05_Churn_Analysis.sql
-- purpose: churn rates across tenure bands, contracts, internet, and add-ons
-- ============================================================================

use telecom_churn_db;

-- 1. churn by lifecycle tenure band
with tenure_banded as (
    select
        customer_id,
        tenure_months,
        monthly_charges,
        churn_flag,
        case
            when tenure_months <= 12 then '01. 0-12 Months (New)'
            when tenure_months <= 24 then '02. 13-24 Months (Developing)'
            when tenure_months <= 48 then '03. 25-48 Months (Established)'
            else '04. 49-72 Months (Tenured)'
        end as tenure_band
    from telco_customers
)
select
    tenure_band,
    count(*) as total_customers,
    sum(churn_flag) as churned_customers,
    round(avg(churn_flag) * 100, 2) as churn_rate_pct,
    round(avg(monthly_charges), 2) as avg_monthly_charges
from tenure_banded
group by tenure_band
order by tenure_band;

-- 2. churn by contract type and internet service
select
    contract_type,
    internet_service,
    count(*) as total_customers,
    sum(churn_flag) as churned_customers,
    round(avg(churn_flag) * 100, 2) as churn_rate_pct,
    round(sum(case when churn_flag = 1 then monthly_charges else 0 end), 2) as lost_mrr
from telco_customers
group by
    contract_type,
    internet_service
order by churn_rate_pct desc;

-- 3. churn comparison across internet add-on services (for internet subscribers)
with addon_summary as (
    select
        'OnlineSecurity' as service_name,
        online_security as service_status,
        count(*) as total_customers,
        sum(churn_flag) as churned_customers,
        round(avg(churn_flag) * 100, 2) as churn_rate_pct
    from telco_customers
    where internet_service <> 'No'
    group by online_security

    union all

    select
        'TechSupport' as service_name,
        tech_support as service_status,
        count(*) as total_customers,
        sum(churn_flag) as churned_customers,
        round(avg(churn_flag) * 100, 2) as churn_rate_pct
    from telco_customers
    where internet_service <> 'No'
    group by tech_support

    union all

    select
        'OnlineBackup' as service_name,
        online_backup as service_status,
        count(*) as total_customers,
        sum(churn_flag) as churned_customers,
        round(avg(churn_flag) * 100, 2) as churn_rate_pct
    from telco_customers
    where internet_service <> 'No'
    group by online_backup

    union all

    select
        'DeviceProtection' as service_name,
        device_protection as service_status,
        count(*) as total_customers,
        sum(churn_flag) as churned_customers,
        round(avg(churn_flag) * 100, 2) as churn_rate_pct
    from telco_customers
    where internet_service <> 'No'
    group by device_protection
)
select
    service_name,
    service_status,
    total_customers,
    churned_customers,
    churn_rate_pct
from addon_summary
order by
    service_name,
    churn_rate_pct desc;


-- ============================================================================
-- file: 06_Customer_Segmentation.sql
-- purpose: multi-attribute customer risk & lifecycle segmentation
-- ============================================================================

use telecom_churn_db;

with segmented_customers as (
    select
        customer_id,
        tenure_months,
        contract_type,
        internet_service,
        monthly_charges,
        total_charges,
        churn_flag,
        case
            when contract_type = 'Month-to-month' and tenure_months <= 12 then 'High Risk - New Month-to-Month'
            when contract_type = 'Month-to-month' and tenure_months > 12 then 'Moderate-High Risk - Tenured Month-to-Month'
            when tenure_months <= 12 then 'Moderate Risk - New Term Customer'
            when contract_type in ('One year', 'Two year') and tenure_months > 24 then 'Low Risk - Loyal Term Customer'
            else 'Moderate-Low Risk - Standard'
        end as retention_risk_segment
    from telco_customers
)
select
    retention_risk_segment,
    count(*) as customer_count,
    round(count(*) * 100.0 / sum(count(*)) over (), 2) as share_of_base_pct,
    sum(churn_flag) as churned_customers,
    round(sum(churn_flag) * 100.0 / nullif(sum(sum(churn_flag)) over (), 0), 2) as share_of_all_churn_pct,
    round(avg(churn_flag) * 100, 2) as segment_churn_rate_pct,
    round(sum(case when churn_flag = 1 then monthly_charges else 0 end), 2) as churned_mrr
from segmented_customers
group by retention_risk_segment
order by churned_mrr desc;


-- ============================================================================
-- file: 07_Revenue_Analysis.sql
-- purpose: revenue exposure by monthly charge tier, contract, and churn status
-- ============================================================================

use telecom_churn_db;

-- 1. churned vs. active revenue summary
select
    churn_status,
    count(*) as customers,
    round(avg(monthly_charges), 2) as avg_monthly_charge,
    round(sum(monthly_charges), 2) as total_monthly_revenue,
    round(avg(total_charges), 2) as avg_historical_total_charges,
    round(sum(total_charges), 2) as sum_historical_total_charges
from telco_customers
group by churn_status;

-- 2. monthly charge tier exposure & share of churned mrr
with charge_tiers as (
    select
        customer_id,
        churn_flag,
        monthly_charges,
        case
            when monthly_charges < 35 then '1. Low (<$35)'
            when monthly_charges < 70 then '2. Medium ($35-$69.99)'
            when monthly_charges < 90 then '3. High ($70-$89.99)'
            else '4. Premium ($90+)'
        end as monthly_charge_tier
    from telco_customers
)
select
    monthly_charge_tier,
    count(*) as total_customers,
    sum(churn_flag) as churned_customers,
    round(avg(churn_flag) * 100, 2) as churn_rate_pct,
    round(sum(case when churn_flag = 1 then monthly_charges else 0 end), 2) as lost_mrr,
    round(
        sum(case when churn_flag = 1 then monthly_charges else 0 end) * 100.0 /
        nullif(sum(sum(case when churn_flag = 1 then monthly_charges else 0 end)) over (), 0),
        2
    ) as pct_of_total_lost_mrr
from charge_tiers
group by monthly_charge_tier
order by monthly_charge_tier;


-- ============================================================================
-- file: 08_Advanced_Analysis.sql
-- purpose: service add-on depth, window rankings, and pareto mrr exposure
-- ============================================================================

use telecom_churn_db;

-- 1. number of active add-on/bundle services vs. churn
with service_depth as (
    select
        customer_id,
        churn_flag,
        monthly_charges,
        (
            (case when phone_service = 'Yes' then 1 else 0 end) +
            (case when multiple_lines = 'Yes' then 1 else 0 end) +
            (case when internet_service <> 'No' then 1 else 0 end) +
            (case when online_security = 'Yes' then 1 else 0 end) +
            (case when online_backup = 'Yes' then 1 else 0 end) +
            (case when device_protection = 'Yes' then 1 else 0 end) +
            (case when tech_support = 'Yes' then 1 else 0 end) +
            (case when streaming_tv = 'Yes' then 1 else 0 end) +
            (case when streaming_movies = 'Yes' then 1 else 0 end)
        ) as active_services_count
    from telco_customers
)
select
    active_services_count,
    count(*) as customers,
    sum(churn_flag) as churned_customers,
    round(avg(churn_flag) * 100, 2) as churn_rate_pct,
    round(avg(monthly_charges), 2) as avg_monthly_charges
from service_depth
group by active_services_count
order by active_services_count;

-- 2. ranked top contract + internet profiles by churned mrr & cumulative share
with profile_mrr as (
    select
        contract_type,
        internet_service,
        count(*) as total_customers,
        sum(churn_flag) as churned_customers,
        round(avg(churn_flag) * 100, 2) as churn_rate_pct,
        round(sum(case when churn_flag = 1 then monthly_charges else 0 end), 2) as churned_mrr
    from telco_customers
    group by
        contract_type,
        internet_service
)
select
    rank() over (order by churned_mrr desc) as mrr_risk_rank,
    contract_type,
    internet_service,
    total_customers,
    churned_customers,
    churn_rate_pct,
    churned_mrr,
    round(
        sum(churned_mrr) over (
            order by churned_mrr desc
            rows between unbounded preceding and current row
        ) * 100.0 / nullif(sum(churned_mrr) over (), 0),
        2
    ) as cumulative_churned_mrr_pct
from profile_mrr
order by mrr_risk_rank;


-- ============================================================================
-- file: 09_Views.sql
-- purpose: create clean analytical views for power bi directquery / import
-- ============================================================================

use telecom_churn_db;

create or replace view vw_telco_customer_analytics as
select
    customer_id,
    gender,
    senior_citizen,
    partner,
    dependents,
    tenure_months,
    case
        when tenure_months <= 12 then '01. 0-12 Months'
        when tenure_months <= 24 then '02. 13-24 Months'
        when tenure_months <= 48 then '03. 25-48 Months'
        else '04. 49-72 Months'
    end as tenure_band,
    case
        when monthly_charges < 35 then '1. Low (<$35)'
        when monthly_charges < 70 then '2. Medium ($35-$69.99)'
        when monthly_charges < 90 then '3. High ($70-$89.99)'
        else '4. Premium ($90+)'
    end as monthly_charge_tier,
    phone_service,
    multiple_lines,
    internet_service,
    online_security,
    online_backup,
    device_protection,
    tech_support,
    streaming_tv,
    streaming_movies,
    (
        (case when phone_service = 'Yes' then 1 else 0 end) +
        (case when multiple_lines = 'Yes' then 1 else 0 end) +
        (case when internet_service <> 'No' then 1 else 0 end) +
        (case when online_security = 'Yes' then 1 else 0 end) +
        (case when online_backup = 'Yes' then 1 else 0 end) +
        (case when device_protection = 'Yes' then 1 else 0 end) +
        (case when tech_support = 'Yes' then 1 else 0 end) +
        (case when streaming_tv = 'Yes' then 1 else 0 end) +
        (case when streaming_movies = 'Yes' then 1 else 0 end)
    ) as active_services_count,
    contract_type,
    paperless_billing,
    payment_method,
    monthly_charges,
    total_charges,
    churn_status,
    churn_flag,
    case
        when churn_flag = 1 then monthly_charges
        else 0.00
    end as churned_monthly_revenue,
    case
        when contract_type = 'Month-to-month' and tenure_months <= 12 then 'High Risk - New Month-to-Month'
        when contract_type = 'Month-to-month' and tenure_months > 12 then 'Moderate-High Risk - Tenured Month-to-Month'
        when tenure_months <= 12 then 'Moderate Risk - New Term Customer'
        when contract_type in ('One year', 'Two year') and tenure_months > 24 then 'Low Risk - Loyal Term Customer'
        else 'Moderate-Low Risk - Standard'
    end as retention_risk_segment
from telco_customers;

create or replace view vw_churn_segment_summary as
select
    contract_type,
    tenure_band,
    internet_service,
    retention_risk_segment,
    count(*) as total_customers,
    sum(churn_flag) as churned_customers,
    count(*) - sum(churn_flag) as active_customers,
    round(avg(churn_flag) * 100, 2) as churn_rate_pct,
    round(sum(monthly_charges), 2) as total_monthly_revenue,
    round(sum(case when churn_flag = 1 then monthly_charges else 0 end), 2) as churned_monthly_revenue
from vw_telco_customer_analytics
group by
    contract_type,
    tenure_band,
    internet_service,
    retention_risk_segment;