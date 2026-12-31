-- #############################################################################
-- # Radial Dashboard - telemetry monitoring for radial engines with 1 to 7 cylinders
-- #
-- # Copyright (c) 2026, Thomas Ekdahl (thomas@ekdahl.no)
-- #
-- # License: Share alike
-- # Can be used and changed non commercial, but feel free to send us changes back to be incorporated in the main code.
-- #
-- # Target: Jeti DC/DS-24 (first generation) and newer color transmitters. Developed for firmware 5.0.8.
-- # Silent cockpit: no message, sound or vibration unless something is wrong.
-- #############################################################################

-- Channels 1-7 are the cylinder head temperatures, channel 8 is the engine speed
local MAX_CYLINDERS = 7
local RPM           = 8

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

-- Limits: 1 normal from, 2 warning, 3 critical (C), 4 low, 5 warning, 6 critical (rpm).
-- Defaults for the Moki S 250, from its handbook. Rpm critical is below the 5800 rpm ignition
-- cut, otherwise the ignition could cut before the alarm is given.
local DEFAULT_LIMITS = {90, 130, 140, 800, 4800, 5500}

-- Events: 1-7 cylinder temperature, 8 high rpm, and these
local EV_LOW, EV_STOPPED, EV_OFFLINE, EV_CYL_LOST, EV_RPM_LOST, EV_SWITCH = 9, 10, 11, 11, 19, 20
-- (EV_CYL_LOST + cylinder = 12-18)
local EV_ORDER = {10, 8, 9, 1, 2, 3, 4, 5, 6, 7, 11, 19, 12, 13, 14, 15, 16, 17, 18, 20} -- Most serious first
local WARNING, CRITICAL = 1, 2

-- Settings
local cylinders = 5           -- Number of cylinders on the engine
local sensors = {}            -- id, param for each channel (16 integers), id 0 = not selected
local limits                  -- As DEFAULT_LIMITS
local ignitionSwitch          -- Off = the engine is stopped on purpose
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

-- Engine state
local running, switchOff, alarmsOn
local startSince, stopSince, lowSince, lowSaidAt, switchOffAt, soakSince
local validCount, configured
local offlineCount, offlineAt
local soundUntil, soundSeverity
local lastRun, faultAt = false, false

-- Setup menu and graphics, only created when they are used
local menu                    -- Sensor lists while the setup menu is open
local limitBoxes              -- Form components of the six limits
local shapes                  -- Antialiased outlines of the cylinders and the crankcase
local layout                  -- Text positions for each cylinder

----------------------------------------------------------------------
-- Sensor id of a channel, 0 if there is none. Cylinders the engine does not have are never used,
-- but their selection is kept in case the number of cylinders is changed back.
local function sensorId(i)
    return (i == RPM or i <= cylinders) and sensors[i * 2 - 1] or 0
end

----------------------------------------------------------------------
-- True if the time t is more than "duration" ago
local function passed(t, now, duration)
    return t and now - t >= duration
end

----------------------------------------------------------------------
-- Limits must be six integers in rising order, or the alarms cannot be trusted
local function limitsValid(l)
    if(type(l) ~= "table") then
        return false
    end
    for i = 1, 6 do
        if(math.type(l[i]) ~= "integer") then
            return false
        end
    end
    return l[1] < l[2] and l[2] < l[3] and l[4] > STOP_RPM and l[4] < l[5] and l[5] < l[6]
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
    lowSaidAt = false
    offlineCount, offlineAt = 0, false
    soundUntil, soundSeverity = false, 0
end

----------------------------------------------------------------------
-- True only if a switch is assigned and in its off position
local function isOff(switch)
    local info = switch and system.getSwitchInfo(switch)

    return (info and info.assigned ~= false and type(info.value) == "number" and info.value < 0) or false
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
-- Message text and sound file name for an event
local function describe(ev, severity)
    local word = severity == CRITICAL and "critical" or "warning"

    if(ev <= MAX_CYLINDERS) then
        return string.format("Cylinder %d %s: %.0f C", ev, word, value[ev] or 0), string.format("cyl%d_%s", ev, word)
    elseif(ev == RPM) then
        return string.format("RPM %s: %.0f", word, value[RPM] or 0), "rpm_" .. word
    elseif(ev == EV_LOW) then
        return string.format("RPM low: %.0f", value[RPM] or 0), "rpm_low"
    elseif(ev == EV_STOPPED) then
        return "Engine stopped", "engine_stopped"
    elseif(ev == EV_OFFLINE) then
        return "Engine telemetry lost", "telemetry_lost"
    elseif(ev == EV_RPM_LOST) then
        return "RPM sensor lost", "rpm_lost"
    elseif(ev == EV_SWITCH) then
        return "Check ignition switch setup", "check_switch"
    end
    return string.format("Cylinder %d sensor lost", ev - EV_CYL_LOST), "sensor_lost"
