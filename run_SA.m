function [best_Z, best_Q, best_TAC, best_details, history] = run_SA(data, T_init, T_min, alpha, max_steps)
% RUN_SA Outer-loop Simulated Annealing for discrete network topology (no splits)
% Inner-loop PSO optimizes continuous heat loads for each topology.

if nargin < 2, T_init    = 5000; end % Initial annealing temperature
if nargin < 3, T_min     = 50;   end % Stopping temperature
if nargin < 4, alpha     = 0.85; end % Cooling rate (T = alpha * T)
if nargin < 5, max_steps = 5;    end % Perturbations per temperature level

% --- 1. GENERATE INITIAL FEASIBLE NON-SPLIT TOPOLOGY ---
curr_Z = generate_random_Z(data);
[curr_Q, curr_TAC, curr_details] = run_PSO(curr_Z, data, 35, 60);

best_Z       = curr_Z;
best_Q       = curr_Q;
best_TAC     = curr_TAC;
best_details = curr_details;

T = T_init;
history = []; % Tracks [Temperature, Current_TAC, Best_TAC]
iter_count = 0;

fprintf('Starting Hybrid SA + PSO Optimization...\n');

% --- 2. MAIN ANNEALING LOOP ---
while T > T_min
    for step = 1:max_steps
        iter_count = iter_count + 1;
        
        % Perturb current network structure (add, remove, or swap a match)
        cand_Z = perturb_Z(curr_Z, data);
        
        % Evaluate candidate topology using inner-loop PSO
        [cand_Q, cand_TAC, cand_details] = run_PSO(cand_Z, data, 35, 60);
        
        % Calculate cost difference
        delta_TAC = cand_TAC - curr_TAC;
        
        % Metropolis Criterion
        if delta_TAC < 0 || rand() < exp(-delta_TAC / T)
            curr_Z       = cand_Z;
            curr_Q       = cand_Q;
            curr_TAC     = cand_TAC;
            curr_details = cand_details;
            
            % Update overall global best
            if curr_TAC < best_TAC
                best_Z       = curr_Z;
                best_Q       = curr_Q;
                best_TAC     = curr_TAC;
                best_details = curr_details;
            end
        end
        
        history = [history; T, curr_TAC, best_TAC]; %#ok<AGROW>
    end
    
    fprintf('Temp: %7.1f | Current TAC: $%9.2f | Best TAC: $%9.2f\n', T, curr_TAC, best_TAC);
    T = T * alpha; % Cool down temperature
end
end

% =========================================================================
% HELPER 1: Generate a random valid non-split network matrix Z
% =========================================================================
function Z = generate_random_Z(data)
Z = zeros(data.num_hot, data.num_cold, data.num_stages);
for k = 1:data.num_stages
    hot_order  = randperm(data.num_hot);
    cold_order = randperm(data.num_cold);
    max_matches = min(data.num_hot, data.num_cold);
    for m = 1:max_matches
        if rand() > 0.3 % 70% chance to place an exchanger in this slot
            Z(hot_order(m), cold_order(m), k) = 1;
        end
    end
end
end

% =========================================================================
% HELPER 2: Perturb Z while strictly preserving the NO-STREAM-SPLIT rule
% =========================================================================
function Z_new = perturb_Z(Z, data)
Z_new = Z;
k = randi(data.num_stages); % Pick a random stage to modify
move_type = randi(3);       % 1 = Add match, 2 = Remove match, 3 = Swap/Rebuild stage

if move_type == 1
    % Find hot and cold streams that are currently unused in stage k
    free_hot  = find(sum(Z_new(:, :, k), 2) == 0);
    free_cold = find(sum(Z_new(:, :, k), 1) == 0);
    if ~isempty(free_hot) && ~isempty(free_cold)
        i = free_hot(randi(length(free_hot)));
        j = free_cold(randi(length(free_cold)));
        Z_new(i, j, k) = 1;
    else
        move_type = 2; % If stage is full, remove one instead
    end
end

if move_type == 2
    % Remove an existing match in stage k
    [r, c] = find(Z_new(:, :, k) == 1);
    if ~isempty(r)
        idx = randi(length(r));
        Z_new(r(idx), c(idx), k) = 0;
    else
        move_type = 3;
    end
end

if move_type == 3
    % Rebuild stage k with a fresh random non-split permutation
    Z_new(:, :, k) = 0;
    hot_order  = randperm(data.num_hot);
    cold_order = randperm(data.num_cold);
    max_matches = min(data.num_hot, data.num_cold);
    for m = 1:max_matches
        if rand() > 0.35
            Z_new(hot_order(m), cold_order(m), k) = 1;
        end
    end
end
end