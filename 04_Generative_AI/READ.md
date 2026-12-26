

# Generative AI and Workflow Automation

## Project Overview

This section demonstrates the application of Generative AI, prompt engineering and Python automation to support Medicare claims analysis and provider audit review.

The objective is to improve audit reporting efficiency, identify potential billing anomalies and support evidence-based decision-making.

## Tools and Technologies

- ChatGPT
- Generative AI
- Prompt Engineering
- Python
- MySQL
- Microsoft Excel
- Microsoft Word

## Task A: Prompt Engineering

### A1. Provider Audit Brief

Developed and evaluated three prompting techniques:

- Zero-shot prompting
- Role-based prompting
- Few-shot prompting

The prompts were designed to generate structured provider audit briefs using aggregated provider-level statistics and billing risk indicators.

### A2. Diagnosis Code Explainer

Used Generative AI to interpret admitting diagnosis and diagnosis-related group codes, with an emphasis on verification and accuracy.

### A3. Text-to-SQL Generation

Applied Generative AI to generate SQL queries from business questions and compared query results with existing SQL analysis.

## Task B: Workflow Automation

The Python automation workflow is designed to process healthcare claims data, calculate provider risk indicators and generate a structured audit watchlist.

### Billing Risk Indicators

- F1: Outpatient claims during an inpatient stay.
- F2: Overlapping inpatient admissions.
- F3: Zero-reimbursement claims.
- F4: Unusually high average inpatient reimbursement.
- F5: Elevated 30-day readmission rate.
- F6: Attending physicians associated with multiple providers.

Provider risk scores are calculated based on the number of applicable billing risk indicators.

## Deliverables

- Prompt Engineering Excel Workbook
- Workflow Automation Documentation
- Provider Audit Brief Comparison
- Diagnosis Code Verification Results
- Text-to-SQL Validation Results

## Data Privacy and Responsible AI

Only appropriate aggregated information should be shared with Generative AI tools. Sensitive patient-level information and personal identifiers must be protected.

All AI-generated findings require verification against the original analytical results.

## Business Impact

The workflow supports efficient audit prioritization, standardized reporting and targeted investigation of potential billing anomalies.

Billing risk indicators are screening signals and do not constitute proof of fraud.
