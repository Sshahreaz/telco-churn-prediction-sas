
A predictive analytics project built in SAS Studio for ITKM 560 — Foundations in Advanced Business Analytics (M.S. Analytics and Systems, University of Bridgeport). The project predicts which telecom customers are likely to churn (cancel service) using a decision tree as the primary model and logistic regression as a comparison model.

Project Overview

Customer churn — customers leaving for a competitor — is one of the most expensive problems a subscription-based business faces. Acquiring a new customer typically costs far more than retaining an existing one, so identifying at-risk customers before they leave has direct business value. This project builds and validates a predictive model that scores telecom customers by churn risk, using real customer data.

Dataset


Source: IBM Telco Customer Churn dataset
Size: 7,043 customers, 21 variables (7,032 after cleaning)
Target variable: Churn (Yes/No) — 26.6% of customers churned
Predictors: Demographics (gender, senior citizen status, partner, dependents), account information (tenure, contract type, payment method, billing), and services subscribed (phone, internet, streaming, security add-ons)


Methodology

The pipeline follows a standard predictive analytics workflow, implemented entirely in SAS:


Import & Explore — Load the raw CSV, inspect structure and distributions.
Clean — Removed 11 customers with missing TotalCharges (zero-tenure customers with no billing history yet); recoded SeniorCitizen from 0/1 to No/Yes for consistency.
Split — Stratified 70/30 train/test split (PROC SURVEYSELECT) preserving the 26.6% churn rate in both sets, to ensure a fair, representative evaluation.
Model

Decision Tree (PROC HPSPLIT, primary model) — entropy-based splitting with cost-complexity pruning (331 leaves pruned down to 12), chosen for full interpretability and because it is the atomic building block of ensemble methods like random forests.
Logistic Regression (PROC LOGISTIC, comparison model) — provides odds ratios for a complementary statistical read on driver significance.



Evaluate — Scored both models against the held-out test set.
Validate — Checked for overfitting via train/test performance comparison and 5-fold cross-validation.


Key Findings

Contract type is the dominant driver of churn, far outweighing every other variable:

VariableRelative Importance (Tree)Contract1.0000InternetService0.5570tenure0.5563TechSupport0.2529PaymentMethod0.2032

From the logistic regression odds ratios:


Two-year contract customers have 77% lower odds of churning than month-to-month customers.
One-year contract customers have 47% lower odds.
Each additional month of tenure reduces churn odds by roughly 6%.
Electronic check payers have 54% higher odds of churning than mailed-check payers.


Model Performance (Test Set, n = 2,108)

MetricDecision Tree (Primary)Logistic RegressionAccuracy80.13%80.36%Sensitivity (recall on churners)58.93%56.61%Specificity87.79%89.08%AUC0.81640.850

The decision tree was selected as the primary model for its higher recall on churners — the metric that matters most for a retention team, since missing an at-risk customer is typically costlier than a false alarm — and for its fully interpretable, presentable structure.

Overfitting Validation


Train vs. test comparison: Accuracy gap of 0.70 points, sensitivity gap of 1.18 points — no evidence of overfitting.
5-fold cross-validation: Misclassification rate ranged 18.88%–22.80% across folds (avg. 20.93%, SE 1.34%), confirming stable, consistent performance independent of any single data split.


Business Recommendation

Contract type and tenure should be used as risk indicators to prioritize retention outreach, not as levers to force behavior — customers who choose long contracts already tend to be more loyal (a selection effect), so mandating contracts would not necessarily reduce underlying dissatisfaction. Instead, the model can be used to flag the highest-risk segment (month-to-month, low-tenure, certain billing behaviors) for proactive retention efforts such as loyalty incentives, contract-upgrade offers, or support outreach.

Repository Contents


churn_full_pipeline.sas — Complete SAS program: import, cleaning, train/test split, both models, evaluation, and validation.


Tools


SAS Studio (SAS OnDemand for Academics)
Procedures: PROC IMPORT, PROC CONTENTS, PROC FREQ, PROC MEANS, PROC SURVEYSELECT, PROC HPSPLIT, PROC LOGISTIC
