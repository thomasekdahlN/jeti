-- #############################################################################
-- # Jeti helper library
-- #
-- # Copyright (c) 2017, Original idea by Thomas Ekdahl (thomas@ekdahl.no)
-- #
-- # License: Share alike
-- # Can be used and changed non commercial, but feel free to send us changes back to be incorporated in the main code.
-- #############################################################################

-- Shared drawing for the telemetry windows. Works in light and dark themes. Transmitters without
-- lcd.renderer get plain bars instead of round gauges.

local drawhelper = {}

local BLUE, GREEN, YELLOW, RED, GREY = 1, 2, 3, 4, 5
drawhelper.BLUE, drawhelper.GREEN, drawhelper.YELLOW, drawhelper.RED, drawhelper.GREY = BLUE, GREEN, YELLOW, RED, GREY

local R = {70, 95, 255, 225, 205} -- Light enough for black text, except red
local G = {150, 185, 200, 35, 205}
local B = {240, 60, 0, 35, 205}

local arc             -- One renderer, reused for every arc

----------------------------------------------------------------------
function drawhelper.setTextColor()
    local r, g, b = lcd.getBgColor()

    if(r + g + b > 382) then
        lcd.setColor(0, 0, 0)
    else
        lcd.setColor(255, 255, 255)
    end
end

----------------------------------------------------------------------
function drawhelper.setColor(color)
    lcd.setColor(R[color], G[color], B[color])
end

----------------------------------------------------------------------
-- Text color on top of a colored field
function drawhelper.setColorOn(color)
    if(color == RED) then
        lcd.setColor(255, 255, 255)
    else
        lcd.setColor(0, 0, 0)
    end
end

----------------------------------------------------------------------
-- Color of a reading from the limits in the turbine config: blue below low, yellow from warning,
-- red above high (the same limit as the alarm).
function drawhelper.level(value, limits)
    if(value > limits.high.value) then
        return RED
    elseif(type(limits.warning) == "number" and value >= limits.warning) then
        return YELLOW
    elseif(value < limits.low.value) then
        return BLUE
    end
    return GREEN
end

----------------------------------------------------------------------
-- Color of the fuel bar, at the levels of the fuel warning and critical alarms
function drawhelper.percentLevel(percent)
    return percent <= 10 and RED or percent <= 20 and YELLOW or GREEN
end

----------------------------------------------------------------------
function drawhelper.centered(x, y, text, font)
    lcd.drawText(x - lcd.getTextWidth(font, text) // 2, y - lcd.getTextHeight(font) // 2, text, font)
end

----------------------------------------------------------------------
function drawhelper.right(x, y, text, font)
    lcd.drawText(x - lcd.getTextWidth(font, text), y - lcd.getTextHeight(font) // 2, text, font)
end

----------------------------------------------------------------------
-- A piece of the half circle from fraction "from" to "to" (0 = left end, 1 = right end)
local function drawArc(cx, cy, outer, inner, from, to)
    local steps = math.max(1, math.ceil((to - from) * 30))
    local a

    arc:reset()
    for i = 0, steps do
        a = math.pi * (1 + from + (to - from) * i / steps)
        arc:addPoint(cx + outer * math.cos(a), cy + outer * math.sin(a))
    end
    for i = steps, 0, -1 do
        a = math.pi * (1 + from + (to - from) * i / steps)
        arc:addPoint(cx + inner * math.cos(a), cy + inner * math.sin(a))
    end
    arc:renderPolygon()
end

----------------------------------------------------------------------
-- Round gauge from 0 to scale, with marks at the warning and high limits
function drawhelper.gauge(cx, cy, outer, inner, value, limits, scale)
    local fraction = value and math.max(0, math.min(1, value / scale)) or 0

    arc = arc or lcd.renderer()
    drawhelper.setColor(GREY)
    drawArc(cx, cy, outer, inner, 0, 1)
    if(fraction > 0.005) then
        drawhelper.setColor(drawhelper.level(value, limits))
        drawArc(cx, cy, outer, inner, 0, fraction)
    end
    if(type(limits.warning) == "number" and limits.warning < scale) then
        lcd.setColor(R[YELLOW], G[YELLOW], B[YELLOW])
        drawArc(cx, cy, outer + 4, inner, limits.warning / scale - 0.008, limits.warning / scale + 0.008)
    end
    if(limits.high.value < scale) then
        lcd.setColor(R[RED], G[RED], B[RED])
        drawArc(cx, cy, outer + 4, inner, limits.high.value / scale - 0.008, limits.high.value / scale + 0.008)
    end
end

----------------------------------------------------------------------
-- Lightning symbol for the position of the turbine switch: green is on, grey is off
function drawhelper.spark(cx, top, height, on)
    local s = height / 23

    arc = arc or lcd.renderer()
    if(on) then lcd.setColor(10, 140, 60) else lcd.setColor(190, 190, 190) end
    arc:reset()
    arc:addPoint(cx + 3 * s, top)
    arc:addPoint(cx - 7 * s, top + 12 * s)
    arc:addPoint(cx - s, top + 12 * s)
    arc:addPoint(cx - 5 * s, top + height)
    arc:addPoint(cx + 7 * s, top + 9 * s)
    arc:addPoint(cx, top + 9 * s)
    arc:addPoint(cx + 3 * s, top)
    arc:renderPolygon()
end

----------------------------------------------------------------------
-- Progress bar with a text at each end. percent false = no valid reading, color is optional.
-- Without lcd.renderer the display may have one color only, so the bar is a line below the text.
function drawhelper.bar(x, y, width, height, percent, left, right, font, color)
    local fill  = percent and math.floor((width - 1) * math.max(0, math.min(100, percent)) / 100 + 0.5) or 0
    local plain = not lcd.renderer
    local top   = plain and height - 3 or 0

    if(not plain) then
        drawhelper.setColor(GREY)
        lcd.drawFilledRectangle(x, y, width, height)
    end
    if(fill > 0) then
        drawhelper.setColor(color or drawhelper.percentLevel(percent))
        lcd.drawFilledRectangle(x, y + top, fill, height - top)
    end
    if(plain) then
        drawhelper.setTextColor()
    else
        lcd.setColor(0, 0, 0)
    end
    lcd.drawText(x + 5, y + (height - lcd.getTextHeight(font)) // 2, left, font)
    if(right) then
        drawhelper.right(x + width - 5, y + height // 2, right, font)
    end
end

return drawhelper
