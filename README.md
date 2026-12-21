# Fraud Risk Analytics

Where is card fraud concentrated across merchants, and which simple rules catch the most of it with the fewest false alarms?

**[View the interactive dashboard](https://public.tableau.com/views/MerchantCardFraudRisk/MerchantCardFraudRisk)**

![Dashboard](Merchant%20Card%20Fraud%20Risk.png)

> All data in this project is **simulated**. The results do not describe real cardholders or merchants.

## Data and tools

- **Data:** `fraudTrain.csv` from [Credit Card Transactions Fraud Detection Dataset](https://www.kaggle.com/datasets/kartik2112/fraud-detection) on Kaggle
- **Size:** 1,296,675 transactions, January 2019 to June 2020
- **Tools:** PySpark (Google Colab), BigQuery SQL, Tableau Public

## Method

1. **Checked quality:** no missing values or duplicate transaction IDs.
2. **Prepared data with PySpark:** added age, hour, weekday, month, each card's earlier average amount and its transaction count in the previous 24 hours. Card features use past transactions only.
3. **Reduced personal data:** names, address details and card numbers were left out of the analysis table, and date of birth was replaced with age.
4. **Analysed with BigQuery SQL:** categories, merchants, time, amount, age and state.
5. **Tested risk rules:** compared rules on 2019 and 2020 data separately.

## Findings

Overall there were 7,506 fraudulent transactions (0.58%), worth $3,988,089.

| Finding | Evidence |
|---|---|
| Three categories drive most losses | `shopping_net`, `shopping_pos` and `misc_net`: 21% of transactions, 80% of fraud value |
| Fraud is concentrated at night | 10 pm to 3:59 am: 23.5% of transactions, 84.8% of fraud cases |
| High amounts are risky | $200 or more: 4.8% of transactions, 76% of fraud cases |
| Risk is spread across merchants | The top 20 merchants hold about 20% of fraud value |
| Some fraud is very small | `gas_transport`: 618 cases but only $7,594 |

## Risk rules

| Rule | Condition |
|---|---|
| R1 | Amount of $200 or more |
| R2 | 10 pm to 3:59 am in `shopping_net`, `shopping_pos`, `misc_net` or `grocery_pos` |
| R3 | Amount at least 3 times the card's earlier average |
| R4 | 5 or more earlier transactions in the previous 24 hours |

A transaction is flagged when **at least three rules** match.

| Period | Capture rate | Precision |
|---|---|---|
| 2019 (selection) | 59.6% | 17.9% |
| 2020 (test) | 61.8% | 23.3% |

In the 2020 data this flagged 6,075 transactions: 1,413 frauds and 4,662 false alarms. Using R1 alone captured more fraud (77.3%) but raised 16,138 false alarms.

## Recommendation

Send transactions matching three or more rules for extra verification, and monitor online shopping and night-time activity closely. Do not rely on blocking individual merchants.

## Limitations

- The data is simulated, so patterns are likely cleaner than in real transactions.
- Exploratory queries used both years, so the 2020 test is not fully blind.
- Capture rate counts fraud cases, not money saved.
- R4 performed poorly (0.9% precision) and should be redesigned or removed.
- The rules were not weighted by the cost of missed fraud or false alarms.

## Files

- `Fraud_Risk_Analytics.ipynb`: PySpark checks and data preparation
- `analysis.sql`: BigQuery analysis and rule testing
- `dashboard.png`: dashboard snapshot
