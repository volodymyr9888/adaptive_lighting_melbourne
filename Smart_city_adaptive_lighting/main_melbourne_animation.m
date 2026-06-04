clear; clc; close all;

% Melbourne adaptive-lighting animation:
% - separate visual project for the thesis presentation
% - uses the same Melbourne MATLAB lighting context as main_melbourne_july
% - pedestrians activate 1 lamp at 100%
% - vehicles/cyclists/e-scooters activate lamps in the pattern 25% - 50% - 100% - 50% - 25%
% - shows the third energy scenario: adaptive LED lighting
% - lamps are LED and never switch fully off; inactive lamps remain at 48 W minimum
% - counts are distributed over a trailing 1-hour window
% - output is an MPEG-4 video plus a preview PNG

ctx = loadMelbourneLightingContext(pwd);
actual = ctx.actual;
streets = addAnimationVisualProps(ctx.streets);
outputDir = ctx.animationOutputDir;

if ~exist(outputDir, 'dir')
    mkdir(outputDir);
end

cfg.selectedDate = '2025-07-01';
cfg.startTime = '17:50:00';
cfg.durationMinutes = 60;
cfg.frameStep_s = 5;
cfg.videoFrameRate = 12;
cfg.videoResolution = [1440, 900];
cfg.quarterBrightness = ctx.model.quarterBrightness;
cfg.vehicleHalfBrightness = ctx.model.vehicleHalfBrightness;
cfg.detectorX_m = 0;
cfg.previewDelayMinutes = 10;
cfg.videoFileName = 'melbourne_adaptive_animation_2025_07_01_1750_60min.mp4';
cfg.previewFileName = 'melbourne_adaptive_animation_preview.png';
cfg.summaryFileName = 'melbourne_adaptive_animation_summary.txt';
cfg.startDateTime = datetime( ...
    sprintf('%s %s', cfg.selectedDate, cfg.startTime), ...
    'InputFormat', 'yyyy-MM-dd HH:mm:ss');
cfg.endDateTime = cfg.startDateTime + minutes(cfg.durationMinutes);

classes = buildClassConfig();
events = buildObjectEvents(actual, streets, classes, cfg);

videoPath = fullfile(outputDir, cfg.videoFileName);
previewPath = fullfile(outputDir, cfg.previewFileName);
summaryPath = fullfile(outputDir, cfg.summaryFileName);
[videoPath, previewPath, summaryPath] = resolveAnimationOutputPaths(videoPath, previewPath, summaryPath);

summary = animateLightingScene(events, streets, classes, cfg, videoPath, previewPath);
writeAnimationSummary(summary, streets, cfg, videoPath, previewPath, summaryPath);

fprintf('Video animácie bolo uložené do: %s\n', videoPath);
fprintf('Náhľad animácie bol uložený do: %s\n', previewPath);
fprintf('Súhrn animácie bol uložený do: %s\n', summaryPath);

function classes = buildClassConfig()
classes = [
    struct( ...
        'id', "vehicle", ...
        'countColumn', "model_vehicle_1h_window_count", ...
        'speedField', "vehicleSpeed_mps", ...
        'marker', 's', ...
        'markerSize', 54, ...
        'color', [0.16, 0.46, 0.90], ...
        'laneOffset', 0.00, ...
        'usesVehicleLampPattern', true)
    struct( ...
        'id', "pedestrian", ...
        'countColumn', "model_pedestrian_1h_window_count", ...
        'speedField', "pedestrianSpeed_mps", ...
        'marker', 'o', ...
        'markerSize', 40, ...
        'color', [0.90, 0.44, 0.12], ...
        'laneOffset', -0.11, ...
        'usesVehicleLampPattern', false)
    struct( ...
        'id', "cyclist", ...
        'countColumn', "model_cyclist_1h_window_count", ...
        'speedField', "cyclistSpeed_mps", ...
        'marker', '^', ...
        'markerSize', 46, ...
        'color', [0.14, 0.62, 0.36], ...
        'laneOffset', 0.11, ...
        'usesVehicleLampPattern', true)
    struct( ...
        'id', "escooter", ...
        'countColumn', "model_escooter_1h_window_count", ...
        'speedField', "escooterSpeed_mps", ...
        'marker', 'd', ...
        'markerSize', 38, ...
        'color', [0.62, 0.22, 0.78], ...
        'laneOffset', -0.22, ...
        'usesVehicleLampPattern', true)
];
end