end

----------------------------------------------------------------------
-- A more serious announcement interrupts, all others wait for their turn.
-- A missing sound file gives beeps, an alarm must never be silent.
local function play(name, severity, now)
    local path = string.format("/Apps/radial/audio/%s.wav", name) -- playFile needs the leading "/"
    local mode = AUDIO_QUEUE
    local file

    if(not soundUntil or now - soundUntil >= 0 or severity > soundSeverity) then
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
    local critical = false

    for severity = WARNING, CRITICAL do
        for i = #EV_ORDER, 1, -1 do
            ev = EV_ORDER[i]
            if(event[ev] == severity) then
                system.messageBox((describe(ev, severity)), 5)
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
                    critical = critical or severity == CRITICAL
                end
            end
        end
    end

    if(critical) then
        system.vibration(false, 4)
    end
end

----------------------------------------------------------------------
-- One cycle of sensor reading and alarm processing (called through pcall from loop)
local function loopBody(now)
    local silent

    switchOff = isOff(ignitionSwitch)
    alarmsOn  = not isOff(alarmSwitch)

    readSensors(now)
    updateEngine(now)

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

    if(lastRun and now - lastRun < PERIOD) then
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
    return v and string.format("%.0f", math.max(-99, math.min(v, 9999))) or "--"
end

