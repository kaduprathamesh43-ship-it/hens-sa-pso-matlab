%% Run_All.m - One-Click Runner for Hybrid SA-PSO HENS Optimizer
clear; clc; close all;

% Choose benchmark: '4stream' or '6stream'
benchmark = '6stream';

if strcmp(benchmark, '4stream')
    data = input_data();
    disp('Running 4-Stream Benchmark...');
else
    data = input_data_6stream();
    disp('Running 6-Stream Benchmark...');
end

% Run Serial vs Parallel SA-PSO (4 independent chains)
num_chains = 4;
[~, ~, ~, ~, ~, t_serial] = run_parallel_SA_PSO(data, num_chains, false);
[best_Z, best_Q, best_TAC, info, hists, t_parallel] = run_parallel_SA_PSO(data, num_chains, true);

% Display Optimal Results
fprintf('\nOptimal TAC: $%.2f / yr\n', best_TAC);
fprintf('Serial Time: %.2f s | Parallel Time: %.2f s (Speedup: %.2fx)\n', ...
    t_serial, t_parallel, t_serial / t_parallel);
disp('Active Exchangers [Stage, Hot_Stream, Cold_Stream, Heat_Load_kW, Area_m2, Cost_$]:');
disp(info.exchangers);

% Generate and display all 3 figures
plot_results(data, info, hists, t_serial, t_parallel);
