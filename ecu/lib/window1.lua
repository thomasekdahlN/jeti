-- #############################################################################
-- # Jeti helper library
-- #
-- # Copyright (c) 2017, Original idea by Thomas Ekdahl (thomas@ekdahl.no)
-- #
-- # License: Share alike
-- # Can be used and changed non commercial, but feel free to send us changes back to be incorporated in the main code.
-- #############################################################################

-- Full screen window: status, round gauges for RPM and EGT, bars for fuel and ECU battery.
-- The small window and transmitters with a smaller screen use the compact layout below.

local drawh   = require "ecu/lib/drawhelper"
local flighth = require "ecu/lib/flighthelper"

local window = {}

local lang = {}
local getState = function()
    return 0, {}, {}, {allOnline = false}
end

----------------------------------------------------------------------
-- Initialize state provider and texts from the main application.
function window.init(stateProvider, texts)
    getState = stateProvider
    lang     = texts
end

----------------------------------------------------------------------
-- The valid sensor of an entry the converter has, nil if it is lost and false if it does not exist
local function reading(sensors, config, name)
    local map   = config.converter and config.converter.sensormap
    local entry = sensors[name]

    if(not map or (tonumber(map[name]) or 0) <= 0) then
        return false
    end
    return entry and entry.sensor and entry.sensor.valid and entry.sensor or nil
end

