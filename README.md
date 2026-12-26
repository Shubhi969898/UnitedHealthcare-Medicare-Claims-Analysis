
# UnitedHealthcare – Medicare Claims Analysis

## Project Overview

This end-to-end healthcare analytics capstone project focuses on analyzing Medicare claims to understand healthcare expenditure, patient cost drivers, inpatient care, provider performance, physician networks and potential billing anomalies.

The project combines SQL, Power BI, Python and Generative AI to transform healthcare claims data into actionable business and audit insights.

## Business Objectives

- Analyze inpatient and outpatient claims.
- Identify major healthcare expenditure and cost drivers.
- Evaluate patient demographics and chronic conditions.
- Assess provider and physician billing patterns.
- Identify potential billing anomalies and high-risk providers.
- Develop interactive dashboards for business and audit teams.
- Automate provider audit watchlist reporting.

## Tools and Technologies

- MySQL Workbench – SQL analysis
- Power BI Desktop – Interactive dashboards and DAX
- Python – Data cleaning and exploratory data analysis
- Pandas, NumPy, Matplotlib and Seaborn
- Jupyter Notebook
- Microsoft Excel
- Generative AI – Prompt engineering and audit reporting
- GitHub – Project documentation and version control

## Project Architecture

```mermaid
flowchart TD
    A[Medicare Claims Dataset] --> B[SQL Analysis]
    A --> C[Python Data Cleaning and EDA]
    B --> D[Power BI Dashboards]
    C --> D
    B --> E[Generative AI and Automation]
    C --> E
    D --> F[Business Insights and Recommendations]
    E --> F
```


## Dataset Overview

The project uses four primary healthcare data tables:

- Beneficiary Data
- Provider Data
- Inpatient Claims
- Outpatient Claims

The analysis covers claims, reimbursement amounts, patient characteristics, chronic conditions, providers and physician billing information.

## Part 1: SQL Analysis

Performed healthcare claims analysis using MySQL, including:

- Claims and reimbursement analysis
- Inpatient and outpatient comparisons
- Patient cost analysis
- Provider performance evaluation
- Hospital readmission analysis
- Physician billing patterns
- Billing anomaly detection
- Provider risk scoring

[View SQL Analysis](./01_SQL_Analysis/)

## Part 2: Power BI Interactive Dashboard

Developed a six-page interactive Power BI dashboard using data modeling, Power Query, DAX measures, slicers and drill-through functionality.

### Dashboard Pages

1. Claims Overview
2. Patient Profile and Cost Drivers
3. Inpatient Care
4. Provider Performance
5. Physician Network
6. Billing Anomalies and Audit Watchlist

[View Power BI Project](./02_Power_BI_Dashboard/)

[View Dashboard Screenshots](./05_Dashboard_Screenshots/)

## Power BI Dashboard Gallery

### 1. Claims Overview

![Claims_Overview](./05_Dashboard_Screenshots/Claims_Overview.png)

### 2. Patient Profile and Cost Drivers

![Patient_Profile](./05_Dashboard_Screenshots/Patient_Profile.png)

### 3. Inpatient Care

![Inpatient_Care](./05_Dashboard_Screenshots/Inpatient_Care.png)

### 4. Provider Performance

![Provider_Performance](./05_Dashboard_Screenshots/Provider_Performance.png)

### 5. Physician Network

![Physician_Network](./05_Dashboard_Screenshots/Physician_network.png)

### 6. Billing Anomalies and Audit Watchlist

![Billing_Anomalies](./05_Dashboard_Screenshots/Billing_Anomalies_and_Audit_Watchlist.png)


## Part 3: Python Exploratory Data Analysis

Conducted exploratory data analysis using Python and Jupyter Notebook.

Key activities included:

- Data loading and integration
- Data quality assessment
- Missing value analysis
- Data cleaning and transformation
- Feature engineering
- Statistical and hypothesis analysis
- Data visualization
- Business insight generation

[View Python EDA](./03_Python_EDA/)

## Part 4: Generative AI and Workflow Automation

Applied Generative AI and Python automation to support healthcare claims review.

### Task A: Prompt Engineering

- Provider audit brief generation
- Zero-shot, role-based and few-shot prompting
- Diagnosis and DRG code interpretation
- Text-to-SQL generation and validation

### Task B: Workflow Automation

Developed a Python-based audit watchlist workflow to identify potential billing anomalies, calculate provider risk scores and generate audit reports.

[View Generative AI Project](./04_Generative_AI/)


## Python Automation Deliverables

The Python automation workflow processes cleaned Medicare claims data, evaluates six billing risk indicators, calculates provider risk scores and generates audit reports.

- [Python Automation Script](./audit_watchlist.py)
- [Provider Audit Watchlist](./audit_watchlist.csv)
- [Audit Summary Report](./audit_summary.txt)

### Billing Risk Indicators Visualization

![Billing Risk Indicators](./flags_by_type.png)

### How to Run the Automation

Run the following command using the cleaned claims dataset:

```bash
python audit_watchlist.py claims_clean.csv --output-dir audit_outputs
```

The workflow generates a provider audit watchlist, summary report and billing risk indicator visualization.


## Part 5: Leadership Insights and Recommendations

Prepared an executive-level report summarizing key analytical findings, healthcare expenditure patterns, provider billing risks, strategic recommendations and an implementation roadmap for leadership.

[View Leadership Insights Report](./06_Leadership_Insights/)

## Business Recommendations

- Prioritize providers with multiple billing risk indicators for further review.
- Monitor unusual reimbursement and readmission patterns.
- Strengthen claims validation and billing controls.
- Analyze chronic conditions associated with higher healthcare expenditure.
- Automate recurring audit reports and provider monitoring.

Risk flags indicate potential anomalies requiring investigation and do not establish fraud.

## Data Privacy

This project is intended for educational and analytical purposes. Sensitive patient-level information and personal identifiers are excluded from the publicly shared deliverables.

## Conclusion

This project demonstrates an end-to-end data analytics workflow, combining data extraction, cleaning, analysis, visualization, business intelligence and AI-powered workflow automation to support healthcare decision-making.



Data Analytics | SQL | Power BI | Python | Generative AI

