function [TAC, details] = evaluate_HEN(Z, Q_vec, data)
% EVALUATE_HEN Calculates Total Annualized Cost (TAC) for a non-split HEN
% Inputs:
%   Z     : Binary matrix of size [num_hot x num_cold x num_stages]
%           Z(i,j,k) = 1 means Hot stream i exchanges heat with Cold stream j in Stage k
%   Q_vec : Vector of heat loads (kW) for the active exchangers in Z
%   data  : Problem structure from input_data()

num_h = data.num_hot;
num_c = data.num_cold;
num_s = data.num_stages;

penalty = 0;
PENALTY_WEIGHT = 1e6; % Large penalty for violating thermodynamics

% --- 1. ENFORCE NO-STREAM-SPLIT RULE ---
% In each stage k, each hot stream can match with at most 1 cold stream,
% and each cold stream can match with at most 1 hot stream.
for k = 1:num_s
    if any(sum(Z(:,:,k), 2) > 1) || any(sum(Z(:,:,k), 1) > 1)
        penalty = penalty + PENALTY_WEIGHT * 10;
    end
end

% Map Q_vec onto a 3D heat load matrix Q(i,j,k)
Q = zeros(num_h, num_c, num_s);
active_idx = find(Z == 1);
if length(Q_vec) ~= length(active_idx)
    error('Length of Q_vec must match the number of active matches in Z.');
end
Q(active_idx) = Q_vec;

% --- 2. TRACK TEMPERATURES ACROSS STAGES ---
% Hot streams march forward: Stage 1 -> Stage 2 -> ... -> num_s
T_hot = zeros(num_h, num_s + 1);
T_hot(:, 1) = data.hot(:, 1); % Supply temperatures

for k = 1:num_s
    for i = 1:num_h
        q_removed = sum(Q(i, :, k));
        T_hot(i, k+1) = T_hot(i, k) - q_removed / data.hot(i, 3);
    end
end

% Cold streams march backward (counter-current): Stage num_s -> ... -> Stage 1
T_cold = zeros(num_c, num_s + 1);
T_cold(:, num_s + 1) = data.cold(:, 1); % Supply temperatures enter at the last stage

for k = num_s:-1:1
    for j = 1:num_c
        q_added = sum(Q(:, j, k));
        T_cold(j, k) = T_cold(j, k+1) + q_added / data.cold(j, 3);
    end
end

% --- 3. CALCULATE EXCHANGER AREAS & CHECK dT_min ---
capital_cost_exchangers = 0;
exchanger_list = [];

for k = 1:num_s
    for i = 1:num_h
        for j = 1:num_c
            if Z(i, j, k) == 1 && Q(i, j, k) > 1e-3
                q_val = Q(i, j, k);
                
                % Terminal temperatures of this exchanger
                Th_in  = T_hot(i, k);
                Th_out = T_hot(i, k+1);
                Tc_in  = T_cold(j, k+1);
                Tc_out = T_cold(j, k);
                
                dT1 = Th_in - Tc_out;  % Hot end approach
                dT2 = Th_out - Tc_in;  % Cold end approach
                
                % Check minimum approach temperature constraint
                if dT1 < data.dT_min
                    penalty = penalty + PENALTY_WEIGHT * (data.dT_min - dT1)^2;
                    dT1 = 0.1; % Prevent log(negative) error
                end
                if dT2 < data.dT_min
                    penalty = penalty + PENALTY_WEIGHT * (data.dT_min - dT2)^2;
                    dT2 = 0.1;
                end
                
                % Log Mean Temperature Difference (LMTD)
                if abs(dT1 - dT2) < 1e-6
                    LMTD = dT1;
                else
                    LMTD = (dT1 - dT2) / log(dT1 / dT2);
                end
                
                % Overall heat transfer coefficient U and Area A
                h_h = data.hot(i, 4);
                h_c = data.cold(j, 4);
                U = 1 / (1/h_h + 1/h_c);
                Area = q_val / (U * LMTD);
                
                % Capital cost of this heat exchanger
                cost_hx = data.fixed_cost + data.area_coeff * (Area ^ data.area_exp);
                capital_cost_exchangers = capital_cost_exchangers + cost_hx;
                
                exchanger_list = [exchanger_list; k, i, j, q_val, Area, cost_hx]; %#ok<AGROW>
            end
        end
    end