function events = buildObjectEvents(actual, streets, classes, cfg)
intervalDuration_s = 300;
events = repmat(struct( ...
    'streetIdx', 0, ...
    'classIdx', 0, ...
    'spawnTime', datetime.empty, ...
    'endTime', datetime.empty, ...
    'speed_mps', 0, ...
    'travelDistance_m', 0, ...
    'laneY', 0), 0, 1);

for streetIdx = 1:numel(streets)
    streetMask = strcmp(string(actual.street_id), streets(streetIdx).id);
    timeMask = actual.local_datetime >= cfg.startDateTime & ...
        actual.local_datetime < cfg.endDateTime;
    streetRows = actual(streetMask & timeMask, :);
    streetRows = sortrows(streetRows, 'local_datetime');

    if isempty(streetRows)
        error('No rows found for %s in the requested animation window.', streets(streetIdx).id);
    end

    residualByClass = zeros(1, numel(classes));
    pathCounterByClass = zeros(1, numel(classes));

    for rowIdx = 1:height(streetRows)
        intervalStart = streetRows.local_datetime(rowIdx);
        for classIdx = 1:numel(classes)
            countColumn = classes(classIdx).countColumn;
            desiredCount = double(streetRows.(countColumn)(rowIdx));
            residualByClass(classIdx) = residualByClass(classIdx) + desiredCount;
            spawnCount = floor(residualByClass(classIdx) + 1e-9);
            residualByClass(classIdx) = residualByClass(classIdx) - spawnCount;

            if spawnCount <= 0
                continue;
            end

            speed_mps = streets(streetIdx).(classes(classIdx).speedField);
            spawnOffsets_s = ((0:(spawnCount - 1)) + 0.5) * (intervalDuration_s / spawnCount);

            for spawnIdx = 1:spawnCount
                pathCounterByClass(classIdx) = pathCounterByClass(classIdx) + 1;
                if mod(pathCounterByClass(classIdx), 2) == 1
                    travelDistance_m = streets(streetIdx).roadLength_m;
                else
                    travelDistance_m = 0.5 * streets(streetIdx).roadLength_m;
                end

                event.spawnTime = intervalStart + seconds(spawnOffsets_s(spawnIdx));
                event.endTime = event.spawnTime + seconds(travelDistance_m / speed_mps);
                event.streetIdx = streetIdx;
                event.classIdx = classIdx;
                event.speed_mps = speed_mps;
                event.travelDistance_m = travelDistance_m;
                event.laneY = streets(streetIdx).vehicleLaneY + classes(classIdx).laneOffset;
                events(end + 1, 1) = event; %#ok<AGROW>
            end
        end
    end
end
end

function streets = addAnimationVisualProps(streets)
visualDefs = [
    struct('baseY', 2.10, 'roadColor', [0.20, 0.23, 0.27], 'labelColor', [0.12, 0.20, 0.30])
    struct('baseY', 0.80, 'roadColor', [0.22, 0.25, 0.29], 'labelColor', [0.25, 0.16, 0.12])
];

for i = 1:numel(streets)
    streets(i).baseY = visualDefs(i).baseY;
    streets(i).roadColor = visualDefs(i).roadColor;
    streets(i).labelColor = visualDefs(i).labelColor;
    streets(i).lampY = streets(i).baseY + 0.18;
    streets(i).vehicleLaneY = streets(i).baseY;
    streets(i).activeRoadTextY = streets(i).baseY - 0.24;
    streets(i).detectorLabelY = streets(i).baseY + 0.35;
end
end

function summary = animateLightingScene(events, streets, classes, cfg, videoPath, previewPath)
dimLampColor = [0.38, 0.40, 0.44];
quarterLampColor = [0.84, 0.78, 0.46];
halfLampColor = [0.98, 0.72, 0.24];
fullLampColor = [1.00, 0.96, 0.44];
lampBaseSize = 170;
lampHighlightSize = 260;

timeVector = cfg.startDateTime:seconds(cfg.frameStep_s):cfg.endDateTime;
if timeVector(end) > cfg.endDateTime
    timeVector(end) = [];
end

fig = figure( ...
    'Name', 'Melbourne - animácia adaptívneho osvetlenia', ...
    'Color', 'w', ...
    'Position', [80, 80, cfg.videoResolution]);
ax = axes('Parent', fig, 'Position', [0.05, 0.10, 0.68, 0.82]);
hold(ax, 'on');
axis(ax, 'off');
xlim(ax, [-15, max([streets.roadLength_m]) + 20]);
ylim(ax, [0.10, 2.65]);

