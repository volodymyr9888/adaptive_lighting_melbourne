clear; clc; close all;

% Melbourne July model:
% - measured 5-minute activity profile from 17:50 to 07:00 local time
% - two selected streets from the CSV dataset
% - counts are distributed over a trailing 1-hour window for smoother switching
% - pedestrians keep 1 lamp at 100%;
%   vehicles/cyclists/e-scooters keep 1 lamp at 100%
%   plus 1 lamp behind/ahead at 50% and 1 lamp behind/ahead at 25%
% - lamps are LED and never switch fully off in adaptive mode;
%   inactive lamps remain at the 48 W minimum level
% - energy is compared across three cases:
%   1) conventional non-LED HPS lamps at maximum power all night
%   2) LED lamps at maximum power all night
%   3) the proposed adaptive LED model
% - exactly three output figures:
%   1) equivalent lighting demand
%   2) energy use
%   3) traffic and pedestrian load

ctx = loadMelbourneLightingContext(pwd);
profile = ctx.profile;
actual = ctx.actual;
model = ctx.model;
streets = ctx.streets;
outputDir = ctx.julyOutputDir;

if ~exist(outputDir, 'dir')
    mkdir(outputDir);
end

[profile, energySummary] = calculateMelbourneLightingResults(profile, actual, streets, model);

disp('================ SÚHRN OSVETLENIA MELBOURNE JÚL ================');
disp(energySummary);

writetable(energySummary, fullfile(outputDir, 'melbourne_july_energy_summary.csv'));
writetable(profile, fullfile(outputDir, 'melbourne_july_5min_model_profile.csv'));

plotLightDemand(profile, streets, model, outputDir);
plotEnergyComparison(energySummary, streets, outputDir);
plotActivityLoad(profile, streets, outputDir);

fprintf('Výstupy modelu Melbourne júl boli uložené do: %s\n', outputDir);

function plotLightDemand(profile, streets, model, outputDir)
fig = figure( ...
    'Name', 'Melbourne júl - potreba adaptívneho osvetlenia', ...
    'Color', 'w', ...
    'Position', [120, 120, 1180, 560], ...
    'ToolBar', 'figure');
ax = axes(fig);
hold(ax, 'on');
palette = streetPalette();

for i = 1:numel(streets)
    street = streets(i);
    colName = sprintf('%s_all_mobility_equivalent_brightness_lamps', street.prefix);
    pctName = sprintf('%s_all_mobility_equivalent_brightness_pct', street.prefix);
    lineHandle = stairs( ...
        ax, ...
        profile.hoursFromStart, ...
        profile.(colName), ...
        'LineWidth', 2.2, ...
        'Color', palette(i,:), ...
        'DisplayName', street.plotLabel);
    configureLineDataTip( ...
        lineHandle, ...
        profile.local_time, ...
        street.fullName, ...
        'Ekvivalent aktívnych lámp', ...
        profile.(colName), ...
        'Podiel nainštalovaných lámp', ...
        profile.(pctName));
end

refLine = yline( ...
    ax, ...
    streets(1).lampCount, ...
    '--', ...
    sprintf('%d lámp na modelovanom úseku', streets(1).lampCount), ...
    'LabelHorizontalAlignment', 'left', ...
    'LabelVerticalAlignment', 'middle', ...
    'Color', [0.55 0.57 0.62], ...
    'LineWidth', 1.1);
refLine.FontSize = 10;
refLine.Annotation.LegendInformation.IconDisplayStyle = 'off';

xlim(ax, [0, max(profile.hoursFromStart) + model.dt_h]);
ylim(ax, [0, max([streets.lampCount]) + 1.5]);
setTimeAxis(ax, profile.hoursFromStart, 2);
xlabel(ax, 'Miestny čas');
ylabel(ax, 'Ekvivalent aktívnych lámp [-]');
titleHandle = title(ax, { ...
    'Potreba adaptívneho osvetlenia počas nočného intervalu', ...
    'Júl 2025, 250 m úsek cesty, krok 5 minút'}, ...
    'FontWeight', 'bold');
titleHandle.Color = [0.12 0.12 0.12];
legendHandle = legend(ax, 'Location', 'northeast', 'Box', 'off');
styleLegend(legendHandle);
styleAxes(ax);

saveFigure(fig, outputDir, '01_light_on_5min_profile.png');
end

function plotEnergyComparison(energySummary, streets, outputDir)
fig = figure( ...
    'Name', 'Melbourne júl - spotreba energie', ...
    'Color', 'w', ...
    'Position', [140, 140, 1080, 560], ...
    'ToolBar', 'figure');
ax = axes(fig);
palette = energyPalette();

