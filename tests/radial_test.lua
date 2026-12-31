-- Simulated flights for radial.lua. Run from the repository root: lua tests/radial_test.lua
-- A fake transmitter supplies the clock, sensors and switches, and records everything the app does.

local clock, sensorData, saved, log, soundFiles, brokenApi
local clockStart = tonumber(arg and arg[1]) or 0 -- e.g. lua tests/radial_test.lua " -5000"
local IGN, MUTE = {name = "ign"}, {name = "mute"}
local app
local passed, failed = 0, 0

AUDIO_IMMEDIATE, AUDIO_QUEUE = "now", "queue"

system = {
    getTimeCounter = function() return (clock + clockStart + 2147483648) % 4294967296 - 2147483648 end,
    getSensorValueByID = function(id, param)
        if(brokenApi) then error("simulated API failure") end
        return sensorData[id * 100 + param]
    end,
    getSwitchInfo = function(s) return {value = s.value, assigned = true} end,
    pLoad      = function(key, default) if(saved[key] == nil) then return default end return saved[key] end,
    messageBox = function(text) log[#log + 1] = {t = clock, kind = "msg", text = text} end,
    playFile   = function(path, mode) log[#log + 1] = {t = clock, kind = "snd", text = path:match("([^/]+)%.wav$"), mode = mode} end,
    playBeep   = function() log[#log + 1] = {t = clock, kind = "beep", text = "beep"} end,
    vibration  = function() log[#log + 1] = {t = clock, kind = "vib", text = "vib"} end,
}
MENU_APPS, FONT_MINI, FONT_NORMAL, FONT_BOLD, FONT_BIG, FONT_MAXI = 1, 1, 2, 3, 4, 5
local forms, windows, formRows, sensorList = {}, {}, {}, {}
system.registerForm = function(n, _, _, init, _, _, close) forms[n] = {init = init, close = close} end
system.registerTelemetry = function(n, _, size, draw) windows[n] = {size = size, draw = draw} end
system.getSensors = function() return sensorList end
system.pSave = function(key, v) -- Like the transmitter: stores a copy
    if(type(v) == "table" and v ~= IGN and v ~= MUTE) then local c = {}; for i = 1, #v do c[i] = v[i] end; v = c end
    saved[key] = v
end

-- Screen: records what is drawn and fails on anything outside the canvas. Sizes measured in the DC-24 emulator.
local reinits = 0
local canvasW, canvasH, texts, polygons, lcdFault, dark = 319, 159, {}, {}, false, false
local color = ""
local HEIGHT, DIGIT = {12, 18, 18, 22, 40}, {6, 8, 8, 10, 18}
local function inside(x, y)
    assert(x == x and x >= 0 and x <= canvasW and y >= -2 and y <= canvasH + 1, string.format("outside canvas: %s,%s", x, y))
end
local function int(...) for _, v in ipairs({...}) do assert(math.type(v) == "integer", "not an integer: " .. tostring(v)) end end
lcd = {
    getBgColor = function() if(dark) then return 0, 0, 0 end return 255, 255, 255 end,
    setColor = function(r, g, b) int(r, g, b); color = r .. "," .. g .. "," .. b end,
    getTextWidth = function(font, t) return #t * DIGIT[font] end,
    getTextHeight = function(font) return HEIGHT[font] end,
    drawText = function(x, y, t, font)
        if(lcdFault) then lcdFault = false; error("simulated drawing failure") end
        int(x, y); inside(x, y); inside(x + #t * DIGIT[font] * 0.8, y + HEIGHT[font] - 4)
        texts[#texts + 1] = t; texts["at" .. t] = {x, y}
    end,
    drawLine = function(a, b, c, d) int(a, b, c, d); inside(a, b); inside(c, d) end,
    drawRectangle = function(x, y, w, h) int(x, y, w, h); inside(x, y); inside(x + w, y + h) end,
    drawFilledRectangle = function(x, y, w, h) int(x, y, w, h); inside(x, y); inside(x + w, y + h); polygons[#polygons + 1] = color end,
    renderer = function()
        local n = 0
        return {addPoint = function(_, x, y) inside(x, y); n = n + 1 end,
            renderPolygon = function() assert(n > 2); polygons[#polygons + 1] = color end,
            renderPolyline = function() polygons[#polygons + 1] = "line" end}
    end,
}
local function draw(n)
    texts, polygons = {}, {}
    canvasW, canvasH = 319, 159
    if(n == 2) then canvasW, canvasH = 151, 69 end
    windows[n].draw(canvasW, canvasH)
    return table.concat(texts, "|"), table.concat(polygons, " ")
end

-- Setup menu: components are kept so the tests can operate them
form = {
    addRow = function() end,
    addLabel = function(p) formRows.label = p.label end,
    addSelectbox = function(list, index, _, cb) assert(list[index], "bad index"); formRows[formRows.label] = {list = list, index = index, change = cb} end,
    addInputbox = function(v, _, cb) formRows[formRows.label] = {value = v, change = cb} end,
    addIntbox = function(v, lo, hi, def, _, _, cb)
        int(v, lo, hi, def)
        formRows[#formRows + 1] = {value = v, change = cb}; formRows[formRows.label] = formRows[#formRows]
        return #formRows
    end,
    addLink = function(cb, p) formRows[p.label] = {change = cb} end,
    setValue = function(n, v) formRows[n].value = v end,
    reinit = function() reinits = reinits + 1 end,
}
local function openForm() formRows = {}; forms[1].init(1); return formRows end
local function pick(row, text)
    for i, l in ipairs(row.list) do if(l == text) then row.index = i; row.change(i); return end end
    error("not in menu: " .. text)
end
local function sensor(id, param, name, label, unit, kind)
    sensorList[#sensorList + 1] = {id = id, param = param, sensorName = name, label = label, unit = unit, type = kind or 1}
end
local function detected()
    sensorList = {}
    for c = 1, 5 do sensor(c, 0, "", "MT" .. c, ""); sensor(c, 1, "MT" .. c, "Temp", "\u{B0}C") end
    sensor(6, 0, "", "MRPM", ""); sensor(6, 1, "MRPM", "Rev", "rpm"); sensor(6, 2, "MRPM", "Voltage", "V")
    sensor(7, 1, "GPS", "Date", "", 5)
end

local realOpen, realPrint = io.open, print
io.open = function(path, mode)
    if(path:find("^/Apps/")) then return nil end -- Like the emulator: io.open only takes "Apps/..."
    if(path:find("^Apps/")) then return soundFiles and {} or nil end
    return realOpen(path, mode)
end
io.close = function() end

-- Set a reading. nil = no valid data. Channel 6 is rpm.
local function set(ch, v)
    sensorData[ch * 100 + 1] = {valid = v ~= nil, value = v or 0, type = 1}
end
local function temps(v) for i = 1, 5 do set(i, v) end; set(16, v); set(17, v) end

local function run(seconds, step)
    for _ = 1, seconds * 40 do
        clock = clock + 25
        if(step) then step() end
        app.loop()
    end
end

-- options: count (of cylinders), noRpm, cylinders (list), noSwitch, limits, savedSensors
-- Sensor ids: 1-5 = cylinders 1-5, 6 = rpm, 16 and 17 = cylinders 6 and 7
local function sensorOf(c) return c > 5 and c + 10 or c end
local function start(o)
    o = o or {}
    clock, sensorData, log, soundFiles, brokenApi = 5000, {}, {}, true, false
    local s = {}
    for i = 1, 16 do s[i] = 0 end
    for _, c in ipairs(o.cylinders or {1, 2, 3, 4, 5, 6, 7}) do s[c * 2 - 1], s[c * 2] = sensorOf(c), 1 end
    if(not o.noRpm) then s[15], s[16] = 6, 1 end
    IGN.value, MUTE.value = 1, 1
    saved = {sensors = s, cylinders = o.count, limits = o.limits, alarmSwitch = MUTE}
    if(o.savedSensors ~= nil) then saved.sensors = o.savedSensors end
    if(not o.noSwitch) then saved.ignitionSwitch = IGN end
    app = dofile("radial.lua")
    app.init()
end

local function flying(o)
    start(o)
    temps(20); set(6, 0); run(10)
    set(6, 1200); run(60)
    temps(105); set(6, 4000); run(60)
end

local function count(kind, text)
    local n = 0
    for _, e in ipairs(log) do
        if(e.kind == kind and (not text or e.text:find(text, 1, true))) then n = n + 1 end
    end
    return n
end
local function dump()
    for _, e in ipairs(log) do realPrint(string.format("      %7.1fs %-4s %s", e.t / 1000, e.kind, e.text)) end
end
local function eq(what, got, want)
    if(got ~= want) then error(string.format("%s: got %s, expected %s", what, tostring(got), tostring(want)), 2) end
end
local function silent(what) eq(what .. " events", #log, 0) end

-- Read a private variable of the app, following nested functions
local function private(name)
    local visited = {}
    local function search(f)
        if(visited[f]) then return end
        visited[f] = true
        for i = 1, 255 do
            local n, v = debug.getupvalue(f, i)
            if(not n) then break end
            if(n == name) then return true, v end
            if(type(v) == "function" and debug.getinfo(v, "S").what == "Lua") then
                local ok, r = search(v)
                if(ok) then return ok, r end
            end
        end
    end
    local ok, v = search(app.init)
    if(not ok) then ok, v = search(app.loop) end
    assert(ok, "no private variable " .. name)
    return v
end

local function test(name, body)
    local ok, err = pcall(body)
    if(ok) then passed = passed + 1; realPrint("ok    " .. name)
    else failed = failed + 1; realPrint("FAIL  " .. name .. "\n      " .. tostring(err)); dump() end
end

----------------------------------------------------------------------
test("normal flight with planned stop and heat soak is completely silent", function()
    flying()
    run(300, function() temps(90 + (clock // 25) % 38); set(6, 1000 + (clock // 50) % 3700) end)
    set(6, 1100); run(20)
    IGN.value = -1; set(6, 500); run(0.6); set(6, 0); run(3)
    temps(145); run(60); temps(60); run(60)
    temps(nil); set(6, nil); run(120)
    silent("flight")
end)

test("transmitter on without model, and model off before start, is silent", function()
    start(); run(60); silent("no model")
    temps(20); set(6, 0); run(10); temps(nil); set(6, nil); run(60); silent("model off")
end)

test("nothing configured is silent", function()
    start({cylinders = {}, noRpm = true}); run(30); silent("unconfigured")
end)

test("warning once, critical repeats every 30 s, in the right order", function()
    flying()
    set(3, 132); run(100)
    eq("warning messages", count("msg", "Cylinder 3 warning: 132 C"), 1)
    eq("warning sounds", count("snd", "cyl3_warning"), 1)
    eq("no vibration", count("vib"), 0)
    set(3, 142); run(65)
    eq("critical sounds", count("snd", "cyl3_critical"), 3)
    eq("vibration", count("vib"), 3)
    eq("total messages", count("msg"), 4)
    set(3, 105); run(60); eq("silent after", count("msg"), 4)
end)

test("limit values: exact warning and critical value trigger, one below does not", function()
    flying(); set(1, 129.9); set(6, 4799); run(30); silent("below")
    set(1, 130); run(5); eq("130", count("snd", "cyl1_warning"), 1)
    set(1, 139.9); run(35); eq("139.9", count("snd", "cyl1_critical"), 0)
    set(1, 140); run(5); eq("140", count("snd", "cyl1_critical"), 1)
end)

test("short spikes are ignored", function()
    flying()
    for _ = 1, 10 do set(2, 180); set(6, 5900); run(1.5); set(2, 105); set(6, 4000); run(3) end
    silent("spikes")
end)

test("value swinging around a limit is announced but does not chatter", function()
    flying()
    run(60, function() set(4, (clock // 400) % 2 == 0 and 141 or 138) end)
    eq("critical", count("snd", "cyl4_critical"), 2)
    flying()
    run(120, function() set(4, (clock // 5000) % 2 == 0 and 131 or 120) end)
    assert(count("msg") <= 4 and count("msg") >= 1, "warnings " .. count("msg"))
end)

test("overspeed warning at 4800, critical at 5500 by default", function()
    flying()
    set(6, 4850); run(5); eq("warning", count("snd", "rpm_warning"), 1)
    set(6, 5500); run(5); eq("critical", count("snd", "rpm_critical"), 1)
    eq("log", count("msg", "RPM critical: 5500"), 1)
end)

test("engine failure is announced once, also from a slow idle", function()
    flying()
    set(6, 0); run(60)
    eq("stopped", count("snd", "engine_stopped"), 1); eq("all", count("msg"), 1)
    flying()
    set(6, 850); run(20); set(6, 500); run(0.5); set(6, 0); run(30)
    eq("idle stop", count("snd", "engine_stopped"), 1); eq("idle all", count("msg"), 1)
end)

test("low rpm is critical while running, and restart arms everything again", function()
    flying()
    set(6, 700); run(10); eq("low", count("snd", "rpm_low"), 1)
    set(6, 0); run(5); eq("stopped", count("snd", "engine_stopped"), 1)
    set(6, 1200); run(10); set(6, 0); run(5); eq("stopped again", count("snd", "engine_stopped"), 2)
end)

test("without a switch every stop is announced once", function()
    flying({noSwitch = true}); set(6, 0); run(60)
    eq("stopped", count("snd", "engine_stopped"), 1); eq("all", count("msg"), 1)
end)

test("switch off and on again right before the stop is planned", function()
    flying(); IGN.value = -1; run(1); IGN.value = 1; set(6, 0); run(20); silent("stop")
end)

test("heat soak is silent for 10 minutes even if the switch is turned on again", function()
    flying(); IGN.value = -1; set(6, 0); run(5); IGN.value = 1; temps(145); run(590); silent("soak")
    run(20); eq("active after", count("snd", "cyl1_critical"), 1)
end)

test("engine starting with the switch off tells about the setup", function()
    start(); temps(20); set(6, 0); IGN.value = -1; run(5); set(6, 1200); run(60)
    eq("switch", count("snd", "check_switch"), 1); eq("all", count("msg"), 1)
end)

test("temperature alarms stay active with the switch off while the engine runs", function()
    flying(); IGN.value = -1; set(5, 145); run(5); eq("critical", count("snd", "cyl5_critical"), 1)
end)

test("temperature alarms stay active after an engine failure (rpm sensor may be the fault)", function()
    flying(); set(6, 0); run(5); set(1, 145); run(5)
    eq("critical", count("snd", "cyl1_critical"), 1)
end)

test("lost rpm sensor is a sensor fault, not an engine stop", function()
    flying(); set(6, nil); run(60)
    eq("rpm lost", count("snd", "rpm_lost"), 1); eq("stopped", count("snd", "engine_stopped"), 0)
    set(2, 145); run(5); eq("temperature still watched", count("snd", "cyl2_critical"), 1)
    set(6, 0); run(5); eq("stop seen when back", count("snd", "engine_stopped"), 1)
end)

test("rpm sensor that never worked is reported when the cylinders get hot", function()
    start(); temps(20); run(30); silent("cold")
    temps(100); run(30); eq("rpm lost", count("snd", "rpm_lost"), 1)
end)

test("ignition switch that also powers the rpm sensor gives no alarm", function()
    flying(); IGN.value = -1; set(6, nil); run(60); silent("stop")
end)

test("lost cylinder sensor: once, not for short dropouts, again after recovery", function()
    flying(); set(4, nil); run(3); set(4, 100); run(5); silent("dropout")
    set(4, nil); run(60); eq("lost", count("snd", "sensor_lost"), 1); eq("text", count("msg", "Cylinder 4 sensor lost"), 1)
    eq("value removed", private("value")[4], false)
    set(4, 100); run(5); set(4, nil); run(10); eq("again", count("snd", "sensor_lost"), 2)
end)

test("sensor missing at start is reported when the engine runs", function()
    start(); temps(20); set(2, nil); set(6, 0); run(20); silent("before start")
    set(6, 1200); run(10); eq("lost", count("msg", "Cylinder 2 sensor lost"), 1)
end)

test("telemetry loss in flight: one kind of alarm, five times, armed again after return", function()
    flying(); temps(nil); set(6, nil); run(200)
    eq("offline", count("snd", "telemetry_lost"), 5); eq("all", count("msg"), 5)
    temps(100); set(6, 4000); run(10); temps(nil); set(6, nil); run(10)
    eq("again", count("snd", "telemetry_lost"), 6)
end)

test("cylinders without sensors, and without rpm", function()
    flying({cylinders = {2, 5}}); silent("two cylinders")
    set(5, 145); run(5); eq("critical", count("snd", "cyl5_critical"), 1)
    flying({noRpm = true}); silent("no rpm"); set(1, 131); run(5)
    eq("warning", count("snd", "cyl1_warning"), 1)
    temps(nil); run(100); eq("offline once", count("snd", "telemetry_lost"), 1)
end)

test("several alarms: most serious first, others queued, message on top is the worst", function()
    flying(); set(1, 133); set(4, 150); set(6, 5600); run(3)
    local sounds, last = {}, nil
    for _, e in ipairs(log) do
        if(e.kind == "snd") then sounds[#sounds + 1] = e.text .. ":" .. e.mode end
        if(e.kind == "msg") then last = e.text end
    end
    eq("order", table.concat(sounds, " "), "rpm_critical:now cyl4_critical:queue cyl1_warning:queue")
    eq("top", last, "RPM critical: 5600")
end)

test("critical interrupts a warning, a warning never interrupts a critical", function()
    flying(); set(1, 133); run(2.3); set(2, 150); run(2.4); set(3, 133); run(2.4)
    local modes = {}
    for _, e in ipairs(log) do if(e.kind == "snd") then modes[#modes + 1] = e.text .. ":" .. e.mode end end
    eq("modes", table.concat(modes, " "), "cyl1_warning:now cyl2_critical:now cyl3_warning:queue")
end)

test("alarm switch mutes sound and vibration, events are still logged", function()
    flying(); MUTE.value = -1; set(1, 150); run(5)
    eq("messages", count("msg"), 1); eq("sound", count("snd") + count("beep") + count("vib"), 0)
    MUTE.value = 1; run(31); eq("sound back", count("snd", "cyl1_critical"), 1)
end)

test("missing sound files give a beep", function()
    flying(); soundFiles = false; set(1, 150); run(5); eq("beep", count("beep"), 1)
end)

test("a script fault is reported and monitoring recovers", function()
    flying(); print = function() end; brokenApi = true; run(65); brokenApi = false; print = realPrint
    eq("fault messages", count("msg", "monitoring fault"), 3); eq("fault sound", count("snd", "fault"), 3)
    set(1, 150); run(5); eq("works again", count("snd", "cyl1_critical"), 1)
end)

test("damaged settings fall back to defaults", function()
    for _, bad in ipairs({{90, 140, 130, 800, 4800, 5500}, {1, 2}, "x", {90, 130, 140, 100, 4800, 5500}, {90.5, 130, 140, 800, 4800, 5500}}) do
        start({limits = bad}); eq("told", count("msg", "limits reset"), 1); eq("critical", private("limits")[3], 140)
    end
    start({limits = {80, 100, 110, 700, 4500, 5000}}); silent("custom"); eq("custom", private("limits")[3], 110)
    start({savedSensors = "junk"}); run(5); silent("sensors")
end)

test("highest values and lowest rpm are meaningful", function()
    flying(); set(6, 1100); run(10); set(6, 4700); temps(120); run(10)
    IGN.value = -1; set(6, 500); run(0.5); set(6, 0); run(2); temps(40); run(20)
    eq("rpm min", private("lowRpm"), 1100); eq("rpm max", private("high")[8], 4700)
    eq("temp max", private("high")[1], 120)
end)

----------------------------------------------------------------------
test("full window: right colors, values and texts in every state", function()
    start(); local t, p = draw(1); assert(t:find("NO SENSORS") or t:find("NO DATA"), t)
    temps(20); set(6, 0); run(1); t = draw(1); assert(t:find("STOPPED"), t)
    set(6, 1200); run(1); assert(draw(1):find("STARTING"))
    run(5); assert(draw(1):find("RUNNING"))
    set(1, 89); set(2, 90); set(3, 130); set(4, 140); set(5, nil); set(6, 4800); run(6)
    t, p = draw(1)
    assert(p:find("^255,200,0 35,105,225 10,140,60 255,200,0 215,25,25"), p)
    assert(p:find("150,150,150 60,60,60$"), p) -- lost cylinder grey, then crankcase
    assert(t:find("4800") and not t:find("HOTTEST") and t:find("|?|", 1, true), t)
    set(6, 0); IGN.value = -1; run(3); assert(draw(1):find("IGN OFF"))
    eq("no fault", t:find("FAULT"), nil)
end)

test("front view: 1 at 12 o'clock, 2 upper left, 3 lower left, 4 lower right, 5 upper right", function()
    start(); for i = 1, 5 do set(i, 100 + i) end; set(6, 0); run(1); draw(1)
    local x, y = {}, {}
    for i = 1, 5 do x[i], y[i] = table.unpack(texts["at10" .. i]) end -- the reading in the cylinder or beside it
    assert(y[1] < y[2] and y[1] < y[5], "1 on top")
    assert(x[2] < x[1] and x[3] < x[1] and x[4] > x[1] and x[5] > x[1], "left and right")
    assert(y[2] < y[3] and y[5] < y[4], "upper and lower")
end)

test("both windows stay inside the canvas with extreme values and dark theme", function()
    for _, v in ipairs({0, 9, 100, 299, 999}) do for count = 1, 7 do
        for _, rpm in ipairs({0, 5800, 99999}) do
            start({count = count}); temps(v); set(6, rpm); run(4); dark = v == 9
            for n = 1, 2 do local t = draw(n); eq("fault " .. count .. " " .. v .. " " .. rpm .. " " .. t, t:find("FAULT"), nil) end
        end
    end end
    dark = false
    for _, o in ipairs({{cylinders = {}, noRpm = true}, {cylinders = {3}}, {noRpm = true}}) do
        start(o); run(1); for n = 1, 2 do eq("fault", draw(n):find("FAULT"), nil) end
    end
end)

test("critical cylinder flashes, cylinder without sensor is outline only", function()
    flying({cylinders = {1, 2}}); set(1, 150)
    local seen = {}
    for _ = 1, 8 do run(0.2); local _, p = draw(1); local _, n = p:gsub("line", ""); seen[n] = true end
    assert(seen[3] and seen[4], "3 outlines, and 4 when flashing")
end)

test("a drawing fault does not stop the monitoring", function()
    flying(); print = function() end; lcdFault = true
    eq("shown", draw(1), "DISPLAY FAULT"); print = realPrint
    set(1, 150); run(5); eq("alarm", count("snd", "cyl1_critical"), 1)
end)

test("setup: lists only fitting sensors, selects the only rpm sensor, saves choices", function()
    start(); saved = {}; app = dofile("radial.lua"); app.init(); detected()
    local f = openForm()
    eq("temp list", #f["Cylinder 1"].list, 6); eq("rpm list", #f["RPM sensor"].list, 2)
    eq("rpm preselected", f["RPM sensor"].index, 2); eq("saved", saved.sensors[15], 6)
    pick(f["Cylinder 3"], "MT3: Temp"); eq("id", saved.sensors[5], 3); eq("param", saved.sensors[6], 1)
    pick(f["RPM sensor"], "---"); forms[1].close(); f = openForm()
    eq("rpm stays off", f["RPM sensor"].index, 1); eq("cylinder 3 kept", f["Cylinder 3"].index, 4)
    pick(f["Cylinder 4"], "MT3: Temp"); eq("double use told", count("msg", "Also used by cylinder 3"), 1)
    app = dofile("radial.lua"); app.init(); eq("loaded again", private("sensors")[5], 3)
end)

test("setup: selected sensor that is not detected is kept", function()
    start(); sensorList = {}
    local f = openForm(); eq("text", f["Cylinder 2"].list[f["Cylinder 2"].index], "(selected, not detected)")
    eq("still saved", private("sensors")[3], 2)
end)

test("setup: unknown units give the full list", function()
    start(); sensorList = {}; sensor(9, 1, "X", "Speed", "xyz"); sensor(9, 2, "X", "Time", "", 5)
    eq("list", table.concat(openForm()["RPM sensor"].list, ","), "---,X: Speed,(selected, not detected)")
end)

test("setup: changing a sensor or switch works at once and clears old readings", function()
    flying(); detected(); set(1, 150); run(5); local f = openForm()
    pick(f["Cylinder 1"], "---"); eq("cleared", private("value")[1], false)
    local n = count("msg"); run(60); eq("no more alarms", count("msg"), n)
    f["Ignition switch (on = run)"].change(nil); eq("switch", saved.ignitionSwitch, nil); set(6, 0); run(5)
    eq("stop announced", count("snd", "engine_stopped"), 1)
end)

test("setup: limits are checked, saved, used and reset; defaults are not damaged", function()
    flying(); detected(); local f = openForm()
    f["Temperature warning"].change(140); eq("refused", f["Temperature warning"].value, 130); eq("not saved", saved.limits, nil)
    f["Low RPM"].change(200); eq("too low", f["Low RPM"].value, 800)
    f["Temperature warning"].change(100); eq("saved", saved.limits[2], 100)
    run(5); eq("used", count("snd", "cyl1_warning"), 1)
    f["Reset limits to default >>"].change(); eq("reset", saved.limits[2], 130); eq("box", f["Temperature warning"].value, 130)
    eq("limits", table.concat(private("DEFAULT_LIMITS"), " "), "90 130 140 800 4800 5500")
    f["Reset highest and lowest >>"].change(); eq("max", private("high")[1], false); forms[1].close(); run(2)
end)

test("1 to 7 cylinders: alarms, windows and setup follow the number", function()
    for n = 1, 7 do
        flying({count = n}); detected(); silent("normal flight " .. n)
        local t, p = draw(1)
        local _, green = p:gsub("10,140,60", ""); eq("cylinders drawn", green, n)
        for c = 1, 7 do eq("number " .. c .. " of " .. n, ("|" .. t .. "|"):find("|" .. c .. "|", 1, true) ~= nil, c <= n) end
        _, p = draw(2); _, green = p:gsub("10,140,60", ""); eq("small window", green, n)
        local f = openForm()
        for c = 1, 7 do eq("row " .. c, f["Cylinder " .. c] ~= nil, c <= n) end
        eq("shown", f["Number of cylinders"].index, n)
        for c = 1, 7 do set(sensorOf(c), 145) end; run(20)
        for c = 1, 7 do eq("alarm " .. c .. " of " .. n, count("snd", "cyl" .. c .. "_critical"), c <= n and 1 or 0) end
    end
end)

test("text and outlines of neighbours do not overlap with 1 to 7 cylinders", function()
    for n = 1, 7 do
        start({count = n}); for c = 1, 7 do set(sensorOf(c), 100 + c) end; set(6, 0); run(1)
        local boxes, real = {}, lcd.drawText
        lcd.drawText = function(x, y, s, font)
            real(x, y, s, font); boxes[#boxes + 1] = {x, y + 2, x + #s * DIGIT[font], y + HEIGHT[font] - 2, s}
        end
        local ok, err = pcall(draw, 1); lcd.drawText = real; assert(ok, err)
        for a = 1, #boxes do for b = a + 1, #boxes do
            local p, q = boxes[a], boxes[b]
            assert(p[3] <= q[1] or q[3] <= p[1] or p[4] <= q[2] or q[4] <= p[2], n .. " cylinders: " .. p[5] .. " over " .. q[5])
        end end
    end
end)

test("setup: changing the number of cylinders works at once and keeps the sensors", function()
    flying({count = 7}); detected(); set(17, 150); run(5); eq("alarm", count("snd", "cyl7_critical"), 1)
    local before, f = reinits, openForm()
    f["Number of cylinders"].change(3); eq("saved", saved.cylinders, 3); eq("menu rebuilt", reinits, before + 1)
    f = openForm(); eq("rows", f["Cylinder 4"], nil)
    local n = count("msg"); run(60); eq("removed cylinder is quiet", count("msg"), n)
    sensorData[1701] = nil; run(20); eq("and not reported lost", count("msg"), n)
    f["Number of cylinders"].change(3); eq("no change, no rebuild", reinits, before + 1)
    f["Number of cylinders"].change(7); eq("sensor kept", private("sensors")[13], 17)
    set(17, 150); run(5); eq("alarm again", count("snd", "cyl7_critical"), 2)
    for _, bad in ipairs({0, 8, -1, 2.5, "x"}) do start(); saved.cylinders = bad; app = dofile("radial.lua"); app.init(); eq("default", private("cylinders"), 5) end
end)

test("negative clock, as in the emulator and after 25 days", function()
    local old = clockStart; clockStart = -1646414159
    local ok, err = pcall(function()
        flying(); silent("flight"); set(1, 145); run(35); eq("critical", count("snd", "cyl1_critical"), 2)
        set(1, 105); set(6, 0); run(5); eq("stopped", count("snd", "engine_stopped"), 1)
    end)
    clockStart = old; assert(ok, err)
end)

test("every sound the app can ask for is in radial/audio", function()
    local names, n = {"fault", "rpm_warning", "rpm_critical"}, 0
    for i = 1, 7 do names[#names + 1] = "cyl" .. i .. "_warning"; names[#names + 1] = "cyl" .. i .. "_critical" end
    for l in io.lines("radial.lua") do
        local name = l:match('return .*, "([a-z_]+)"$') or l:match('" *, "([a-z_]+)"$')
        if(name) then names[#names + 1] = name end
    end
    for _, name in ipairs(names) do
        local f = realOpen("radial/audio/" .. name .. ".wav", "rb"); assert(f, "missing " .. name)
        eq("format", f:read(4), "RIFF"); f:close(); n = n + 1
    end
    eq("sounds", n, 23)
end)

test("random data: no script fault", function()
    math.randomseed(250)
    local odd = {0 / 0, 1 / 0, -1 / 0, -40, 0, 799, 5800, 1e9}
    flying({count = 7})
    for _ = 1, 20000 do
        local c, r = math.random(8), math.random()
        c = c > 6 and c + 9 or c
        if(r > 0.998) then form.reinit(); openForm()["Number of cylinders"].change(math.random(7)) end
        if(r < 0.1) then set(c, nil) elseif(r < 0.15) then sensorData[c * 100 + 1] = nil
        elseif(r < 0.2) then set(c, odd[math.random(#odd)]) elseif(r < 0.22) then sensorData[c * 100 + 1] = {valid = true}
        else set(c, c == 6 and math.random(0, 6000) or math.random(0, 160)) end
        if(r > 0.99) then IGN.value = -IGN.value end
        clock = clock + 210; app.loop()
        if(_ % 20 == 0) then canvasW, canvasH = 1e9, 1e9; texts = {}; windows[1].draw(); windows[2].draw() end
    end
    eq("faults", count("msg", "monitoring fault"), 0)
end)

test("memory does not grow during ten hours", function()
    flying()
    local before, after
    collectgarbage(); collectgarbage(); before = collectgarbage("count")
    for i = 1, 180000 do clock = clock + 200; app.loop(); if(i % 50 == 0) then draw(1); draw(2) end end
    silent("ten hours")
    collectgarbage(); collectgarbage(); after = collectgarbage("count")
    assert(after - before < 0.5, string.format("grew %.2f kB", after - before))
end)

realPrint(string.format("\n%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
