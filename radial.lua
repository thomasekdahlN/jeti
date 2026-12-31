-- #############################################################################
-- # Radial Dashboard - telemetry monitoring for radial engines with 1 to 9 cylinders
-- #
-- # Copyright (c) 2026, Thomas Ekdahl (thomas@ekdahl.no)
-- #
-- # License: Share alike
-- # Can be used and changed non commercial, but feel free to send us changes back to be incorporated in the main code.
-- #
-- # Target: Jeti DC/DS-24 (first generation) and newer color transmitters. Developed for firmware 5.0.8.
-- # Silent cockpit: no message, sound or vibration unless something is wrong.
-- #############################################################################

-- Channels 1-9 are the cylinder head temperatures, channel 10 is the engine speed
local MAX_CYLINDERS = 9
local RPM           = 10

-- Everything is timed in integer milliseconds from system.getTimeCounter(). The counter is a signed
-- 32-bit number that can be negative and wraps around, so times are only compared by their
-- difference, and "not started" is false, never a number.
local PERIOD        = 200     -- Time between sensor readings
local ALARM_HOLD    = 2000    -- A limit must be exceeded this long before it counts
local START_HOLD    = 3000    -- Above the low rpm limit this long = the engine is running
local STOP_HOLD     = 1000    -- Below STOP_RPM this long = the engine has stopped
local LOST_HOLD     = 5000    -- A sensor without valid data this long is lost
local REPEAT        = 30000   -- Time between repeats of a critical alarm
local OFFLINE_REPEAT, OFFLINE_MAX = 15000, 5
local SWITCH_GRACE  = 5000    -- A stop this soon after the ignition was off is still planned
local SOAK_TIME     = 600000  -- Heads heat up after a planned stop, temperature alarms wait this long
local SOUND_TIME    = 2500    -- Assumed length of one announcement
local STOP_RPM      = 200
local TEMP_HYST, RPM_HYST, LOW_HYST = 3, 200, 50

local POWER_HOLD    = 5000    -- High throttle this long without the rpm for it = not responding
local POWER_THROTTLE = 70     -- High throttle, in percent
local IDLE_THROTTLE  = 20     -- Switching the ignition with more throttle than this is probably a mistake
local LEFT_ON_TIME   = 180000 -- Ignition still on this long after the engine stopped, also time between repeats
local LEFT_ON_MAX    = 3

-- Limits: 1 normal from, 2 warning, 3 critical (C), 4 low, 5 warning, 6 critical (rpm),
-- 7 lowest rpm at high throttle (only used if a throttle control is selected).
-- They come from the engine files in Apps/radial/engine. These, for the Moki S 250 with 5 cylinders,
-- are only used if the file cannot be read.
local DEFAULT_LIMITS = {90, 130, 140, 800, 4800, 5500, 2500}
local DEFAULT_AMPS   = 3

local BATT_HOLD      = 5000   -- The ignition battery must be low this long, starting takes a short peak
local BATT_USED      = {80, 90} -- Percent of the capacity used: warning, critical

-- Events: 1-9 cylinder temperature, 10 high rpm, and these
local EV_LOW, EV_STOPPED, EV_OFFLINE, EV_CYL_LOST, EV_RPM_LOST, EV_SWITCH, EV_POWER = 11, 12, 13, 13, 23, 24, 25
-- (EV_CYL_LOST + cylinder = 14-22)
local EV_BATT, EV_BATT_LOST, EV_AMPS, EV_BATT_TYPE = 26, 27, 28, 29
local EV_IGN_OFF, EV_IGN_ON, EV_LEFT_ON = 30, 31, 32
local EV_ORDER = {12, 10, 11, 25, 30, 31, 26, 1, 2, 3, 4, 5, 6, 7, 8, 9, 13, 23, 14, 15, 16, 17, 18, 19, 20, 21, 22,
    27, 28, 24, 29, 32} -- Most serious first, every event once
local WARNING, CRITICAL = 1, 2

-- Settings
local engineMake, engineModel -- Folder and file in Apps/radial/engine
local cylinders = 5           -- From the engine file, like the limits
local limits                  -- As DEFAULT_LIMITS
local maxAmps                 -- Highest normal ignition current
local sensors = {}            -- id, param for each channel (20 integers), id 0 = not selected
local batteryName             -- File in Apps/batt, nil = no ignition battery to watch
local battery                 -- What is in it: low, warning and high voltage
local battSensors = {}        -- id, param of voltage, used mAh and current (6 integers)
local battCapacity = 0        -- mAh, 0 = not known
local ignitionSwitch          -- Off = the engine is stopped on purpose
local throttle                -- Optional: the throttle stick, tells what the pilot asks for
local alarmSwitch             -- Off = no sound and vibration, messages are still logged

-- Readings by channel. value, high and lowRpm are false until there is something to show.
local value, high                = {}, {}
local lowRpm                     = false
local valid, lost, seen, lostSaid = {}, {}, {}, {}
local invalidSince               = {}
-- Alarm state by channel
local level                 = {} -- 0 normal, WARNING or CRITICAL
local warnSince, critSince  = {}, {}
local said                  = {} -- Severity announced while the level has been raised
local lastSaid, lastSaidAt  = {}, {}
local event                 = {} -- Severity of each event waiting to be announced

-- Ignition battery. The readings are false until there is something to show.
local battValue, battInvalid = {}, {}
local battPercent = false
local battLevel, battSaid, battWarnSince, battCritSince, battSaidAt
local battSeen, battLostSaid, battTypeSaid, ampsSince, ampsSaid

-- Engine state
local running, switchOff, alarmsOn
local startSince, stopSince, lowSince, lowSaidAt, switchOffAt, soakSince
local throttlePos              -- Percent, or nil if it is not known
local powerSince, powerSaidAt
local validCount, configured
local offlineCount, offlineAt
local soundUntil, soundSeverity
local lastRun, faultAt = false, false
local ignitionOn              -- Ignition switch position, nil if no switch is selected
local wasOn                   -- The same one cycle earlier
local hasRun, leftSince, leftCount -- For the ignition left on after the engine stopped

-- Setup menu and graphics, only created when they are used
local menu                    -- Lists while the setup menu is open
local shapes                  -- Antialiased outlines of the cylinders and the crankcase
local layout                  -- Text positions for each cylinder

----------------------------------------------------------------------
-- Sensor id of a channel, 0 if there is none. Cylinders the engine does not have are never used,
-- but their selection is kept in case the number of cylinders is changed back.
local function sensorId(i)
    return (i == RPM or i <= cylinders) and sensors[i * 2 - 1] or 0
end

----------------------------------------------------------------------
-- Milliseconds from t to now, also when the counter has wrapped around in between
local function elapsed(t, now)
    local d = now - t

    return d < -2147483647 and d + 4294967296 or d
