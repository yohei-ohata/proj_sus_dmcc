%% define path, task, run
% clear; close all; clc;

baseDir = '/home/y_ohata/proj_sus_ohata/results';
taskName = 'Axcpt';
runNum = 1;

%% build tensor

function dataTensor = buildDataTensor(baseDir, taskName, runNum)
     % 入力:
    %   baseDir     : データのベースディレクトリ
    %   taskName    : 'Axcpt' などのタスク名
    %   runNum      : 実行番号（整数）
    %
    % 出力:
    %   dataTensor  : T × V × S のテンソル（double型）

    % ワイルドカードで.matファイルを探す
    searchPattern = fullfile(baseDir, 'sub-*', ...
        sprintf('task-%s', taskName), ...
        sprintf('run-%d', runNum), ...
        sprintf('sub-*_task-%s_run-%d_clean_synced.mat', taskName, runNum));
    fileList = dir(searchPattern);

    if isempty(fileList)
        error('No .mat files found for task %s and run %d in directory %s.', taskName, runNum, baseDir);
    end
    fprintf("Building Tensor from .mat for task: %s, run: %d...\n", taskName, runNum)

    % 最初のファイルを読み込んで、データのサイズを確認
    firstFilePath = fullfile(fileList(1).folder, fileList(1).name);
    firstData = load(firstFilePath);  % 中身を確認して変数名を取得する

    % 変数名が 'syncedData' だと仮定（必要なら修正）
    if isfield(firstData, 'Xsynced')
        sampleData = firstData.Xsynced;
    else
        error('Expected variable syncedData or data not found in %s', firstFilePath);
    end

    [T, V] = size(sampleData);
    S = length(fileList);
    dataTensor = zeros(T, V, S, 'double');

    % 各参加者のデータを読み込んでテンソルに格納
    for s = 1:S
        filePath = fullfile(fileList(s).folder, fileList(s).name);
        fprintf('Loading: %d / %d - %s\n', s, S, fileList(s).name);
        temp = load(filePath);

        if isfield(temp, 'Xsynced')
            data = temp.Xsynced;
        else
            error('Expected variable syncedData or data not found in %s', fileList(s).name);
        end

        % T × V であることを確認
        if size(data, 1) ~= T || size(data, 2) ~= V
            error('Size mismatch in subject %d', s);
        end

        dataTensor(:, :, s) = data;
    end
end

dataTensor = buildDataTensor(baseDir, taskName, runNum);

%% save tensor

% 例: 保存先ディレクトリを作成
saveDir = fullfile(baseDir, sprintf('%s', taskName)); 
if ~exist(saveDir, 'dir')
    mkdir(saveDir);
end

% ファイル名を定義
saveFile = fullfile(saveDir, sprintf('run-%d_synced_dataTensor.mat', runNum));

% 保存
save(saveFile, 'dataTensor', '-v7.3');  % -v7.3: 大きなファイル (>2GB) に対応
fprintf('Saved data tensor to: %s\n', saveFile);
