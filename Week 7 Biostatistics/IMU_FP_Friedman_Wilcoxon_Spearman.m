%% BIOMEDICAL BIOSTATISTICS LAB: FRIEDMAN, WILCOXON, SPEARMAN
% Synthetic data: 36 participants tested at 3 fatigue stages.
% FP = force plate: center-of-pressure (CoP) path length over 30 seconds.
% IMU = inertial measurement unit: trunk angular velocity RMS.
% Each participant contributes REPEATED (paired) observations.
%
% Teaching flow: IMPORT -> CHECK -> CLEAN -> DESCRIBE -> PLOT -> NORMALITY
% -> CHOOSE TEST -> FRIEDMAN -> WILCOXON -> HOLM POST-HOC -> SPEARMAN
% -> INTERPRET -> SAVE.
%
% Requirements: MATLAB + Statistics and Machine Learning Toolbox.
% Put IMU_FP_Balance_RepeatedMeasures.xlsx in the current MATLAB folder.
% Run ONE SECTION at a time with Ctrl+Enter.

%% 0. Start a fresh analysis
clear;
clc;
close all;
alpha = 0.05;  % Significance level, selected before looking at p-values

%% 1. Import the dataset (one row = one participant)
filename = 'IMU_FP_Balance_RepeatedMeasures.xlsx';
if ~isfile(filename)
    error('Dataset not found. Save %s in the MATLAB Current Folder.', filename);
end
T = readtable(filename,'Sheet','Data');
disp('FIRST ROWS OF THE DATASET:');
head(T)
fprintf('Number of participants: %d\n', height(T));
fprintf('Number of columns: %d\n', width(T));

%% 2. Identify measurement scales and study design
% SubjectID: nominal identifier (NOT a measurement)
% Age_years: ratio-scale numerical variable
% FP_CoP_*_mm: ratio-scale numerical variable (large = more sway)
% IMU_RMS_*_dps: ratio-scale numerical variable (large = more movement)
% BalanceScore_*: ordinal 1-5 rating (large = better balance)
%
% Repeated measures: Baseline, Mild fatigue, Fatigued are SAME people.
% Therefore, independent-group tests like ranksum/kruskalwallis are NOT
% the right tests for comparing these three conditions.

