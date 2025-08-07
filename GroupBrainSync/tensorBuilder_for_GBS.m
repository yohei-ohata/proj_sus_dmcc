    % 入力:
    %   baseDir     : データのベースディレクトリ
    %   taskName    : 'Axcpt' などのタスク名
    %   runNum      : 実行番号（整数）
    %
    % 出力:
    %   dataTensor  : T × V × S のテンソル（double型）


%% build tensor

function dataTensor = tensorBuilder_for_GBS(baseDir, taskName, runNum)

    % ファイル検索パターン
    searchPattern = fullfile(baseDir, 'sub-*', ...
        sprintf('task-%s', taskName), ...
        sprintf('run-%d', runNum), ...
        sprintf('sub-*_task-%s_run-%d_cleaned_bold_gs.mat', taskName, runNum));
    fileList = dir(searchPattern);

    if isempty(fileList)
        error('No .mat files found for task %s and run %d in directory %s.', taskName, runNum, baseDir);
    end

    fprintf("Building Tensor for task: %s, run: %d... \n", taskName, runNum)

    % === 1. データサイズ確認 ===
    matFilePath = fullfile(fileList(1).folder, fileList(1).name);
    dataStruct = load(matFilePath);  % 中身は bold_data
    boldData = dataStruct.bold_data;  % [T × V]

    [T, V] = size(boldData);
    S = length(fileList);  % 被験者数

    % === 2. テンソルの初期化 ===
    dataTensor = zeros(T, V, S, 'single');

    % === 3. parfor で読み込み ===
    parfor s = 1:S
        filePath = fullfile(fileList(s).folder, fileList(s).name);
        fprintf('Loading: %d / %d \n', s, S);
        temp = load(filePath);
        boldData = temp.bold_data;  % [T × V]

        % サイズ確認（エラー防止）
        if ~isequal(size(boldData), [T, V])
            error('Size mismatch in file: %s', filePath);
        end

        dataTensor(:, :, s) = boldData;
    end
end