end

----------------------------------------------------------------------
-- True if the time t is more than "duration" ago
local function passed(t, now, duration)
    return t and elapsed(t, now) >= duration
end

----------------------------------------------------------------------
-- Limits must be integers in rising order, or the alarms cannot be trusted
local function limitsValid(l)
    if(type(l) ~= "table") then
        return false
    end
    for i = 1, #DEFAULT_LIMITS do
        if(math.type(l[i]) ~= "integer") then
            return false
        end
    end
    return l[1] < l[2] and l[2] < l[3] and l[4] > STOP_RPM and l[4] < l[7] and l[7] < l[5] and l[5] < l[6]
end

----------------------------------------------------------------------
-- Read and decode a JSON file, nil if that is not possible
local function readJson(path)
    local text = io.readall(path)
    local ok, data

    if(text) then
        ok, data = pcall(json.decode, text)
    end
    return ok and type(data) == "table" and data or nil
end

----------------------------------------------------------------------
-- A number from a file as an integer, false if it is none
local function whole(v)
    return type(v) == "number" and math.tointeger(math.floor(v + 0.5)) or false
end

----------------------------------------------------------------------
-- Cylinders and limits of the selected engine. Returns false if the file cannot be used: then the
-- defaults apply, so the engine is still watched, and the pilot is told.
local function loadEngine()
    local e = readJson(string.format("Apps/radial/engine/%s/%s.jsn", engineMake, engineModel))
    local t, r = e and e.temp, e and e.rpm
    local n    = e and whole(e.cylinders)
    local l

    if(type(t) == "table" and type(r) == "table" and n and n >= 1 and n <= MAX_CYLINDERS) then
        l = {whole(t.normal), whole(t.warning), whole(t.critical), whole(r.low), whole(r.warning), whole(r.critical), whole(r.power)}
    end
    if(limitsValid(l)) then
        cylinders, limits = n, l
        maxAmps = type(e.ignition) == "table" and tonumber(e.ignition.amps) or DEFAULT_AMPS
        return true
    end

    limits = {}
    for i = 1, #DEFAULT_LIMITS do
        limits[i] = DEFAULT_LIMITS[i]
    end
    cylinders, maxAmps = 5, DEFAULT_AMPS
    return false
end

----------------------------------------------------------------------
-- Voltages of the selected battery. The files are shared with the other dashboards.
local function loadBattery()
    local b = batteryName and readJson(string.format("Apps/batt/%s.jsn", batteryName))

    battery = nil
    if(b and type(b.low) == "number" and type(b.warning) == "number" and type(b.high) == "number"
        and 0 < b.low and b.low < b.warning and b.warning < b.high) then
        battery = b
    end
    return battery ~= nil or not batteryName
end

----------------------------------------------------------------------
local function resetBattery()
    for i = 1, 3 do
        battValue[i], battInvalid[i] = false, false
    end
    battPercent = false
    battLevel, battSaid, battWarnSince, battCritSince, battSaidAt = 0, 0, false, false, false
    battSeen, battLostSaid, battTypeSaid, ampsSince, ampsSaid = false, false, false, false, false
end

----------------------------------------------------------------------
-- Clear the highest values and the lowest rpm
local function resetMinMax()
    lowRpm = false
    for i = 1, RPM do
        high[i] = false
    end
end

----------------------------------------------------------------------
local function clearAlarm(i)
    level[i], said[i] = 0, 0
    warnSince[i], critSince[i] = false, false
end

----------------------------------------------------------------------
local function resetChannel(i)
    value[i], valid[i], lost[i], seen[i], lostSaid[i] = false, false, false, false, false
    high[i] = false
    if(i == RPM) then
        lowRpm = false
    end
    invalidSince[i] = false
    lastSaid[i], lastSaidAt[i] = 0, false
    clearAlarm(i)
end

----------------------------------------------------------------------
local function resetState()
    for i = 1, RPM do
        resetChannel(i)
    end
    for i = 1, #EV_ORDER do
        event[i] = 0
    end
    running, switchOff, alarmsOn = false, false, true
    startSince, stopSince, lowSince, switchOffAt, soakSince = false, false, false, false, false
    lowSaidAt, powerSince, powerSaidAt, throttlePos = false, false, false, nil
    wasOn, hasRun, leftSince, leftCount = nil, false, false, 0
    offlineCount, offlineAt = 0, false
    soundUntil, soundSeverity = false, 0
    resetBattery()
end

----------------------------------------------------------------------
-- True only if a switch is assigned and in its off position
local function isOff(switch)
    local info = switch and system.getSwitchInfo(switch)

    return (info and info.assigned ~= false and type(info.value) == "number" and info.value < 0) or false
end

----------------------------------------------------------------------
-- Throttle in percent, nil if none is selected. The value goes from -1 to 1, or from 0 to 1 if the
-- control is set up as one-way ("C" in the mode).
local function readThrottle()
    local info = throttle and system.getSwitchInfo(throttle)
    local v    = info and info.assigned ~= false and info.value

    if(type(v) ~= "number" or v ~= v) then
        return nil
    end
    if(not (type(info.mode) == "string" and info.mode:find("C", 1, true))) then
        v = (v + 1) / 2
    end
    return math.floor(math.max(0, math.min(1, v)) * 100 + 0.5)
end

----------------------------------------------------------------------
-- Read all selected sensors. A short dropout keeps the last value, LOST_HOLD makes it lost.
local function readSensors(now)
    local id, sensor, v

    validCount, configured = 0, 0
    for i = 1, RPM do
        id = sensorId(i)
        if(id ~= 0) then
            configured = configured + 1
            sensor = system.getSensorValueByID(id, sensors[i * 2])
            v = sensor and sensor.valid and sensor.value
            if(type(v) == "number" and v == v) then -- v ~= v is NaN
                value[i], valid[i], lost[i], seen[i], lostSaid[i] = v, true, false, true, false
                invalidSince[i] = false
                validCount = validCount + 1
            else
                valid[i] = false
                if(not invalidSince[i]) then
                    invalidSince[i] = now
                elseif(not lost[i] and passed(invalidSince[i], now, LOST_HOLD)) then
                    lost[i], value[i] = true, false
                    clearAlarm(i)
                end
            end
        end
    end
end

