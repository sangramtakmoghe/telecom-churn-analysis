# Telecom Customer Churn Analysis

An end-to-end analytics project on the IBM Telco customer churn dataset: data cleaned in **Excel**, validated, segmented and analysed in **MySQL**, and presented in a 3-page dark-theme **Power BI** dashboard that shows who is leaving, why, and how much monthly revenue is at stake.

**Tools:** Excel · MySQL 8 (CTEs, window functions, views) · Power BI (data model, DAX)

---

## Business Questions

1. How many customers churn, and which customer groups churn the most?
2. Which contract, tenure, payment, internet and add-on patterns separate churners from loyal customers?
3. Where does the lost monthly revenue (MRR) concentrate, and what should the business test to reduce it?

## Dashboard Preview

| Page 1: Executive Churn Overview | Page 2: Churn Drivers | Page 3: Revenue Risk & Retention Strategy |
|---|---|---|
| ![Page 1](screenshots/page1_executive_overview.png) | ![Page 2](screenshots/page2_churn_drivers.png) | ![Page 3](screenshots/page3_revenue_risk.png) |

Scope: 7,043 subscribers in a cross-sectional snapshot. **MRR = monthly charges.** "Churned MRR exposure" is the monthly revenue of customers who have already left.

## Key Findings

| Metric | Result |
|---|---|
| Total customers | 7,043 |
| Churn rate | 26.54% (retention 73.46%) |
| Churned MRR exposure | $139.1K per month (avg $74.44 per churned customer) |
| Month-to-month contracts | 55% of customers but 88.55% of all churn |
| Churn by contract | Month-to-month 42.7% · One year 11.3% · Two year 2.8% |
| Churn by tenure | 47.4% in months 0-12, falling to 9.5% beyond 4 years |
| Churn by payment method | Electronic check 45.3%, against 15-19% for the other methods |
| Churn by internet service | Fiber optic 41.9% · DSL 19.0% · No internet 7.4% |
| Highest-risk segment | Month-to-month fiber: 54.6% churn, 72.2% of all lost MRR |
| New month-to-month customers | 1,994 customers, 51.35% churn, against 6.88% for loyal term customers |
| Active MRR still at risk | $84.7K from 966 active month-to-month fiber customers |
| Lost MRR by charge tier | High ($70-$89.99) and Premium ($90+) tiers account for $112.98K of the $139.13K |

Customers with online security churn at 14.6% against 41.8% without it (internet customers only). This is an association, not proof that the add-on reduces churn.

## Recommended Actions (hypotheses to test, not costed)

1. **Convert new month-to-month customers:** offer a contract incentive at Day 60 and Day 180. Metric: month-to-month to 1-year conversion rate.
2. **Fix month-to-month fiber:** test a price lock and a service-quality review. Metric: churn rate of that segment.
3. **Attach security and support:** trial add-ons for new internet customers with a control group. Metric: day-90 attach rate.

## Project Workflow

**1. Excel: data preparation**
- Standardised the Senior Citizen field from 0/1 to No/Yes.
- Handled the blank `TotalCharges` values for customers with zero tenure (set to 0).
- Produced the cleaned CSV used for loading into MySQL.

**2. MySQL: validation, analysis and views** (`sql/telecom_churn_analysis.sql`)
- `01` Created the `telecom_churn_db` database, a staging table and a typed analytical table with a primary key, check constraints and indexes.
- `02` Data quality checks: row counts, duplicate IDs, nulls, numeric ranges, zero-tenure billing, and dependency checks between phone/internet services and add-ons.
- `03` Cleaning and load into the analytical table (trimmed text, standardised flags, created `churn_flag`).
- `04` Exploratory analysis: overall churn, gender and senior citizen, household structure, contract and payment profiles.
- `05` Churn analysis: tenure bands, contract by internet service, add-on comparison.
- `06` Customer risk segmentation with a CASE-based `retention_risk_segment`.
- `07` Revenue analysis: churned vs active revenue and monthly charge tiers with share of lost MRR.
- `08` Advanced analysis: churn by number of active services, and a ranked Pareto of lost MRR by contract and internet profile using window functions (`RANK`, cumulative `SUM() OVER`).
- `09` Views for Power BI: `vw_telco_customer_analytics` (customer level) and `vw_churn_segment_summary` (segment level).

**3. Power BI: model and dashboard** (`powerbi/telecom_customer_churn.pbix`)
- Connected to the MySQL views and built DAX measures for churn rate, retention rate, churned MRR exposure and segment MRR metrics.
- Built a 3-page report with slicers for contract type, internet service, tenure and senior citizen.

## Repository Structure

```
telecom-churn-analysis/
├── README.md
├── sql/
│   └── telecom_churn_analysis.sql
├── powerbi/
│   └── telecom_customer_churn.pbix
└── screenshots/
    ├── page1_executive_overview.png
    ├── page2_churn_drivers.png
    └── page3_revenue_risk.png
```

## How to Reproduce

1. Download the dataset from Kaggle: https://www.kaggle.com/datasets/blastchar/telco-customer-churn
2. Apply the cleaning steps above to produce the cleaned CSV.
3. Load the CSV into the staging table and run `sql/telecom_churn_analysis.sql` in order (MySQL 8.0+).
4. Open `powerbi/telecom_customer_churn.pbix`, point the data source to your MySQL server and the `telecom_churn_db` database, and refresh.

## Limitations

- The data is a **cross-sectional snapshot** of a public sample dataset, so it shows who has churned, not when they left, and it supports no forecasting.
- MRR figures are based on current monthly charges and describe revenue already lost, not a prediction of future loss.
- Relationships such as "online security vs churn" are associations. They do not show cause and effect.
- The recommendations are hypotheses that need testing, and their cost has not been estimated.

## Data Source

[Telco Customer Churn](https://www.kaggle.com/datasets/blastchar/telco-customer-churn) (IBM sample dataset, available on Kaggle). The data is not included in this repository; please download it from the source and check its license terms.

## Author

**Sangram Takmoghe**
[LinkedIn](https://www.linkedin.com/in/sangramtakmoghe/)
