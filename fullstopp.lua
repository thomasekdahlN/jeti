-- #############################################################################
-- # Full Stop
-- # Gives a full stop (engine off) signal when the throttle is at idle and you
-- # turn on your full stop switch. Raising the throttle cancels it.
-- #
-- # Copyright (c) 2021, Original idea by Thomas Ekdahl.
-- #
-- # License: Share alike
-- # Can be used and changed non commercial, but feel free to send us changes back to be incorporated in the main code.
-- # If using parts of this project elsewhere, please give me credit for it
-- #############################################################################

local CONTROL = 2 -- Kept from earlier versions, so the assignment in the model stays

local stopSwitch, throttle
local spring    = true -- A momentary switch: the stop stays on when you let go
local threshold = 10   -- Percent of the throttle travel
local armed     = false -- Throttle at idle with the stop switch off has been seen
local active    = false
local control   = false

local function setActive(value)
    if(value ~= active) then
        active = value
        if(control) then
            system.setControl(CONTROL, active and 1 or -1, 0)
        end
    end
end

local function loop()
    local stop, position
    if(stopSwitch and throttle) then
        stop, position = system.getInputsVal(stopSwitch, throttle)
    end

    -- A missing input or raised throttle always means no full stop
    if(not (stop and position) or (position + 1) * 50 > threshold) then
        armed = false
        setActive(false)
    elseif(stop < 0) then
        armed = true
        if(not spring) then
            setActive(false)
        end
    elseif(stop > 0 and armed) then -- A switch that is already on does nothing
        setActive(true)
    end
end

----------------------------------------------------------------------
local function initForm()
    local checkbox

    form.addRow(2)
    form.addLabel({label = "Full stop switch", width = 220})
    form.addInputbox(stopSwitch, true, function(value)
        stopSwitch, armed = value, false
        system.pSave("StopSwitch", value)
    end)

    form.addRow(2)
    form.addLabel({label = "Momentary switch", width = 260})
    checkbox = form.addCheckbox(spring, function(value)
        spring = not value
        form.setValue(checkbox, spring)
        system.pSave("StopSwitchSpring", spring and 1 or 0)
    end)

    form.addRow(2)
    form.addLabel({label = "Throttle stick", width = 220})
    form.addInputbox(throttle, true, function(value)
        throttle, armed = value, false
        system.pSave("ThrottleSwitch", value)
    end)

    form.addRow(2)
    form.addLabel({label = "Idle below (%)", width = 220})
    form.addIntbox(threshold, 0, 100, 10, 0, 1, function(value)
        threshold = value
        system.pSave("ThrottlePercentThreshold", value)
    end)
    collectgarbage()
end

local function printForm()
    local position = throttle and system.getInputsVal(throttle)
    local text = position and string.format("Throttle %.0f%%", (position + 1) * 50) or "Throttle not selected"
    lcd.drawText(5, 100, text, FONT_NORMAL)
    lcd.drawText(5, 120, not control and "No free control for the output!" or (active and "FULL STOP ACTIVE" or "Full stop off"), FONT_BOLD)
end

----------------------------------------------------------------------
local function init()
    stopSwitch = system.pLoad("StopSwitch")
    throttle   = system.pLoad("ThrottleSwitch")
    threshold  = system.pLoad("ThrottlePercentThreshold", 10)
    spring     = system.pLoad("StopSwitchSpring", 1) == 1

    control = system.registerControl(CONTROL, "Full stop", "C01") and true or false
    if(control) then
        system.setControl(CONTROL, -1, 0)
    end
    system.registerForm(1, MENU_APPS, "Full stop", initForm, nil, printForm)
    collectgarbage()
end

return {init = init, loop = loop, author = "Thomas Ekdahl", version = "0.3", name = "Full Stop"}