----------------------------------------------------------------------
-- The ignition switched with the throttle up, or left on so it empties the ignition battery.
-- A switch that is already on when the app starts is not a change.
local function checkIgnition(now)
    local volts = battValue[1]

    if(throttlePos and throttlePos >= IDLE_THROTTLE) then
        if(running and wasOn and ignitionOn == false) then
            event[EV_IGN_OFF] = CRITICAL
        elseif(not running and wasOn == false and ignitionOn) then
            event[EV_IGN_ON] = CRITICAL
        end
    end
    wasOn  = ignitionOn
    hasRun = hasRun or running

    -- No telemetry or no voltage: the model or the ignition battery is already disconnected
    if(running or not hasRun or not ignitionOn or validCount == 0 or (volts and volts < 1)) then
        leftSince, leftCount = false, 0
    elseif(not leftSince) then
        leftSince = now
    elseif(leftCount < LEFT_ON_MAX and passed(leftSince, now, LEFT_ON_TIME)) then
        leftSince, leftCount = now, leftCount + 1
        event[EV_LEFT_ON] = WARNING
    end
end

----------------------------------------------------------------------
-- Follow the engine: started, too slow, stopped on purpose or stopped by itself
local function updateEngine(now)
    local rpm = value[RPM]
    local planned

    if(switchOff) then
        switchOffAt = now
    end
    planned = switchOffAt and not passed(switchOffAt, now, SWITCH_GRACE)

    if(not valid[RPM]) then
        startSince, stopSince, lowSince = false, false, false
        if(running and lost[RPM] and switchOff) then -- The ignition also powers the rpm sensor
            running   = false
            soakSince = now
        end
        return
    end

    if(not running) then
        if(rpm < limits[4]) then
            startSince = false
        elseif(not startSince) then
            startSince = now
        elseif(passed(startSince, now, START_HOLD)) then
            running = true
            startSince, stopSince, lowSince, soakSince = false, false, false, false
            lowSaidAt = false
            if(switchOff) then -- Wrong switch or direction would hide an engine stop
                event[EV_SWITCH] = WARNING
            end
        end
        return
    end

    if(rpm < STOP_RPM) then
        lowSince = false
        if(not stopSince) then
            stopSince = now
        elseif(passed(stopSince, now, STOP_HOLD)) then
            running, stopSince = false, false
            if(planned) then
                soakSince = now
            else
                event[EV_STOPPED] = CRITICAL
            end
        end
        return
    end
    stopSince = false

    if(planned or rpm >= limits[4] + LOW_HYST) then
        lowSince = false
    elseif(rpm < limits[4]) then
        if(not lowSince) then
            lowSince = now
        elseif(passed(lowSince, now, ALARM_HOLD) and (not lowSaidAt or passed(lowSaidAt, now, REPEAT))) then
            lowSaidAt = now
            event[EV_LOW] = CRITICAL
        end
    end
end

----------------------------------------------------------------------
-- High throttle but not the rpm for it: the engine does not do what the pilot asks for.
-- Below the low rpm limit the low rpm alarm already tells about it.
local function checkPower(now)
    if(not running or switchOff or not valid[RPM] or not throttlePos or throttlePos < POWER_THROTTLE
        or value[RPM] < limits[4] or value[RPM] >= limits[7]) then
        powerSince = false
    elseif(not powerSince) then
        powerSince = now
    elseif(passed(powerSince, now, POWER_HOLD) and (not powerSaidAt or passed(powerSaidAt, now, REPEAT))) then
        powerSaidAt = now
        event[EV_POWER] = CRITICAL
    end
end

----------------------------------------------------------------------
-- The lowest rpm only counts while the engine is running, otherwise it would always be 0
local function updateMinMax(i)
    local v = value[i]

    if(not high[i] or v > high[i]) then
        high[i] = v
    end

    if(i == RPM and running and not switchOff and v >= STOP_RPM and (not lowRpm or v < lowRpm)
        and (v >= limits[4] or passed(lowSince, lastRun, ALARM_HOLD))) then
        lowRpm = v
    end
end

----------------------------------------------------------------------
-- High limit alarm for one channel. The hold timers start at the limit and are only cleared
-- below the hysteresis, so a value moving around the limit neither chatters nor hides.
local function updateHigh(i, now, warn, crit, hyst, silent)
    local v   = value[i]
    local new = level[i]
    local again                 -- Long enough since the last announcement

    if(v >= crit) then
        if(not critSince[i]) then critSince[i] = now end
        if(passed(critSince[i], now, ALARM_HOLD)) then new = CRITICAL end
    elseif(v < crit - hyst) then
        critSince[i] = false
        if(new == CRITICAL) then new = WARNING end
    end

    if(v >= warn) then
        if(not warnSince[i]) then warnSince[i] = now end
        if(new == 0 and passed(warnSince[i], now, ALARM_HOLD)) then new = WARNING end
    elseif(v < warn - hyst) then
        warnSince[i] = false
        new = 0
    end

    level[i] = new
    if(said[i] > new) then
        said[i] = new
    end
    if(silent or new == 0) then
        return
    end

    -- Announce a raised level at once, and repeat only while it is critical
    again = not lastSaidAt[i] or passed(lastSaidAt[i], now, REPEAT)
    if((new > said[i] and (new > lastSaid[i] or again)) or (new == CRITICAL and again)) then
        said[i], lastSaid[i], lastSaidAt[i] = new, new, now
        event[i] = new
    end
end

----------------------------------------------------------------------
-- Tell about lost sensors, but only when the engine is running (or may be running)
local function checkLost(now, silent)
    local noRpm = sensorId(RPM) == 0
    local watch = running or noRpm
    local allLost, anySeen = true, false

    for i = 1, RPM do
        if(sensorId(i) ~= 0) then
            allLost = allLost and lost[i]
            anySeen = anySeen or seen[i]
            -- A hot cylinder without rpm data: the engine probably runs, but nobody can tell
            if(i ~= RPM and lost[RPM] and valid[i] and value[i] >= limits[1]) then
                watch = true
            end
        end
    end

    if(validCount > 0) then
        offlineCount, offlineAt = 0, false
    end
    if(silent or not watch or (noRpm and not anySeen)) then
        return
    end

    if(validCount == 0) then
        if(allLost and offlineCount < (noRpm and 1 or OFFLINE_MAX) 
            and (not offlineAt or passed(offlineAt, now, OFFLINE_REPEAT))) then
            offlineCount, offlineAt = offlineCount + 1, now
            event[EV_OFFLINE] = CRITICAL
        end
        return
    end

    for i = 1, RPM do
        if(lost[i] and not lostSaid[i]) then
            lostSaid[i] = true
            if(i == RPM) then
                event[EV_RPM_LOST] = CRITICAL
            else
                event[EV_CYL_LOST + i] = WARNING
            end
        end
    end
end

