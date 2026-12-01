%% STUDENT PRACTICE - Repeated IMU/FP measurements
% Open AFTER completing the instructor script.
% Same dataset: IMU_FP_Balance_RepeatedMeasures.xlsx

%% TASK 1: Import and inspect
clear; clc; close all;
T = readtable('IMU_FP_Balance_RepeatedMeasures.xlsx','Sheet','Data');
% Q1. How many participants and variables are there?
% YOUR CODE:

%% TASK 2: Missing values and participant pairing
% Q2. Which numeric variables contain missing values?
% Q3. Prepare complete paired observations for Baseline and Fatigued IMU RMS.
% YOUR CODE:

%% TASK 3: Descriptive statistics and normality
% Q4. For IMU Baseline and Fatigued, calculate median and IQR.
% Q5. Make a histogram and a normal Q-Q plot of paired IMU differences.
% Q6. Use lillietest on the differences; interpret p = 0.05 threshold.
% YOUR CODE:

%% TASK 4: Wilcoxon
% Q7. Run a TWO-SIDED Wilcoxon signed-rank test for paired IMU RMS
%     Baseline vs Fatigued. Report n, median change and p-value.
% YOUR CODE:

%% TASK 5: Friedman
% Q8. Test IMU RMS across Baseline, Mild and Fatigued with Friedman.
%     Include only complete participants for all three values.
% YOUR CODE:

%% TASK 6: Spearman
% Q9. Correlate FP Fatigued CoP with the ordinal Fatigued BalanceScore.
% Q10. Give the direction of rho, p-value, and a noncausal interpretation.
% YOUR CODE:

%% TASK 7: Multiple comparisons (optional challenge)
% Q11. If the IMU Friedman result is significant, run three paired
%      signrank comparisons. Explain why adjusting p-values matters.
% YOUR CODE:
