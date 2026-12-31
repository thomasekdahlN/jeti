-- #############################################################################
-- # senslist.lua - Sensor discovery utility
-- #
-- # Shows all telemetry sensors with live values in the Applications menu.
-- # F1 = Refresh sensors and values   F5 = Write JSON files to Apps/<label>.jsn
-- #
-- # V3.1 - Reads values only when you ask, safe file names and JSON text
-- #############################################################################

-- GPS-type sensors (5, 9) have non-numeric data structures and are skipped.
local GPS_TYPES = { [5] = true, [9] = true }

local sensorGroups = {}  -- { id, label, children={param,label,unit,type,decimals,value,max,valid} }
local rows         = {}  -- flat display list built from sensorGroups
local scrollOffset = 0
local ROWS_PER_PAGE = 8  -- rows visible at once in the form
local statusMsg    = ""
local statusExpiry = 0

-- ---------------------------------------------------------------------------
local function collectSensors()
    local parent = nil
    sensorGroups = {}

    for _, s in ipairs(system.getSensors()) do
        if s.param == 0 then
            parent = { id = s.id, label = s.label, children = {} }
            sensorGroups[#sensorGroups + 1] = parent
        elseif parent and not GPS_TYPES[s.type] then
            parent.children[#parent.children + 1] = {
                param    = s.param,
                label    = s.label,
                unit     = s.unit     or "",
                type     = s.type     or 0,
                decimals = s.decimals or 0,
                value    = 0,
                max      = 0,
                valid    = false,
            }
        end
    end

    -- Build flat row list for paginated display
    rows = {}
    for _, g in ipairs(sensorGroups) do
        rows[#rows + 1] = { isHeader = true, label = g.label }
        for _, c in ipairs(g.children) do
            rows[#rows + 1] = { isHeader = false, child = c }
        end
    end

    print(string.format("[senslist] Found %d sensor group(s), %d rows", #sensorGroups, #rows))
end

-- ---------------------------------------------------------------------------
local function pollValues()
    for _, g in ipairs(sensorGroups) do
        for _, c in ipairs(g.children) do
            local live = system.getSensorValueByID(g.id, c.param)
            if live then
                c.value = live.value
                c.max   = live.max
                c.valid = live.valid
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Text inside a JSON string
local function quoted(text)
    return (tostring(text):gsub('[\\"]', '\\%0'):gsub("%c", " "))
end

local function writeFile(group, used)
    local name = tostring(group.label):gsub('[/\\:*?"<>|%c]', "_")
    if used[name] then -- Two devices with the same name
        name = string.format("%s_%s", name, group.id)
    end
    used[name] = true
    local path = string.format("Apps/%s.jsn", name)
    local file = io.open(path, "w")
    if not file then
        print(string.format("[senslist] ERROR: cannot open: %s", path))
        return false
    end
    local ch = group.children
    io.write(file, "{\n")
    io.write(file, string.format("    \"id\"      : %s,\n",     tostring(group.id)))
    io.write(file, string.format("    \"label\"   : \"%s\",\n", quoted(group.label)))
    io.write(file, "    \"sensors\" : {\n")
    for i, s in ipairs(ch) do
        local comma = (i == #ch) and "" or ","
        local fmt   = "%." .. tostring(s.decimals) .. "f"
        io.write(file, string.format("        \"%s\" : {\n",           quoted(s.label)))
        io.write(file, string.format("            \"param\"    : %s,\n",    tostring(s.param)))
        io.write(file, string.format("            \"unit\"     : \"%s\",\n", quoted(s.unit)))
        io.write(file, string.format("            \"type\"     : %s,\n",    tostring(s.type)))
        io.write(file, string.format("            \"decimals\" : %s,\n",    tostring(s.decimals)))
        io.write(file, string.format("            \"value\"    : %s,\n",    string.format(fmt, s.value or 0)))
        io.write(file, string.format("            \"max\"      : %s,\n",    string.format(fmt, s.max   or 0)))
        io.write(file, string.format("            \"valid\"    : %s\n",     tostring(s.valid or false)))
        io.write(file, "        }" .. comma .. "\n")
    end
    io.write(file, "    }\n}\n")
    io.close(file)
    print(string.format("[senslist] Written: %s", path))
    return true
end

-- ---------------------------------------------------------------------------
local function writeAllFiles()
    local count, used = 0, {}
    pollValues()
    for _, group in ipairs(sensorGroups) do
        if writeFile(group, used) then
            count = count + 1
        end
    end
    statusMsg    = string.format("Saved %d file(s) - see Apps/*.jsn", count)
    statusExpiry = system.getTime() + 10
    print(string.format("[senslist] %s", statusMsg))
end

-- ---------------------------------------------------------------------------
local function initForm(subform)
    form.setButton(1, "Refresh", ENABLED)
    form.setButton(5, "Save", ENABLED)

    -- Clamp scroll offset
    local maxOffset = math.max(0, #rows - ROWS_PER_PAGE)
    if scrollOffset > maxOffset then scrollOffset = maxOffset end
    if scrollOffset < 0 then scrollOffset = 0 end

    -- Status or navigation hint
    if statusExpiry > system.getTime() then
        form.addLabel({ label = statusMsg, font = FONT_MINI })
    elseif #rows == 0 then
        form.addLabel({ label = "No sensors found", font = FONT_MINI })
    else
        local last = math.min(scrollOffset + ROWS_PER_PAGE, #rows)
        form.addLabel({ label = string.format("Up/Down scrolls  [%d-%d/%d]", scrollOffset + 1, last, #rows), font = FONT_MINI })
    end

    -- Render only the visible slice of rows
    for i = scrollOffset + 1, math.min(scrollOffset + ROWS_PER_PAGE, #rows) do
        local row = rows[i]
        if row.isHeader then
            form.addLabel({ label = string.format("--- %s ---", row.label), font = FONT_MINI })
        else
            local c   = row.child
            local fmt = "%." .. tostring(c.decimals) .. "f"
            local val = string.format(fmt, c.value or 0)
            local flg = c.valid and "" or " ?"
            form.addLabel({ label = string.format("P%-2s %-10s %s%s %s", c.param, c.label, val, flg, c.unit), font = FONT_MINI })
        end
    end
end

-- ---------------------------------------------------------------------------
local function keyPressed(key)
    if key == KEY_5 then
        form.preventDefault() -- Stay in the app and show the result
        writeAllFiles()
    elseif key == KEY_1 then
        collectSensors()
        pollValues()
    elseif key == KEY_UP then
        scrollOffset = math.max(0, scrollOffset - 1)
    elseif key == KEY_DOWN then
        scrollOffset = math.min(math.max(0, #rows - ROWS_PER_PAGE), scrollOffset + 1)
    else
        return
    end
    form.reinit(1)
end

-- ---------------------------------------------------------------------------
local function init()
    collectSensors()
    pollValues()
    system.registerForm(1, MENU_APPS, "SensorList", initForm, keyPressed)
end

-- ---------------------------------------------------------------------------
return {
    init    = init,
    author  = "Thomas Ekdahl",
    version = "3.1",
    name    = "SensorList"
}