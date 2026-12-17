import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

class TacticalArcView extends WatchUi.WatchFace {

    // Strict FR245 64-color RGB222 palette (channels in {00, 55, AA, FF})
    private const COLOR_BG         = Graphics.COLOR_BLACK;
    private const COLOR_TEXT       = Graphics.COLOR_WHITE;
    private const COLOR_GREEN      = 0x55FF00;
    private const COLOR_GREEN_MID  = 0x00AA00;
    private const COLOR_GREEN_DARK = 0x005500;
    private const COLOR_TRACK      = 0x555555;
    private const COLOR_DIVIDER    = 0xAAAAAA;
    private const COLOR_LOW_BAT    = 0xFF5500;

    private const ARC_RADIUS       = 107;
    private const ARC_PEN_WIDTH    = 9;
    private const ARC_CAP_RADIUS   = 4;

    // Left step arc grows bottom-to-top (214 -> 164 clockwise); move chevrons sit at 155 and 148
    private const LEFT_ARC_START   = 214;
    private const LEFT_ARC_END     = 164;

    // Right battery arc drains top-to-bottom (drawn bottom-to-top 326 -> 32 counterclockwise)
    // Bottom 326 mirrors 214; top 32 mirrors upper chevron 148
    private const RIGHT_ARC_START  = 326;
    private const RIGHT_ARC_END    = 32;

    // Upper divider splits slightly right of center so "WED, DEC 16" has room without truncation
    private const UPPER_SPLIT_X    = 132;
    private const UPPER_LINE_Y     = 63;
    private const LOWER_LINE_Y     = 152;

    private var _clockFont as WatchUi.FontResource?;
    private var _stepFont as WatchUi.FontResource?;
    private var _smallFont as WatchUi.FontResource?;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        _clockFont = WatchUi.loadResource(Rez.Fonts.ClockDigits) as WatchUi.FontResource;
        _stepFont = WatchUi.loadResource(Rez.Fonts.StepDigits) as WatchUi.FontResource;
        _smallFont = WatchUi.loadResource(Rez.Fonts.SmallFont) as WatchUi.FontResource;
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var cy = h / 2;

        dc.setColor(COLOR_BG, COLOR_BG);
        dc.clear();

        var deviceSettings = System.getDeviceSettings();
        var sysStats = System.getSystemStats();
        var actInfo = ActivityMonitor.getInfo();

        var rawSteps = (actInfo != null) ? actInfo.steps : null;
        var steps = (rawSteps != null) ? rawSteps : 0;

        var rawGoal = (actInfo != null) ? actInfo.stepGoal : null;
        var stepGoal = (rawGoal != null && rawGoal > 0) ? rawGoal : 10000;

        var rawMove = (actInfo != null) ? actInfo.moveBarLevel : null;
        var moveLevel = (rawMove != null) ? rawMove : 0;

        var battery = clampNumber(sysStats.battery.toNumber(), 0, 100);

        // 1. Structural dividers
        drawDividers(dc, cx);

        // 2. Top status row (Bluetooth when connected + message envelope + count)
        drawTopStatus(dc, cx, deviceSettings);

        // 3. Date & battery row
        drawDateAndBattery(dc, battery);

        // 4. Center hero time
        drawCenterTime(dc, cx, deviceSettings);

        // 5. Left arc (step goal progress, bottom-to-top) + move chevrons
        var stepProgress = clampFloat(steps.toFloat() / stepGoal.toFloat(), 0.0f, 1.0f);
        drawCurvedGauge(
            dc, cx, cy,
            LEFT_ARC_START, LEFT_ARC_END,
            Graphics.ARC_CLOCKWISE, stepProgress, COLOR_GREEN
        );
        drawMoveChevrons(dc, cx, cy, moveLevel);

        // 6. Right arc (battery level, emptying top-to-bottom)
        var batProgress = clampFloat(battery.toFloat() / 100.0f, 0.0f, 1.0f);
        var batArcColor = (battery <= 20) ? COLOR_LOW_BAT : COLOR_GREEN;
        drawCurvedGauge(
            dc, cx, cy,
            RIGHT_ARC_START, RIGHT_ARC_END,
            Graphics.ARC_COUNTER_CLOCKWISE, batProgress, batArcColor
        );

        // 7. Bottom-left footprints & step count
        drawStepsSection(dc, steps);