----------------------------------------------------------------------
-- Read voltage, used mAh and current. A short dropout keeps the last value.
local function readBattery(now)
    local id, sensor, v

    for i = 1, 3 do
        id = battSensors[i * 2 - 1]
        if(id ~= 0) then
            sensor = system.getSensorValueByID(id, battSensors[i * 2])
            v = sensor and sensor.valid and sensor.value
            if(type(v) == "number" and v == v) then
                battValue[i], battInvalid[i] = v, false
            elseif(not battInvalid[i]) then
                battInvalid[i] = now
            elseif(passed(battInvalid[i], now, LOST_HOLD)) then
                battValue[i] = false
            end
        end
    end

    -- Used mAh is more accurate than the voltage, but needs the capacity
    if(battValue[2] and battCapacity > 0) then
        v = 100 - battValue[2] * 100 / battCapacity
    elseif(battValue[1] and battery) then
        v = (battValue[1] - battery.low) * 100 / (battery.high - battery.low)
    else
        v = false
    end
    battPercent = v and math.max(0, math.min(100, v))
end

----------------------------------------------------------------------
-- How bad the battery is now. margin > 0 is used to get out of an alarm, so it does not chatter.
local function batteryState(margin)
    local volts = battValue[1]
    local used  = battValue[2] and battCapacity > 0 and battValue[2] * 100 / battCapacity
    local state = 0

    if(volts and battery) then
        state = volts < battery.low * (1 + margin) and CRITICAL or volts < battery.warning * (1 + margin) and WARNING or 0
    end
    if(used) then
        state = math.max(state, used >= BATT_USED[2] and CRITICAL or used >= BATT_USED[1] and WARNING or 0)
    end
    return state
end

----------------------------------------------------------------------
-- Alarms for the ignition battery: an empty one stops the engine. A battery that is switched off or
-- not connected before the start is no fault.
local function checkBattery(now)
    local volts, amps, state

    readBattery(now)
    volts, amps = battValue[1], battValue[3]
    battSeen = battSeen or (volts and volts >= 1)

    if(switchOff or (not running and (not volts or volts < 1))) then
        battLevel, battSaid, battWarnSince, battCritSince, ampsSince = 0, 0, false, false, false
        return
    end

    state = batteryState(0)
    if(state >= WARNING) then battWarnSince = battWarnSince or now else battWarnSince = false end
    if(state == CRITICAL) then battCritSince = battCritSince or now else battCritSince = false end
    if(passed(battCritSince, now, BATT_HOLD)) then
        battLevel = CRITICAL
    elseif(battLevel == 0 and passed(battWarnSince, now, BATT_HOLD)) then
        battLevel = WARNING
    elseif(state < battLevel) then
        battLevel = math.min(battLevel, batteryState(0.02))
    end
    if(battLevel == 0 and passed(battSaidAt, now, REPEAT)) then
        battSaid = 0
    end
    if(battLevel > battSaid or (battLevel == CRITICAL and passed(battSaidAt, now, REPEAT))) then
        battSaid, battSaidAt = battLevel, now
        event[EV_BATT] = battLevel
    end

    if(battery and volts and volts > battery.high * 1.05 and not battTypeSaid) then
        battTypeSaid = true -- The wrong battery is selected, then its limits do not protect
        event[EV_BATT_TYPE] = WARNING
    end

    if(amps and amps > maxAmps) then
        ampsSince = ampsSince or now
        if(not ampsSaid and passed(ampsSince, now, BATT_HOLD)) then
            ampsSaid = true
            event[EV_AMPS] = WARNING
        end
    else
        ampsSince = false
        if(amps and amps < maxAmps * 0.9) then
            ampsSaid = false
        end
    end

    -- Without any other telemetry the loss of all of it is told instead
    if(volts) then
        battLostSaid = false
    elseif(running and battSeen and validCount > 0 and not battLostSaid) then
        battLostSaid = true
        event[EV_BATT_LOST] = WARNING
    end
end

----------------------------------------------------------------------
-- The battery readings for the messages, "7.1 V, 35%"
local function batteryText()
    local volts = battValue[1] and string.format("%.1f V", battValue[1]) or ""

    if(battPercent) then
        volts = string.format("%s%s%.0f%%", volts, volts ~= "" and ", " or "", battPercent)
    end
    return volts
end

----------------------------------------------------------------------
-- Message text and sound file name for an event
local function describe(ev, severity)
    local word = severity == CRITICAL and "critical" or "warning"
    local gas  = throttlePos and string.format(", throttle %d%%", throttlePos) or "" -- For the flight log

    if(ev <= MAX_CYLINDERS) then
        return string.format("Cylinder %d %s: %.0f C", ev, word, value[ev] or 0), string.format("cyl%d_%s", ev, word)
    elseif(ev == RPM) then
        return string.format("RPM %s: %.0f", word, value[RPM] or 0), "rpm_" .. word
    elseif(ev == EV_LOW) then
        return string.format("RPM low: %.0f%s", value[RPM] or 0, gas), "rpm_low"
    elseif(ev == EV_STOPPED) then
        return "Engine stopped" .. gas, "engine_stopped"
    elseif(ev == EV_POWER) then
        return string.format("Engine not responding: %.0f%s", value[RPM] or 0, gas), "no_response"
    elseif(ev == EV_OFFLINE) then
        return "Engine telemetry lost", "telemetry_lost"
    elseif(ev == EV_RPM_LOST) then
        return "RPM sensor lost", "rpm_lost"
    elseif(ev == EV_SWITCH) then
        return "Check ignition switch setup", "check_switch"
    elseif(ev == EV_IGN_OFF) then
        return "Ignition switched off" .. gas, "ignition_off"
    elseif(ev == EV_IGN_ON) then
        return "Ignition on" .. gas, "throttle_high"
    elseif(ev == EV_LEFT_ON) then
        return "Ignition still on", "ignition_on"
    elseif(ev == EV_BATT) then
        return string.format("Ignition battery %s: %s", severity == CRITICAL and "critical" or "low", batteryText()), "ignition_" .. word
    elseif(ev == EV_BATT_LOST) then
        return "Ignition battery sensor lost", "ignition_lost"
    elseif(ev == EV_AMPS) then
        return string.format("Ignition current high: %.1f A", battValue[3] or 0), "ignition_current"
    elseif(ev == EV_BATT_TYPE) then
        return string.format("Check ignition battery type: %.1f V", battValue[1] or 0), "ignition_check"
    end
    return string.format("Cylinder %d sensor lost", ev - EV_CYL_LOST), "sensor_lost"
end

----------------------------------------------------------------------
-- A more serious announcement interrupts, all others wait for their turn.
-- A missing sound file gives beeps, an alarm must never be silent.
local function play(name, severity, now)
    local path = string.format("/Apps/sound/%s.wav", name) -- playFile needs the leading "/"
    local mode = AUDIO_QUEUE
    local file

    if(not soundUntil or elapsed(soundUntil, now) >= 0 or severity > soundSeverity) then
        mode, soundUntil, soundSeverity = AUDIO_IMMEDIATE, now, severity
    end
    soundUntil = soundUntil + SOUND_TIME

    file = io.open(path:sub(2), "r") -- and io.open fails with it (checked in the DC-24 emulator, 5.08)
    if(file) then
        pcall(io.close, file)
        system.playFile(path, mode)
    else
        system.playBeep(severity, 3000, 200)
    end
