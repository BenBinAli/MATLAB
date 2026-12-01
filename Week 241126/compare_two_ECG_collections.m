%% BME3026 - SIMPLE COMPARISON OF TWO ALREADY-PROCESSED ECG RECORDINGS
% RUN THIS FILE using the green Run button or by typing:
%     COMPARE_PROCESSED_ECG_SIMPLE
%
% Required input: for EACH collection choose ONE of:
%   (1) Phase_summary.csv        (preferred, small and fast)
%   (2) Analysis_workspace.mat   (created by RUN_ECG_ANALYSIS.m)
%
% This comparison does NOT redo filtering or PQRST detection.
% It uses the previously processed Pre / Stroop / Post phase summaries.
% No helper functions or extra toolboxes are required.
%
% Outputs (saved beside this script):
%   ECG_Comparison_Results/Comparison_A_vs_B.csv
%   ECG_Comparison_Results/01_Mean_HR.png
%   ECG_Comparison_Results/02_RR_and_HRV.png
%
% A change in mean HR does not alone prove a Stroop-induced stress effect.
% HRV estimates are meaningful only after verifying R peaks / artifacts.

clearvars; clc; close all;

%% STEP 1 - CHOOSE TWO PROCESSED RESULTS
% Optional: write paths here. Leave empty to choose files with a dialog.
fileA = '';
fileB = '';

labelA = 'Collection A';
labelB = 'Collection B';

scriptFolder = fileparts(mfilename('fullpath'));
if isempty(scriptFolder), scriptFolder = pwd; end

if isempty(fileA)
    [nameA, folderA] = uigetfile( ...
        {'Phase_summary.csv;*.mat','Processed ECG results (*.csv, *.mat)'; ...
         '*.csv','CSV phase summary (*.csv)'; ...
         '*.mat','MAT workspace (*.mat)'}, ...
        'Select FIRST processed ECG result', scriptFolder);
    if isequal(nameA,0)
        disp('Cancelled: first file not selected.');
        return;
    end
    fileA = fullfile(folderA, nameA);
end

if isempty(fileB)
    [nameB, folderB] = uigetfile( ...
        {'Phase_summary.csv;*.mat','Processed ECG results (*.csv, *.mat)'; ...
         '*.csv','CSV phase summary (*.csv)'; ...
         '*.mat','MAT workspace (*.mat)'}, ...
        'Select SECOND processed ECG result', scriptFolder);
    if isequal(nameB,0)
        disp('Cancelled: second file not selected.');
        return;
    end
    fileB = fullfile(folderB, nameB);
end

if ~exist(fileA,'file') || ~exist(fileB,'file')
    disp('One or both input files do not exist. Check fileA and fileB.');
    return;
end
if strcmpi(char(fileA),char(fileB))
    disp('Please choose two DIFFERENT processed results.');
    return;
end

%% STEP 2 - READ FILE A (a CSV phase table OR a processed MAT workspace)
try
    [~,~,extA] = fileparts(fileA);
    if strcmpi(extA,'.csv')
        TA = readtable(fileA);
    elseif strcmpi(extA,'.mat')
        varsA = whos('-file',fileA);
        namesA = {varsA.name};
        if ismember('result',namesA)
            SA = load(fileA,'result');
            if isstruct(SA.result) && isfield(SA.result,'summary')
                TA = SA.result.summary;
            else
                disp('File A: result.summary was not found.');
                return;
            end
        elseif ismember('summary',namesA)
            SA = load(fileA,'summary');
            TA = SA.summary;
        else
            disp('File A is not a processed ECG workspace.');
            disp('Run RUN_ECG_ANALYSIS.m first; select its Analysis_workspace.mat');
            disp('or its Phase_summary.csv file.');
            return;
        end
    else
        disp('File A must be a CSV or MAT file.');
        return;
    end
catch ME
    fprintf(2,'Could not read File A: %s\n', ME.message);
    return;
end

