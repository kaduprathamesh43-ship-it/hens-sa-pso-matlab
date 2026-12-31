function data = input_data()
% INPUT_DATA Loads the classic 4-stream HENS benchmark problem
% All temperatures in Kelvin (K), FCp in kW/K, h in kW/(m^2*K)

% --- 1. HOT STREAMS (Need to be cooled down) ---
% Columns: [Supply_Temp (Tin), Target_Temp (Tout), Flowrate*Cp (FCp), Heat_Transfer_Coeff (h)]
data.hot = [
    448, 333, 20, 0.8;   % Stream H1
    423, 303, 40, 0.8    % Stream H2
];

% --- 2. COLD STREAMS (Need to be heated up) ---
% Columns: [Supply_Temp (Tin), Target_Temp (Tout), Flowrate*Cp (FCp), Heat_Transfer_Coeff (h)]
data.cold = [
    293, 408, 30, 0.8;   % Stream C1
    353, 413, 15, 0.8    % Stream C2
];

% --- 3. UTILITIES (External Steam & Cooling Water) ---
data.hot_util  = [500, 499, 1.2];  % [Tin, Tout, h] (Steam)
data.cold_util = [293, 313, 0.8];  % [Tin, Tout, h] (Cooling Water)

% --- 4. CONSTRAINTS & COST PARAMETERS ---
data.dT_min = 10; % Minimum approach temperature (K)

% Utility operating costs ($ per kW-year)
data.cost_HU = 80;  % Hot utility cost ($/kW-yr)
data.cost_CU = 20;  % Cold utility cost ($/kW-yr)

% Capital cost formula for each exchanger/heater/cooler:
% Annualized Capital Cost = fixed_cost + area_coeff * (Area ^ area_exp)
data.fixed_cost = 1000; % Fixed installation cost ($/yr)
data.area_coeff = 60;   % Area cost coefficient ($/(m^2 * yr))
data.area_exp   = 0.6;  % Economy of scale exponent

% --- 5. NETWORK STRUCTURE SETTINGS ---
data.num_hot  = size(data.hot, 1);
data.num_cold = size(data.cold, 1);
data.num_stages = 2; % Number of stages in series (no stream splits)

end