statusAx = axes('Parent', fig, 'Position', [0.76, 0.10, 0.21, 0.82]);
axis(statusAx, 'off');
hold(statusAx, 'on');
xlim(statusAx, [0, 1]);
ylim(statusAx, [0, 1]);

for i = 1:numel(streets)
    street = streets(i);
    drawStreetBase(ax, street, cfg.detectorX_m);
    lampHandles(i) = scatter( ... %#ok<AGROW>
        ax, street.lampX_m, repmat(street.lampY, 1, numel(street.lampX_m)), ...
        lampBaseSize, repmat(dimLampColor, numel(street.lampX_m), 1), ...
        'filled', 'MarkerEdgeColor', [0.20, 0.20, 0.22], 'LineWidth', 0.8);
end

for streetIdx = 1:numel(streets)
    for classIdx = 1:numel(classes)
        objectHandles(streetIdx, classIdx) = scatter( ... %#ok<AGROW>
            ax, nan, nan, classes(classIdx).markerSize, ...
            classes(classIdx).color, ...
            'filled', ...
            'Marker', classes(classIdx).marker, ...
            'MarkerEdgeColor', [0.10, 0.10, 0.12], ...
            'LineWidth', 0.6);
    end
end

title(ax, 'Animácia adaptívneho verejného osvetlenia', 'FontSize', 15, 'FontWeight', 'bold');
subtitle(ax, ...
    'Rovnaký MATLAB model ako v hlavnom výpočte: chodci aktivujú 1 lampu na 100 %; vozidlá, cyklisti a kolobežky používajú profil 25 % - 50 % - 100 % - 50 % - 25 %', ...
    'Color', [0.25, 0.25, 0.28]);
ax.Title.Color = [0.14, 0.14, 0.16];

timeText = text(statusAx, 0.0, 0.96, '', 'FontSize', 13, 'FontWeight', 'bold', ...
    'VerticalAlignment', 'top', 'Color', [0.14, 0.14, 0.16]);
modeText = text(statusAx, 0.0, 0.90, ...
    sprintf('Model: spoločný MATLAB kontext\n60 min, krok simulácie 5 s'), ...
    'FontSize', 10, 'Color', [0.18, 0.18, 0.22], 'VerticalAlignment', 'top');
legendText = text(statusAx, 0.0, 0.80, ...
    sprintf(['Vozidlo = modrý štvorec\nChodec = oranžový kruh\n' ...
             'Cyklista = zelený trojuholník\nKolobežka = fialový kosoštvorec\n' ...
             'Farby lámp: minimum / 25%% / 50%% / 100%%']), ...
    'FontSize', 10, 'VerticalAlignment', 'top', 'Color', [0.18, 0.18, 0.22]);
streetStatusText(1) = text(statusAx, 0.0, 0.56, '', 'FontSize', 10, ...
    'VerticalAlignment', 'top', 'Color', [0.18, 0.18, 0.22]); %#ok<AGROW>
streetStatusText(2) = text(statusAx, 0.0, 0.28, '', 'FontSize', 10, ...
    'VerticalAlignment', 'top', 'Color', [0.18, 0.18, 0.22]); %#ok<AGROW>

writer = VideoWriter(videoPath, 'MPEG-4');
writer.FrameRate = cfg.videoFrameRate;
open(writer);

cumulativeEnergy_kWh = zeros(1, numel(streets));
previewSaved = false;
previewThresholdFrame = max(2, round((cfg.previewDelayMinutes * 60) / cfg.frameStep_s));