%% STEP 3 - READ FILE B
try
    [~,~,extB] = fileparts(fileB);
    if strcmpi(extB,'.csv')
        TB = readtable(fileB);
    elseif strcmpi(extB,'.mat')
        varsB = whos('-file',fileB);
        namesB = {varsB.name};
        if ismember('result',namesB)
            SB = load(fileB,'result');
            if isstruct(SB.result) && isfield(SB.result,'summary')
                TB = SB.result.summary;
            else
                disp('File B: result.summary was not found.');
                return;
            end
        elseif ismember('summary',namesB)
            SB = load(fileB,'summary');
            TB = SB.summary;
        else
            disp('File B is not a processed ECG workspace.');
            disp('Run RUN_ECG_ANALYSIS.m first; select its Analysis_workspace.mat');
            disp('or its Phase_summary.csv file.');
            return;
        end
    else
        disp('File B must be a CSV or MAT file.');
        return;
    end
catch ME
    fprintf(2,'Could not read File B: %s\n', ME.message);
    return;
end

%% STEP 4 - VALIDATE AND ALIGN PHASES
if ~istable(TA) || ~istable(TB)
    disp('Both processed results must contain a MATLAB table.');
    return;
end
if ~ismember('Phase',TA.Properties.VariableNames) || ...
   ~ismember('Phase',TB.Properties.VariableNames)
    disp('Missing Phase column in one result. Select Phase_summary.csv');
    disp('from the earlier ECG analysis.');
    return;
end

% Convert labels to lowercase; ignore spaces, underscores and hyphens.
% This makes row order independent and accepts Pre / Pre-Rest, etc.
phaseA = lower(regexprep(strtrim(string(TA.Phase)),'[\s_\-]',''));
phaseB = lower(regexprep(strtrim(string(TB.Phase)),'[\s_\-]',''));
phaseWanted = {'Pre';'Stroop';'Post'};
possibleNames = { ...
    {'pre','prerest','prest','baseline','before'}, ...
    {'stroop','task','during','experiment'}, ...
    {'post','postrest','recovery','after'} };

idxA = zeros(3,1);
idxB = zeros(3,1);
for k = 1:3
    hitA = find(ismember(phaseA, string(possibleNames{k})),1,'first');
    hitB = find(ismember(phaseB, string(possibleNames{k})),1,'first');
    if ~isempty(hitA), idxA(k) = hitA; end
    if ~isempty(hitB), idxB(k) = hitB; end
end

if any(idxA == 0)
    fprintf('File A is missing phases: %s\n',strjoin(phaseWanted(idxA==0),', '));
end
if any(idxB == 0)
    fprintf('File B is missing phases: %s\n',strjoin(phaseWanted(idxB==0),', '));
end
if all(idxA == 0) || all(idxB == 0)
    disp('No recognized phases in one of the files. Expected Pre, Stroop, Post.');
    return;
end

%% STEP 5 - EXTRACT AVAILABLE METRICS (missing columns become NaN)
% The names below match the Phase_summary.csv created by RUN_ECG_ANALYSIS.m.
metricNames = {'MeanHR_bpm','MeanRR_s','SDNN_ms','RMSSD_ms', ...
               'Duration_s','RPeaks'};
metricCount = numel(metricNames);
valuesA = nan(3,metricCount);
valuesB = nan(3,metricCount);

for m = 1:metricCount
    field = metricNames{m};
    if ismember(field,TA.Properties.VariableNames)
        raw = TA.(field);
        if ~isnumeric(raw), raw = str2double(string(raw)); end
        raw = double(raw(:));
        for k = 1:3
            if idxA(k)>0 && idxA(k)<=numel(raw)
                valuesA(k,m) = raw(idxA(k));
            end
        end
    else
        fprintf('File A missing %s: values shown as NaN.\n', field);
    end
    if ismember(field,TB.Properties.VariableNames)
        raw = TB.(field);
        if ~isnumeric(raw), raw = str2double(string(raw)); end
        raw = double(raw(:));
        for k = 1:3
            if idxB(k)>0 && idxB(k)<=numel(raw)
                valuesB(k,m) = raw(idxB(k));
            end
        end
    else
        fprintf('File B missing %s: values shown as NaN.\n', field);
    end
