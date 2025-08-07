%% Parallel pool
clear; close all; clc;
if isempty(gcp('nocreate'))
    parpool;  % 並列プールを起動
end

%% Task list and run numbers
tasks = {'Axcpt', 'Cuedts', 'Stern', 'Stroop'};
runs = [1, 2];

baseDir = '/home/y_ohata/proj_sus_ohata/results';

for t = 1:length(tasks)
    for r = 1:length(runs)
        taskName = tasks{t};
        runNum = runs(r);

        fprintf('Processing task: %s, run: %d\n', taskName, runNum);
        
        tic;
        dataTensor = tensorBuilder_for_GBS(baseDir, taskName, runNum);
        toc;
        
        % 保存ディレクトリ
        saveDir = fullfile(baseDir, taskName);
        if ~exist(saveDir, 'dir')
            mkdir(saveDir);
        end

        % ファイル名定義
        saveFile = fullfile(saveDir, sprintf('run-%d_dataTensor_gs.mat', runNum));
        disp("Saving...")

        % 必要であれば single に変換
        dataTensor = single(dataTensor);

        tic;
        save(saveFile, 'dataTensor', '-v7.3');  % 2GB超を許容
        toc;
        fprintf('Saved to: %s\n', saveFile);
    end
end
