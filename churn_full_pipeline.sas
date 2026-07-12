/* ================================================================
   PROJECT: Customer Churn Prediction in the Telecommunications
            Industry
   COURSE:  ITKM 560 - Foundations in Advanced Business Analytics
   DATASET: IBM Telco Customer Churn (7,043 customers, 21 variables)
   MODELS:  Decision Tree (PROC HPSPLIT) - Primary
            Logistic Regression (PROC LOGISTIC) - Comparison
   ================================================================ */


/* ================================================================
   STAGE 1: SETUP AND DATA IMPORT
   PURPOSE: Load the raw CSV into SAS and verify it imported
            correctly before any further work.
   ================================================================ */

LIBNAME churn '/home/u64474167';

PROC IMPORT DATAFILE='/home/u64474167/Telco-Customer-Churn.csv'
    OUT=churn.raw
    DBMS=CSV
    REPLACE;
    GETNAMES=YES;
RUN;

PROC CONTENTS DATA=churn.raw; RUN;
PROC PRINT DATA=churn.raw (OBS=10); RUN;
PROC MEANS DATA=churn.raw N MEAN STD MIN MAX; RUN;


/* ================================================================
   STAGE 2: EXPLORE (EDA)
   PURPOSE: Understand distributions and the target's class
            balance before cleaning or modeling.
   ================================================================ */

PROC FREQ DATA=churn.raw;
    TABLES Churn Contract InternetService PaymentMethod;
RUN;

PROC MEANS DATA=churn.raw N NMISS MEAN STD MIN MAX;
    VAR tenure MonthlyCharges TotalCharges;
RUN;


/* ================================================================
   STAGE 3: DATA CLEANING
   PURPOSE: (1) Drop the 11 zero-tenure customers with missing
                TotalCharges - they have no billing history and
                cannot have churned yet.
            (2) Recode SeniorCitizen from 0/1 to No/Yes for
                consistency with the other binary variables.
   INPUT:   churn.raw (7043 obs)
   OUTPUT:  churn.clean (7032 obs expected)
   ================================================================ */

DATA churn.clean;
    SET churn.raw;

    /* Drop the 11 rows where TotalCharges is missing (tenure = 0) */
    IF TotalCharges = . THEN DELETE;

    /* Recode SeniorCitizen: 0 -> 'No', 1 -> 'Yes' */
    LENGTH SeniorCitizen_Label $3;
    IF SeniorCitizen = 0 THEN SeniorCitizen_Label = 'No';
    ELSE IF SeniorCitizen = 1 THEN SeniorCitizen_Label = 'Yes';

    DROP SeniorCitizen;
    RENAME SeniorCitizen_Label = SeniorCitizen;
RUN;

PROC CONTENTS DATA=churn.clean; RUN;
PROC FREQ DATA=churn.clean;
    TABLES SeniorCitizen Churn;
RUN;
PROC MEANS DATA=churn.clean N NMISS;
    VAR TotalCharges;
RUN;


/* ================================================================
   STAGE 4: TRAIN/TEST SPLIT
   PURPOSE: Partition churn.clean into a 70% training set and a
            30% test set, stratified on Churn so both sets
            preserve the same ~26.6% churn rate.
   INPUT:   churn.clean (7032 obs)
   OUTPUT:  churn.train, churn.test
   ================================================================ */

PROC SORT DATA=churn.clean;
    BY Churn;
RUN;

PROC SURVEYSELECT DATA=churn.clean
    OUT=churn.split
    SEED=12345
    SAMPRATE=0.7
    OUTALL
    METHOD=SRS;
    STRATA Churn;
RUN;

DATA churn.train churn.test;
    SET churn.split;
    IF Selected = 1 THEN OUTPUT churn.train;
    ELSE OUTPUT churn.test;
RUN;

PROC FREQ DATA=churn.train;
    TABLES Churn;
    TITLE 'Training Set Churn Distribution';
RUN;

PROC FREQ DATA=churn.test;
    TABLES Churn;
    TITLE 'Test Set Churn Distribution';
RUN;
TITLE;


/* ================================================================
   STAGE 5a: MODEL - DECISION TREE (PRIMARY MODEL)
   PURPOSE: Train a decision tree to predict Churn using the
            training set. TARGET = Churn. Predictors = all
            variables except customerID (identifier) and Churn.
   ================================================================ */