        // 8. Bottom-right daily distance & smooth 7-day area graph
        drawDistanceSection(dc, actInfo, deviceSettings);
    }

    private function drawDividers(dc as Dc, cx as Number) as Void {
        dc.setColor(COLOR_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);

        // Upper winged horizontal divider (symmetrical around cx=120, well clear of chevrons & right arc)
        dc.drawLine(48, UPPER_LINE_Y - 6, 54, UPPER_LINE_Y);
        dc.drawLine(54, UPPER_LINE_Y, 186, UPPER_LINE_Y);
        dc.drawLine(186, UPPER_LINE_Y, 192, UPPER_LINE_Y - 6);

        // Upper vertical divider between date and battery
        dc.drawLine(UPPER_SPLIT_X, 42, UPPER_SPLIT_X, UPPER_LINE_Y);

        // Lower horizontal & vertical center dividers
        dc.drawLine(54, LOWER_LINE_Y, 186, LOWER_LINE_Y);
        dc.drawLine(cx, LOWER_LINE_Y, cx, 218);
    }

    private function drawTopStatus(dc as Dc, cx as Number, deviceSettings as System.DeviceSettings) as Void {
        var font = getSmallFont();
        var iconY = 26;
        var btW = 8;
        var envW = 14;
        var gapBtEnv = 8;
        var gapEnvText = 6;

        var phoneConnected = deviceSettings.phoneConnected;
        var notifCount = deviceSettings.notificationCount;
        var notifStr = notifCount.format("%d");
        var textW = dc.getTextWidthInPixels(notifStr, font);

        var totalW = envW + gapEnvText + textW;
        if (phoneConnected) {
            totalW += btW + gapBtEnv;
        }

        var cursorX = cx - (totalW / 2);

        if (phoneConnected) {
            drawBluetoothIcon(dc, cursorX + 4, iconY, COLOR_TEXT);
            cursorX += btW + gapBtEnv;
        }

        var notifColor = (notifCount > 0) ? COLOR_TEXT : COLOR_DIVIDER;
        drawEnvelopeIcon(dc, cursorX, iconY, notifColor);
        cursorX += envW + gapEnvText;

        dc.setColor(notifColor, Graphics.COLOR_TRANSPARENT);
        // SmallFont ink spans textY+2 .. textY+14 (center = textY+8) -> iconY - 8 aligns dead-center
        dc.drawText(cursorX, iconY - 8, font, notifStr, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function drawBluetoothIcon(dc as Dc, spineX as Number, centerY as Number, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(spineX, centerY - 6, spineX, centerY + 6);
        dc.drawLine(spineX, centerY - 6, spineX + 4, centerY - 3);
        dc.drawLine(spineX + 4, centerY - 3, spineX - 4, centerY + 3);
        dc.drawLine(spineX, centerY + 6, spineX + 4, centerY + 3);
        dc.drawLine(spineX + 4, centerY + 3, spineX - 4, centerY - 3);
    }

    private function drawEnvelopeIcon(dc as Dc, leftX as Number, centerY as Number, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        // Crisp 14x10 outline envelope with centered V-flap
        dc.drawRectangle(leftX, centerY - 5, 14, 10);
        dc.drawLine(leftX + 1, centerY - 4, leftX + 7, centerY + 1);
        dc.drawLine(leftX + 7, centerY + 1, leftX + 12, centerY - 4);
    }

    private function drawDateAndBattery(dc as Dc, battery as Number) as Void {
        var font = getSmallFont();
        // SmallFont cap ink spans y = textY+1 .. textY+14 -> at textY = 42, baseline is 56 (7px above UPPER_LINE_Y=63)
        var textY = 42;

        var now = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dow = now.day_of_week.toString().toUpper();
        var mon = now.month.toString().toUpper();
        var dayStr = now.day.format("%d");

        var dateStr = Lang.format("$1$, $2$ $3$", [dow, mon, dayStr]);
        var maxDateW = 74;
        var dateW = dc.getTextWidthInPixels(dateStr, font);
        if (dateW > maxDateW) {
            dateStr = dow + " " + mon + " " + dayStr;
            dateW = dc.getTextWidthInPixels(dateStr, font);
        }

        // Centered in left compartment [54 .. UPPER_SPLIT_X - 4] = [54..128], center = 91
        var dateX = 91;
        if (dateX + (dateW / 2) > UPPER_SPLIT_X - 4) {
            dateX = (UPPER_SPLIT_X - 4) - (dateW / 2);
        }
        if (dateX - (dateW / 2) < 53) {
            dateX = 53 + (dateW / 2);
        }

        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dateX, textY, font, dateStr, Graphics.TEXT_JUSTIFY_CENTER);

        // Battery readout centered in right compartment [UPPER_SPLIT_X + 4 .. 186] = [136..186], center = 161
        var batColor = (battery <= 20) ? COLOR_LOW_BAT : COLOR_TEXT;
        dc.setColor(batColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(161, textY, font, battery.format("%d") + "/100", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawCenterTime(dc as Dc, cx as Number, deviceSettings as System.DeviceSettings) as Void {
        var font = _clockFont;
        if (font == null) {
            return;
        }

        var clockTime = System.getClockTime();
        var hours = clockTime.hour;
        if (!deviceSettings.is24Hour) {
            if (hours > 12) {
                hours = hours - 12;
            } else if (hours == 0) {
                hours = 12;
            }
        }

        var timeStr = Lang.format("$1$:$2$", [
            hours.format("%02d"),
            clockTime.min.format("%02d")
        ]);

        // ClockDigits cap height = 57px -> y = 79 places ink at y=79..136 (16px below 63, 16px above 152)
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 79, font, timeStr, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawCurvedGauge(
        dc as Dc,
        cx as Number,
        cy as Number,
        startDeg as Number,
        endDeg as Number,
        dir as Graphics.ArcDirection,
        ratio as Float,
        activeColor as Number
    ) as Void {
        // Background track with rounded outer tips only
        dc.setColor(COLOR_TRACK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(ARC_PEN_WIDTH);
        dc.drawArc(cx, cy, ARC_RADIUS, dir, startDeg, endDeg);
        drawArcCap(dc, cx, cy, ARC_RADIUS, startDeg, ARC_CAP_RADIUS);
        drawArcCap(dc, cx, cy, ARC_RADIUS, endDeg, ARC_CAP_RADIUS);

        if (ratio <= 0.0f) {
            return;
        }

        var totalSweep = (dir == Graphics.ARC_CLOCKWISE)
            ? ((startDeg - endDeg + 360) % 360)
            : ((endDeg - startDeg + 360) % 360);
        var activeSweep = Math.round(totalSweep.toFloat() * ratio).toNumber();
        dc.setColor(activeColor, Graphics.COLOR_TRANSPARENT);

        if (activeSweep <= 0) {
            return;
        }

        if (activeSweep > totalSweep) {
            activeSweep = totalSweep;
        }

        var activeEndDeg = (dir == Graphics.ARC_CLOCKWISE)
            ? ((startDeg - activeSweep + 360) % 360)
            : ((startDeg + activeSweep) % 360);

        dc.setPenWidth(ARC_PEN_WIDTH);
        dc.drawArc(cx, cy, ARC_RADIUS, dir, startDeg, activeEndDeg);
        // Round the outer bottom tip; keep the inner green/gray transition razor-flat unless 100% full
        drawArcCap(dc, cx, cy, ARC_RADIUS, startDeg, ARC_CAP_RADIUS);
        if (activeSweep >= totalSweep) {
            drawArcCap(dc, cx, cy, ARC_RADIUS, endDeg, ARC_CAP_RADIUS);
        }
    }

    private function drawArcCap(
        dc as Dc,
        cx as Number,
        cy as Number,
        radius as Number,
        deg as Number,
        capRadius as Number
    ) as Void {
        var rad = Math.toRadians(deg.toFloat());
        var px = cx + Math.round(radius.toFloat() * Math.cos(rad)).toNumber();
        var py = cy - Math.round(radius.toFloat() * Math.sin(rad)).toNumber();
        dc.fillCircle(px, py, capRadius);
    }

    private function drawMoveChevrons(dc as Dc, cx as Number, cy as Number, moveLevel as Number) as Void {
        // Positioned at 155 and 148 degrees: clean gap above 164 arc cap and clears left wing
        var angles = [155, 148] as Array<Number>;
        for (var i = 0; i < angles.size(); i++) {
            var color = (moveLevel >= i + 1) ? COLOR_GREEN : COLOR_TRACK;
            drawTangentChevron(dc, cx, cy, ARC_RADIUS, angles[i], color);
        }
    }

    private function drawTangentChevron(
        dc as Dc,
        cx as Number,
        cy as Number,
        radius as Number,
        deg as Number,
        color as Number
    ) as Void {
        var rad = Math.toRadians(deg.toFloat());
        var cosA = Math.cos(rad);
        var sinA = Math.sin(rad);

        var baseX = cx.toFloat() + (radius.toFloat() * cosA);
        var baseY = cy.toFloat() - (radius.toFloat() * sinA);

        // Outward radial R = (cosA, -sinA), clockwise upward tangent T = (sinA, cosA)
        var rx = cosA;
        var ry = -sinA;
        var tx = sinA;
        var ty = cosA;

        var localPts = [
            [ 3.8f,  0.0f],
            [-1.3f,  4.2f],
            [-4.4f,  4.2f],
            [ 0.6f,  0.0f],
            [-4.4f, -4.2f],
            [-1.3f, -4.2f]
        ] as Array<Array<Float>>;

        var poly = [] as Array<Graphics.Point2D>;
        for (var i = 0; i < localPts.size(); i++) {
            var t = localPts[i][0];
            var n = localPts[i][1];
            var px = Math.round(baseX + (t * tx) + (n * rx)).toNumber();
            var py = Math.round(baseY + (t * ty) + (n * ry)).toNumber();
            poly.add([px, py] as Graphics.Point2D);
        }

        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(poly);
    }

    private function drawStepsSection(dc as Dc, steps as Number) as Void {
        var colCenterX = 87;
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);

        // Clean fuller footprints centered in left quadrant (y = 162..182, 10px below LOWER_LINE_Y=152)
        // Left foot (slightly lower)
        dc.fillEllipse(colCenterX - 6, 169, 3, 5);
        dc.fillCircle(colCenterX - 6, 179, 2);
        // Right foot (slightly higher)
        dc.fillEllipse(colCenterX + 6, 167, 3, 5);
        dc.fillCircle(colCenterX + 6, 177, 2);

        var font = _stepFont;
        if (font == null) {
            return;
        }

        var stepsStr = steps.format("%d");
        var useFont = font as Graphics.FontType;
        var textY = 190;
        var textW = dc.getTextWidthInPixels(stepsStr, useFont);

        if (textW > 64) {
            useFont = getSmallFont();
            textW = dc.getTextWidthInPixels(stepsStr, useFont);
            textY = 194;
        }

        var stepX = colCenterX;
        if (stepX + (textW / 2) > 115) {
            stepX = 115 - (textW / 2);
        }
        if (stepX - (textW / 2) < 50) {
            stepX = 50 + (textW / 2);
        }

        dc.drawText(stepX, textY, useFont, stepsStr, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawDistanceSection(
        dc as Dc,
        actInfo as ActivityMonitor.Info?,
        deviceSettings as System.DeviceSettings
    ) as Void {
        var rawDist = (actInfo != null) ? actInfo.distance : null;
        var distCm = (rawDist != null) ? rawDist : 0;
        var isStatute = (deviceSettings.distanceUnits == System.UNIT_STATUTE);
        var distVal = distCm.toFloat() / 100000.0f;
        if (isStatute) {
            distVal = distVal * 0.621371f;
        }

        // Daily distance readout: "6.8 km" (baseline-aligned StepDigits + SmallFont, 10px below LOWER_LINE_Y)
        var sFont = _stepFont;
        var uFont = getSmallFont();
        if (sFont != null) {
            var distStr = distVal.format("%.1f");
            var unitStr = isStatute ? "mi" : "km";
            var distW = dc.getTextWidthInPixels(distStr, sFont);
            var unitW = dc.getTextWidthInPixels(unitStr, uFont);
            var gap = 4;
            var totalW = distW + gap + unitW;

            // Center in right quadrant [125..185] -> center = 155
            var startX = 155 - (totalW / 2);
            if (startX < 126) {
                startX = 126;
            }

            var distY = 162;
            // StepDigits base=20, SmallFont base=14 -> offset = +6 aligns baselines cleanly
            var unitY = distY + Graphics.getFontAscent(sFont) - Graphics.getFontAscent(uFont);

            dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
            dc.drawText(startX, distY, sFont, distStr, Graphics.TEXT_JUSTIFY_LEFT);
            dc.drawText(startX + distW + gap, unitY, uFont, unitStr, Graphics.TEXT_JUSTIFY_LEFT);
        }

        // 7-day distance area graph (oldest -> yesterday + today)
        var history = ActivityMonitor.getHistory();
        var values = [] as Array<Float>;
        var maxVal = distVal;
        if (maxVal < 1.0f) {
            maxVal = 1.0f;
        }

        if (history != null) {
            var count = history.size();
            if (count > 6) {
                count = 6;
            }
            for (var i = count - 1; i >= 0; i--) {
                var entry = history[i];
                var entryDist = (entry != null) ? entry.distance : null;
                var hDist = (entryDist != null) ? (entryDist.toFloat() / 100000.0f) : 0.0f;
                if (isStatute) {
                    hDist = hDist * 0.621371f;
                }
                values.add(hDist);
                if (hDist > maxVal) {
                    maxVal = hDist;
                }
            }
        }
        values.add(distVal);

        if (values.size() < 2) {
            values = [0.0f, distVal] as Array<Float>;
        }

        drawDistanceGraph(dc, values, maxVal);
    }

    private function drawDistanceGraph(dc as Dc, values as Array<Float>, maxVal as Float) as Void {
        var gx = 128;
        var gw = 54; // x = 128..182
        var gyBase = 210;
        var gh = 22; // y = 188..210 (aligned with step count bottom at 210)
        var rawN = values.size();

        // Smooth cosine interpolation between daily points so 7-day hills look organic like the mock
        var subSteps = 3;
        var smoothVals = [] as Array<Float>;
        for (var s = 0; s < rawN - 1; s++) {
            var v0 = values[s];
            var v1 = values[s + 1];
            for (var k = 0; k < subSteps; k++) {
                var t = k.toFloat() / subSteps.toFloat();
                var mu = (1.0f - Math.cos(t * Math.PI).toFloat()) * 0.5f;
                smoothVals.add(v0 + (v1 - v0) * mu);
            }
        }
        smoothVals.add(values[rawN - 1]);

        var n = smoothVals.size();
        var curvePts = [] as Array<Graphics.Point2D>;
        var darkPoly = [] as Array<Graphics.Point2D>;
        var midPoly = [] as Array<Graphics.Point2D>;

        darkPoly.add([gx, gyBase] as Graphics.Point2D);
        for (var j = 0; j < n; j++) {
            var px = gx + Math.round((gw.toFloat() * j.toFloat()) / (n - 1).toFloat()).toNumber();
            var py = gyBase - Math.round((gh.toFloat() * smoothVals[j]) / maxVal).toNumber();
            if (py > gyBase - 2) {
                py = gyBase - 2;
            } else if (py < gyBase - gh) {
                py = gyBase - gh;
            }
            var pt = [px, py] as Graphics.Point2D;
            curvePts.add(pt);
            darkPoly.add(pt);
            midPoly.add(pt);
        }
        darkPoly.add([gx + gw, gyBase] as Graphics.Point2D);

        // Lower fill band in dark green
        dc.setColor(COLOR_GREEN_DARK, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(darkPoly);

        // Upper shaded band in medium green (~55% of curve height)
        for (var j = n - 1; j >= 0; j--) {
            var px = curvePts[j][0];
            var py = curvePts[j][1];
            var bandH = Math.round((gyBase - py).toFloat() * 0.55f).toNumber();
            if (bandH < 1) {
                bandH = 1;
            }
            var by = py + bandH;
            if (by > gyBase) {
                by = gyBase;
            }
            midPoly.add([px, by] as Graphics.Point2D);
        }
        dc.setColor(COLOR_GREEN_MID, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(midPoly);

        // Crisp 2px bright green top ridge
        dc.setColor(COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        for (var k = 0; k < n - 1; k++) {
            dc.drawLine(curvePts[k][0], curvePts[k][1], curvePts[k + 1][0], curvePts[k + 1][1]);
        }
    }

    private function getSmallFont() as Graphics.FontType {
        if (_smallFont != null) {
            return _smallFont as Graphics.FontType;
        }
        return Graphics.FONT_XTINY;
    }

    private function clampNumber(val as Number, minVal as Number, maxVal as Number) as Number {
        if (val < minVal) {
            return minVal;
        }
        if (val > maxVal) {
            return maxVal;
        }
        return val;
    }

    private function clampFloat(val as Float, minVal as Float, maxVal as Float) as Float {
        if (val < minVal) {
            return minVal;
        }
        if (val > maxVal) {
            return maxVal;
        }
        return val;
    }

    function onShow() as Void {
    }

    function onHide() as Void {
    }

    function onExitSleep() as Void {
    }

    function onEnterSleep() as Void {
    }
}
