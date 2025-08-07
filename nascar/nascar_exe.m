%% NASCAR Tensor Decomposition Script
% clear; close all; clc;

% put the directory of the downloaded folder below or just switch to that folder in Matlab
%mainDir = pwd;
%addpath(fullfile(mainDir, 'dependency'));
addpath("/home/y_ohata/proj_sus_ohata/nascar/dependency/")

% (optional) uncomment the following two lines and provide the TFOCS directory
% tfocsDir = '';
% addpath(tfocsDir);

% (optional) uncomment the following two lines and provide the nway toolbox directory
% nwayDir = '';
% addpath(nwayDir);
%% Paths and Parameters
baseDir = '/home/y_ohata/proj_sus_ohata/results';
taskList = {'Cuedts', 'Stern', 'Stroop'};
% runList = [1,2];
runList = 1;
R = 50;  % 分解ランク
numRepeat = 9;

for taskIdx = 1:length(taskList)
    for runIdx = 1:length(runList)
        %% Build data tensor directly (no .mat loading)
        taskName = taskList{taskIdx};
        runName = runList(runIdx);

        fprintf('\n=== Processing Task: %s | Run: %d ===\n', taskName, runName);

        
        searchPattern = fullfile(baseDir, 'sub-*', ...
            sprintf('task-%s', taskName), ...
            sprintf('run-%d', runName), ...
            sprintf('sub-*_task-%s_run-%d_clean_synced.mat', taskName, runName));
        fileList = dir(searchPattern);

        if isempty(fileList)
            warning('No .mat files found for task %s and run %d in directory %s. Skipping...\n', taskName, runName, baseDir);
            continue;
        end

        fprintf("Building Tensor from .mat for task: %s, run: %d...\n", taskName, runName)

        % 最初のファイルからサイズ取得
        firstData = load(fullfile(fileList(1).folder, fileList(1).name));
        if isfield(firstData, 'Xsynced')
            sampleData = firstData.Xsynced;
        else
            error('Expected variable Xsynced in %s', fileList(1).name);
        end

        [T, V] = size(sampleData);
        S = length(fileList);
        dataTensor = zeros(T, V, S, 'single');

        for s = 1:S
            filePath = fullfile(fileList(s).folder, fileList(s).name);
            fprintf('Loading: %d / %d - %s\n', s, S, fileList(s).name);
            temp = load(filePath);
            if isfield(temp, 'Xsynced')
                data = temp.Xsynced;
            else
                error('Expected variable Xsynced in %s', fileList(s).name);
            end

            if size(data, 1) ~= T || size(data, 2) ~= V
                error('Size mismatch in subject %d (%s)', s, fileList(s).name);
            end

            dataTensor(:, :, s) = single(data);
        end

        for repeatIdx = 1:numRepeat
            fprintf('\n[Repeat %d / %d] Initializing...\n', repeatIdx, numRepeat);
            
            rng('shuffle');  % ランダムシードを毎回変える
        
            %% Set NASCAR options
            option = srscpd('opt');  % 初期化
            
            % 非負制約: 時間 × 空間 × 被験者（例：時間と空間は連続信号、被験者軸だけ非負）
            option.nonnegative = [0, 0, 1];
            
            % 初期値は毎回ランダムにする
            option.rankOneInit = "random";
    
            % ランク1テンソル最適化の方法
            option.rankOneOptALS.useTFOCS = false;  % ALSを使う
            
            % 正則化パラメータ（オーバーフィッティングを防止）
            option.optAlg.normRegParam = 0.01;
            
            % 最適化ソルバーのパラメータ
            option.optAlg.optSolver.learningRate = 1e-3;
            option.optAlg.optSolver.maxNumIter = 2000;
            
            % 中間計算のキャッシュ
            option.optAlg.cacheMTS = true;
            
            %% Run NASCAR tensor decomposition
            fprintf('Running NASCAR tensor decomposition (repeat %d)...\n', repeatIdx);
            result = srscpd(dataTensor, R, option);
            
            % 最終的な分解結果（U: cell配列, Lambda: スカラー重み）
            U = result(R).U;
            lambda = result(R).Lambda;
            
            %% saving results
            output_base = fullfile(baseDir, taskName, sprintf('run-%d_components', runName));
            
            
            repeat_folder = sprintf('repeat_%03d_rank_%d_nonfilter', repeatIdx, R);
            
            
            data_network_dir = fullfile(output_base, repeat_folder, 'data_topology_comp');
            if ~exist(data_network_dir, 'dir')
                mkdir(data_network_dir);
            end
            
            data_dynamics_dir = fullfile(output_base, repeat_folder, 'data_temporal_comp');
            if ~exist(data_dynamics_dir, 'dir')
                mkdir(data_dynamics_dir);
            end
            
            data_subject_dir = fullfile(output_base, repeat_folder, 'data_subject');
            if ~exist(data_subject_dir, 'dir')
                mkdir(data_subject_dir);
            end
            
            for r = 1:R

                % 空間
                netowork_2D = U{2}(:, r);
                filepath_network_csv = fullfile(data_network_dir, sprintf('network_%d_spatial_component.csv', r));
                writematrix(netowork_2D, filepath_network_csv);
                disp(['Network CSV saved to: ', filepath_network_csv]);
            
                % 時間（図とcsv）
                if size(U{1}, 1) > 1
                    temporal_dynamics = U{1}(:, r) * lambda(r)^(1/3);
                    filepath_temporal_csv = fullfile(data_dynamics_dir, sprintf('network_%d_dynamics_component.csv', r));
                    writematrix(temporal_dynamics, filepath_temporal_csv);
                    disp(['Temporal CSV saved to: ', filepath_temporal_csv]);
            
                    figure;
                    plot(temporal_dynamics,'LineWidth', 1.5);
                    title(['Network ', num2str(r), ' - temporal Dynamics']);
                    xlabel('Time Points');
                    ylabel('Amplitude');
                    grid on;
                    filepath_temporal_png = fullfile(data_dynamics_dir, sprintf('Network_%d_Dynamics.png', r));
                    saveas(gcf, filepath_temporal_png);
                    disp(['Temporal plot saved to: ', filepath_temporal_png]);
                    close;
                else
                    warning(['Network', num2str(r), ' dose not have valid temporal dynamics.']);
                end
                
                % 被験者（図とcsv）
                subject_contributions = U{3}(:, r) * lambda(r)^1/3;
                filepath_subject_csv = fullfile(data_subject_dir, sprintf('network_%d_subject_contribuions.csv', r));
                writematrix(subject_contributions, filepath_subject_csv);
                disp(['Subject CSV saved to: ', filepath_subject_csv]);
            
                figure;
                bar(subject_contributions);
                title(['Network ', num2str(r), ' - Subject Contributions']);
                xlabel('Subjects');
                ylabel('contribution');
                grid on;
                filepath_subject_png = fullfile(data_subject_dir, sprintf('Network_%d_Subject_Contributions.png', r));
                saveas(gcf, filepath_subject_png);
                disp(['Subject plot saved to: ', filepath_subject_png]);
                close;
            end
            
            lambda_vector = reshape(lambda, [], 1);
            lambda_summary = [(1:R)', lambda_vector];
            lambda_file = fullfile(output_base, repeat_folder, 'lambda_values.csv');
            writematrix(lambda_summary, lambda_file);
            disp(['Lambda values saved to: ', lambda_file]);
        end
    end
end
