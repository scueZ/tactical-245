import Toybox.ActivityMonitor;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.WatchUi;

class Tactical245View extends WatchUi.WatchFace {

    // Exact FR245 palette entries avoid rounding warm beige to pink.
    private const COLOR_BG        = Graphics.COLOR_BLACK;
    private const COLOR_TEXT      = Graphics.COLOR_WHITE;
    private const COLOR_SAGE      = 0x55FF55;
    private const COLOR_TRACK     = 0x555555;
    private const COLOR_DIVIDER   = 0xAAAAAA;
    private const COLOR_DIM       = 0xAAAAAA;
    private const COLOR_LOW_BAT   = 0xFF5500; // Low battery warning (<20%)

    private var clockFont;
    private var stepFont;

    function initialize() {
        WatchFace.initialize();
    }

    function onLayout(dc as Dc) as Void {
        clockFont = WatchUi.loadResource(Rez.Fonts.ClockDigits);
        stepFont = WatchUi.loadResource(Rez.Fonts.StepDigits);
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();   // 240 on Forerunner 245
        var h = dc.getHeight();  // 240 on Forerunner 245
        var cx = w / 2;
        var cy = h / 2;

        // Clear screen
        dc.setColor(COLOR_BG, COLOR_BG);
        dc.clear();

        var deviceSettings = System.getDeviceSettings();
        var sysStats = System.getSystemStats();
        var actInfo = ActivityMonitor.getInfo();

        // 1. Diagonal tactical divider lines
        drawDividers(dc);

        // 2. Top-center Bluetooth + Notifications
        drawTopCenterStatus(dc, deviceSettings);

        // 3. Top-left Footprints + Step Progress Bar + Date
        var steps = (actInfo != null && actInfo.steps != null) ? actInfo.steps : 0;
        var stepGoal = (actInfo != null && actInfo.stepGoal != null && actInfo.stepGoal > 0) ? actInfo.stepGoal : 10000;
        drawTopLeftSection(dc, steps, stepGoal);

        // 4. Top-right battery arc + lightning + XX/100
        var battery = sysStats.battery.toNumber();
        drawBatterySection(dc, cx, cy, battery);

        // 5. Center-left Hero Time (no seconds, respects 12h/24h setting)
        drawTime(dc, deviceSettings);

        // 6. Left edge curved MOVE! bar + MOVE! label
        var moveLevel = (actInfo != null && actInfo.moveBarLevel != null) ? actInfo.moveBarLevel : 0;
        drawMoveBar(dc, cx, cy, moveLevel);

        // 7. Center-right Distance + 7-day history area graph
        drawDistanceSection(dc, actInfo, deviceSettings);

        // 8. Bottom Footprints + Enlarged Step count
        drawStepsSection(dc, steps);
    }

    private function drawDividers(dc as Dc) as Void {
        dc.setColor(COLOR_DIVIDER, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);

        // Upper horizontal bar under date -> diagonal slash up-right
        dc.drawLine(15, 87, 118, 87);
        dc.drawLine(118, 87, 155, 24);

        // Lower horizontal bar under time -> diagonal slash down-left
        dc.drawLine(226, 154, 94, 154);
        dc.drawLine(94, 154, 52, 204);
    }

