-- #############################################################################
-- # Speed warning
-- # Warns by voice, message and vibration about over speed, minimum safe speed,
-- # stall speed and take-off speed.
-- #
-- # Copyright (c) 2017, Original idea by Thomas Ekdahl.
-- #
-- # License: Share alike
-- # Can be used and changed non commercial, but feel free to send us changes back to be incorporated in the main code.
-- # If using parts of this project elsewhere, please give me credit for it
-- #############################################################################

local OVER_REPEAT   = 5   -- Seconds between repeats of the over speed warning
local TAKEOFF_RESET = 10  -- Seconds below take-off speed before it is called out again
local HYSTERESIS    = 2   -- Speed above a low limit needed to arm that warning again

local KINDS = { -- Order in the menu. The keys are also the names of the saved settings
    {key = "OverSpeed",        label = "Over speed",     message = "Over speed"},
    {key = "MinimumSafeSpeed", label = "Min safe speed", message = "Minimum safe speed"},
    {key = "StallSpeed",       label = "Stall speed",    message = "Stall speed"},
    {key = "TakeOffSpeed",     label = "Take off speed", message = "Take off speed"},
}
local OVER, MINIMUM, STALL, TAKEOFF = 1, 2, 3, 4

local sensorId, sensorParam = 0, 0
local offSwitch
local limit, sound, haptic = {}, {}, {}
local ids, params = {}, {} -- The sensors in the menu

local armed    = {false, false, false, true}
local overAt   = 0
local aboveAt  = 0

local function resetState()
    armed[MINIMUM], armed[STALL], armed[TAKEOFF] = false, false, true
    overAt, aboveAt = 0, 0
end

-- The message is written to the flight log, also when sound and vibration are off
local function warn(i, speed)
    system.messageBox(string.format("%s: %.0f", KINDS[i].message, speed), 2)
    if(offSwitch and system.getInputsVal(offSwitch) == 1) then
        return
    end
    if(sound[i] ~= "") then
        system.playFile(sound[i], AUDIO_QUEUE)
    end
    if(haptic[i]) then
        system.vibration(false, 1)
    end
end

-- A warning for too low speed. It only works after the speed has been above the limit
local function checkLow(i, speed)
    if(limit[i] == 0) then
        return
    elseif(speed > limit[i] + HYSTERESIS) then
        armed[i] = true
    elseif(armed[i] and speed < limit[i]) then
        armed[i] = false
        warn(i, speed)
    end
end

local function loop()
    if(sensorId == 0) then
        return
    end
    local sensor = system.getSensorValueByID(sensorId, sensorParam)
    if(not (sensor and sensor.valid)) then
        return
    end
    local speed, now = sensor.value, system.getTime()

    checkLow(MINIMUM, speed)
    checkLow(STALL, speed)

    if(limit[OVER] > 0 and speed > limit[OVER] and now >= overAt) then
        overAt = now + OVER_REPEAT
        warn(OVER, speed)
    end

    if(limit[TAKEOFF] > 0) then
        if(speed >= limit[TAKEOFF]) then
            aboveAt = now
            if(armed[TAKEOFF]) then
                armed[TAKEOFF] = false
                warn(TAKEOFF, speed)
            end
        elseif(now - aboveAt > TAKEOFF_RESET) then
            armed[TAKEOFF] = true
        end
    end
end

----------------------------------------------------------------------
local function sensorChanged(value)
    sensorId, sensorParam = ids[value] or 0, params[value] or 0
    system.pSave("SensorID", sensorId)
    system.pSave("SensorParam", sensorParam)
    resetState()
    form.reinit(1) -- The unit can change
end

local function addLimit(i)
    local key = KINDS[i].key
    local checkbox

    form.addRow(2)
    form.addLabel({label = KINDS[i].label, width = 220})
    form.addIntbox(limit[i], 0, 1000, 0, 0, 1, function(value)
        limit[i] = value
        system.pSave(key, value)
        resetState()
    end)

    form.addRow(2)
    form.addLabel({label = "  Sound", width = 130})
    form.addAudioFilebox(sound[i], function(value)
        sound[i] = value
        system.pSave(key .. "File", value)
    end)

    form.addRow(2)
    form.addLabel({label = "  Vibration", width = 220})
    checkbox = form.addCheckbox(haptic[i], function(value)
        haptic[i] = not value
        form.setValue(checkbox, haptic[i])
        system.pSave(key .. "Haptic", haptic[i] and 1 or 0)
    end)
end

local function initForm()
    local list, current, unit, device = {}, 0, "", ""
    ids, params = {}, {}
    for _, s in ipairs(system.getSensors()) do
        if(s.param == 0) then
            device = s.label
        else
            list[#list + 1] = string.format("%s - %s", device, s.label)
            ids[#list], params[#list] = s.id, s.param
            if(s.id == sensorId and s.param == sensorParam) then
                current, unit = #list, s.unit or ""
            end
        end
    end

    form.addRow(2)
    form.addLabel({label = "Speed sensor", width = 130})
    form.addSelectbox(list, current, true, sensorChanged)

    form.addRow(1)
    form.addLabel({label = string.format("Speeds in %s. 0 = no warning", unit ~= "" and unit or "the unit of the sensor"), font = FONT_MINI})

    for i = 1, #KINDS do
        addLimit(i)
    end

    form.addRow(2)
    form.addLabel({label = "Silence switch", width = 220})
    form.addInputbox(offSwitch, true, function(value)
        offSwitch = value
        system.pSave("OffSwitch", value)
    end)
    collectgarbage()
end

----------------------------------------------------------------------
local function init()
    sensorId    = system.pLoad("SensorID", 0)
    sensorParam = system.pLoad("SensorParam", 0)
    offSwitch   = system.pLoad("OffSwitch")

    for i = 1, #KINDS do
        local key = KINDS[i].key
        limit[i]  = system.pLoad(key, 0)
        sound[i]  = system.pLoad(key .. "File", "")
        haptic[i] = system.pLoad(key .. "Haptic", 0) == 1
    end

    system.registerForm(1, MENU_APPS, "Speed warning", initForm)
    collectgarbage()
end

return {init = init, loop = loop, author = "Thomas Ekdahl", version = "2.3", name = "Speed warning"}
