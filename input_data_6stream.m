function data = input_data_6stream()
% INPUT_DATA_6STREAM Loads a standard 6-stream HENS literature benchmark
% 3 Hot Streams, 3 Cold Streams, 3 Stages (No Stream Splits)

% --- 1. HOT STREAMS [Tin (K), Tout (K), FCp (kW/K), h (kW/m^2*K)] ---
data.hot = [
    500, 320, 10.0, 0.8;  % H1
    480, 380, 20.0, 0.8;  % H2
    460, 360, 15.0, 0.8   % H3
];

% --- 2. COLD STREAMS [Tin (K), Tout (K), FCp (kW/K), h (kW/m^2*K)] ---
data.cold = [
    300, 480, 12.0, 0.8;  % C1
    310, 440, 18.0, 0.8;  % C2
    340, 420, 14.0, 0.8   % C3
];

% --- 3. UTILITIES ---
data.hot_util  = [550, 549, 1.2]; % Steam
data.cold_util = [290, 310, 0.8]; % Cooling Water

% --- 4. CONSTRAINTS & COST PARAMETERS ---
data.dT_min     = 10;   % Minimum approach temperature (K)
data.cost_HU    = 80;   % $/kW-yr
data.cost_CU    = 20;   % $/kW-yr
data.fixed_cost = 1200; % $/yr per unit
data.area_coeff = 65;   % $/(m^2 * yr)
data.area_exp   = 0.6;

% --- 5. NETWORK STRUCTURE ---
data.num_hot    = size(data.hot, 1);
data.num_cold   = size(data.cold, 1);
data.num_stages = 3;
end