energy = [
    energySummary.ConventionalAvgNight_kWh, ...
    energySummary.LedBaselineAvgNight_kWh, ...
    energySummary.AdaptiveAvgNight_kWh
];
barHandles = bar(ax, energy, 'grouped', 'BarWidth', 0.72);
barHandles(1).FaceColor = palette(1,:);
barHandles(1).DisplayName = 'Tradičné HPS';
barHandles(2).FaceColor = palette(2,:);
barHandles(2).DisplayName = 'LED stále zapnuté';
barHandles(3).FaceColor = palette(3,:);
barHandles(3).DisplayName = 'Adaptívne LED';

streetNames = string({streets.fullName})';
configureBarDataTip( ...
    barHandles(1), ...
    streetNames, ...
    "Tradičné HPS", ...
    energySummary.ConventionalAvgNight_kWh, ...
    "Referenčná úspora [%]", ...
    zeros(height(energySummary), 1));
configureBarDataTip( ...
    barHandles(2), ...
    streetNames, ...
    "LED stále zapnuté", ...
    energySummary.LedBaselineAvgNight_kWh, ...
    "Úspora oproti HPS [%]", ...
    energySummary.LedVsConventionalSavings_pct);
configureBarDataTip( ...
    barHandles(3), ...
    streetNames, ...
    "Adaptívne LED", ...
    energySummary.AdaptiveAvgNight_kWh, ...
    "Úspora oproti HPS [%]", ...
    energySummary.SavingsVsConventional_pct);

xticks(ax, 1:numel(streets));
xticklabels(ax, {streets.plotLabel});
ylabel(ax, 'Energia za priemernú júlovú noc [kWh]');
titleHandle = title(ax, { ...
    'Priemerná nočná spotreba energie', ...
    'Tradičné HPS, stále zapnuté LED a adaptívne LED riadenie'}, ...
    'FontWeight', 'bold');
titleHandle.Color = [0.12 0.12 0.12];
ylim(ax, [0, max(energy(:)) * 1.18]);
legendHandle = legend(ax, 'Location', 'northoutside', 'Orientation', 'horizontal', 'Box', 'off');
styleLegend(legendHandle);
styleAxes(ax);

for i = 1:height(energySummary)
    text( ...
        ax, ...
        mean([barHandles(1).XEndPoints(i), barHandles(3).XEndPoints(i)]), ...
        max(energy(i,:)) * 1.04, ...
        sprintf('Úspora adaptívneho režimu: %.1f%% oproti HPS / %.1f%% oproti LED', ...
            energySummary.SavingsVsConventional_pct(i), ...
            energySummary.SavingsVsLedBaseline_pct(i)), ...
        'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'bottom', ...
        'FontSize', 9, ...
        'FontWeight', 'bold', ...
        'Color', [0.18 0.18 0.18]);
end

for k = 1:numel(barHandles)
    text( ...
        ax, ...
        barHandles(k).XEndPoints, ...
        barHandles(k).YEndPoints + 0.18, ...
        compose('%.2f kWh', barHandles(k).YData + 1e-9), ...
        'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'bottom', ...
        'FontSize', 9, ...
        'Color', [0.18 0.18 0.18]);
end

saveFigure(fig, outputDir, '02_energy_baseline_vs_adaptive.png');
end

function plotActivityLoad(profile, streets, outputDir)
fig = figure( ...
    'Name', 'Melbourne júl - dopravná záťaž', ...
    'Color', 'w', ...
    'Position', [150, 150, 1200, 760], ...
    'ToolBar', 'figure');
tileLayout = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
palette = streetPalette();

ax1 = nexttile(tileLayout);
hold(ax1, 'on');
totalSeries = [
    profile.busy_model_avg_total_1h_window_per_5min, ...
    profile.local_model_avg_total_1h_window_per_5min
];
for i = 1:numel(streets)
    lineHandle = stairs( ...
        ax1, ...
        profile.hoursFromStart, ...
        totalSeries(:, i), ...
        'LineWidth', 2.0, ...
        'Color', palette(i,:), ...
        'DisplayName', streets(i).plotLabel);
    configureLineDataTip( ...
        lineHandle, ...
        profile.local_time, ...
        streets(i).fullName, ...
        'Objekty za 5 min', ...
        totalSeries(:, i), ...
        'Profil', ...
        repmat("rozdelené cez 1-hodinové okno", height(profile), 1));
end
xlim(ax1, [0, max(profile.hoursFromStart) + 5/60]);
setTimeAxis(ax1, profile.hoursFromStart, 2);
ylabel(ax1, 'Objekty za 5 min');
titleHandle = title(ax1, 'Celková aktivita');
titleHandle.Color = [0.12 0.12 0.12];
legendHandle = legend(ax1, 'Location', 'northeast', 'Box', 'off');
styleLegend(legendHandle);
styleAxes(ax1);

