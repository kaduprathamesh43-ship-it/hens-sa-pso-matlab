function [best_Q, best_TAC, best_details] = run_PSO(Z, data, num_particles, max_iter)
% RUN_PSO Optimizes continuous heat loads (Q) for a fixed network topology Z
% Inputs:
%   Z             : Binary matrix [num_hot x num_cold x num_stages]
%   data          : Problem struct from input_data()
%   num_particles : Swarm size (e.g., 30)
%   max_iter      : Number of PSO iterations (e.g., 60)

if nargin < 3, num_particles = 30; end
if nargin < 4, max_iter = 60; end

% Find active heat exchangers in Z
active_idx = find(Z == 1);
dim = length(active_idx);

% If no process exchangers are active (all heating/cooling via utilities)
if dim == 0
    best_Q = [];
    [best_TAC, best_details] = evaluate_HEN(Z, best_Q, data);
    return;
end

% --- 1. DETERMINE UPPER BOUNDS FOR EACH ACTIVE EXCHANGER ---
% Maximum possible heat load of any match is limited by the smaller stream duty
[h_idx, c_idx, ~] = ind2sub(size(Z), active_idx);
lb = zeros(1, dim);
ub = zeros(1, dim);

for d = 1:dim
    i = h_idx(d);
    j = c_idx(d);
    max_Q_hot  = (data.hot(i, 1)  - data.hot(i, 2))  * data.hot(i, 3);
    max_Q_cold = (data.cold(j, 2) - data.cold(j, 1)) * data.cold(j, 3);
    ub(d) = min(max_Q_hot, max_Q_cold);
end

% --- 2. INITIALIZE SWARM POSITIONS & VELOCITIES ---
pos = repmat(lb, num_particles, 1) + rand(num_particles, dim) .* repmat(ub - lb, num_particles, 1);
vel = zeros(num_particles, dim);

pBest_pos = pos;
pBest_val = inf(num_particles, 1);

gBest_pos = pos(1, :);
gBest_val = inf;

% PSO Hyperparameters
w_max = 0.9; % Initial inertia weight
w_min = 0.4; % Final inertia weight
c1 = 1.5;    % Cognitive (personal) acceleration
c2 = 1.5;    % Social (global) acceleration
v_max = 0.2 * (ub - lb);

% --- 3. MAIN PSO LOOP ---
for iter = 1:max_iter
    w = w_max - (w_max - w_min) * (iter / max_iter);
    
    for p = 1:num_particles
        cost = evaluate_HEN(Z, pos(p, :)', data);
        
        % Update Personal Best
        if cost < pBest_val(p)
            pBest_val(p) = cost;
            pBest_pos(p, :) = pos(p, :);
            
            % Update Global Best
            if cost < gBest_val
                gBest_val = cost;
                gBest_pos = pos(p, :);
            end
        end
    end
    
    % Update Velocities & Positions
    r1 = rand(num_particles, dim);
    r2 = rand(num_particles, dim);
    
    vel = w .* vel ...
        + c1 .* r1 .* (pBest_pos - pos) ...
        + c2 .* r2 .* (repmat(gBest_pos, num_particles, 1) - pos);
    
    % Clamp velocity
    vel = max(min(vel, repmat(v_max, num_particles, 1)), -repmat(v_max, num_particles, 1));
    
    % Move particles & enforce bounds [lb, ub]
    pos = pos + vel;
    pos = max(min(pos, repmat(ub, num_particles, 1)), repmat(lb, num_particles, 1));
end

best_Q = gBest_pos';
[best_TAC, best_details] = evaluate_HEN(Z, best_Q, data);
end