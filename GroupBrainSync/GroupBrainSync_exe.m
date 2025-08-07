%% Load dependency
clear; close all; clc;
parpool;

addpath("/home/y_ohata/proj_sus_ohata/GroupBrainSync/dependency/")
baseDir = '/home/y_ohata/proj_sus_ohata/results';

% 複数タスクとランを定義
tasks = {'Axcpt', 'Cuedts', 'Stern', 'Stroop'};
runs = 1;

%% 全task × run をループ
for t = 1:length(tasks)
    for r = 1:length(runs)
        taskName = tasks{t};
        runNum = runs(r);

        fprintf("\n\n===== Processing task: %s | run: %d =====\n", taskName, runNum);

        %% Load tensor
        filepath = fullfile(baseDir, taskName, sprintf('run-%d_dataTensor_gs.mat', runNum));
        if ~exist(filepath, 'file')
            warning('Tensor file not found: %s. Skipping...', filepath);
            continue;
        end
        fprintf("Loading Tensor: %s\n", filepath);
        load(filepath);
        [T, V, S] = size(dataTensor);
        fprintf("Loaded data tensor of size: [T: %d x V: %d x S: %d]\n", T, V, S);

        %% Normalize
        parfor s = 1:S
            X = dataTensor(:, :, s);
            X = X - mean(X, 1);
            norms = sqrt(sum(X.^2, 1)) + eps;
            dataTensor(:, :, s) = X ./ norms;
        end
        clear norms;

        %% groupBrainSync
        option = struct;
        option.isDataMatrix = true;
        option.numCPU = 8;
        option.epsX = 1e-3;
        option.isVerbose = true;
        option.dataLoadingFunc = [];
        option.batchSize = 1;

        [Y, O] = groupBrainSync(dataTensor, option);
        disp('Group BrainSync completed')

        %% Save results
        out_path = fullfile(baseDir, taskName, sprintf('run-%d_groupbrainSynced_gs.mat', runNum));
        if ~exist(fileparts(out_path), 'dir')
            mkdir(fileparts(out_path));
        end
        save(out_path, 'Y', 'O', '-v7.3');
        disp(['Saved groupBrainSync to: ', out_path]);

        %% Transform each NIfTI
        searchPattern = fullfile(baseDir, 'sub-*', ...
            sprintf('task-%s', taskName), ...
            sprintf('run-%d', runNum), ...
            sprintf('sub-*_task-%s_run-%d_cleaned_bold_gs.mat', taskName, runNum));
        fileList = dir(searchPattern);

        for s = 1:length(fileList)
            fileInfo = fileList(s);
            filePath = fullfile(fileInfo.folder, fileInfo.name);

            fprintf("Reading: %s\n", filePath);
            matData = load(filePath);

            if isfield(matData, 'bold_data')
                reshapedData = matData.bold_data;
            else
                warning('Field "bold_data" not found in: %s. Skipping...', filePath);
                continue;
            end

            [t_rows, t_cols] = size(reshapedData);
            if t_cols < t_rows
                reshapedData = reshapedData';
            end

            % Apply BrainSync
            Xsynced = O(:, :, s) * reshapedData;

            % Save synced data
            [~, fname, ~] = fileparts(filePath);
            outPath = fullfile(fileInfo.folder, [fname(1:end-7), '_synced_gs.mat']);
            save(outPath, 'Xsynced', '-v7.3');
            fprintf('Saved synced data to: %s\n', outPath);
        end
    end
end