end

----------------------------------------------------------------------
-- Message boxes are written to the flight log. The most serious one is given last so it is
-- the one that stays on the screen, but it is the first one to be spoken.
local function announce(now)
    local ev, _, name
    local vibrate = false

    for severity = WARNING, CRITICAL do
        for i = #EV_ORDER, 1, -1 do
            ev = EV_ORDER[i]
            if(event[ev] == severity) then
                system.messageBox((describe(ev, severity)), 5)
                vibrate = vibrate or severity == CRITICAL or ev == EV_BATT
            end
        end
    end

    for severity = CRITICAL, WARNING, -1 do
        for i = 1, #EV_ORDER do
            ev = EV_ORDER[i]
            if(event[ev] == severity) then
                event[ev] = 0
                if(alarmsOn) then
                    _, name = describe(ev, severity)
                    play(name, severity, now)
                end
            end
        end
    end

    if(vibrate and alarmsOn) then
        system.vibration(false, 4)
    end
end

----------------------------------------------------------------------
-- One cycle of sensor reading and alarm processing (called through pcall from loop)
local function loopBody(now)
    local silent, info

    switchOff  = isOff(ignitionSwitch)
    ignitionOn = nil
    if(ignitionSwitch) then
        info = system.getSwitchInfo(ignitionSwitch)
        if(info and info.assigned ~= false and type(info.value) == "number") then
            ignitionOn = not switchOff
        end
    end
    alarmsOn  = not isOff(alarmSwitch)
    throttlePos = readThrottle()

    readSensors(now)
    checkIgnition(now)
    updateEngine(now)
    checkPower(now)
    checkBattery(now)

    -- After a planned stop the heads get hotter for a while, that is not a fault
    silent = not running and (switchOff or (soakSince and not passed(soakSince, now, SOAK_TIME)))

    for i = 1, RPM do
        if(valid[i]) then
            updateMinMax(i)
            if(i == RPM) then
                updateHigh(i, now, limits[5], limits[6], RPM_HYST, false)
            else
                updateHigh(i, now, limits[2], limits[3], TEMP_HYST, silent)
            end
        end
    end

    checkLost(now, silent)
    announce(now)
end

----------------------------------------------------------------------
-- A Lua error must never stop the monitoring silently: tell about it and keep running
local function loop()
    local now = system.getTimeCounter()
    local ok, err

    if(lastRun and not passed(lastRun, now, PERIOD)) then
        return
    end
    lastRun = now

    ok, err = pcall(loopBody, now)
    if(not ok and (not faultAt or passed(faultAt, now, REPEAT))) then
        faultAt = now
        print(string.format("Radial: monitoring fault: %s", tostring(err)))
        system.messageBox("Radial: monitoring fault", 5)
        if(alarmsOn) then
            play("fault", CRITICAL, now)
        end
    end
end

----------------------------------------------------------------------
-- Graphics. The telemetry canvas is 319 x 159 on the DC/DS-24.
----------------------------------------------------------------------
local IGNITION = RPM + 1      -- Place of the ignition symbol among the shapes
local SPARK = {21, 5, 11, 17, 17, 17, 13, 28, 25, 14, 18, 14, 21, 5} -- Lightning, beside the RPM text
local CX, CY = 212, 78        -- Center of the engine, CY depends on the number of cylinders
-- Cylinder outline from the crankcase and out: distance, half width, ...
local PROFILE = {22, 11, 28, 11, 28, 18, 31, 18, 31, 16, 35, 16, 35, 19, 38, 19, 38, 16, 42, 16, 42, 19, 45, 19,
    45, 16, 49, 16, 49, 19, 52, 19, 52, 16, 56, 16, 56, 19, 59, 19, 59, 16, 62, 16, 64, 19, 70, 17, 74, 11}

----------------------------------------------------------------------
local function setTextColor()
    local r, g, b = lcd.getBgColor()

    if(r + g + b > 382) then
        lcd.setColor(0, 0, 0)
    else
        lcd.setColor(255, 255, 255)
    end
end

----------------------------------------------------------------------
-- Set the color for a reading. Returns true if black text is needed on top of it.
local function setLevelColor(i)
    local v = value[i]
    local warn, crit = limits[2], limits[3]

    if(i == RPM) then
        warn, crit = limits[5], limits[6]
    end
    if(not v) then
        lcd.setColor(150, 150, 150)
        return true
    elseif(v >= crit) then
        lcd.setColor(215, 25, 25)
    elseif(v >= warn) then
        lcd.setColor(255, 200, 0)
        return true
    elseif(i ~= RPM and v < limits[1]) then
        lcd.setColor(35, 105, 225)
    else
        lcd.setColor(10, 140, 60)
    end
    return false
end