ax2 = nexttile(tileLayout);
hold(ax2, 'on');
pedSeries = [
    profile.busy_model_avg_pedestrian_1h_window_per_5min, ...
    profile.local_model_avg_pedestrian_1h_window_per_5min
];
for i = 1:numel(streets)
    lineHandle = stairs( ...
        ax2, ...
        profile.hoursFromStart, ...
        pedSeries(:, i), ...
        'LineWidth', 2.0, ...
        'Color', palette(i,:), ...
        'DisplayName', streets(i).plotLabel);
    configureLineDataTip( ...
        lineHandle, ...
        profile.local_time, ...
        streets(i).fullName, ...
        'Chodci za 5 min', ...
        pedSeries(:, i), ...
        'Profil', ...
        repmat("rozdelené cez 1-hodinové okno", height(profile), 1));
end
xlim(ax2, [0, max(profile.hoursFromStart) + 5/60]);
setTimeAxis(ax2, profile.hoursFromStart, 2);
xlabel(ax2, 'Miestny čas');
ylabel(ax2, 'Chodci za 5 min');
titleHandle = title(ax2, 'Aktivita chodcov');
titleHandle.Color = [0.12 0.12 0.12];
legendHandle = legend(ax2, 'Location', 'northeast', 'Box', 'off');
styleLegend(legendHandle);
styleAxes(ax2);

titleHandle = title(tileLayout, { ...
    'Dopravná záťaž počas nočného intervalu', ...
    'Júl 2025, hodnoty rozdelené cez kĺzavé 1-hodinové okno'}, ...
    'FontWeight', 'bold');
titleHandle.Color = [0.12 0.12 0.12];

saveFigure(fig, outputDir, '03_activity_load_5min_profile.png');
end

function setTimeAxis(ax, hoursFromStart, tickStepHours)
if nargin < 3
    tickStepHours = 1;
end

maxHour = ceil(max(hoursFromStart));
tickPositions = 0:tickStepHours:maxHour;
tickLabels = strings(size(tickPositions));
startMinutes = 17 * 60 + 50;

for i = 1:numel(tickPositions)
    totalMinutes = mod(startMinutes + tickPositions(i) * 60, 24 * 60);
    hh = floor(totalMinutes / 60);
    mm = mod(totalMinutes, 60);
    tickLabels(i) = sprintf('%02d:%02d', hh, mm);
end

xticks(ax, tickPositions);
xticklabels(ax, tickLabels);
end

function configureLineDataTip(lineHandle, localTimes, streetName, valueLabel, values, extraLabel, extraValues)
lineHandle.DataTipTemplate.DataTipRows(1) = dataTipTextRow('Miestny čas', string(localTimes));
lineHandle.DataTipTemplate.DataTipRows(2) = dataTipTextRow('Ulica', repmat(string(streetName), numel(values), 1));
lineHandle.DataTipTemplate.DataTipRows(3) = dataTipTextRow(valueLabel, values);

if nargin >= 6 && ~isempty(extraLabel)
    lineHandle.DataTipTemplate.DataTipRows(4) = dataTipTextRow(extraLabel, extraValues);
end
end

function configureBarDataTip(barHandle, streetNames, scenarioName, energyValues, extraLabel, extraValues)
barHandle.DataTipTemplate.DataTipRows(1) = dataTipTextRow('Ulica', streetNames);
barHandle.DataTipTemplate.DataTipRows(2) = dataTipTextRow('Scenár', repmat(string(scenarioName), numel(energyValues), 1));
barHandle.DataTipTemplate.DataTipRows(3) = dataTipTextRow('Energia [kWh]', energyValues);
barHandle.DataTipTemplate.DataTipRows(4) = dataTipTextRow(extraLabel, extraValues);
end

function styleAxes(ax)
ax.Color = 'w';
ax.Box = 'off';
ax.FontName = 'Segoe UI';
ax.FontSize = 11;
ax.LineWidth = 1.0;
ax.XColor = [0.18 0.18 0.18];
ax.YColor = [0.18 0.18 0.18];
ax.GridColor = [0.78 0.80 0.84];
ax.GridAlpha = 0.60;
ax.MinorGridColor = [0.88 0.89 0.92];
ax.MinorGridAlpha = 0.35;
grid(ax, 'on');
ax.Layer = 'top';
end

function styleLegend(legendHandle)
legendHandle.TextColor = [0.12 0.12 0.12];
legendHandle.FontSize = 10;
legendHandle.Color = 'none';
end

function colors = streetPalette()
colors = [
    0.00 0.45 0.74
    0.85 0.33 0.10
];
end

function colors = energyPalette()
colors = [
    0.56 0.35 0.20
    0.16 0.47 0.75
    0.18 0.64 0.32
];
end

function saveFigure(fig, outputDir, fileName)
[~, ~] = enableInteractiveDataTips(fig);
[~, baseName, ~] = fileparts(fileName);
savefig(fig, fullfile(outputDir, [baseName '.fig']));
exportgraphics(fig, fullfile(outputDir, fileName), 'Resolution', 220);
end

function [enabled, message] = enableInteractiveDataTips(fig)
enabled = false;
message = "";

try
    cursorMode = datacursormode(fig);
    cursorMode.Enable = 'on';
    cursorMode.SnapToDataVertex = 'on';
    enabled = true;
catch err
    message = string(err.message);
end
end
