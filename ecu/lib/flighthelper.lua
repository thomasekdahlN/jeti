-- #############################################################################
-- # Jeti helper library
-- #
-- # Copyright (c) 2017, Original idea by Thomas Ekdahl (thomas@ekdahl.no)
-- #
-- # License: Share alike
-- # Can be used and changed non commercial, but feel free to send us changes back to be incorporated in the main code.
-- #############################################################################

-- Follows one run of the turbine from start to stop: run time, peak values, fuel time left,
-- a summary after the stop, the pump voltage trend and a turbine that does not follow the throttle.

local flighthelper = {}

local START_HOLD      = 3    -- Seconds above the low rpm limit before the turbine counts as running
local STOP_HOLD       = 1    -- Seconds below the stop rpm before it counts as stopped
local FUEL_SAMPLE     = 20   -- Seconds between fuel consumption samples
local MIN_RUN         = 30   -- Shorter runs give no summary
local MIN_TREND_RUN   = 120  -- Shorter runs do not count in the pump trend
local HIGH_THROTTLE   = 70   -- Percent
local THROTTLE_HOLD   = 8    -- Seconds at high throttle without the rpm for it
local THROTTLE_REPEAT = 30
local BASE_RUNS       = 5    -- Runs that make up the normal pump voltage
local PUMP_RISE       = 1.15 -- Warn when the last three runs are this much above normal
local PUMP_DELAY      = 8    -- Seconds from the summary to the pump message, so both can be read

-- Read by the telemetry windows. The peak values are kept until the next start.
local flight = {running = false, seconds = 0, maxRpm = false, maxEgt = false, fuelMinutes = false,
                slow = false} -- slow = the turbine does not follow the throttle

local startAt, stopAt, startedAt = false, false, 0
local maxPump, powerRpm, powerPump = false, 0, false
local fuelStart, fuelAt, fuelPercent, fuelRate = false, false, 0, false
local throttleAt, throttleSaidAt = false, false
local pumpText, pumpTextAt = false, 0

----------------------------------------------------------------------
function flighthelper.state()
    return flight
end

----------------------------------------------------------------------
-- The turbine is not turning if the rpm is far below the low limit
function flighthelper.isStopRpm(value, lowLimit)
    return value < lowLimit / 4
end

----------------------------------------------------------------------
local function validSensor(entry)
    local sensor = entry and entry.sensor

    return sensor and sensor.valid and sensor or nil
end

----------------------------------------------------------------------
-- Forget the run, used when the configuration changes
function flighthelper.reset()
    flight.running, flight.seconds, flight.fuelMinutes = false, 0, false
    flight.maxRpm, flight.maxEgt = false, false
    startAt, stopAt = false, false
    throttleAt, throttleSaidAt = false, false
    flight.slow = false
    pumpText = false
end

----------------------------------------------------------------------
function flighthelper.resetPumpTrend()
    system.pSave("pumpTrend", nil)
end

----------------------------------------------------------------------
local function begin(now, sensors)
    flighthelper.reset()
    flight.running = true
    startedAt      = now
    maxPump, powerRpm, powerPump = false, 0, false
    fuelStart      = validSensor(sensors.fuel) and sensors.fuel.percent or false
    fuelAt, fuelRate = false, false
end

