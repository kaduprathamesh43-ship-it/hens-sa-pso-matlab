function plot_results(data, info, all_histories, t_serial, t_parallel)
% PLOT_RESULTS Generates convergence, speedup, and HEN grid diagrams

% --- FIGURE 1: CONVERGENCE CURVES ACROSS PARALLEL CHAINS ---
figure('Name', 'Convergence Curve', 'Color', 'w');
hold on; grid on;
for c = 1:length(all_histories)
    h = all_histories{c};
    plot(1:size(h,1), h(:, 3), 'LineWidth', 1.8, 'DisplayName', sprintf('Chain %d', c));
end
xlabel('SA Iteration', 'FontWeight', 'bold');
ylabel('Best Total Annualized Cost ($/yr)', 'FontWeight', 'bold');
title('Parallel SA + PSO Convergence Profile', 'FontSize', 12);
legend('Location', 'northeast');
hold off;

% --- FIGURE 2: SERIAL VS PARALLEL EXECUTION TIME ---
if nargin >= 5 && ~isempty(t_serial) && ~isempty(t_parallel)
    figure('Name', 'Parallel Speedup', 'Color', 'w');
    bar([t_serial, t_parallel], 0.5, 'FaceColor', [0.2 0.5 0.8]);
    set(gca, 'XTickLabel', {'Serial (1 Core)', 'Parallel (Multi-Core)'}, 'FontWeight', 'bold');
    ylabel('Execution Time (Seconds)', 'FontWeight', 'bold');
    speedup = t_serial / t_parallel;
    title(sprintf('Computational Time Comparison (Speedup = %.2fx)', speedup), 'FontSize', 12);
    grid on;
end

% --- FIGURE 3: HEAT EXCHANGER NETWORK GRID DIAGRAM ---
figure('Name', 'HEN Grid Diagram', 'Color', 'w');
hold on; axis off;

num_h = data.num_hot;
num_c = data.num_cold;
num_s = data.num_stages;
total_streams = num_h + num_c;

% Draw Hot Streams (Top rows, flowing left -> right)
for i = 1:num_h
    y = total_streams - i + 1;
    plot([0, num_s + 1], [y, y], 'r-', 'LineWidth', 2.2);
    text(-0.1, y, sprintf('H%d (%.0fK)', i, data.hot(i,1)), 'HorizontalAlignment', 'right', 'Color', 'r', 'FontWeight', 'bold');
    text(num_s + 1.1, y, sprintf('%.0fK', data.hot(i,2)), 'HorizontalAlignment', 'left', 'Color', 'r', 'FontWeight', 'bold');
    
    % Draw Cooler if needed
    if info.T_hot(i, end) > data.hot(i, 2) + 0.5
        q_cu = (info.T_hot(i, end) - data.hot(i, 2)) * data.hot(i, 3);
        plot(num_s + 0.6, y, 'bo', 'MarkerSize', 14, 'MarkerFaceColor', [0.7 0.9 1], 'LineWidth', 1.5);
        text(num_s + 0.6, y + 0.25, sprintf('C: %.0fkW', q_cu), 'HorizontalAlignment', 'center', 'FontSize', 8, 'Color', 'b');
    end
end

% Draw Cold Streams (Bottom rows, flowing right -> left)
for j = 1:num_c
    y = num_c - j + 1;
    plot([0, num_s + 1], [y, y], 'b-', 'LineWidth', 2.2);
    text(-0.1, y, sprintf('C%d (%.0fK)', j, data.cold(j,2)), 'HorizontalAlignment', 'right', 'Color', 'b', 'FontWeight', 'bold');
    text(num_s + 1.1, y, sprintf('%.0fK', data.cold(j,1)), 'HorizontalAlignment', 'left', 'Color', 'b', 'FontWeight', 'bold');
    
    % Draw Heater if needed
    if info.T_cold(j, 1) < data.cold(j, 2) - 0.5
        q_hu = (data.cold(j, 2) - info.T_cold(j, 1)) * data.cold(j, 3);
        plot(0.4, y, 'ro', 'MarkerSize', 14, 'MarkerFaceColor', [1 0.8 0.8], 'LineWidth', 1.5);
        text(0.4, y - 0.25, sprintf('H: %.0fkW', q_hu), 'HorizontalAlignment', 'center', 'FontSize', 8, 'Color', 'r');
    end
end

% Draw Process Heat Exchangers
ex_list = info.exchangers; % [Stage, Hot, Cold, Q, Area, Cost]
for idx = 1:size(ex_list, 1)
    k = ex_list(idx, 1);
    i = ex_list(idx, 2);
    j = ex_list(idx, 3);
    q_val = ex_list(idx, 4);
    
    x_pos = k;
    y_hot  = total_streams - i + 1;
    y_cold = num_c - j + 1;
    
    plot([x_pos, x_pos], [y_cold, y_hot], 'k-', 'LineWidth', 1.8);
    plot(x_pos, y_hot,  'ko', 'MarkerSize', 10, 'MarkerFaceColor', 'y');
    plot(x_pos, y_cold, 'ko', 'MarkerSize', 10, 'MarkerFaceColor', 'y');
    text(x_pos + 0.08, (y_hot + y_cold)/2, sprintf('Q = %.0f kW', q_val), 'FontWeight', 'bold', 'FontSize', 9, 'BackgroundColor', 'w');
end

xlim([-0.8, num_s + 1.8]);
ylim([0.3, total_streams + 0.8]);
title(sprintf('Optimal Non-Split Heat Exchanger Network (TAC = $%.2f/yr)', info.TAC), 'FontSize', 12);
hold off;
end