-- Simulated flights for ecu.lua and ecu_16.lua. Run from the repository root: lua tests/ecu_test.lua
-- The real apps and config files run against a fake Jeti API. No transmitter is needed.

local START = tonumber(arg and arg[1]) or 100000 -- Transmitter clock at power on, can be negative
local realOpen, realPrint = io.open, print
local ONLY = arg and arg[2] -- "ecu.lua" or "ecu_16.lua" to run only one of them
local passed, failed = 0, 0

----------------------------------------------------------------------
-- Small JSON decoder
local function decode(s)
    local p = 1
    local value

    local function skip() p = s:find("%S", p) or #s + 1 end
    local function text()
        local out = {}
        p = p + 1
        while(true) do
            local c = s:sub(p, p)
            assert(c ~= "", "unexpected end")
            if(c == '"') then p = p + 1 return table.concat(out) end
            if(c == "\\") then
                p = p + 1
                c = s:sub(p, p)
                if(c == "u") then c = "?" p = p + 4 end
            end
            out[#out + 1] = c
            p = p + 1
        end
    end
    function value()
        skip()
        local c = s:sub(p, p)
        if(c == "{" or c == "[") then
            local t, close = {}, c == "{" and "}" or "]"
            p = p + 1
            skip()
            if(s:sub(p, p) == close) then p = p + 1 return t end
            while(true) do
                skip()
                if(c == "{") then
                    local k = text()
                    skip()
                    p = p + 1
                    t[k] = value()
                else
                    t[#t + 1] = value()
                end
                skip()
                local d = s:sub(p, p)
                p = p + 1
                if(d == close) then return t end
                assert(d == ",", "bad json")
            end
        elseif(c == '"') then
            return text()
        end
        local w = s:match("^[%w%.%+%-]+", p)
        p = p + #w
        if(w == "true") then return true elseif(w == "false") then return false elseif(w == "null") then return nil end
        return math.tointeger(tonumber(w)) or tonumber(w)
    end
    return value()
end

----------------------------------------------------------------------
-- Fake transmitter
local clock, sensors, events, saved, windows, switches, drawn, app, map, codes, version, form1, prints, countsDown
local renderer = true

local function rel(path) return (path:gsub("^Apps/", "")) end
local function readFile(path)
    local f = realOpen(rel(path), "rb")
    if(not f) then return nil end
    local s = f:read("a")
    f:close()
    return s
end

json = {decode = decode}
io.readall = readFile
io.open = function(path, mode)
    if(path:sub(1, 1) == "/") then return nil end -- As on the transmitter
    return realOpen(rel(path), mode)
end
dir = function(path)
    local list, i = {}, 0
    local pipe = io.popen('ls -p "' .. rel(path) .. '" 2>/dev/null')
    for l in pipe:lines() do list[#list + 1] = l end
    pipe:close()
    return function()
        i = i + 1
        local n = list[i]
        if(n) then
            local folder = n:sub(-1) == "/"
            return folder and n:sub(1, -2) or n, folder and "folder" or "file", 0
        end
    end
end
print = function(...) prints[#prints + 1] = tostring((...)) end

MENU_APPS, AUDIO_IMMEDIATE, AUDIO_QUEUE = 1, 1, 0
FONT_NORMAL, FONT_MINI, FONT_BOLD, FONT_BIG, FONT_MAXI = 0, 1, 2, 3, 4
local HEIGHT = {[0] = 18, 12, 18, 22, 40}
local WIDTH  = {[0] = 8, 6, 8, 10, 18}
local bounds

local function event(kind, text) events[#events + 1] = {(clock - START) / 1000, kind, tostring(text)} end
local function inside(x, y, what)
    if(bounds and (x < 0 or y < 0 or x > bounds[1] or y > bounds[2])) then
        drawn.outside = drawn.outside or string.format("%s at %.0f,%.0f", what, x, y)
    end
end

local function noop() end
form = setmetatable({
    addLabel = function(t) form1[#form1 + 1] = t.label end,
    addInputbox = function(v, prop, cb) form1[#form1 + 1] = {v, prop, cb} end
}, {__index = function() return noop end})
lcd = {
    getBgColor = function() return 255, 255, 255 end,
    setColor = function(r, g, b)
        assert(r and g and b, "color")
        drawn.color = string.format("%d,%d,%d", r, g, b)
    end,
    getTextWidth = function(font, t) return utf8.len(t) * WIDTH[font] end,
    getTextHeight = function(font) return HEIGHT[font] end,
    drawText = function(x, y, t, font)
        inside(x, y, t)
        inside(x + utf8.len(t) * WIDTH[font or 0], y + HEIGHT[font or 0] - 4, t)
        drawn[#drawn + 1] = t
    end,
    drawFilledRectangle = function(x, y, w, h)
        inside(x, y, "rectangle") inside(x + w, y + h, "rectangle")
        drawn.fields[#drawn.fields + 1] = {drawn.color, w}
    end,
    drawRectangle = noop, drawLine = noop, drawNumber = noop, drawCircle = noop, drawPoint = noop, drawImage = noop
}
local fakeRenderer = {
    addPoint = function(_, x, y) inside(x, y, "point") end, reset = noop, renderPolyline = noop,
    renderPolygon = function() drawn.shapes[drawn.color] = true end
}

system = {
    getTimeCounter = function() return (clock + 2147483648) % 4294967296 - 2147483648 end,
    getTime = function() return clock // 1000 end,
    getLocale = function() return "en" end,
    getSensors = function() return {{id = 5, param = 0, label = "ECU"}} end,
    pLoad = function(k, d) if(saved[k] ~= nil) then return saved[k] end return d end,
    pSave = function(k, v) saved[k] = v end,
    registerForm = function(_, _, _, f) form1 = {f = f} end,
    registerTelemetry = function(i, name, size, f)
        assert(i <= 2 and #name <= 40)
        windows[i] = {f, size}
    end,
    getSensorByID = function(_, p)
        local x = sensors[p]
        return x and {value = x[1], max = x[1], valid = x[2], unit = x[3] or "", decimals = 0} or nil
    end,
    messageBox = function(m) event("MSG", m) end,
    playFile = function(f)
        assert(f:sub(1, 6) == "/Apps/", f)
        assert(readFile(f:sub(2)), "missing sound " .. f)
        event("SND", f:match("([^/]+)%.wav$"))
    end,
    playNumber = function(n) event("NUM", n) end,
    playBeep = function() event("BEEP", "") end,
    vibration = noop,
    getSwitchInfo = function(item) return switches[item] end
}

----------------------------------------------------------------------
local function start(converter, turbine, settings)
    clock, sensors, events, windows, switches, form1, prints = START, {}, {}, {}, {}, {}, {}
    drawn = {fields = {}, shapes = {}}
    lcd.renderer = renderer and function() return fakeRenderer end or nil
    saved = {SensorID = 5, ConverterType = converter, TurbineType = turbine, TurbineConfig = "generic",
        BatteryConfig = "life-2s", TankSize = 3500}
    for k, v in pairs(settings or {}) do saved[k] = v end
    for name in pairs(package.loaded) do
        if(name:find("^ecu/")) then package.loaded[name] = nil end
    end
    app = dofile(version)
    app.init()
    local c = decode(readFile(string.format("ecu/converter/%s/%s/config.jsn", converter, turbine)))
    map, codes, countsDown = c.sensormap, c.statusmap or {}, c.fuel and c.fuel.countingdown
end

local function set(name, value, valid, unit)
    local p = tonumber(map[name] or 0)
    if(p > 0) then sensors[p] = {value, valid ~= false, unit} end
end

local function status(...)
    for _, wanted in ipairs({...}) do
        for code, name in pairs(codes) do
            if(name == wanted) then set("status", tonumber(code)) return end
        end
    end
end

local function run(seconds)
    for _ = 1, math.floor(seconds * 10 + 0.5) do
        clock = clock + 100
        app.loop()
    end
end

local function cruise()
    set("rpm", 110000) set("egt", 600) set("pumpv", 1.5) set("ecuv", 6.8) set("rpm2", 0)
    set("fuel", countsDown and 3000 or 500, true, "ml")
    status("Run", "Running", "Run reg.", "Regulating")
end

local function stopped()
    set("rpm", 0) set("egt", 80) set("pumpv", 0)
    status("Off", "Stop")
end

local function count(pattern)
    local n = 0
    for _, e in ipairs(events) do
        if((e[2] .. " " .. e[3]):find(pattern)) then n = n + 1 end
    end
    return n
end

local function clear() events = {} end
local function dump()
    local t = {}
    for i = 1, math.min(#events, 12) do t[i] = string.format("%.1f %s %s", table.unpack(events[i])) end
    return table.concat(t, "; ")
end
local function noFaults()
    assert(count("monitoring fault") == 0 and count("NOT monitored") == 0, dump() .. table.concat(prints, "\n", math.max(1, #prints - 2)))
end
local function silent(what) assert(#events == 0, (what or "not silent") .. ": " .. dump()) end

-- Draw a window and check that nothing is outside of it
local function draw(i, width, height)
    drawn, bounds = {fields = {}, shapes = {}}, {width, height}
    windows[i][1](width, height)
    bounds = nil
    assert(not drawn.outside, drawn.outside)
    return table.concat(drawn, " | ")
end

local function test(name, f)
    local ok, err = xpcall(f, debug.traceback)
    if(ok) then
        passed = passed + 1
    else
        failed = failed + 1
        realPrint(string.format("FAIL %s: %s\n   %s", version, name, err))
    end
end

local function warm(converter, turbine, settings)
    start(converter or "vspeak", turbine or "jetcat", settings)
    cruise()
    run(60)
    noFaults()
    clear()
end

----------------------------------------------------------------------
local function common()
    local all = {}
    for path in io.popen("ls ecu/converter/*/*/config.jsn"):lines() do
        local c, t = path:match("converter/([^/]+)/([^/]+)/")
        all[#all + 1] = {c, t}
    end
    assert(#all >= 35)

    test("every converter runs a normal flight without alarms", function()
        for _, s in ipairs(all) do
            start(s[1], s[2])
            cruise()
            run(40)
            noFaults()
            clear()
            run(60)
            silent(s[1] .. "/" .. s[2])
        end
    end)

    test("every converter warns about high EGT", function()
        for _, s in ipairs(all) do
            warm(s[1], s[2])
            if(tonumber(map.egt or 0) > 0) then
                set("egt", 900)
                run(1)
                assert(count("MSG") > 0 and count("SND") > 0, s[1] .. "/" .. s[2])
            end
        end
    end)

    test("planned stop is announced at most once", function()
        for _, s in ipairs(all) do
            warm(s[1], s[2])
            stopped()
            run(5)
            clear()
            run(300)
            silent(s[1] .. "/" .. s[2])
        end
    end)

    test("planned stop with status gives no low alarms", function()
        warm()
        stopped()
        run(120)
        assert(count("low") == 0 and count("lameout") == 0, dump())
    end)

    test("status falls first, then the values", function()
        warm()
        status("Off", "Stop")
        run(0.1)
        stopped()
        run(20)
        assert(count("low") == 0, dump())
    end)

    test("flameout is announced", function()
        for _, s in ipairs({{"vspeak", "jetcat"}, {"kingtech", "kingtechg1"}}) do
            warm(s[1], s[2])
            set("rpm", 0) set("egt", 80) set("pumpv", 0)
            run(3)
            assert(count("MSG") >= 2 and count("SND") >= 2, dump())
        end
    end)

    test("alarms work again after a restart in the same session", function()
        warm("kingtech", "kingtechg1")
        stopped()
        run(60)
        cruise()
        run(40)
        clear()
        set("rpm", 20000)
        run(2)
        assert(count("MSG") > 0, "no alarm on second run")
    end)

    test("short dropout is ignored and does not mute the alarms", function()
        warm()
        set("rpm", 0, false)
        run(0.5)
        cruise()
        run(0.5)
        silent("dropout")
        set("egt", 900)
        run(1)
        assert(count("SND") > 0, "EGT alarm was muted")
    end)

    test("lost telemetry in flight is announced and alarms return quickly", function()
        warm()
        set("rpm", 0, false) set("egt", 0, false) set("status", 0, false)
        run(5)
        assert(count("ffline") > 0, dump())
        cruise()
        run(1)
        clear()
        set("egt", 900)
        run(35)
        assert(count("SND") > 0, dump())
    end)

    test("unknown status code is announced once", function()
        warm()
        set("status", 9999)
        run(20)
        assert(count("MSG") <= 1, dump())
        noFaults()
    end)

    test("lost fuel sensor is announced once", function()
        warm()
        set("fuel", 0, false)
        run(60)
        assert(count("MSG .*[Ff][Uu][Ee][Ll] sensor lost") == 1, dump())
        assert(count("ritical") == 0, dump())
    end)

    test("JetCat converter shows and warns about fuel", function()
        warm("jetcat", "jetcat")
        for f = 3000, 100, -50 do set("fuel", countsDown and f or 3500 - f, true, "ml") run(1) end
        assert(count("uel") > 0, dump())
    end)

    test("Xicoy X is monitored", function()
        warm("xicoy", "xicoyvx")
        set("egt", 900)
        run(1)
        assert(count("SND") > 0)
    end)

    test("invalid values never stop the monitoring", function()
        math.randomseed(7)
        warm()
        local odd = {0, -1, 1e9, -1e9, 0.5, 99999}
        for _ = 1, 5000 do
            local p = math.random(0, 10)
            sensors[p] = math.random(5) > 1 and {odd[math.random(#odd)], math.random(3) > 1} or nil
            run(0.1)
            if(math.random(20) == 1) then
                for i = 1, #windows do windows[i][1](windows[i][2] == 4 and 319 or 151, windows[i][2] == 4 and 159 or 69) end
            end
        end
        noFaults()
    end)

    test("clock that wraps around in flight keeps the alarms", function()
        local old = START
        START = 2147483647 - 50000
        local ok, err = pcall(function()
            warm()
            run(30)
            silent("over the wrap")
            set("egt", 900)
            run(35)
            assert(count("SND") >= 2, dump())
        end)
        START = old
        assert(ok, err)
    end)

    test("no memory growth", function()
        warm()
        collectgarbage() collectgarbage()
        local before = collectgarbage("count")
        run(3600)
        silent("one hour of cruise")
        collectgarbage() collectgarbage()
        assert(collectgarbage("count") - before < 3, collectgarbage("count") - before)
    end)
end

----------------------------------------------------------------------
if(ONLY ~= "ecu.lua") then
    version = "ecu_16.lua"
    common()
end
if(ONLY ~= "ecu.lua") then
    test("critical fuel does not wait for the pause after the warning", function()
        start("ecusimulator", "jetcat")
        cruise()
        run(60)
        set("fuel", 500, true, "ml") run(3)
        assert(count("SND .*fuel_warning") == 1, dump())
        set("fuel", 200, true, "ml") run(3)
        assert(count("SND .*fuel_critical") == 1, dump())
        run(30)
        assert(count("SND .*fuel_critical") == 2, dump())
    end)
end
if(ONLY == "ecu_16.lua") then
    realPrint(string.format("%d passed, %d failed", passed, failed))
    os.exit(failed == 0 and 0 or 1)
end

version = "ecu.lua"
common()

local RED, YELLOW, GREEN, BLUE = "225,35,35", "255,200,0", "95,185,60", "70,150,240"

test("every turbine config has valid colour limits", function()
    for path in io.popen("ls ecu/turbine/*/*.jsn"):lines() do
        local c = decode(readFile(path))
        for _, name in ipairs({"rpm", "egt"}) do
            local s = c[name]
            assert(s.low.value < s.warning and s.warning <= s.high.value, path .. " " .. name)
        end
        assert(c.rpm.low.value < c.rpm.power and c.rpm.power < c.rpm.warning, path)
    end
end)

test("both windows fit for every converter, with and without lcd.renderer", function()
    for _, r in ipairs({true, false}) do
        renderer = r
        for path in io.popen("ls ecu/converter/*/*/config.jsn"):lines() do
            local c, t = path:match("converter/([^/]+)/([^/]+)/")
            start(c, t)
            draw(1, 319, 159) draw(2, 151, 69)
            cruise()
            set("rpm2", 6000)
            run(70)
            draw(1, 319, 159) draw(1, 319, 143) draw(2, 151, 69)
            set("egt", 9999) set("rpm", 999999)
            run(5)
            draw(1, 319, 159) draw(2, 151, 69)
            sensors = {}
            run(20)
            draw(1, 319, 159) draw(2, 151, 69)
        end
    end
    renderer = true
end)

test("window shows no config and config error", function()
    start("vspeak", "jetcat", {SensorID = 0})
    assert(draw(1, 319, 159):find("NO CONFIG"))
    start("vspeak", "jetcat", {BatteryConfig = "missing"})
    run(1)
    local text = draw(1, 319, 159)
    assert(text:find("NOT MONITORED"), text)
end)

test("gauge colours follow the limits in the config", function()
    warm()
    local text = draw(1, 319, 159)
    assert(drawn.shapes[GREEN] and text:find("110K") and text:find("600"), text)
    -- 170000 is the warning limit for RPM and 720 for EGT
    draw(2, 151, 69)
    assert(drawn.fields[2][1] == GREEN and drawn.fields[3][1] == GREEN)
    set("rpm", 171000) set("egt", 725)
    run(1)
    draw(2, 151, 69)
    assert(drawn.fields[2][1] == YELLOW and drawn.fields[3][1] == YELLOW)
    silent("yellow has no sound")
    set("rpm", 181000) set("egt", 760)
    run(1)
    draw(2, 151, 69)
    assert(drawn.fields[1][1] == RED and drawn.fields[2][1] == RED and drawn.fields[3][1] == RED)
    set("rpm", 10000) set("egt", 100)
    run(1)
    draw(2, 151, 69)
    assert(drawn.fields[2][1] == BLUE and drawn.fields[3][1] == BLUE)
end)

test("battery bar uses the selected battery", function()
    local function percent(battery, volts)
        start("vspeak", "jetcat", {BatteryConfig = battery})
        cruise()
        set("ecuv", volts)
        run(40)
        return tonumber(draw(1, 319, 159):match("Battery (%d+)%%"))
    end
    assert(percent("life-2s", 6.6) == 50, percent("life-2s", 6.6))
    assert(percent("lipo-2s", 8.4) == 100)
    assert(percent("lipo-3s", 9.3) == 0)
    assert(percent("lipo-2s", 7.3) == 50)
end)

test("lost battery sensor is shown and announced", function()
    warm()
    set("ecuv", 0, false)
    run(10)
    assert(count("MSG ECU: ECUV sensor lost") == 1 and count("SND ecuv_lost") == 1, dump())
    local text = draw(1, 319, 159)
    assert(text:find("ECUV sensor lost") and text:find("Battery %?"), text)
end)

test("alarm switches and the turbine off switch", function()
    warm("kingtech", "kingtechg1", {turbineOffSwitch = "t"})
    switches.t = {value = -1, assigned = true}
    run(1)
    stopped()
    run(120)
    assert(count("low") == 0 and count("SND") == 0, "planned stop with switch: " .. dump())
    -- A wrong switch direction must not hide the alarms
    warm("kingtech", "kingtechg1", {turbineOffSwitch = "t"})
    switches.t = {value = -1, assigned = true}
    run(20)
    assert(count("Check turbine off switch") == 1 and count("SND check_switch") == 1, dump())
    clear()
    set("rpm", 0) set("egt", 80)
    run(3)
end)

test("throttle without response is announced", function()
    warm(nil, nil, {throttleInput = "s"})
    switches.s = {value = 1, assigned = true, mode = "P"}
    run(20)
    silent("full throttle, full rpm")
    set("rpm", 45000)
    run(7)
    assert(count("not responding") == 0, dump())
    run(3)
    assert(count("MSG ECU: Turbine not responding: 45000, throttle 100%%") == 1 and count("SND no_response") == 1, dump())
    -- Idle rpm at low throttle is normal
    warm(nil, nil, {throttleInput = "s"})
    switches.s = {value = -1, assigned = true, mode = "P"}
    set("rpm", 45000)
    run(30)
    silent("idle")
end)

test("switched off with the throttle up is told once, a planned stop is silent", function()
    for _, position in ipairs({0.5, -1}) do
        warm("kingtech", "kingtechg1", {turbineOffSwitch = "t", throttleInput = "s"})
        switches.t = {value = 1, assigned = true}
        switches.s = {value = position, assigned = true, mode = "P"}
        run(10)
        silent("switch on")
        switches.t.value = -1
        run(1)
        stopped()
        run(60)
        assert(count("Turbine switched off, throttle 75%%") == (position == 0.5 and 1 or 0), dump())
        assert(count("SND Turbine off") == (position == 0.5 and 1 or 0), dump())
    end
end)

test("throttle line follows the stick, and shows switched off and not following", function()
    local bars, real = {}, lcd.drawFilledRectangle
    lcd.drawFilledRectangle = function(x, y, w, h) if(w == 4) then bars[#bars + 1] = {y, h} end real(x, y, w, h) end
    local ok, err = pcall(function()
        warm(nil, nil, {throttleInput = "s"})
        for _, c in ipairs({{-1, false}, {0, 66}, {1, 133}}) do
            switches.s = {value = c[1], assigned = true, mode = "P"}
            run(1)
            bars = {}
            draw(1, 319, 159)
            assert(bars[1][1] == 26 and bars[1][2] == 133, "track")
            assert((bars[2] and bars[2][2] or false) == c[2], tostring(bars[2] and bars[2][2]))
            assert(not bars[2] or bars[2][1] + bars[2][2] == 159, "bottom")
        end
        warm()
        bars = {}
        draw(1, 319, 159)
        assert(#bars == 0, "no throttle selected")
    end)
    lcd.drawFilledRectangle = real
    assert(ok, err)
end)

test("switch symbol: green when on, grey when off, hidden without a switch", function()
    local color, seen, real = "", {}, lcd.setColor
    lcd.setColor = function(r, g, b, ...) color = r .. "," .. g .. "," .. b; seen[color] = (seen[color] or 0) + 1; real(r, g, b, ...) end
    local ok, err = pcall(function()
        for _, c in ipairs({{1, 1, 0}, {-1, 0, 1}, {false, 0, 0}}) do
            warm("kingtech", "kingtechg1", c[1] and {turbineOffSwitch = "t"} or nil)
            if(c[1]) then switches.t = {value = c[1], assigned = true} end
            run(1)
            seen = {}
            draw(1, 319, 159)
            assert((seen["10,140,60"] or 0) == c[2] and (seen["190,190,190"] or 0) == c[3], tostring(c[1]))
        end
    end)
    lcd.setColor = real
    assert(ok, err)
end)

test("run timer, fuel time left and flight summary", function()
    warm()
    for i = 1, 180 do
        set("fuel", countsDown and 3000 - i * 5 or 500 + i * 5, true, "ml") -- 300 ml a minute
        run(1)
    end
    local text = draw(1, 319, 159)
    assert(text:find("0[34]:%d%d"), text)
    local left = tonumber(text:match("(%d+) min"))
    assert(left and left >= 6 and left <= 8, text) -- 2100 ml left
    assert(text:find("2100 ml"), text)
    set("rpm", 154000) set("egt", 640)
    run(5)
    clear()
    stopped()
    run(5)
    assert(count("MSG ECU: Run %d:%d%d 154K 640\u{B0} 1.5V Fuel 2%d%%") == 1, dump())
    assert(draw(1, 319, 159):find("max 154K"))
end)

test("pump voltage trend warns when it creeps up", function()
    local trend
    local function flight(pump)
        start("vspeak", "jetcat", {pumpTrend = trend})
        cruise()
        set("pumpv", pump)
        run(200)
        clear()
        stopped()
        run(20)
        trend = saved.pumpTrend
        return count("check fuel filter")
    end
    for i = 1, 8 do assert(flight(1.5) == 0, "normal flight " .. i) end
    assert(flight(1.8) == 0 and flight(1.8) == 0, "too early")
    assert(flight(1.8) == 1, "no warning")
end)

realPrint(string.format("%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)