PROC HPSPLIT DATA=churn.train
    SEED=12345;
    CLASS Churn gender SeniorCitizen Partner Dependents PhoneService
          MultipleLines InternetService OnlineSecurity OnlineBackup
          DeviceProtection TechSupport StreamingTV StreamingMovies
          Contract PaperlessBilling PaymentMethod;

    MODEL Churn(EVENT='Yes') = gender SeniorCitizen Partner Dependents
          tenure PhoneService MultipleLines InternetService OnlineSecurity
          OnlineBackup DeviceProtection TechSupport StreamingTV
          StreamingMovies Contract PaperlessBilling PaymentMethod
          MonthlyCharges TotalCharges;

    PRUNE COSTCOMPLEXITY;

    CODE FILE='/home/u64474167/tree_scoring.sas';
RUN;


/* ================================================================
   STAGE 5b: MODEL - LOGISTIC REGRESSION (COMPARISON MODEL)
   PURPOSE: Fit a logistic regression on the same training set
            to compare against the decision tree's performance.
   ================================================================ */

PROC LOGISTIC DATA=churn.train;
    CLASS gender (REF='Male') SeniorCitizen (REF='No') Partner (REF='No')
          Dependents (REF='No') PhoneService (REF='No')
          MultipleLines (REF='No') InternetService (REF='No')
          OnlineSecurity (REF='No') OnlineBackup (REF='No')
          DeviceProtection (REF='No') TechSupport (REF='No')
          StreamingTV (REF='No') StreamingMovies (REF='No')
          Contract (REF='Month-to-month') PaperlessBilling (REF='No')
          PaymentMethod (REF='Mailed check')
          / PARAM=REF;

    MODEL Churn(EVENT='Yes') = gender SeniorCitizen Partner Dependents
          tenure PhoneService MultipleLines InternetService OnlineSecurity
          OnlineBackup DeviceProtection TechSupport StreamingTV
          StreamingMovies Contract PaperlessBilling PaymentMethod
          MonthlyCharges TotalCharges;

    OUTPUT OUT=churn.logistic_train_scored PREDICTED=PredProb;

    /* Score the held-out test set using this trained model */
    SCORE DATA=churn.test OUT=churn.logistic_test_scored;
RUN;


/* ================================================================
   STAGE 6: EVALUATE - SCORE BOTH MODELS ON THE TEST SET
   PURPOSE: Apply both trained models to churn.test (data neither
            model has seen) and compare performance head-to-head.
   ================================================================ */

/* ---- Decision Tree: apply the saved scoring logic to the test set ---- */
DATA churn.tree_test_scored;
    SET churn.test;
    %INCLUDE '/home/u64474167/tree_scoring.sas';
RUN;

DATA churn.tree_test_class;
    SET churn.tree_test_scored;
    LENGTH Predicted $3;
    IF P_ChurnYes >= 0.5 THEN Predicted = 'Yes';
    ELSE Predicted = 'No';
RUN;

PROC FREQ DATA=churn.tree_test_class;
    TABLES Churn * Predicted / NOROW NOCOL NOPERCENT;
    TITLE 'Decision Tree - Test Set Confusion Matrix (0.5 cutoff)';
RUN;
TITLE;

/* ---- Logistic Regression: use the P_Yes probability column ---- */
DATA churn.logistic_test_class;
    SET churn.logistic_test_scored;
    LENGTH Predicted $3;
    IF P_Yes >= 0.5 THEN Predicted = 'Yes';
    ELSE Predicted = 'No';
RUN;

PROC FREQ DATA=churn.logistic_test_class;
    TABLES Churn * Predicted / NOROW NOCOL NOPERCENT;
    TITLE 'Logistic Regression - Test Set Confusion Matrix (0.5 cutoff)';
RUN;
TITLE;

/* Cross-check against SAS's own built-in classification (I_Churn) */
PROC FREQ DATA=churn.logistic_test_scored;
    TABLES Churn * I_Churn / NOROW NOCOL NOPERCENT;
    TITLE 'Logistic Regression - Test Set Confusion Matrix (SAS built-in I_Churn)';
RUN;
TITLE;

/* ================================================================
   END OF PIPELINE
   RESULTS SUMMARY (from last run):
   Decision Tree   - Test Accuracy: 80.13%  Sensitivity: 58.93%
   Logistic Reg.   - Test Accuracy: 80.36%  Sensitivity: 56.61%
   Decision Tree selected as primary model: higher recall on
   churners, which matters most for retention targeting, and
   fully interpretable tree structure for the business narrative.
   ================================================================ */