for frameIdx = 1:numel(timeVector)
    currentTime = timeVector(frameIdx);
    [objectData, lampState, streetMetrics] = evaluateFrame(events, streets, classes, currentTime, cfg);

    if frameIdx > 1
        dt_h = hours(timeVector(frameIdx) - timeVector(frameIdx - 1));
        for streetIdx = 1:numel(streets)
            cumulativeEnergy_kWh(streetIdx) = cumulativeEnergy_kWh(streetIdx) + ...
                streetMetrics(streetIdx).adaptivePower_W * dt_h / 1000;
        end
    end

    for streetIdx = 1:numel(streets)
        [lampColors, lampSizes] = buildLampVisuals( ...
            lampState(streetIdx).brightness, ...
            dimLampColor, ...
            quarterLampColor, ...
            halfLampColor, ...
            fullLampColor, ...
            lampBaseSize, ...
            lampHighlightSize);
        set(lampHandles(streetIdx), 'CData', lampColors, 'SizeData', lampSizes);

        for classIdx = 1:numel(classes)
            set(objectHandles(streetIdx, classIdx), ...
                'XData', objectData{streetIdx, classIdx}, ...
                'YData', repmat(streets(streetIdx).vehicleLaneY + classes(classIdx).laneOffset, ...
                    1, numel(objectData{streetIdx, classIdx})));
        end

        set(streetStatusText(streetIdx), 'String', buildStreetStatusText( ...
            streets(streetIdx), streetMetrics(streetIdx), cumulativeEnergy_kWh(streetIdx)));
    end

    set(timeText, 'String', sprintf('Simulovaný čas\n%s', datestr(currentTime, 'yyyy-mm-dd HH:MM:SS')));

    drawnow;
    if ~previewSaved && frameIdx >= previewThresholdFrame
        exportgraphics(fig, previewPath, 'Resolution', 150);
        previewSaved = true;
    end

    writeVideo(writer, getframe(fig));
end

close(writer);
if ~previewSaved
    exportgraphics(fig, previewPath, 'Resolution', 150);
end
close(fig);

summary.videoPath = videoPath;
summary.previewPath = previewPath;
summary.startDateTime = cfg.startDateTime;
summary.endDateTime = cfg.endDateTime;
summary.frames = numel(timeVector);
summary.cumulativeEnergy_kWh = cumulativeEnergy_kWh;
summary.totalObjectsByStreet = zeros(1, numel(streets));
summary.vehiclesByStreet = zeros(1, numel(streets));
summary.pedestriansByStreet = zeros(1, numel(streets));
summary.cyclistsByStreet = zeros(1, numel(streets));
summary.escootersByStreet = zeros(1, numel(streets));
for streetIdx = 1:numel(streets)
    eventMask = [events.streetIdx] == streetIdx;
    classValues = [events.classIdx];
    summary.totalObjectsByStreet(streetIdx) = sum(eventMask);
    summary.vehiclesByStreet(streetIdx) = sum(eventMask & classValues == 1);
    summary.pedestriansByStreet(streetIdx) = sum(eventMask & classValues == 2);
    summary.cyclistsByStreet(streetIdx) = sum(eventMask & classValues == 3);
    summary.escootersByStreet(streetIdx) = sum(eventMask & classValues == 4);
end
end

function drawStreetBase(ax, street, detectorX_m)
roadHalfHeight = 0.07;
patch(ax, ...
    [0, street.roadLength_m, street.roadLength_m, 0], ...
    [street.baseY - roadHalfHeight, street.baseY - roadHalfHeight, ...
     street.baseY + roadHalfHeight, street.baseY + roadHalfHeight], ...
    street.roadColor, ...
    'EdgeColor', [0.12, 0.12, 0.14], ...
    'LineWidth', 0.8);

plot(ax, [0, street.roadLength_m], [street.baseY - 0.14, street.baseY - 0.14], ...
    ':', 'Color', [0.55, 0.55, 0.60], 'LineWidth', 0.8);

text(ax, 0, street.baseY + 0.30, street.plotLabel, ...
    'FontWeight', 'bold', 'FontSize', 12, 'Color', street.labelColor, ...
    'VerticalAlignment', 'middle');
text(ax, street.roadLength_m, street.baseY + 0.30, ...
    sprintf('%d m / %d lámp', round(street.roadLength_m), round(street.lampCount)), ...
    'HorizontalAlignment', 'right', 'FontSize', 10, 'Color', [0.28, 0.28, 0.32]);

plot(ax, [detectorX_m, detectorX_m], [street.baseY - 0.22, street.baseY + 0.22], ...
    '--', 'Color', [0.82, 0.16, 0.16], 'LineWidth', 1.1);
text(ax, detectorX_m + 2, street.detectorLabelY, 'Detektor', ...
    'Color', [0.70, 0.12, 0.12], 'FontSize', 9, 'HorizontalAlignment', 'left');
end

function [objectData, lampState, streetMetrics] = evaluateFrame(events, streets, classes, currentTime, cfg)
objectData = cell(numel(streets), numel(classes));
lampState = repmat(struct('brightness', []), 1, numel(streets));
streetMetrics = repmat(struct( ...
    'fullLampCount', 0, ...
    'halfLampCount', 0, ...
    'quarterLampCount', 0, ...
    'dimmedLampCount', 0, ...
    'equivalentLampCount', 0, ...
    'adaptivePower_W', 0, ...
    'vehicleCount', 0, ...
    'pedestrianCount', 0, ...
    'cyclistCount', 0, ...
    'escooterCount', 0), 1, numel(streets));

