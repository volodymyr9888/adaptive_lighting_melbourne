function brightness = applyAdaptiveLampPattern(brightness, x_m, classConfig, street, halfBrightness, quarterBrightness)
lampIndex = nearestLampIndex(x_m, street.lampX_m);

if classConfig.usesVehicleLampPattern
    brightness(lampIndex) = 1.0;
    halfOffsets = 1:street.vehicleHalfLampsEachSide;
    halfIdx = unique([lampIndex - halfOffsets, lampIndex + halfOffsets]);
    halfIdx = halfIdx(halfIdx >= 1 & halfIdx <= numel(brightness));
    brightness(halfIdx) = max(brightness(halfIdx), halfBrightness);
    quarterOffsets = (street.vehicleHalfLampsEachSide + 1):(street.vehicleHalfLampsEachSide + street.vehicleQuarterLampsEachSide);
    if ~isempty(quarterOffsets)
        quarterIdx = unique([lampIndex - quarterOffsets, lampIndex + quarterOffsets]);
        quarterIdx = quarterIdx(quarterIdx >= 1 & quarterIdx <= numel(brightness));
        brightness(quarterIdx) = max(brightness(quarterIdx), quarterBrightness);
    end
    return;
end

[~, sortIdx] = sort(abs(street.lampX_m - x_m), 'ascend');
activeIdx = sortIdx(1:min(street.singleObjectFullLamps, numel(sortIdx)));
brightness(activeIdx) = 1.0;
end

function lampIndex = nearestLampIndex(x_m, lampPositions_m)
[~, lampIndex] = min(abs(lampPositions_m - x_m));
end