----------------------------------------------------------------------
local function thousands(value)
    return string.format("%.0fK", math.max(0, math.min(value, 999000)) // 1000)
end

local function degrees(value)
    return string.format("%.0f\u{B0}", math.max(-99, math.min(value, 9999)))
end

----------------------------------------------------------------------
-- Voltage. Some converters send the raw pump signal, a large number without a unit.
local function volts(value)
    return string.format(value < 100 and "%.1fV" or "%.0f", math.max(-9, math.min(value, 99999)))
end

----------------------------------------------------------------------
-- What the status field shows: text and color. A fault goes before the turbine status.
local function statusLine(sensorID, sensors, config, state)
    local names = {"egt", "rpm", "rpm2", "pumpv", "ecuv"}
    local flight = flighth.state()
    local entry

    if(sensorID == 0) then
        return "NO CONFIG", drawh.GREY
    elseif(state.configError) then
        return "CONFIG ERR - NOT MONITORED", drawh.RED
    elseif(not state.allOnline) then
        if(state.quiet or not (state.hadFullSignal or state.offlineAlerts > 0)) then
            return "NO DATA", drawh.GREY -- Never online, or switched off after a planned stop
        end
        return "OFFLINE", drawh.RED
    end

    for i = 1, #names do
        entry = sensors[names[i]]
        if(entry and entry.alarm) then
            return entry.alarm.text, drawh.RED
        end
    end
    for name, item in pairs(sensors) do
        if(item.lost and config[name] and flight.running) then
            return string.format("%s sensor lost", string.upper(name)), drawh.RED
        end
    end

    entry = sensors.status
    return entry and entry.text or flight.running and "Running" or "Stopped", flight.running and drawh.GREEN or drawh.GREY
end

----------------------------------------------------------------------
local function drawStatus(width, height, font, ...)
    local text, color = statusLine(...)
    local flight = flighth.state()

    drawh.setColor(color)
    lcd.drawFilledRectangle(0, 0, width, height)
    drawh.setColorOn(color)
    lcd.drawText(5, (height - lcd.getTextHeight(font)) // 2, text, font)
    if(flight.running or flight.seconds > 0) then
        drawh.right(width - 5, height // 2, string.format("%02d:%02d", flight.seconds // 60, flight.seconds % 60), font)
    end
end

----------------------------------------------------------------------
local function drawGauge(cx, sensor, limits, scale, name, peak, format)
    drawh.gauge(cx, 91, 62, 42, sensor and sensor.value, limits, scale)
    if(sensor and sensor.value > limits.high.value) then
        drawh.setColor(drawh.RED)
    else
        drawh.setTextColor()
    end
    drawh.centered(cx, 78, sensor and format(sensor.value) or "?", FONT_BIG)
    drawh.setTextColor()
    drawh.centered(cx, 100, peak and string.format("%s  max %s", name, format(peak)) or name, FONT_MINI)
end

----------------------------------------------------------------------
-- Yellow and red at the warning and low voltage of the selected battery
local function batteryLevel(value, limits)
    return value < limits.low.value and drawh.RED
        or type(limits.warning) == "number" and value < limits.warning and drawh.YELLOW or drawh.GREEN
end

----------------------------------------------------------------------
local function drawBars(sensors, config, x, y, width, height, gap, font, detailed)
    local fuel   = reading(sensors, config, "fuel")
    local ecuv   = reading(sensors, config, "ecuv")
    local flight = flighth.state()
    local percent, right, amount

    if(fuel ~= false) then
        percent = fuel and sensors.fuel.percent
        if(fuel and flight.fuelMinutes) then
            right = string.format("%d min", flight.fuelMinutes)
        end
        if(fuel and detailed and fuel.unit == "ml") then
            amount = config.converter.fuel.countingdown and fuel.value or config.fuel.tanksize - fuel.value
            right  = string.format("%.0f ml%s", math.max(0, amount), right and "   " .. right or "")
        end
        drawh.bar(x, y, width, height, percent, percent and string.format("%s %.0f%%", lang.fuel or "Fuel", percent)
            or string.format("%s ?", lang.fuel or "Fuel"), right, font)
    end
    if(ecuv ~= false) then
        percent = ecuv and math.max(0, math.min(100, sensors.ecuv.percent))
        drawh.bar(x, y + height + gap, width, height, percent, percent and string.format("%s %.0f%%", lang.battery or "Battery", percent)
            or string.format("%s ?", lang.battery or "Battery"), ecuv and volts(ecuv.value), font,
            ecuv and batteryLevel(ecuv.value, config.ecuv))
    end
end

----------------------------------------------------------------------
-- A number on a field in the color of its level
local function drawField(x, y, width, height, sensor, limits, format, name)
    local color = sensor and drawh.level(sensor.value, limits) or drawh.GREY
    local text  = sensor and format(sensor.value) or "?"

    if(lcd.renderer) then
        drawh.setColor(color)
        lcd.drawFilledRectangle(x, y, width, height)
        drawh.setColorOn(color)
    else
        drawh.setTextColor()
        lcd.drawRectangle(x, y, width, height)
    end
    lcd.drawText(x + 4, y + (height - lcd.getTextHeight(FONT_MINI)) // 2, name, FONT_MINI)
    drawh.right(x + width - 4, y + height // 2, text, FONT_BOLD)
end

----------------------------------------------------------------------
-- Compact layout, scaled to the size of the window
function window.small(width, height)
    local sensorID, sensors, config, state = getState()
    local unit = height // 14
    local half = width // 2

    drawStatus(width, unit * 3, FONT_MINI, sensorID, sensors, config, state)
    if(sensorID == 0 or state.configError) then
        return
    end
    if(config.rpm and reading(sensors, config, "rpm") ~= false) then
        drawField(0, unit * 3 + 2, half - 1, unit * 4, reading(sensors, config, "rpm"), config.rpm, thousands, "RPM")
    end
    if(config.egt and reading(sensors, config, "egt") ~= false) then
        drawField(half + 1, unit * 3 + 2, width - half - 1, unit * 4, reading(sensors, config, "egt"), config.egt, degrees, "EGT")
    end
    drawBars(sensors, config, 0, unit * 7 + 4, width, unit * 3, 2, FONT_MINI, false)
end

----------------------------------------------------------------------
-- The throttle stick as a thin line along the left edge, full throttle at the top. Grey when the
-- turbine switch is off, red when the turbine does not follow the throttle.
local function drawThrottle(top, height, state)
    local length = state.throttle * height // 100

    drawh.setColor(drawh.GREY)
    lcd.drawFilledRectangle(0, top, 4, height)
    if(state.switchOff) then
        lcd.setColor(150, 150, 150)
    elseif(flighth.state().slow) then
        drawh.setColor(drawh.RED)
    else
        drawh.setTextColor()
    end
    if(length > 0) then
        lcd.drawFilledRectangle(0, top + height - length, 4, length)
    end
end

----------------------------------------------------------------------
function window.full(width, height)
    local sensorID, sensors, config, state = getState()
    local flight = flighth.state()
    local pump, rpm2
    local left = state.throttle and 8 or 0 -- Room for the throttle line

    if(not lcd.renderer or width < 300 or height < 150) then
        return window.small(width, height)
    end

    drawStatus(width, 24, FONT_BOLD, sensorID, sensors, config, state)
    if(sensorID == 0 or state.configError) then
        drawh.setTextColor()
        drawh.centered(width // 2, 85, sensorID == 0 and "Select the ECU sensor in the setup" or "See the debug log", FONT_NORMAL)
        return
    end

    if(config.rpm and reading(sensors, config, "rpm") ~= false) then
        drawGauge(68, reading(sensors, config, "rpm"), config.rpm, config.rpm.high.value * 1.1, "RPM", flight.maxRpm, thousands)
    end
    if(config.egt and reading(sensors, config, "egt") ~= false) then
        drawGauge(width - 68, reading(sensors, config, "egt"), config.egt, config.egt.high.value * 1.2, "EGT", flight.maxEgt, degrees)
    end

    drawh.setTextColor()
    pump = reading(sensors, config, "pumpv")
    if(pump ~= false) then
        drawh.centered(width // 2, 36, lang.pump or "Pump", FONT_MINI)
        drawh.centered(width // 2, 50, pump and volts(pump.value) or "?", FONT_BOLD)
    end
    rpm2 = reading(sensors, config, "rpm2")
    if(rpm2 and rpm2.value > 0) then -- Only shaft turbines have it, others send 0
        drawh.centered(width // 2, 80, "RPM2", FONT_MINI)
        drawh.centered(width // 2, 94, string.format("%.0f", math.min(rpm2.value, 99999)), FONT_BOLD)
    end
    if(state.switchOn ~= nil) then -- Smaller if RPM2 needs the room
        if(rpm2 and rpm2.value > 0) then
            drawh.spark(width // 2, 58, 15, state.switchOn)
        else
            drawh.spark(width // 2, 66, 26, state.switchOn)
        end
    end

    drawBars(sensors, config, left, 111, width - left, 22, 4, FONT_BOLD, true)
    if(state.throttle) then
        drawThrottle(26, 133, state)
    end
end

return window