for streetIdx = 1:numel(streets)
    lampState(streetIdx).brightness = zeros(1, streets(streetIdx).lampCount);
end

for eventIdx = 1:numel(events)
    event = events(eventIdx);
    if currentTime < event.spawnTime || currentTime >= event.endTime
        continue;
    end

    streetIdx = event.streetIdx;
    classIdx = event.classIdx;
    elapsed_s = seconds(currentTime - event.spawnTime);
    x_m = min(event.travelDistance_m, elapsed_s * event.speed_mps);
    objectData{streetIdx, classIdx}(end + 1) = x_m; %#ok<AGROW>

    streetMetrics(streetIdx) = incrementObjectCounter(streetMetrics(streetIdx), classIdx);
    lampState(streetIdx).brightness = applyAdaptiveLampPattern( ...
        lampState(streetIdx).brightness, ...
        x_m, ...
        classes(classIdx), ...
        streets(streetIdx), ...
        cfg.vehicleHalfBrightness, ...
        cfg.quarterBrightness);
end

for streetIdx = 1:numel(streets)
    brightnessMetrics = summarizeAdaptiveLampState( ...
        lampState(streetIdx).brightness, ...
        streets(streetIdx), ...
        cfg.vehicleHalfBrightness, ...
        cfg.quarterBrightness);
    streetMetrics(streetIdx).fullLampCount = brightnessMetrics.fullLampCount;
    streetMetrics(streetIdx).halfLampCount = brightnessMetrics.halfLampCount;
    streetMetrics(streetIdx).quarterLampCount = brightnessMetrics.quarterLampCount;
    streetMetrics(streetIdx).dimmedLampCount = brightnessMetrics.dimmedLampCount;
    streetMetrics(streetIdx).equivalentLampCount = brightnessMetrics.equivalentLampCount;
    streetMetrics(streetIdx).adaptivePower_W = brightnessMetrics.adaptivePower_W;
end
end

function metric = incrementObjectCounter(metric, classIdx)
switch classIdx
    case 1
        metric.vehicleCount = metric.vehicleCount + 1;
    case 2
        metric.pedestrianCount = metric.pedestrianCount + 1;
    case 3
        metric.cyclistCount = metric.cyclistCount + 1;
    case 4
        metric.escooterCount = metric.escooterCount + 1;
end
end

function [lampColors, lampSizes] = buildLampVisuals(brightness, dimLampColor, quarterLampColor, halfLampColor, fullLampColor, lampBaseSize, lampHighlightSize)
lampColors = repmat(dimLampColor, numel(brightness), 1);
lampSizes = lampBaseSize * ones(numel(brightness), 1);

quarterMask = brightness >= 0.24 & brightness < 0.49;
halfMask = brightness >= 0.49 & brightness < 0.99;
fullMask = brightness >= 0.99;

lampColors(quarterMask, :) = repmat(quarterLampColor, sum(quarterMask), 1);
lampColors(halfMask, :) = repmat(halfLampColor, sum(halfMask), 1);
lampColors(fullMask, :) = repmat(fullLampColor, sum(fullMask), 1);

lampSizes(quarterMask) = lampBaseSize + 0.22 * (lampHighlightSize - lampBaseSize);
lampSizes(halfMask) = lampBaseSize + 0.45 * (lampHighlightSize - lampBaseSize);
lampSizes(fullMask) = lampHighlightSize;
end

function textValue = buildStreetStatusText(street, metric, cumulativeEnergy_kWh)
textValue = sprintf([ ...
    '%s\n' ...
    'Aktuálny výkon: %.1f W\n' ...
    'Energia vo videu: %.3f kWh\n' ...
    'Lampy: %d naplno / %d na 50 %% / %d na 25 %% / %d minimum\n' ...
    'Ekvivalent jasu: %.2f z %d lámp\n' ...
    'Objekty teraz: %d vozidiel, %d chodcov,\n' ...
    '%d cyklistov, %d kolobežiek'], ...
    street.plotLabel, ...
    metric.adaptivePower_W, ...
    cumulativeEnergy_kWh, ...
    metric.fullLampCount, ...
    metric.halfLampCount, ...
    metric.quarterLampCount, ...
    metric.dimmedLampCount, ...
    metric.equivalentLampCount, ...
    street.lampCount, ...
    metric.vehicleCount, ...
    metric.pedestrianCount, ...
    metric.cyclistCount, ...
    metric.escooterCount);