    private function drawTopCenterStatus(dc as Dc, deviceSettings as System.DeviceSettings) as Void {
        var iconY = 23;

        // Bluetooth icon (dimmed if disconnected)
        var btColor = deviceSettings.phoneConnected ? COLOR_TEXT : COLOR_DIM;
        dc.setColor(btColor, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        var bx = 86;
        dc.drawLine(bx, iconY - 5, bx, iconY + 5);
        dc.drawLine(bx, iconY - 5, bx + 4, iconY - 2);
        dc.drawLine(bx + 4, iconY - 2, bx - 3, iconY + 3);
        dc.drawLine(bx, iconY + 5, bx + 4, iconY + 2);
        dc.drawLine(bx + 4, iconY + 2, bx - 3, iconY - 3);

        // Notification bubble icon + count
        var notifCount = deviceSettings.notificationCount;
        var notifColor = (notifCount > 0) ? COLOR_TEXT : COLOR_DIM;
        dc.setColor(notifColor, Graphics.COLOR_TRANSPARENT);
        var mx = 99;
        dc.fillRectangle(mx, iconY - 4, 11, 8);
        dc.fillPolygon([[mx + 2, iconY + 4], [mx + 5, iconY + 4], [mx + 2, iconY + 7]]);
        // Three tiny dots inside the message bubble
        dc.setColor(COLOR_BG, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(mx + 2, iconY - 1, 1, 2);
        dc.fillRectangle(mx + 5, iconY - 1, 1, 2);
        dc.fillRectangle(mx + 8, iconY - 1, 1, 2);

        dc.setColor(notifColor, Graphics.COLOR_TRANSPARENT);
        dc.drawText(115, iconY - 10, Graphics.FONT_XTINY, notifCount.format("%d"), Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function drawTopLeftSection(dc as Dc, steps as Number, stepGoal as Number) as Void {
        // Small sage footprints icon to the left of the step progress bar
        dc.setColor(COLOR_SAGE, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(39, 46, 2, 3);
        dc.fillCircle(39, 51, 1);
        dc.fillEllipse(46, 44, 2, 3);
        dc.fillCircle(46, 49, 1);

        // Slanted green step-progress bar (matches diagonal divider angle)
        var barX = 54;
        var barY = 39;
        var barW = 77;
        var barH = 11;
        var slant = 5;

        // Track background
        dc.setColor(COLOR_TRACK, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [barX + slant, barY],
            [barX + barW, barY],
            [barX + barW - slant, barY + barH],
            [barX, barY + barH]
        ]);

        // Filled portion based on step goal progress
        var ratio = steps.toFloat() / stepGoal.toFloat();
        if (ratio > 1.0) {
            ratio = 1.0;
        }
        if (ratio > 0.0) {
            var fillW = (barW * ratio).toNumber();
            if (fillW < slant + 2) {
                fillW = slant + 2;
            }
            dc.setColor(COLOR_SAGE, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([
                [barX + slant, barY],
                [barX + fillW, barY],
                [barX + fillW - slant, barY + barH],
                [barX, barY + barH]
            ]);
        }

        // Date: "WED, DEC 16"
        var now = Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var dateStr = Lang.format("$1$, $2$ $3$", [
            now.day_of_week.toUpper(),
            now.month.toUpper(),
            now.day.format("%d")
        ]);
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        // Keep a clear margin from the diagonal even for wide weekday names.
        if (dc.getTextWidthInPixels(dateStr, Graphics.FONT_XTINY) > 92) {
            dateStr = now.day_of_week.toUpper() + " " + now.month.toUpper() + now.day.format("%d");
        }
        dc.drawText(70, 60, Graphics.FONT_XTINY, dateStr, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawBatterySection(dc as Dc, cx as Number, cy as Number, battery as Number) as Void {
        var batColor = (battery <= 20) ? COLOR_LOW_BAT : COLOR_SAGE;
        var radius = 106;

        // Top-right bezel arc: spans from 66° down to 22° (44° sweep, clockwise)
        dc.setPenWidth(6);
        dc.setColor(COLOR_TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, radius, Graphics.ARC_CLOCKWISE, 66, 22);

        if (battery > 0) {
            var sweep = (44.0 * battery / 100.0).toNumber();
            if (sweep < 2) {
                sweep = 2;
            }
            var startDeg = 22 + sweep;
            if (startDeg > 66) {
                startDeg = 66;
            }
            dc.setColor(batColor, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, cy, radius, Graphics.ARC_CLOCKWISE, startDeg, 22);
        }

        // Lightning bolt icon centered in top-right wedge (x=172, y=50)
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        var bolt = [
            [172, 41],
            [167, 49],
            [171, 49],
            [170, 56],
            [176, 48],
            [172, 48]
        ];
        dc.fillPolygon(bolt);

        // Battery text "66/100"
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(172, 60, Graphics.FONT_XTINY, battery.format("%d") + "/100", Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawTime(dc as Dc, deviceSettings as System.DeviceSettings) as Void {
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

        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(29, 98, clockFont, timeStr, Graphics.TEXT_JUSTIFY_LEFT);
    }

    private function drawMoveBar(dc as Dc, cx as Number, cy as Number, moveLevel as Number) as Void {
        // Bottom solid curved bar (always green)
        dc.setPenWidth(5);
        dc.setColor(COLOR_SAGE, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, 106, Graphics.ARC_COUNTER_CLOCKWISE, 196, 224);

        // 4 upward-pointing chevrons stacked along the left bezel above the solid bar
        var chevrons = [
            [19, 134],
            [17, 124],
            [17, 114],
            [19, 104]
        ];

        dc.setPenWidth(2);
        for (var i = 0; i < chevrons.size(); i++) {
            var segColor = (moveLevel >= i + 2) ? COLOR_SAGE : COLOR_TRACK;
            dc.setColor(segColor, Graphics.COLOR_TRANSPARENT);
            var sx = chevrons[i][0];
            var sy = chevrons[i][1];
            dc.drawLine(sx - 3, sy + 2, sx, sy - 2);
            dc.drawLine(sx, sy - 2, sx + 3, sy + 2);
        }

        // Show "MOVE!" label below time when move alert is active
        if (moveLevel > 0) {
            dc.setColor(COLOR_SAGE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(36, 154, Graphics.FONT_XTINY, "MOVE!", Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    private function drawDistanceSection(dc as Dc, actInfo as ActivityMonitor.Info?, deviceSettings as System.DeviceSettings) as Void {
        var rx = 191;

        // Road icon
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([[rx - 4, 94], [rx + 4, 94], [rx + 7, 106], [rx - 7, 106]]);
        dc.setColor(COLOR_BG, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(rx, 96, rx, 99);
        dc.drawLine(rx, 101, rx, 105);

        // Today's distance (km or mi based on watch setting)
        var distCm = (actInfo != null && actInfo.distance != null) ? actInfo.distance : 0;
        var distVal = distCm / 100000.0; // km
        if (deviceSettings.distanceUnits == System.UNIT_STATUTE) {
            distVal = distVal * 0.621371; // miles
        }

        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(rx, 106, Graphics.FONT_TINY, distVal.format("%.1f"), Graphics.TEXT_JUSTIFY_CENTER);

        // Mini 7-day distance area graph
        var history = ActivityMonitor.getHistory();
        var values = [] as Array<Float>;
        var maxVal = distVal;
        if (maxVal < 1.0) {
            maxVal = 1.0;
        }

        if (history != null) {
            var count = history.size();
            if (count > 6) {
                count = 6;
            }
            for (var i = count - 1; i >= 0; i--) {
                var hDist = (history[i].distance != null) ? (history[i].distance / 100000.0) : 0.0;
                if (deviceSettings.distanceUnits == System.UNIT_STATUTE) {
                    hDist = hDist * 0.621371;
                }
                values.add(hDist);
                if (hDist > maxVal) {
                    maxVal = hDist;
                }
            }
        }
        values.add(distVal);

        // Ensure at least 2 points for the area polygon
        if (values.size() < 2) {
            values = [0.0, distVal];
        }

        var gx = rx - 30;
        var gyBase = 144;
        var gw = 60;
        var gh = 12;
        var n = values.size();

        var poly = [] as Array<Graphics.Point2D>;
        poly.add([gx, gyBase]);
        for (var j = 0; j < n; j++) {
            var px = gx + ((gw * j) / (n - 1));
            var py = gyBase - ((gh * values[j]) / maxVal).toNumber();
            if (py > gyBase - 2) {
                py = gyBase - 2;
            }
            poly.add([px, py]);
        }
        poly.add([gx + gw, gyBase]);

        dc.setColor(COLOR_SAGE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(poly);

        // Highlight ridge line
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        for (var k = 1; k < poly.size() - 2; k++) {
            dc.drawLine(poly[k][0], poly[k][1], poly[k + 1][0], poly[k + 1][1]);
        }
    }

    private function drawStepsSection(dc as Dc, steps as Number) as Void {
        var count = steps.format("%d");
        // Keep the icon and number together inside the lower diagonal wedge.
        var width = dc.getTextWidthInPixels(count, stepFont);
        var left = (width > 80 ? 140 : 136) - (width + 28) / 2;
        dc.setColor(COLOR_TEXT, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(left + 4, 183, 4, 7);
        dc.fillCircle(left + 5, 193, 3);
        dc.fillEllipse(left + 15, 179, 4, 7);
        dc.fillCircle(left + 14, 189, 3);
        dc.drawText(left + 28, 171, stepFont, count, Graphics.TEXT_JUSTIFY_LEFT);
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