disp('VARIABLE NAMES:');
disp(T.Properties.VariableNames');
uniqueIDs = numel(unique(T.SubjectID));
fprintf('Unique participant IDs = %d (should equal number of rows).\n',uniqueIDs);

%% 3. Check missing values BEFORE analyzing
% In the spreadsheet, intentionally blank numeric cells become NaN.
missingMap = ismissing(T);
missingByColumn = sum(missingMap, 1);
missingTable = table(string(T.Properties.VariableNames(:)), ...
    missingByColumn(:), 'VariableNames',{'Variable','MissingCount'});
disp('MISSING OBSERVATIONS BY VARIABLE:');
disp(missingTable);

% Build the force-plate matrix: subjects (rows) x conditions (columns).
fp3 = [T.FP_CoP_Baseline_mm, T.FP_CoP_Mild_mm, T.FP_CoP_Fatigued_mm];

% Friedman needs all three observations for a participant.
completeFP = all(~isnan(fp3),2);
fpComplete = fp3(completeFP,:);
fprintf('Friedman complete cases: %d of %d subjects.\n', ...
    size(fpComplete,1),size(fp3,1));

% For a paired TWO-condition comparison, keep subjects with BOTH values.
pairedOK = ~isnan(T.FP_CoP_Baseline_mm) & ...
           ~isnan(T.FP_CoP_Fatigued_mm);
beforeFP = T.FP_CoP_Baseline_mm(pairedOK);
afterFP = T.FP_CoP_Fatigued_mm(pairedOK);
pairedDifference = afterFP - beforeFP;  % positive = MORE sway after fatigue
fprintf('Paired Baseline/Fatigued cases: %d.\n',numel(beforeFP));
% Never replace blanks with zero or delete individual unpaired cells.

%% 4. Describe the force-plate outcome before testing
% For skewed data, medians and interquartile ranges are useful summaries.
stageNames = {'Baseline';'Mild fatigue';'Fatigued'};
medians = zeros(3,1); q1 = zeros(3,1); q3 = zeros(3,1);
for j = 1:3
    medians(j) = median(fpComplete(:,j));
    quartiles = prctile(fpComplete(:,j),[25 75]);
    q1(j) = quartiles(1);
    q3(j) = quartiles(2);
end
summaryTable = table(string(stageNames), medians, q1, q3, q3-q1, ...
    'VariableNames',{'Condition','Median_mm','Q1_mm','Q3_mm','IQR_mm'});
disp('FP CoP PATH LENGTH: MEDIAN AND IQR (SAME COMPLETE CASES)');
disp(summaryTable);

%% 5. Plot FIRST: distributions, spread, and repeated individual changes
figure('Name','1 - Distribution of CoP path');
histogram(T.FP_CoP_Fatigued_mm,'NumBins',9);
xlabel('FP CoP path length after fatigue (mm)');
ylabel('Number of participants');
title('Distribution before choosing a statistical test');
grid on;

figure('Name','2 - Paired differences');
histogram(pairedDifference,'NumBins',9);
xlabel('Fatigued minus Baseline CoP path (mm)');
ylabel('Number of participants');
title('Distribution of the paired DIFFERENCES');
grid on;

figure('Name','3 - Q-Q plot of differences');
qqplot(pairedDifference);
title('Normal Q-Q plot: paired differences');

figure('Name','4 - Three repeated conditions');
plot(1:3,fpComplete','-o','LineWidth',0.65,'MarkerSize',3);
xlim([0.8 3.2]);
xticks([1 2 3]);
xticklabels({'Baseline','Mild','Fatigued'});
ylabel('FP CoP path length (mm)');
title('Each connected line represents one participant');
grid on;

figure('Name','5 - Box-and-whisker');
boxplot(fpComplete,'Labels',{'Baseline','Mild','Fatigued'});
ylabel('FP CoP path length (mm)');
title('Overall spread (boxplot does not show individual pairing)');
grid on;

%% 6. Check normality where relevant (AFTER plotting)
% The paired t-test assumes APPROXIMATELY NORMAL PAIRED DIFFERENCES.
% Lilliefors test: H0 = the differences come from a normal distribution.
% h = 1: reject normality at chosen alpha; h = 0: do not reject.
% No normality test can prove a population is normal.
[hNormal,pNormal] = lillietest(pairedDifference,'Alpha',alpha);
fprintf('\nNORMALITY: Lilliefors on paired changes: p = %.6g, h = %d\n', ...
    pNormal,hNormal);
if hNormal == 1
    disp('There is evidence against normality of paired differences.');
else
    disp('Normality not rejected; also inspect the histogram and Q-Q plot.');
end
% Friedman, Wilcoxon signed-rank, and Spearman do NOT require normality.
% However, Wilcoxon signed-rank assumes approximately symmetric paired
% difference distributions for a median-shift interpretation.
% Score 1-5 is ORDINAL: do not use a normality test on these scores.

%% 7. FRIEDMAN: three repeated FP measurements, same participants
% H0: no systematic condition effect (same condition distributions/ranks).
% H1: at least one condition has a different rank pattern.
% 1 means one replicate per participant x condition.
[pFriedman, friedmanTable, friedmanStats] = friedman(fpComplete,1,'off');
fprintf('\nFRIEDMAN (FP CoP): n=%d; p=%.6g\n',size(fpComplete,1),pFriedman);
disp(friedmanTable);
if pFriedman < alpha
    disp('Reject H0: evidence of a condition effect on FP CoP path.');
else
    disp('Do not reject H0: no overall difference detected.');
end
% Important: a significant Friedman result does not identify WHICH PAIRS.

%% 8. WILCOXON SIGNED-RANK: two repeated conditions, same participants
% H0: paired differences are centered around 0 (assuming symmetry).
% H1: paired differences are not centered around 0.
% signrank(x,y) handles paired data; default test is two-sided.
[pWilcoxon, hWilcoxon, wStats] = signrank(beforeFP,afterFP,'alpha',alpha);
fprintf('\nWILCOXON signed-rank: n=%d; p=%.6g, reject H0=%d\n', ...
    numel(beforeFP),pWilcoxon,hWilcoxon);
fprintf('Observed median (Fatigued - Baseline) = %.2f mm\n', ...
    median(pairedDifference));
disp(wStats);
% The median change is DESCRIPTIVE; it is not automatically a confidence
% interval estimate or an assertion of a causal intervention effect.

%% 9. POST-HOC: 3 paired Wilcoxon tests, adjusted by Holm's method
% Use the SAME complete-case participants as the overall Friedman test.
% The three questions are Baseline vs Mild, Baseline vs Fatigued, Mild vs Fatigued.
comparisonIndices = [1 2; 1 3; 2 3];
comparisonNames = {'Baseline vs Mild';'Baseline vs Fatigued';'Mild vs Fatigued'};
pRaw = zeros(3,1);
medianChange = zeros(3,1);
for k = 1:3
    i = comparisonIndices(k,1);
    j = comparisonIndices(k,2);
    pRaw(k) = signrank(fpComplete(:,i),fpComplete(:,j));
    medianChange(k) = median(fpComplete(:,j)-fpComplete(:,i));
end

% Holm step-down familywise adjustment, demonstrated explicitly.
% This adjusts the THREE post-hoc p-values, not the omnibus Friedman p.
[sortedP,order] = sort(pRaw);
m = numel(pRaw);
adjustedSorted = zeros(m,1);
for k = 1:m
    candidate = min(1,(m-k+1)*sortedP(k));
    if k == 1
        adjustedSorted(k) = candidate;
    else
        adjustedSorted(k) = max(adjustedSorted(k-1),candidate);
    end
end
pHolm = zeros(m,1);
pHolm(order) = adjustedSorted;
postHocTable = table(string(comparisonNames),repmat(size(fpComplete,1),3,1), ...
    medianChange,pRaw,pHolm,pHolm<alpha, ...
    'VariableNames',{'Pair','N','MedianChange_mm','RawP','HolmP','Significant'});
disp('HOLM-ADJUSTED WILCOXON POST-HOC COMPARISONS:');
disp(postHocTable);

%% 10. SPEARMAN: association between IMU and FP at the Fatigued condition
% H0: population Spearman rank correlation rho = 0.
% H1: rho differs from 0 (two-sided).
% Spearman measures MONOTONIC ASSOCIATION; it DOES NOT measure agreement.
xIMU = T.IMU_RMS_Fatigued_dps;
yFP  = T.FP_CoP_Fatigued_mm;
validSpearman = ~isnan(xIMU) & ~isnan(yFP);
x = xIMU(validSpearman);
y = yFP(validSpearman);
[rho,pSpearman] = corr(x,y,'Type','Spearman');
fprintf('\nSPEARMAN IMU vs FP: n=%d; rho=%.3f; p=%.6g\n', ...
    numel(x),rho,pSpearman);
if rho > 0
    disp('Direction: positive monotonic relationship.');
elseif rho < 0
    disp('Direction: negative monotonic relationship.');
else
    disp('No rank correlation observed in this sample.');
end

figure('Name','6 - IMU versus force plate');
scatter(x,y,50,'filled');
xlabel('IMU trunk angular velocity RMS (deg/s)');
ylabel('FP CoP path length (mm)');
title(sprintf('Spearman rank correlation: rho = %.2f, p = %.3g',rho,pSpearman));
grid on;
% Do not conclude that the sensors can be used interchangeably from rho.

%% 11. OPTIONAL: Friedman on ordinal scores (1-5)
% The outcome is ordinal: compare 3 conditions within the SAME subjects.
scores3 = [T.BalanceScore_Baseline, T.BalanceScore_Mild, ...
           T.BalanceScore_Fatigued];
validScores = all(~isnan(scores3),2);
[pScore, scoreTable] = friedman(scores3(validScores,:),1,'off');
fprintf('\nOPTIONAL ORDINAL FRIEDMAN: n=%d, p=%.6g\n', ...
    sum(validScores),pScore);
disp(scoreTable);

% Optional Spearman on mixed ordinal/numeric: Balance rating vs FP CoP.
validRank = ~isnan(T.BalanceScore_Fatigued) & ~isnan(yFP);
[rhoScore,pScoreCorr] = corr(T.BalanceScore_Fatigued(validRank), ...
    yFP(validRank),'Type','Spearman');
fprintf('OPTIONAL SCORE-FP SPEARMAN: rho=%.3f, p=%.6g\n',rhoScore,pScoreCorr);

%% 12. Save results (use the current MATLAB folder)
writetable(missingTable,'Missing_Value_Summary.csv');
writetable(summaryTable,'FP_CoP_Descriptive_Summary.xlsx');
writetable(postHocTable,'Holm_PostHoc_Results.xlsx');
save('IMU_FP_Nonparametric_Workspace.mat','T','summaryTable','postHocTable', ...
     'pFriedman','pWilcoxon','rho','pSpearman','fpComplete','pairedDifference');
% MATLAB figures can also be saved manually using Figure > Save As.
disp('Files saved. Interpretation: state design, n, test, p, direction, and limitations.');

%% 13. Class discussion: do NOT just report p < 0.05
% 1. Why did we keep only complete subjects for Friedman?
% 2. Why is signrank used instead of ranksum?
% 3. Why must the three pairwise p-values be corrected?
% 4. What does a positive Spearman rho tell us? What does it NOT tell us?
% 5. Can we conclude the IMU and FP methods agree? (No; rank correlation
%    is not measurement agreement. Also these are different physical metrics.)
% 6. How might an outlier affect the mean, histogram, and conclusions?