end

function writeAnimationSummary(summary, streets, cfg, videoPath, previewPath, summaryPath)
lines = strings(0, 1);
lines(end + 1) = "Súhrn animácie adaptívneho osvetlenia Melbourne";
lines(end + 1) = "";
lines(end + 1) = "Výstupné súbory:";
lines(end + 1) = "  Video:  " + string(videoPath);
lines(end + 1) = "  Náhľad: " + string(previewPath);
lines(end + 1) = "";
lines(end + 1) = sprintf('Simulovaný interval: %s až %s', ...
    datestr(cfg.startDateTime, 'yyyy-mm-dd HH:MM:SS'), ...
    datestr(cfg.endDateTime, 'yyyy-mm-dd HH:MM:SS'));
lines(end + 1) = sprintf('Krok snímky: %d s, snímková frekvencia videa: %d fps, počet snímok: %d', ...
    cfg.frameStep_s, cfg.videoFrameRate, summary.frames);
lines(end + 1) = "";
lines(end + 1) = "Poznámky k modelu:";
lines(end + 1) = "  - Animácia zobrazuje iba adaptívny LED scenár";
lines(end + 1) = "  - Chodec -> 1 lampa na 100 % jasu";
lines(end + 1) = "  - Vozidlo/cyklista/kolobežka -> profil lámp 25 % - 50 % - 100 % - 50 % - 25 %";
lines(end + 1) = "  - LED lampy sa nikdy úplne nevypnú; neaktívne lampy zostávajú na minime 48 W";
lines(end + 1) = "  - Animácia používa rovnaký MATLAB kontext ako main_melbourne_july";
lines(end + 1) = "  - Počty objektov sú rozdelené cez kĺzavé 1-hodinové okno";
lines(end + 1) = "  - 50 % objektov prejde celých 250 m, 50 % objektov prejde 125 m";
lines(end + 1) = "";

for streetIdx = 1:numel(streets)
    lines(end + 1) = sprintf('%s:', streets(streetIdx).plotLabel);
    lines(end + 1) = sprintf('  Energia vo video intervale: %.3f kWh', summary.cumulativeEnergy_kWh(streetIdx));
    lines(end + 1) = sprintf('  Vygenerované objekty: %d spolu', summary.totalObjectsByStreet(streetIdx));
    lines(end + 1) = sprintf('    Vozidlá: %d', summary.vehiclesByStreet(streetIdx));
    lines(end + 1) = sprintf('    Chodci: %d', summary.pedestriansByStreet(streetIdx));
    lines(end + 1) = sprintf('    Cyklisti: %d', summary.cyclistsByStreet(streetIdx));
    lines(end + 1) = sprintf('    Kolobežky: %d', summary.escootersByStreet(streetIdx));
    lines(end + 1) = "";
end

fid = fopen(summaryPath, 'w');
if fid == -1
    error('Could not open summary file for writing: %s', summaryPath);
end
cleanup = onCleanup(@() fclose(fid));
fprintf(fid, '%s\n', lines);
end

function [videoPathOut, previewPathOut, summaryPathOut] = resolveAnimationOutputPaths(videoPath, previewPath, summaryPath)
fallbackSuffix = "";

if ~prepareOutputPath(videoPath)
    fallbackSuffix = "_" + string(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
end

if strlength(fallbackSuffix) > 0
    videoPathOut = appendSuffixToPath(videoPath, fallbackSuffix);
    previewPathOut = appendSuffixToPath(previewPath, fallbackSuffix);
    summaryPathOut = appendSuffixToPath(summaryPath, fallbackSuffix);
else
    videoPathOut = videoPath;
    previewPathOut = previewPath;
    summaryPathOut = summaryPath;
end

prepareOutputPath(previewPathOut);
prepareOutputPath(summaryPathOut);
end

function ok = prepareOutputPath(filePath)
ok = true;
if ~isfile(filePath)
    return;
end

try
    delete(filePath);
catch
    ok = false;
end
end

function filePathOut = appendSuffixToPath(filePath, suffix)
[folderPath, baseName, ext] = fileparts(filePath);
filePathOut = fullfile(folderPath, baseName + suffix + ext);
end
