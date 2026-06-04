function ctx = loadMelbourneLightingContext(baseDir)
if nargin < 1 || strlength(string(baseDir)) == 0
    baseDir = pwd;
end

dataDir = fullfile(baseDir, 'data');
paths.profile = fullfile(dataDir, 'melbourne_july_night_5min_light_profile_wide.csv');
paths.actual = fullfile(dataDir, 'melbourne_july_night_5min_light_profile_actual_complete.csv');

if ~isfile(paths.profile)
    error('Missing input file: %s', paths.profile);
end

if ~isfile(paths.actual)
    error('Missing input file: %s', paths.actual);
end

profile = readtable(paths.profile);
profile.hoursFromStart = localTimeToHoursFromStart(profile.local_time, '17:50:00');
profile = sortrows(profile, 'hoursFromStart');

actual = readtable(paths.actual, 'TextType', 'string');
actual.local_datetime = datetime(actual.local_datetime, 'InputFormat', 'yyyy-MM-dd HH:mm:ss');
actual = sortrows(actual, {'street_id', 'local_datetime'});

model = struct( ...
    'dt_h', 5 / 60, ...
    'nJulyNights', 31, ...
    'profileMode', 'all_mobility', ...
    'lightingStartTime', '17:50:00', ...
    'quarterBrightness', 0.25, ...
    'vehicleHalfBrightness', 0.5, ...
    'defaultLedLampPower_W', 135, ...
    'defaultDimmedPower_W', 48);

streets = buildStreetConfig(actual, model);

ctx = struct( ...
    'baseDir', baseDir, ...
    'dataDir', dataDir, ...
    'julyOutputDir', fullfile(baseDir, 'outputs_melbourne_july'), ...
    'animationOutputDir', fullfile(baseDir, 'outputs_melbourne_animation'), ...
    'paths', paths, ...
    'profile', profile, ...
    'actual', actual, ...
    'model', model, ...
    'streets', streets);
end

function streets = buildStreetConfig(actual, model)
streetDefs = [
    struct( ...
        'id', 'la_trobe_busy', ...
        'plotLabel', 'La Trobe St', ...
        'fullName', 'La Trobe St', ...
        'prefix', 'busy')
    struct( ...
        'id', 'drummond_reading_local', ...
        'plotLabel', 'Drummond St', ...
        'fullName', 'Drummond St', ...
        'prefix', 'local')
];

streets = streetDefs;
for i = 1:numel(streetDefs)
    rowMask = strcmp(string(actual.street_id), streetDefs(i).id);
    if ~any(rowMask)
        error('Street data not found for %s.', streetDefs(i).id);
    end

    row = actual(find(rowMask, 1, 'first'), :);
    streets(i).roadLength_m = double(row.road_length_m);
    streets(i).lampSpacing_m = double(row.lamp_spacing_m);
    streets(i).lampCount = double(row.model_lamp_count);
    streets(i).lampPower_W = model.defaultLedLampPower_W;
    streets(i).ledLampPower_W = model.defaultLedLampPower_W;
    streets(i).dimmedPower_W = model.defaultDimmedPower_W;
    if strcmp(streetDefs(i).id, 'la_trobe_busy')
        streets(i).conventionalLampPower_W = 250;
    else
        streets(i).conventionalLampPower_W = 150;
    end
    streets(i).halfPower_W = streets(i).dimmedPower_W + ...
        model.vehicleHalfBrightness * (streets(i).lampPower_W - streets(i).dimmedPower_W);
    streets(i).quarterPower_W = streets(i).dimmedPower_W + ...
        model.quarterBrightness * (streets(i).lampPower_W - streets(i).dimmedPower_W);
    streets(i).vehicleSpeed_mps = double(row.vehicle_speed_mps);
    streets(i).pedestrianSpeed_mps = double(row.pedestrian_speed_mps);
    streets(i).cyclistSpeed_mps = double(row.cyclist_speed_mps);
    streets(i).escooterSpeed_mps = double(row.escooter_speed_mps);
    streets(i).expectedPathDistance_m = double(row.model_expected_path_distance_m);
    streets(i).vehicleFullLamps = double(row.vehicle_full_lamps);
    streets(i).vehicleHalfLampsEachSide = double(row.vehicle_half_lamps_each_side);
    streets(i).vehicleHalfLampsTotal = double(row.vehicle_half_lamps_total);
    streets(i).vehicleQuarterLampsEachSide = double(row.vehicle_quarter_lamps_each_side);
    streets(i).vehicleQuarterLampsTotal = double(row.vehicle_quarter_lamps_total);
    streets(i).singleObjectFullLamps = double(row.single_object_full_lamps);
    streets(i).lampX_m = (0:(streets(i).lampCount - 1)) * streets(i).lampSpacing_m + ...
        streets(i).lampSpacing_m / 2;
end
end

function hoursFromStart = localTimeToHoursFromStart(localTimeValues, startTime)
timeText = string(localTimeValues);
startParts = split(string(startTime), ':');
startMinutes = str2double(startParts(1)) * 60 + str2double(startParts(2));

parts = split(timeText, ':');
timeMinutes = str2double(parts(:,1)) * 60 + str2double(parts(:,2));

hoursFromStart = (timeMinutes - startMinutes) / 60;
hoursFromStart(hoursFromStart < 0) = hoursFromStart(hoursFromStart < 0) + 24;
end