----------------------------------------------------------------------
local function drawCentered(x, y, text, font)
    lcd.drawText(x - lcd.getTextWidth(font, text) // 2, y - lcd.getTextHeight(font) // 2, text, font)
end

----------------------------------------------------------------------
local function number(v)
    -- Capped to the space there is, a faulty sensor can send anything
    return v and string.format("%.0f", math.max(-99, math.min(v, 99999))) or "--"
end

----------------------------------------------------------------------
-- The highest value, with an up arrow
local function drawMax(i, x, y)
    lcd.drawLine(x, y + 8, x + 2, y + 4)
    lcd.drawLine(x + 2, y + 4, x + 4, y + 8)
    lcd.drawText(x + 7, y, number(high[i]), FONT_MINI)
end

----------------------------------------------------------------------
-- Fit the drawing to the number of cylinders. Calculated once and kept in the renderers and in
-- layout: x, y of the temperature, of the cylinder number and of the highest temperature.
-- The engine is seen from the front: cylinder 1 at 12 o'clock, the others counter clockwise.
local function buildShapes()
    local list, pos = {}, {}
    local n     = #PROFILE
    local step  = 2 * math.pi / cylinders
    -- With many cylinders the inner part is made narrower so neighbours do not touch
    local slope = cylinders > 2 and math.tan(step / 2) or 99
    local shape, a, c, s, r, w, reach

    CY = cylinders == 1 and 102 or cylinders == 3 and 90 or 78 -- These do not reach as far down

    for i = 1, cylinders do
        shape = lcd.renderer()
        a     = -math.pi / 2 - step * (i - 1)
        c, s  = math.cos(a), math.sin(a)
        reach = 0
        for p = 1, n, 2 do
            r, w  = PROFILE[p], math.min(PROFILE[p + 1], PROFILE[p] * slope - 1)
            reach = math.max(reach, r * math.abs(c) + w * math.abs(s))
            shape:addPoint(CX + r * c - w * s, CY + r * s + w * c)
        end
        for p = n - 1, 1, -2 do
            r, w = PROFILE[p], math.min(PROFILE[p + 1], PROFILE[p] * slope - 1)
            shape:addPoint(CX + r * c + w * s, CY + r * s - w * c)
        end
        r, w = PROFILE[1], math.min(PROFILE[2], PROFILE[1] * slope - 1)
        shape:addPoint(CX + r * c - w * s, CY + r * s + w * c)
        list[i] = shape

        pos[#pos + 1] = math.floor(CX + 47 * c + 0.5)
        pos[#pos + 1] = math.floor(CY + 47 * s + 0.5)
        pos[#pos + 1] = math.floor(CX + 17 * c + 0.5)
        pos[#pos + 1] = math.floor(CY + 17 * s + 0.5)
        if(math.abs(c) < 0.1) then -- Upright cylinder: beside the top of it, otherwise outside
            pos[#pos + 1] = CX + 22
            pos[#pos + 1] = s < 0 and CY - 76 or CY + 66
        else
            pos[#pos + 1] = math.floor(c < 0 and CX - reach - 29 or CX + reach + 5)
            pos[#pos + 1] = math.floor(CY + 74 * s - 5)
        end
    end

    shape = lcd.renderer()
    for deg = 0, 350, 15 do
        shape:addPoint(CX + 26 * math.cos(math.rad(deg)), CY + 26 * math.sin(math.rad(deg)))
    end
    list[RPM] = shape

    shape = lcd.renderer()
    for i = 1, #SPARK, 2 do
        shape:addPoint(SPARK[i], SPARK[i + 1])
    end
    list[IGNITION] = shape
    shapes, layout = list, pos
end

----------------------------------------------------------------------
local function stateText()
    if(configured == 0) then
        return "NO SENSORS"
    elseif(validCount == 0) then
        return "NO DATA"
    elseif(running) then
        return "RUNNING"
    elseif(sensorId(RPM) == 0) then
        return ""
    elseif(not value[RPM]) then
        return "NO RPM"
    elseif(value[RPM] >= STOP_RPM) then
        return "STARTING"
    end
    return switchOff and "IGN OFF" or "STOPPED"
end

----------------------------------------------------------------------
-- Engine speed, on a colored field when it is too high
local function drawRpm(x, y, width)
    if(value[RPM] and value[RPM] >= limits[5]) then
        local black = setLevelColor(RPM)
        lcd.drawFilledRectangle(x, y, width, 40)
        if(black) then lcd.setColor(0, 0, 0) else lcd.setColor(255, 255, 255) end
    end
    drawCentered(x + width // 2, y + 20, number(value[RPM]),
        value[RPM] and value[RPM] >= 9999.5 and width < 100 and FONT_BIG or FONT_MAXI)
    setTextColor()
end

----------------------------------------------------------------------
local function drawCylinder(i)
    local p = i * 6 - 5
    local black

    if(sensorId(i) == 0) then -- No sensor selected: plain light grey. A thin outline is hard to see
        lcd.setColor(190, 190, 190)
        shapes[i]:renderPolygon()
        return
    end

    black = setLevelColor(i)
    shapes[i]:renderPolygon()
    if(value[i] and value[i] >= limits[3] and (lastRun or 0) // 400 % 2 == 0) then
        setTextColor() -- Critical: flashing outline
        shapes[i]:renderPolyline(3)
    end
    if(black) then lcd.setColor(0, 0, 0) else lcd.setColor(255, 255, 255) end
    drawCentered(layout[p], layout[p + 1], value[i] and number(math.min(value[i], 999)) or "?",
        cylinders > 7 and FONT_BOLD or FONT_BIG)

    setTextColor()
    drawMax(i, layout[p + 4], layout[p + 5])
end

----------------------------------------------------------------------
-- True if there is an ignition battery to show
local function hasBattery()
    return battSensors[1] ~= 0 or battSensors[3] ~= 0
end

----------------------------------------------------------------------
-- Ignition battery, the same bar as in the turbine dashboard: charge to the left, voltage to the right
local function drawBattery(x, y, width, height, font)
    local state = batteryState(0)
    local left  = battPercent and string.format("%.0f%%", battPercent) or "?"
    local right = battValue[1] and string.format("%.1fV", math.max(0, math.min(battValue[1], 99))) or ""

    lcd.setColor(205, 205, 205)
    lcd.drawFilledRectangle(x, y, width, height)
    if(battPercent and battPercent > 1) then
        if(state == CRITICAL) then
            lcd.setColor(225, 35, 35)
        elseif(state == WARNING) then
            lcd.setColor(255, 200, 0)
        else
            lcd.setColor(95, 185, 60)
        end
        lcd.drawFilledRectangle(x, y, math.floor(width * battPercent / 100), height)
    end
    lcd.setColor(0, 0, 0)
    lcd.drawText(x + 3, y + (height - lcd.getTextHeight(font)) // 2, left, font)
    lcd.drawText(x + width - 3 - lcd.getTextWidth(font, right), y + (height - lcd.getTextHeight(font)) // 2, right, font)
    setTextColor()
end

----------------------------------------------------------------------
-- "IGN 0.8A 340mAh", with what there are sensors for
local function batteryLabel()
    local text = "IGN"

    if(battValue[3]) then
        text = string.format(battValue[3] < 9.95 and "%s %.1fA" or "%s %.0fA", text, math.max(0, math.min(battValue[3], 99)))
    end
    if(battValue[2]) then
        text = string.format("%s %.0fmAh", text, math.max(0, math.min(battValue[2], 9999)))
    end
    return text
end

----------------------------------------------------------------------
-- The throttle stick as a thin line along the left edge, full throttle at the top. Grey when the
-- ignition is off, red when the engine does not follow the throttle.
local function drawThrottle()
    local height = throttlePos * 158 // 100

    lcd.setColor(205, 205, 205)
    lcd.drawFilledRectangle(0, 0, 4, 158)
    if(switchOff) then
        lcd.setColor(150, 150, 150)
    elseif(powerSince and passed(powerSince, lastRun, POWER_HOLD)) then
        lcd.setColor(215, 25, 25)
    else
        setTextColor()
    end
    if(height > 0) then
        lcd.drawFilledRectangle(0, 158 - height, 4, height)
    end
end

----------------------------------------------------------------------
local function drawFull()
    local left   = throttlePos and 8 or 0 -- Room for the throttle line
    local middle = 50 + left // 2

    if(not shapes) then
        buildShapes()
    end

    if(throttlePos) then
        drawThrottle()
    end
    if(ignitionOn ~= nil) then -- Position of the switch: green is on, grey is off
        if(ignitionOn) then lcd.setColor(10, 140, 60) else lcd.setColor(190, 190, 190) end
        shapes[IGNITION]:renderPolygon()
    end
    setTextColor()
    drawCentered(middle, 18, "RPM", FONT_MINI)
    drawRpm(left, 28, 100 - left)
    if(sensorId(RPM) ~= 0) then
        drawMax(RPM, 32, 73)
        lcd.drawLine(32, 90, 34, 94)
        lcd.drawLine(34, 94, 36, 90)
        lcd.drawText(39, 86, number(lowRpm), FONT_MINI)
    end
    if(hasBattery()) then
        drawCentered(middle, 112, stateText(), FONT_BOLD)
        drawCentered(middle, 130, batteryLabel(), FONT_MINI)
        drawBattery(left, 138, 100 - left, 20, FONT_BOLD)
    else
        drawCentered(middle, 132, stateText(), FONT_BOLD)
    end

    for i = 1, cylinders do
        drawCylinder(i)
    end

    lcd.setColor(60, 60, 60)
    shapes[RPM]:renderPolygon()
    lcd.setColor(255, 255, 255)
    for i = 1, cylinders do
        drawCentered(layout[i * 6 - 3], layout[i * 6 - 2], string.format("%d", i), FONT_MINI)
    end
end

----------------------------------------------------------------------
local function drawSmall()
    local rows   = cylinders > 7 and 2 or 1 -- Many cylinders need two rows
    local perRow = (cylinders + rows - 1) // rows
    local step   = 150 // perRow            -- Width of each field
    local height = rows == 2 and 11 or 20
    local font   = cylinders > 5 and FONT_MINI or FONT_BOLD
    local x, y, black

    setTextColor()
    drawRpm(0, 0, 84)
    if(hasBattery()) then
        drawCentered(118, 9, stateText(), FONT_MINI)
        drawBattery(87, 20, 63, 18, FONT_MINI)
    else
        drawCentered(118, 9, "RPM", FONT_MINI)
        drawCentered(118, 29, stateText(), FONT_MINI)
    end

    for i = 1, cylinders do
        x = (i - 1) % perRow * step + 1
        y = 45 + (i - 1) // perRow * 12
        if(sensorId(i) == 0) then
            lcd.setColor(190, 190, 190)
            lcd.drawFilledRectangle(x, y, step - 2, height)
        else
            black = setLevelColor(i)
            lcd.drawFilledRectangle(x, y, step - 2, height)
            if(black) then lcd.setColor(0, 0, 0) else lcd.setColor(255, 255, 255) end
            drawCentered(x + step // 2 - 1, y + height // 2, value[i] and number(math.min(value[i], 999)) or "?", font)
        end
    end
end

----------------------------------------------------------------------
-- A drawing fault must never stop the monitoring
local function draw(body)
    local ok, err = pcall(body)

    if(not ok) then
        print(string.format("Radial: drawing fault: %s", tostring(err)))
        lcd.setColor(215, 25, 25)
        lcd.drawText(2, 2, "DISPLAY FAULT", FONT_BOLD)
    end
end

local function printFull()
    draw(drawFull)
end

local function printSmall()
    draw(drawSmall)
end

----------------------------------------------------------------------
-- Setup menu
----------------------------------------------------------------------
-- Build the list for a sensor menu. Shows sensors with a matching unit, or all if there are none.
-- list holds id, param pairs, labels the texts. The first entry is "no sensor".
local function sensorMenu(all, pattern)
    local list, labels = {0, 0}, {"---"}
    local device = ""

    for pass = 1, 2 do
        for _, s in ipairs(all) do
            if(s.param == 0) then
                device = s.label
            elseif(s.type ~= 5 and s.type ~= 9 and (pass == 2 or string.find(string.lower(s.unit or ""), pattern))) then
                list[#list + 1]     = s.id
                list[#list + 1]     = s.param
                labels[#labels + 1] = string.format("%s: %s", s.sensorName or device, s.label)
            end
        end
        if(#labels > 1) then
            break
        end
    end
    return {list = list, labels = labels}
end

----------------------------------------------------------------------
-- Index in the menu of the selected sensor. One that is not detected now stays in the menu, so
-- opening the setup never hides or changes it.
local function sensorIndex(m, id, param)

    if(id == 0) then
        return 1
    end
    for n = 1, #m.labels do
        if(m.list[n * 2 - 1] == id and m.list[n * 2] == param) then
            return n
        end
    end
    m.list[#m.list + 1]     = id
    m.list[#m.list + 1]     = param
    m.labels[#m.labels + 1] = "(selected, not detected)"
    return #m.labels
end

----------------------------------------------------------------------
local function selectSensor(channel, id, param)
    if(id ~= 0) then
        for i = 1, RPM do
            if(i ~= channel and sensorId(i) == id and sensors[i * 2] == param) then
                system.messageBox(i == RPM and "Also used for RPM" or string.format("Also used by cylinder %d", i), 3)
            end
        end
    end
    sensors[channel * 2 - 1], sensors[channel * 2] = id, param
    system.pSave("sensors", sensors)
    resetChannel(channel) -- Old readings belong to the old sensor
    if(channel == RPM) then
        running = false
        startSince, stopSince, lowSince, soakSince = false, false, false, false
    end
end

----------------------------------------------------------------------
local function addSensorRow(label, channel, m)
    form.addRow(2)
    form.addLabel({label = label, width = 120})
    form.addSelectbox(m.labels, sensorIndex(m, sensors[channel * 2 - 1], sensors[channel * 2]), true, function(n)
        selectSensor(channel, m.list[n * 2 - 1], m.list[n * 2])
    end, {width = 190})
end

----------------------------------------------------------------------
-- Sensor of the ignition battery: 1 voltage, 2 used mAh, 3 current
local function addBatteryRow(label, n, m)
    form.addRow(2)
    form.addLabel({label = label, width = 120})
    form.addSelectbox(m.labels, sensorIndex(m, battSensors[n * 2 - 1], battSensors[n * 2]), true, function(k)
        battSensors[n * 2 - 1], battSensors[n * 2] = m.list[k * 2 - 1], m.list[k * 2]
        system.pSave("battSensors", battSensors)
        resetBattery()
    end, {width = 190})
end

----------------------------------------------------------------------
-- Names of the folders in a path, or of the .jsn files without the ending, in alphabetical order.
-- The selected one is always in the list. Returns the list and the index of the selected one.
local function names(path, folders, selected, first)
    local list = {}
    local name, index

    for n, kind in dir(path) do
        name = folders and kind == "folder" and n or not folders and n:match("^(.+)%.jsn$")
        if(name and name:sub(1, 1) ~= ".") then
            list[#list + 1] = name
            index = index or name == selected
        end
    end
    if(selected and not index) then
        list[#list + 1] = selected
    end
    table.sort(list)
    if(first) then
        table.insert(list, 1, first)
    end
    for i = 1, #list do
        if(list[i] == selected) then
            return list, i
        end
    end
    return list, 1
end

----------------------------------------------------------------------
-- The engine decides the cylinders and all limits. Setup menu and windows follow at once.
local function selectEngine(make, model)
    engineMake, engineModel = make, model
    system.pSave("engineMake", make)
    system.pSave("engineModel", model)
    if(not loadEngine()) then
        system.messageBox("Radial: engine file cannot be used", 5)
    end
    for i = 1, RPM do -- No readings or alarms left from the old engine
        resetChannel(i)
    end
    shapes, layout = nil, nil
    form.reinit(1)
end

----------------------------------------------------------------------
local function selectBattery(name)
    batteryName = name
    system.pSave("battery", name)
    if(not loadBattery()) then
        system.messageBox("Radial: battery file cannot be used", 5)
    end
    resetBattery()
    form.reinit(1)
end

----------------------------------------------------------------------
local function addSwitchRow(label, item, proportional, changed)
    form.addRow(2)
    form.addLabel({label = label, width = 200})
    form.addInputbox(item, proportional, changed)
end

----------------------------------------------------------------------
local function initForm()
    local all = system.getSensors()
    local list, index

    menu = {temp = sensorMenu(all, "[cf]$"), rpm = sensorMenu(all, "rpm")}

    -- First setup: the only rpm sensor is selected without asking
    if(system.pLoad("sensors") == nil and #menu.rpm.labels == 2) then
        selectSensor(RPM, menu.rpm.list[3], menu.rpm.list[4])
    end

    menu.makes, index = names("Apps/radial/engine", true, engineMake)
    form.addRow(2)
    form.addLabel({label = "Engine make", width = 120})
    form.addSelectbox(menu.makes, index, true, function(n)
        if(menu.makes[n] ~= engineMake) then
            list = names(string.format("Apps/radial/engine/%s", menu.makes[n]), false)
            if(list[1]) then
                selectEngine(menu.makes[n], list[1])
            end
        end
    end, {width = 190})

    menu.models, index = names(string.format("Apps/radial/engine/%s", engineMake), false, engineModel)
    form.addRow(2)
    form.addLabel({label = "Engine", width = 120})
    form.addSelectbox(menu.models, index, true, function(n)
        if(menu.models[n] ~= engineModel) then
            selectEngine(engineMake, menu.models[n])
        end
    end, {width = 190})

    form.addRow(1)
    form.addLabel({label = string.format("%d cyl, warning/critical %d/%d\u{B0}C, %d/%d rpm", cylinders, limits[2], limits[3],
        limits[5], limits[6]), font = FONT_MINI})

    addSensorRow("RPM sensor", RPM, menu.rpm)
    for i = 1, cylinders do
        addSensorRow(string.format("Cylinder %d", i), i, menu.temp)
    end

    addSwitchRow("Ignition switch (on = run)", ignitionSwitch, false, function(v)
        ignitionSwitch = v
        system.pSave("ignitionSwitch", v)
    end)
    addSwitchRow("Throttle (optional)", throttle, true, function(v)
        throttle = v
        system.pSave("throttle", v)
    end)
    addSwitchRow("Alarm sound switch", alarmSwitch, false, function(v)
        alarmSwitch = v
        system.pSave("alarmSwitch", v)
    end)

    menu.batteries, index = names("Apps/batt", false, batteryName, "---")
    form.addRow(2)
    form.addLabel({label = "Ignition battery", width = 120})
    form.addSelectbox(menu.batteries, index, true, function(n)
        selectBattery(n > 1 and menu.batteries[n] or nil)
    end, {width = 190})

    if(batteryName) then
        addBatteryRow("Battery voltage", 1, sensorMenu(all, "^m?v$"))
        addBatteryRow("Battery mAh", 2, sensorMenu(all, "ah$"))
        addBatteryRow("Battery current", 3, sensorMenu(all, "^m?a$"))
        form.addRow(2)
        form.addLabel({label = "Battery capacity", width = 200})
        form.addIntbox(battCapacity, 0, 20000, 0, 0, 50, function(v)
            battCapacity = v
            system.pSave("battCapacity", v)
        end, {label = "mAh"})
    end

    form.addRow(1)
    form.addLink(resetMinMax, {label = "Reset highest and lowest >>"})
end

----------------------------------------------------------------------
local function closeForm()
    menu = nil
    collectgarbage()
end

----------------------------------------------------------------------
local function init()
    local saved, engineOk

    engineMake  = system.pLoad("engineMake")
    engineModel = system.pLoad("engineModel")
    if(type(engineMake) ~= "string" or type(engineModel) ~= "string") then
        engineMake, engineModel = "moki", "s250"
    end
    engineOk = loadEngine()
    shapes, layout = nil, nil

    batteryName = system.pLoad("battery")
    if(type(batteryName) ~= "string") then
        batteryName = nil
    end
    if(not loadBattery()) then
        system.messageBox("Radial: battery file cannot be used", 5)
    end
    if(not engineOk) then
        system.messageBox("Radial: engine file cannot be used", 5)
    end

    saved = system.pLoad("sensors")
    for i = 1, RPM * 2 do
        sensors[i] = type(saved) == "table" and #saved == RPM * 2 and math.type(saved[i]) == "integer" and saved[i] or 0
    end
    saved = system.pLoad("battSensors")
    for i = 1, 6 do
        battSensors[i] = batteryName and type(saved) == "table" and math.type(saved[i]) == "integer" and saved[i] or 0
    end
    saved = system.pLoad("battCapacity")
    battCapacity = math.type(saved) == "integer" and saved > 0 and saved or 0

    ignitionSwitch = system.pLoad("ignitionSwitch")
    throttle       = system.pLoad("throttle")
    alarmSwitch    = system.pLoad("alarmSwitch")

    resetState()
    lastRun, faultAt = false, false
    validCount, configured  = 0, 0

    system.registerForm(1, MENU_APPS, "Radial Dashboard", initForm, nil, nil, closeForm)
    system.registerTelemetry(1, "Radial Dashboard", 4, printFull)
    system.registerTelemetry(2, "Radial small", 2, printSmall)
    collectgarbage()
end

return {init = init, loop = loop, author = "Thomas Ekdahl", version = "1.2", name = "Radial Dashboard"}
