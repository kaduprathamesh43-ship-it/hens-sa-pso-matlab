function [global_Z, global_Q, global_TAC, global_details, all_histories, exec_time] = run_parallel_SA_PSO(data, num_chains, use_parallel)
% RUN_PARALLEL_SA_PSO Runs multiple independent SA+PSO chains in parallel
% Inputs:
%   data         : Problem struct
%   num_chains   : Number of parallel SA Markov chains (e.g., 4 or 8)
%   use_parallel : true for parfor (parallel), false for serial benchmark

if nargin < 2, num_chains = 4; end
if nargin < 3, use_parallel = true; end

% SA Parameters
T_init    = 6000;
T_min     = 50;
alpha     = 0.85;
max_steps = 5;

% Preallocate cell arrays to store outputs from each worker
Z_cells       = cell(num_chains, 1);
Q_cells       = cell(num_chains, 1);
TAC_arr       = inf(num_chains, 1);
details_cells = cell(num_chains, 1);
hist_cells    = cell(num_chains, 1);

% Check if Parallel Computing Toolbox is available
has_pct = ~isempty(ver('parallel'));

tic; % Start timer
if use_parallel && has_pct
    if isempty(gcp('nocreate'))
        parpool; % Start local worker pool across CPU cores
    end
    fprintf('Running %d SA+PSO chains in PARALLEL across CPU cores...\n', num_chains);
    parfor c = 1:num_chains
        [Z_cells{c}, Q_cells{c}, TAC_arr(c), details_cells{c}, hist_cells{c}] = ...
            run_SA_quiet(data, T_init, T_min, alpha, max_steps);
    end
else
    fprintf('Running %d SA+PSO chains in SERIAL mode...\n', num_chains);
    for c = 1:num_chains
        [Z_cells{c}, Q_cells{c}, TAC_arr(c), details_cells{c}, hist_cells{c}] = ...
            run_SA_quiet(data, T_init, T_min, alpha, max_steps);
    end
end
exec_time = toc; % Stop timer

% Pick the best network discovered across all parallel chains
[global_TAC, best_idx] = min(TAC_arr);
global_Z       = Z_cells{best_idx};
global_Q       = Q_cells{best_idx};
global_details = details_cells{best_idx};
all_histories  = hist_cells;

fprintf('Finished in %.2f seconds | Best TAC across %d chains: $%.2f/yr\n', ...
    exec_time, num_chains, global_TAC);
end

% Quiet version of run_SA for clean parallel worker execution
function [best_Z, best_Q, best_TAC, best_details, history] = run_SA_quiet(data, T_init, T_min, alpha, max_steps)
curr_Z = zeros(data.num_hot, data.num_cold, data.num_stages);
for k = 1:data.num_stages
    ho = randperm(data.num_hot); co = randperm(data.num_cold);
    for m = 1:min(data.num_hot, data.num_cold)
        if rand() > 0.3, curr_Z(ho(m), co(m), k) = 1; end
    end
end

[curr_Q, curr_TAC, curr_details] = run_PSO(curr_Z, data, 35, 60);
best_Z = curr_Z; best_Q = curr_Q; best_TAC = curr_TAC; best_details = curr_details;
T = T_init; history = [];

while T > T_min
    for step = 1:max_steps
        cand_Z = curr_Z;
        k = randi(data.num_stages);
        cand_Z(:, :, k) = 0;
        ho = randperm(data.num_hot); co = randperm(data.num_cold);
        for m = 1:min(data.num_hot, data.num_cold)
            if rand() > 0.35, cand_Z(ho(m), co(m), k) = 1; end
        end
        
        [cand_Q, cand_TAC, cand_details] = run_PSO(cand_Z, data, 35, 60);
        delta = cand_TAC - curr_TAC;
        if delta < 0 || rand() < exp(-delta / T)
            curr_Z = cand_Z; curr_Q = cand_Q; curr_TAC = cand_TAC; curr_details = cand_details;
            if curr_TAC < best_TAC
                best_Z = curr_Z; best_Q = curr_Q; best_TAC = curr_TAC; best_details = curr_details;
            end
        end
        history = [history; T, curr_TAC, best_TAC]; %#ok<AGROW>
    end
    T = T * alpha;
end
end