----------------------------------------------------------------------
-- Max with an up arrow above min with a down arrow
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
    drawCentered(x + width // 2, y + 20, number(value[RPM]), FONT_MAXI)
    setTextColor()
end

----------------------------------------------------------------------
local function drawCylinder(i)
    local p = i * 6 - 5
    local black

    if(sensorId(i) == 0) then -- No sensor selected: outline only
        lcd.setColor(150, 150, 150)
        shapes[i]:renderPolyline(1)
        return
    end

    black = setLevelColor(i)
    shapes[i]:renderPolygon()
    if(value[i] and value[i] >= limits[3] and (lastRun or 0) // 400 % 2 == 0) then
        setTextColor() -- Critical: flashing outline
        shapes[i]:renderPolyline(3)
    end
    if(black) then lcd.setColor(0, 0, 0) else lcd.setColor(255, 255, 255) end
    drawCentered(layout[p], layout[p + 1], value[i] and number(value[i]) or "?", FONT_BIG)

    setTextColor()
    drawMax(i, layout[p + 4], layout[p + 5])
end

----------------------------------------------------------------------
local function drawFull()
    if(not shapes) then
        buildShapes()
    end

    setTextColor()
    drawCentered(50, 18, "RPM", FONT_MINI)
    drawRpm(0, 28, 100)
    if(sensorId(RPM) ~= 0) then
        drawMax(RPM, 32, 73)
        lcd.drawLine(32, 90, 34, 94)
        lcd.drawLine(34, 94, 36, 90)
        lcd.drawText(39, 86, number(lowRpm), FONT_MINI)
    end
    drawCentered(50, 132, stateText(), FONT_BOLD)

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
    local step = 150 // cylinders -- Width of each field
    local font = cylinders > 5 and FONT_MINI or FONT_BOLD
    local x, black

    setTextColor()
    drawRpm(0, 0, 84)
    drawCentered(118, 9, "RPM", FONT_MINI)
    drawCentered(118, 29, stateText(), FONT_MINI)

    for i = 1, cylinders do
        x = (i - 1) * step + 1
        if(sensorId(i) == 0) then
            lcd.setColor(150, 150, 150)
            lcd.drawRectangle(x, 46, step - 2, 20)
        else
            black = setLevelColor(i)
            lcd.drawFilledRectangle(x, 46, step - 2, 20)
            if(black) then lcd.setColor(0, 0, 0) else lcd.setColor(255, 255, 255) end
            drawCentered(x + step // 2 - 1, 56, value[i] and number(value[i]) or "?", font)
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
-- Index in the menu of the sensor used by a channel. A selected sensor that is not detected now
-- stays in the menu, so opening the setup never hides or changes it.
local function sensorIndex(m, channel)
    local id, param = sensors[channel * 2 - 1], sensors[channel * 2]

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
    form.addSelectbox(m.labels, sensorIndex(m, channel), true, function(n)
        selectSensor(channel, m.list[n * 2 - 1], m.list[n * 2])
    end, {width = 190})
end

----------------------------------------------------------------------
-- A limit that would pass its neighbour is refused, the box goes back to the last good value
local function addLimitRow(label, n, step, unit)
    form.addRow(2)
    form.addLabel({label = label, width = 200})
    limitBoxes[n] = form.addIntbox(limits[n], 0, 9900, DEFAULT_LIMITS[n], 0, step, function(v)
        local old = limits[n]

        if(v == old) then
            return
        end
        limits[n] = v
        if(limitsValid(limits)) then
            system.pSave("limits", limits)
        else
            limits[n] = old
            form.setValue(limitBoxes[n], old)
        end
    end, {label = unit})
end

----------------------------------------------------------------------
-- The setup menu and the windows follow the new number at once
local function setCylinders(n)
    if(n == cylinders) then
        return
    end
    cylinders = n
    system.pSave("cylinders", n)
    for i = n + 1, MAX_CYLINDERS do -- No readings or alarms left from removed cylinders
        resetChannel(i)
    end
    shapes, layout = nil, nil
    form.reinit(1)
end

----------------------------------------------------------------------
local function initForm()
    local all = system.getSensors()

    menu       = {temp = sensorMenu(all, "[cf]$"), rpm = sensorMenu(all, "rpm")}
    limitBoxes = {}

    -- First setup: the only rpm sensor is selected without asking
    if(system.pLoad("sensors") == nil and #menu.rpm.labels == 2) then
        selectSensor(RPM, menu.rpm.list[3], menu.rpm.list[4])
    end

    form.addRow(2)
    form.addLabel({label = "Number of cylinders", width = 200})
    form.addSelectbox({"1", "2", "3", "4", "5", "6", "7"}, cylinders, true, setCylinders)

    addSensorRow("RPM sensor", RPM, menu.rpm)
    for i = 1, cylinders do
        addSensorRow(string.format("Cylinder %d", i), i, menu.temp)
    end

    form.addRow(2)
    form.addLabel({label = "Ignition switch (on = run)", width = 200})
    form.addInputbox(ignitionSwitch, false, function(v)
        ignitionSwitch = v
        system.pSave("ignitionSwitch", v)
    end)
    form.addRow(2)
    form.addLabel({label = "Alarm sound switch", width = 200})
    form.addInputbox(alarmSwitch, false, function(v)
        alarmSwitch = v
        system.pSave("alarmSwitch", v)
    end)

    addLimitRow("Normal from", 1, 1, "\u{B0}C")
    addLimitRow("Temperature warning", 2, 1, "\u{B0}C")
    addLimitRow("Temperature critical", 3, 1, "\u{B0}C")
    addLimitRow("Low RPM", 4, 50, "")
    addLimitRow("RPM warning", 5, 50, "")
    addLimitRow("RPM critical", 6, 50, "")

    form.addRow(1)
    form.addLink(function()
        for i = 1, 6 do
            limits[i] = DEFAULT_LIMITS[i]
            form.setValue(limitBoxes[i], limits[i])
        end
        system.pSave("limits", limits)
    end, {label = "Reset limits to default >>"})
    form.addRow(1)
    form.addLink(resetMinMax, {label = "Reset highest and lowest >>"})
end

----------------------------------------------------------------------
local function closeForm()
    menu, limitBoxes = nil, nil
    collectgarbage()
end

----------------------------------------------------------------------
local function init()
    local saved = system.pLoad("cylinders")

    cylinders = math.type(saved) == "integer" and saved >= 1 and saved <= MAX_CYLINDERS and saved or 5
    shapes, layout = nil, nil

    saved = system.pLoad("sensors")
    for i = 1, RPM * 2 do
        sensors[i] = type(saved) == "table" and math.type(saved[i]) == "integer" and saved[i] or 0
    end

    saved  = system.pLoad("limits")
    if(not limitsValid(saved)) then
        if(saved ~= nil) then
            system.messageBox("Radial: limits reset to default", 5)
        end
        saved = DEFAULT_LIMITS
    end
    limits = {}
    for i = 1, 6 do -- A copy, the setup menu changes it
        limits[i] = saved[i]
    end

    ignitionSwitch = system.pLoad("ignitionSwitch")
    alarmSwitch    = system.pLoad("alarmSwitch")

    resetState()
    lastRun, faultAt = false, false
    validCount, configured  = 0, 0

    system.registerForm(1, MENU_APPS, "Radial Dashboard", initForm, nil, nil, closeForm)
    system.registerTelemetry(1, "Radial Dashboard", 4, printFull)
    system.registerTelemetry(2, "Radial small", 2, printSmall)
    collectgarbage()
end

return {init = init, loop = loop, author = "Thomas Ekdahl", version = "1.0", name = "Radial Dashboard"}