----------------------------------------------------------------------
-- Compare the pump voltage at full power with the first runs. It creeps up when the fuel filter
-- clogs. Saved as integers: runs in the base, base voltage * 1000, base rpm, last three voltages.
-- Returns the rise in percent if it is too high.
local function pumpTrend(rpm, pump)
    local t = system.pLoad("pumpTrend")
    local rise

    if(type(t) ~= "table" or #t ~= 6) then
        t = {0, 0, 0, 0, 0, 0}
    end
    rpm, pump = math.floor(rpm), math.floor(pump * 1000 + 0.5)

    if(t[1] > 0 and rpm < t[3] * 0.95) then
        return nil -- Not flown at full power, cannot be compared
    end

    if(t[1] == 0 or rpm > t[3] * 1.05) then
        t[1], t[2], t[3], t[4], t[5], t[6] = 1, pump, rpm, 0, 0, 0 -- More power than before: start again
    elseif(t[1] < BASE_RUNS) then
        t[2] = (t[2] * t[1] + pump) // (t[1] + 1)
        t[3] = (t[3] * t[1] + rpm) // (t[1] + 1)
        t[1] = t[1] + 1
    else
        t[4], t[5], t[6] = t[5], t[6], pump
        if(t[4] > 0 and t[2] > 0) then
            rise = (t[4] + t[5] + t[6]) / 3 / t[2]
        end
    end
    system.pSave("pumpTrend", t)

    if(rise and rise >= PUMP_RISE) then
        return math.floor((rise - 1) * 100 + 0.5)
    end
    return nil
end

----------------------------------------------------------------------
-- Returns the summary text, or nil after a short run. It must fit in a message box (about 40 characters).
local function finish(now, sensors)
    local text, rise

    flight.running, flight.fuelMinutes = false, false
    startAt, stopAt = false, false
    if(flight.seconds < MIN_RUN) then
        return nil
    end

    text = string.format("Run %d:%02d", flight.seconds // 60, flight.seconds % 60)
    if(flight.maxRpm) then
        text = string.format("%s %.0fK", text, flight.maxRpm / 1000)
    end
    if(flight.maxEgt) then
        text = string.format("%s %.0f\u{B0}", text, flight.maxEgt)
    end
    if(maxPump) then
        text = string.format(maxPump < 100 and "%s %.1fV" or "%s %.0f", text, maxPump)
    end
    if(fuelStart and validSensor(sensors.fuel)) then
        text = string.format("%s Fuel %.0f%%", text, math.max(0, fuelStart - sensors.fuel.percent))
    end

    if(powerPump and flight.seconds >= MIN_TREND_RUN) then
        rise = pumpTrend(powerRpm, powerPump)
        if(rise) then
            pumpText   = string.format("Pump voltage up %d%%: check fuel filter", rise)
            pumpTextAt = now + PUMP_DELAY
        end
    end
    return text
end

----------------------------------------------------------------------
-- Minutes left at the consumption so far, from the fuel level itself so it works with every converter
local function updateFuel(now, entry)
    local percent = validSensor(entry) and entry.percent
    local rate

    if(not percent) then
        fuelAt, flight.fuelMinutes = false, false
        return
    end

    if(not fuelAt or percent > fuelPercent + 1) then -- First sample, or the level went up
        fuelAt, fuelPercent = now, percent
    elseif(now - fuelAt >= FUEL_SAMPLE) then
        rate = math.max(0, fuelPercent - percent) * 60 / (now - fuelAt)
        fuelRate = fuelRate and (fuelRate + rate) / 2 or rate
        fuelAt, fuelPercent = now, percent
    end
    flight.fuelMinutes = fuelRate and fuelRate > 0.2 and math.floor(math.min(99, percent / fuelRate)) or false
end

----------------------------------------------------------------------
-- High throttle but not the rpm for it. Below the low limit the low rpm alarm already tells.
local function notResponding(now, rpm, limits, throttle)
    if(not throttle or throttle < HIGH_THROTTLE or type(limits.power) ~= "number"
        or rpm < limits.low.value or rpm >= limits.power) then
        throttleAt  = false
        flight.slow = false
    elseif(not throttleAt) then
        throttleAt = now
    elseif(now - throttleAt >= THROTTLE_HOLD) then
        flight.slow = true
        if(not throttleSaidAt or now - throttleSaidAt >= THROTTLE_REPEAT) then
            throttleSaidAt = now
            return true
        end
    end
    return false
end

----------------------------------------------------------------------
-- Call once per loop. stopped = the turbine is stopped on purpose, throttle = percent or nil.
-- Returns nothing, or what happened and a text: "summary", "pump" or "throttle".
function flighthelper.update(now, sensors, config, stopped, throttle)
    local limits = config.rpm
    local rpm    = validSensor(sensors.rpm)
    local egt, pump, text

    if(pumpText and now >= pumpTextAt) then
        text, pumpText = pumpText, false
        return "pump", text
    end

    if(not limits or not rpm) then
        return nil -- Telemetry is lost: keep the run until it is back
    end
    rpm = rpm.value

    if(not flight.running) then
        if(stopped or rpm < limits.low.value) then
            startAt = false
        elseif(not startAt) then
            startAt = now
        elseif(now - startAt >= START_HOLD) then
            begin(now, sensors)
        end
        return nil
    end

    if(stopped or flighthelper.isStopRpm(rpm, limits.low.value)) then
        throttleAt, flight.slow = false, false
        if(not stopAt) then
            stopAt = now
        elseif(now - stopAt >= STOP_HOLD) then
            text = finish(now, sensors)
            if(text) then
                return "summary", text
            end
        end
        return nil
    end
    stopAt = false

    flight.seconds = now - startedAt
    flight.maxRpm  = math.max(flight.maxRpm or rpm, rpm)
    egt = validSensor(sensors.egt)
    if(egt) then
        flight.maxEgt = math.max(flight.maxEgt or egt.value, egt.value)
    end
    pump = validSensor(sensors.pumpv)
    if(pump) then
        maxPump = math.max(maxPump or pump.value, pump.value)
        if(rpm > powerRpm * 1.02) then
            powerRpm, powerPump = rpm, pump.value
        elseif(rpm >= powerRpm * 0.97) then
            powerPump = powerPump and powerPump * 0.95 + pump.value * 0.05 or pump.value
        end
    end
    updateFuel(now, sensors.fuel)

    if(notResponding(now, rpm, limits, throttle)) then
        return "throttle", string.format("Turbine not responding: %.0f, throttle %d%%", rpm, throttle)
    end
    return nil
end

return flighthelper
