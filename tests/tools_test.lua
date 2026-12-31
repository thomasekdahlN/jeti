-- Simulated runs of speedwar.lua, fullstopp.lua and senslist.lua.
-- Run from the repository root: lua tests/tools_test.lua

local saved, inputs, events, controls, sensors, files = {}, {}, {}, {}, {}, {}
local clock, formRows, buttons, prevented = 100, {}, {}, false
local realOpen, realWrite, realClose, realPrint = io.open, io.write, io.close, print

local function log(kind, text) events[#events + 1] = kind .. " " .. tostring(text) end
local function count(pattern)
    local n = 0
    for _, e in ipairs(events) do if(e:find(pattern, 1, true)) then n = n + 1 end end
    return n
end

AUDIO_QUEUE, AUDIO_IMMEDIATE, MENU_APPS, ENABLED = 1, 2, 3, 1
KEY_1, KEY_5, KEY_UP, KEY_DOWN, KEY_ESC = 1, 5, 6, 7, 8
FONT_MINI, FONT_NORMAL, FONT_BOLD = 1, 2, 3

local function value(id, param)
    for _, s in ipairs(sensors) do
        if(s.id == id and s.param == param) then
            return {value = s.value, max = s.value, valid = s.valid, type = 1}
        end
    end
end

system = {
    pLoad = function(k, d) if(saved[k] == nil) then return d end return saved[k] end,
    pSave = function(k, v) assert(type(v) ~= "boolean", "pSave cannot store booleans") saved[k] = v end,
    getTime = function() return clock end,
    getInputsVal = function(...)
        local r = {}
        for i = 1, select("#", ...) do r[i] = inputs[(select(i, ...))] end
        return table.unpack(r, 1, select("#", ...))
    end,
    getSensors = function() return sensors end,
    getSensorValueByID = value,
    messageBox = function(t) log("MSG", t) end,
    playFile = function(f) log("SND", f) end,
    vibration = function() log("VIB", "") end,
    registerForm = function() end,
    registerControl = function(n) return n end,
    setControl = function(n, v) controls[n] = v log("CTRL", v) end,
}
local function add(kind) return function(a) formRows[#formRows + 1] = {kind, a} return #formRows end end
form = {
    addRow = function() end, addLabel = add("label"), addIntbox = add("int"), addCheckbox = add("check"),
    addAudioFilebox = add("audio"), addInputbox = add("input"), addSelectbox = add("select"),
    setValue = function() end, reinit = function() end,
    setButton = function(n, t) buttons[n] = t end,
    preventDefault = function() prevented = true end,
}
lcd = {drawText = function() end}

local passed, failed = 0, 0
local function test(name, run)
    saved, inputs, events, controls, sensors, files, formRows = {}, {}, {}, {}, {}, {}, {}
    clock, prevented = 100, false
    local ok, err = pcall(run)
    if(ok) then passed = passed + 1 else failed = failed + 1 realPrint("FAIL " .. name .. ": " .. err) end
end

local function start(script, settings)
    for k, v in pairs(settings or {}) do saved[k] = v end
    local app = dofile(script)
    app.init()
    return app
end

---------------------------------------------------------------------- Speed warning
local function speed(app, v, seconds)
    sensors[1].value = v
    clock = clock + (seconds or 1)
    app.loop()
end

local function speedApp(settings)
    sensors = {{id = 1, param = 2, label = "Speed", value = 0, valid = true}}
    local s = {SensorID = 1, SensorParam = 2}
    for k, v in pairs(settings) do s[k] = v end
    return start("speedwar.lua", s)
end

test("speed: no limits, no warnings", function()
    local app = speedApp({})
    speed(app, 0) speed(app, 200) speed(app, 0)
    assert(#events == 0, events[1])
end)

test("speed: low limits are silent on the ground and warn once in the air", function()
    local app = speedApp({StallSpeed = 40, StallSpeedFile = "stall.wav"})
    speed(app, 0) speed(app, 30)
    assert(#events == 0)
    speed(app, 80) speed(app, 39) speed(app, 38) speed(app, 41) speed(app, 39)
    assert(count("SND stall.wav") == 1, count("SND stall.wav"))
    speed(app, 80) speed(app, 39)
    assert(count("SND stall.wav") == 2)
end)

test("speed: over speed repeats every 5 seconds", function()
    local app = speedApp({OverSpeed = 100, OverSpeedFile = "over.wav"})
    for _ = 1, 11 do speed(app, 120) end
    assert(count("SND over.wav") == 3, count("SND over.wav"))
end)

test("speed: take off speed is called once until 10 seconds below it", function()
    local app = speedApp({TakeOffSpeed = 50, TakeOffSpeedFile = "go.wav"})
    speed(app, 0) speed(app, 55) speed(app, 90) speed(app, 40, 3) speed(app, 60)
    assert(count("SND go.wav") == 1)
    speed(app, 0, 11) speed(app, 55)
    assert(count("SND go.wav") == 2)
end)

test("speed: vibration only where it is turned on", function()
    local app = speedApp({OverSpeed = 100, OverSpeedHaptic = 1, StallSpeed = 40})
    speed(app, 80) speed(app, 120)
    assert(count("VIB") == 1)
    speed(app, 30)
    assert(count("VIB") == 1 and count("MSG Stall") == 1)
end)

test("speed: silence switch stops sound and vibration, not the message", function()
    local app = speedApp({OverSpeed = 100, OverSpeedFile = "over.wav", OverSpeedHaptic = 1, OffSwitch = "SA"})
    inputs.SA = 1
    speed(app, 120)
    assert(count("SND") == 0 and count("VIB") == 0 and count("MSG") == 1)
end)

test("speed: invalid or missing sensor is ignored", function()
    local app = speedApp({OverSpeed = 100})
    sensors[1].valid = false
    speed(app, 150)
    sensors = {}
    app.loop()
    assert(#events == 0)
end)

---------------------------------------------------------------------- Full stop
local function stopApp(settings)
    local s = {StopSwitch = "SW", ThrottleSwitch = "THR"}
    for k, v in pairs(settings or {}) do s[k] = v end
    return start("fullstopp.lua", s)
end
local function set(app, stop, throttle) inputs.SW, inputs.THR = stop, throttle app.loop() end
local IDLE, HALF, FULL = -1, 0, 1

test("full stop: inactive output at start", function()
    stopApp()
    assert(controls[2] == -1)
end)

test("full stop: momentary switch at idle stays on until the throttle is raised", function()
    local app = stopApp()
    set(app, -1, IDLE) set(app, 1, IDLE)
    assert(controls[2] == 1)
    set(app, -1, IDLE)
    assert(controls[2] == 1)
    set(app, -1, HALF)
    assert(controls[2] == -1)
end)

test("full stop: a normal switch releases when turned off", function()
    local app = stopApp({StopSwitchSpring = 0})
    set(app, -1, IDLE) set(app, 1, IDLE)
    assert(controls[2] == 1)
    set(app, -1, IDLE)
    assert(controls[2] == -1)
end)

test("full stop: nothing happens at half or full throttle", function()
    local app = stopApp()
    set(app, -1, HALF) set(app, 1, HALF) set(app, -1, FULL) set(app, 1, FULL)
    assert(count("CTRL 1") == 0)
end)

test("full stop: 10 percent means 10 percent of the stick travel", function()
    local app = stopApp()
    set(app, -1, -0.7) set(app, 1, -0.7) -- 15 percent
    assert(controls[2] == -1)
    set(app, -1, -0.84) set(app, 1, -0.84) -- 8 percent
    assert(controls[2] == 1)
end)

test("full stop: a switch that is already on does nothing", function()
    local app = stopApp()
    set(app, 1, IDLE) set(app, 1, IDLE)
    assert(controls[2] == -1)
    set(app, 1, HALF) set(app, 1, IDLE) -- Raised and lowered with the switch still on
    assert(controls[2] == -1)
end)

test("full stop: missing inputs mean off", function()
    local app = start("fullstopp.lua", {})
    app.loop()
    assert(controls[2] == -1)
    app = stopApp()
    set(app, -1, IDLE) set(app, 1, IDLE)
    inputs.THR = nil
    app.loop()
    assert(controls[2] == -1)
end)

test("full stop: the output is only written when it changes", function()
    local app = stopApp()
    events = {}
    for _ = 1, 20 do set(app, -1, IDLE) end
    assert(#events == 0)
end)

---------------------------------------------------------------------- Sensor list
local function listApp()
    sensors = {
        {id = 7, param = 0, label = 'ECU "A/B"', type = 0},
        {id = 7, param = 1, label = "RPM", unit = "rpm", type = 4, decimals = 0, value = 42, valid = true},
        {id = 7, param = 2, label = "GPS", type = 9},
    }
    local key, init
    system.registerForm = function(_, _, _, i, k) init, key = i, k end
    io.open = function(path) files[#files + 1] = {path = path, text = ""} return #files end
    io.write = function(f, t) files[f].text = files[f].text .. t end
    io.close = function() end
    print = function() end
    local app = start("senslist.lua")
    init(1)
    return app, key
end

test("sensor list: no loop, two buttons", function()
    local app = listApp()
    assert(app.loop == nil and buttons[1] == "Refresh" and buttons[5] == "Save")
end)

test("sensor list: saves valid JSON with a safe file name and stays open", function()
    local _, key = listApp()
    key(KEY_5)
    assert(prevented and #files == 1, #files)
    assert(files[1].path == "Apps/ECU _A_B_.jsn", files[1].path)
    assert(files[1].text:find('\\"A/B\\"', 1, true) and files[1].text:find('"value"    : 42', 1, true), files[1].text)
    assert(not files[1].text:find("GPS"))
end)

test("sensor list: exit keys are left alone", function()
    local _, key = listApp()
    key(KEY_ESC)
    assert(not prevented and #files == 0)
end)

io.open, io.write, io.close, print = realOpen, realWrite, realClose, realPrint
print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
