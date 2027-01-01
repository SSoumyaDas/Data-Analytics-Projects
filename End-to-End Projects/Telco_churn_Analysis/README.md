# Why are telecom customers leaving?

An end-to-end churn analysis of 7,043 telecom customers using PostgreSQL, Python and Power BI.

![Dashboard](Dashboard.png)

## 1. Business requirement
*A self-defined brief for this portfolio project.*

**Problem:** About one in four customers has left. The business needs to know which customers are most at risk and where to act first.

**Audience:** Customer retention and marketing managers.

**Questions**
1. What is the overall churn rate?
2. How does churn differ by contract type, tenure and internet service?
3. Which customer segment is most at risk?
4. Do customers who leave pay more?

**KPIs:** total customers, churned customers, churn %, monthly charges.

## 2. Data
Source: [Telco Customer Churn](https://www.kaggle.com/datasets/blastchar/telco-customer-churn), one row per customer.

## 3. Project flow
CSV → PostgreSQL (load, check, clean, analyse) → Python (explore) → Power BI (dashboard) → recommendations

## 4. SQL
All queries are in [telco_churn_analysis.sql](telco_churn_analysis.sql).

- Checked 7,043 rows and 7,043 unique customers.
- Found 11 blank total charges, all with zero tenure, and set them to 0.
- Created the `customers_clean` view with a `churn_flag` column (1 = left).
- Compared churn by contract, tenure group, internet service and their combinations.

## 5. Python
Notebook: [telco_churn_analysis.ipynb](telco_churn_analysis.ipynb) (pandas, matplotlib).

- Loaded the clean data and checked for missing values.
- Compared monthly charges of leavers and stayers with a box plot.
- Leavers had a higher median charge overall (about 80 against 64).
- Within each internet service, the pattern reversed or nearly disappeared (Simpson's paradox):

| Internet service | Stayed (median) | Left (median) |
|---|---|---|
| DSL | 59.75 | 49.25 |
| Fiber optic | 94.80 | 87.55 |
| No internet | 20.15 | 20.00 |

## 6. Power BI
Loaded `customers_clean` and built:
- Measures: Total Customers, Churn %, Churned Customers
- A Tenure Group column
- Three KPI cards and three charts (contract, tenure, internet service by contract)

## 7. Key findings
- 26.5% of customers churned (1,869 of 7,043).
- Month-to-month churn was 42.7%, against 11.3% (one year) and 2.8% (two year).
- First-year churn was 47.4%, falling to 9.5% after four years.
- Fiber optic churn was 41.9%, against 19.0% for DSL and 7.4% without internet.
- Month-to-month fiber customers churned at 54.6%. They are 30% of customers but 62% of those who left.

## 8. Recommendations
- Target month-to-month fiber customers first.
- Test an offer that encourages longer contracts.
- Improve onboarding and check in during the first year.
- Investigate fiber pricing and service quality.

## 9. Limitations
- These are associations and do not prove cause.
- The data is a single snapshot, so trends over time cannot be measured.
- Other factors, such as add-on services and payment method, were not analysed in depth.