end

%% STEP 6 - CREATE A COMPARISON TABLE (B MINUS A)
Phase = string(phaseWanted);
comparison = table(Phase, ...
    valuesA(:,1),valuesB(:,1),valuesB(:,1)-valuesA(:,1), ...
    valuesA(:,2),valuesB(:,2),valuesB(:,2)-valuesA(:,2), ...
    valuesA(:,3),valuesB(:,3),valuesB(:,3)-valuesA(:,3), ...
    valuesA(:,4),valuesB(:,4),valuesB(:,4)-valuesA(:,4), ...
    valuesA(:,5),valuesB(:,5), ...
    valuesA(:,6),valuesB(:,6), ...
    'VariableNames',{'Phase', ...
        'HR_A_bpm','HR_B_bpm','HR_Difference_B_minus_A', ...
        'RR_A_s','RR_B_s','RR_Difference_B_minus_A', ...
        'SDNN_A_ms','SDNN_B_ms','SDNN_Difference_B_minus_A', ...
        'RMSSD_A_ms','RMSSD_B_ms','RMSSD_Difference_B_minus_A', ...
        'Duration_A_s','Duration_B_s','RPeaks_A','RPeaks_B'});

fprintf('\n================ ECG PHASE COMPARISON ================\n');
fprintf('A: %s\nB: %s\n',fileA,fileB);
disp(comparison);

% Phase lengths matter for HRV comparisons.
if any(abs(valuesA(:,5)-valuesB(:,5))>10)
    warning('Some phase durations differ by > 10 s. HRV values may not be comparable.');
end

%% STEP 7 - SAVE COMPARISON TABLE
outputFolder = fullfile(scriptFolder,'ECG_Comparison_Results');
if ~exist(outputFolder,'dir')
    [ok,msg] = mkdir(outputFolder);
    if ~ok
        fprintf(2,'Cannot create output folder: %s\n',msg);
        return;
    end
end

try
    writetable(comparison,fullfile(outputFolder,'Comparison_A_vs_B.csv'));
    save(fullfile(outputFolder,'Comparison_A_vs_B.mat'), ...
         'comparison','fileA','fileB','labelA','labelB');
catch ME
    fprintf(2,'Could not save output files: %s\n',ME.message);
end

%% STEP 8 - PLOT MEAN HEART RATE
try
    f1 = figure('Color','w','Name','ECG Mean Heart Rate');
    bar([valuesA(:,1), valuesB(:,1)]);
    grid on;
    set(gca,'XTick',1:3,'XTickLabel',phaseWanted);
    ylabel('Mean heart rate (bpm)');
    xlabel('Experimental phase');
    title('Mean heart rate: two ECG collections');
    legend(labelA,labelB,'Location','best');
    saveas(f1,fullfile(outputFolder,'01_Mean_HR.png'));
catch ME
    fprintf('HR plot skipped: %s\n',ME.message);
end

%% STEP 9 - PLOT RR, SDNN, AND RMSSD
try
    f2 = figure('Color','w','Name','ECG RR and HRV');
    displayNames = {'Mean RR (s)','SDNN (ms)','RMSSD (ms)'};
    cols = [2,3,4];
    for k = 1:3
        subplot(3,1,k);
        m = cols(k);
        bar([valuesA(:,m),valuesB(:,m)]);
        grid on;
        set(gca,'XTick',1:3,'XTickLabel',phaseWanted);
        ylabel(displayNames{k});
        if k == 1
            title('RR interval and simple HRV comparison');
            legend(labelA,labelB,'Location','best');
        end
    end
    xlabel('Experimental phase');
    saveas(f2,fullfile(outputFolder,'02_RR_and_HRV.png'));
catch ME
    fprintf('RR / HRV plot skipped: %s\n',ME.message);
end

fprintf('\nComparison finished. Results saved in:\n%s\n',outputFolder);
fprintf('Check PQRST/R peaks and RR artifacts before interpreting HRV.\n');
fprintf('This script compares processed summaries; it does not process raw ECG.\n');