end

% --- 4. UTILITIES (COOLERS & HEATERS) ---
% Coolers bring hot streams from T_hot(:, end) down to Target Temp
capital_cost_coolers = 0;
total_CU_load = 0;

for i = 1:num_h
    T_current = T_hot(i, end);
    T_target  = data.hot(i, 2);
    
    if T_current < T_target - 1e-3
        % Over-cooled by process exchangers (infeasible)
        penalty = penalty + PENALTY_WEIGHT * (T_target - T_current)^2;
    elseif T_current > T_target + 1e-3
        q_cu = (T_current - T_target) * data.hot(i, 3);
        total_CU_load = total_CU_load + q_cu;
        
        dT1 = T_current - data.cold_util(2);
        dT2 = T_target  - data.cold_util(1);
        if dT1 < data.dT_min || dT2 < data.dT_min
            penalty = penalty + PENALTY_WEIGHT * 100;
            dT1 = max(dT1, 0.1); dT2 = max(dT2, 0.1);
        end
        
        LMTD = (abs(dT1 - dT2) < 1e-6) * dT1 + (abs(dT1 - dT2) >= 1e-6) * ((dT1 - dT2) / log(dT1 / dT2));
        U = 1 / (1/data.hot(i, 4) + 1/data.cold_util(3));
        Area = q_cu / (U * LMTD);
        capital_cost_coolers = capital_cost_coolers + data.fixed_cost + data.area_coeff * (Area ^ data.area_exp);
    end
end

% Heaters bring cold streams from T_cold(:, 1) up to Target Temp
capital_cost_heaters = 0;
total_HU_load = 0;

for j = 1:num_c
    T_current = T_cold(j, 1);
    T_target  = data.cold(j, 2);
    
    if T_current > T_target + 1e-3
        % Over-heated by process exchangers (infeasible)
        penalty = penalty + PENALTY_WEIGHT * (T_current - T_target)^2;
    elseif T_current < T_target - 1e-3
        q_hu = (T_target - T_current) * data.cold(j, 3);
        total_HU_load = total_HU_load + q_hu;
        
        dT1 = data.hot_util(1) - T_target;
        dT2 = data.hot_util(2) - T_current;
        if dT1 < data.dT_min || dT2 < data.dT_min
            penalty = penalty + PENALTY_WEIGHT * 100;
            dT1 = max(dT1, 0.1); dT2 = max(dT2, 0.1);
        end
        
        LMTD = (abs(dT1 - dT2) < 1e-6) * dT1 + (abs(dT1 - dT2) >= 1e-6) * ((dT1 - dT2) / log(dT1 / dT2));
        U = 1 / (1/data.cold(j, 4) + 1/data.hot_util(3));
        Area = q_hu / (U * LMTD);
        capital_cost_heaters = capital_cost_heaters + data.fixed_cost + data.area_coeff * (Area ^ data.area_exp);
    end
end

% --- 5. TOTAL ANNUALIZED COST (TAC) ---
utility_cost = total_HU_load * data.cost_HU + total_CU_load * data.cost_CU;
capital_cost = capital_cost_exchangers + capital_cost_coolers + capital_cost_heaters;
TAC = utility_cost + capital_cost + penalty;

% Save breakdown for inspection
details.TAC          = TAC;
details.utility_cost = utility_cost;
details.capital_cost = capital_cost;
details.penalty      = penalty;
details.HU_load      = total_HU_load;
details.CU_load      = total_CU_load;
details.exchangers   = exchanger_list; % [Stage, Hot, Cold, Q, Area, Cost]
details.T_hot        = T_hot;
details.T_cold       = T_cold;
end