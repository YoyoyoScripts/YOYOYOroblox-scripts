-- language: Luau, file: esp_univer.lua, target: Roblox (executor — universal)
-- *ESP de players usa Highlight + BillboardGui por Character de cada Player; ignora o LocalPlayer e personagens sem HumanoidRootPart.*
-- *Fullbright guarda o estado original de Lighting e restaura ao desligar ou fechar o painel.*
-- *Atalho: RightShift esconde/mostra o painel; End liga/desliga o fullbright.*

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local LocalPlayer = Players.LocalPlayer

local CONFIG = {
    Window = { W = 280, H = 220 },
    Palette = {
        Bg     = Color3.fromRGB(24, 24, 28),
        Border = Color3.fromRGB(70, 72, 80),
        Text   = Color3.fromRGB(235, 237, 241),
        Dim    = Color3.fromRGB(160, 164, 172),
        On     = Color3.fromRGB(72, 156, 88),
        Off    = Color3.fromRGB(54, 56, 60),
    },
    ESP = {
        Enabled = false,
        Color   = Color3.fromRGB(0, 200, 255),
        Dist    = 500,
    },
    Fullbright = { Enabled = false },
}

-- ============================================================
-- ESP PLAYERS
-- ============================================================
local ESPState = {} -- [Character] = { highlight, billboard, label }

local function destroyESP(ch)
    local s = ESPState[ch]
    if not s then return end
    if s.highlight and s.highlight.Parent then pcall(function() s.highlight:Destroy() end) end
    if s.billboard and s.billboard.Parent then pcall(function() s.billboard:Destroy() end) end
    ESPState[ch] = nil
end

local function clearESP()
    for ch in pairs(ESPState) do destroyESP(ch) end
end

local function makeESP(ch, name)
    if ESPState[ch] then return end
    local color = CONFIG.ESP.Color

    local h = Instance.new("Highlight")
    h.FillColor = color
    h.OutlineColor = color
    h.FillTransparency = 0.8
    h.OutlineTransparency = 0.05
    h.Adornee = ch
    h.Parent = ch

    local bb = Instance.new("BillboardGui")
    bb.AlwaysOnTop = true
    bb.Size = UDim2.new(0, 120, 0, 26)
    bb.StudsOffset = Vector3.new(0, 3, 0)
    bb.Adornee = ch
    bb.Parent = ch

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 1, 0)
    lbl.BackgroundTransparency = 1
    lbl.Font = Enum.Font.Code
    lbl.TextSize = 11
    lbl.TextColor3 = color
    lbl.TextStrokeTransparency = 0.35
    lbl.Text = name
    lbl.Parent = bb

    ESPState[ch] = { highlight = h, billboard = bb, label = lbl }
end

local function updateESP()
    if not CONFIG.ESP.Enabled then
        clearESP()
        return
    end

    local myChar = LocalPlayer.Character
    local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
    local origin = myHrp and myHrp.Position or Vector3.zero
    local maxDist = CONFIG.ESP.Dist
    local wanted = {}

    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local ch = plr.Character
            local hrp = ch:FindFirstChild("HumanoidRootPart") or ch:FindFirstChild("Head")
            if hrp and ch:FindFirstChildOfClass("Humanoid") then
                local d = (hrp.Position - origin).Magnitude
                if d <= maxDist then
                    wanted[ch] = { name = plr.DisplayName or plr.Name, dist = d }
                end
            end
        end
    end

    for ch in pairs(ESPState) do
        if not wanted[ch] then destroyESP(ch) end
    end

    for ch, info in pairs(wanted) do
        if not ESPState[ch] then makeESP(ch, info.name) end
        local s = ESPState[ch]
        if s and s.label then
            s.label.Text = string.format("%s [%dm]", info.name, math.floor(info.dist))
        end
    end
end

-- ============================================================
-- FULLBRIGHT
-- ============================================================
local fbBackup = nil
local fbConn = nil

local function enableFB()
    if fbBackup then return end
    fbBackup = {
        Ambient = Lighting.Ambient,
        OutdoorAmbient = Lighting.OutdoorAmbient,
        Brightness = Lighting.Brightness,
        FogEnd = Lighting.FogEnd,
        FogStart = Lighting.FogStart,
        GlobalShadows = Lighting.GlobalShadows,
        ClockTime = Lighting.ClockTime,
    }
    fbConn = RunService.RenderStepped:Connect(function()
        Lighting.Ambient = Color3.fromRGB(255, 255, 255)
        Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
        Lighting.Brightness = 3
        Lighting.FogEnd = 100000
        Lighting.FogStart = 0
        Lighting.GlobalShadows = false
        Lighting.ClockTime = 14
    end)
end

local function disableFB()
    if fbConn then fbConn:Disconnect(); fbConn = nil end
    if fbBackup then
        Lighting.Ambient = fbBackup.Ambient
        Lighting.OutdoorAmbient = fbBackup.OutdoorAmbient
        Lighting.Brightness = fbBackup.Brightness
        Lighting.FogEnd = fbBackup.FogEnd
        Lighting.FogStart = fbBackup.FogStart
        Lighting.GlobalShadows = fbBackup.GlobalShadows
        Lighting.ClockTime = fbBackup.ClockTime
        fbBackup = nil
    end
end

local function setFB(v)
    CONFIG.Fullbright.Enabled = v
    if v then enableFB() else disableFB() end
end

-- ============================================================
-- UI
-- ============================================================
local function makeGui()
    local gui = Instance.new("ScreenGui")
    gui.Name = "ESP_UNIVER"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = (CoreGui and CoreGui:FindFirstChild("RobloxGui")) or CoreGui

    local main = Instance.new("Frame")
    main.Size = UDim2.fromOffset(CONFIG.Window.W, CONFIG.Window.H)
    main.Position = UDim2.new(0.5, -CONFIG.Window.W/2, 0.5, -CONFIG.Window.H/2)
    main.BackgroundColor3 = CONFIG.Palette.Bg
    main.BackgroundTransparency = 0.06
    main.BorderColor3 = CONFIG.Palette.Border
    main.BorderSizePixel = 2
    main.Active = true
    main.Draggable = true
    main.Parent = gui

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -40, 0, 32)
    title.Position = UDim2.new(0, 12, 0, 0)
    title.BackgroundTransparency = 1
    title.Font = Enum.Font.Code
    title.TextSize = 18
    title.TextColor3 = CONFIG.Palette.Text
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Text = "ESP UNIVER"
    title.Parent = main

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.fromOffset(24, 24)
    closeBtn.Position = UDim2.new(1, -30, 0, 4)
    closeBtn.BackgroundColor3 = CONFIG.Palette.Off
    closeBtn.BorderColor3 = CONFIG.Palette.Border
    closeBtn.Text = "×"
    closeBtn.Font = Enum.Font.Code
    closeBtn.TextSize = 14
    closeBtn.TextColor3 = CONFIG.Palette.Text
    closeBtn.Parent = main

    local body = Instance.new("Frame")
    body.Size = UDim2.new(1, -20, 1, -46)
    body.Position = UDim2.new(0, 10, 0, 38)
    body.BackgroundTransparency = 1
    body.Parent = main

    local function makeToggle(text, y, initial, onChange)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 32)
        row.Position = UDim2.new(0, 0, 0, y)
        row.BackgroundColor3 = CONFIG.Palette.Off
        row.BackgroundTransparency = 0.35
        row.BorderColor3 = CONFIG.Palette.Border
        row.BorderSizePixel = 1
        row.Parent = body

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(0, 180, 1, 0)
        lbl.Position = UDim2.fromOffset(10, 0)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.Code
        lbl.TextSize = 12
        lbl.TextColor3 = CONFIG.Palette.Text
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Text = text
        lbl.Parent = row

        local state = initial
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.fromOffset(50, 20)
        btn.Position = UDim2.new(1, -56, 0.5, -10)
        btn.BackgroundColor3 = CONFIG.Palette.Off
        btn.BorderColor3 = CONFIG.Palette.Border
        btn.Font = Enum.Font.Code
        btn.TextSize = 11
        btn.TextColor3 = CONFIG.Palette.Text
        btn.Parent = row

        local function render()
            btn.Text = state and "ON" or "OFF"
            btn.BackgroundColor3 = state and CONFIG.Palette.On or CONFIG.Palette.Off
        end
        render()

        local function set(v)
            state = v
            render()
            if onChange then onChange(state) end
        end

        btn.MouseButton1Click:Connect(function() set(not state) end)
        return row, set
    end

    local function makeSlider(text, y, minV, maxV, initial, onChange)
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, 0, 0, 44)
        row.Position = UDim2.new(0, 0, 0, y)
        row.BackgroundColor3 = CONFIG.Palette.Off
        row.BackgroundTransparency = 0.35
        row.BorderColor3 = CONFIG.Palette.Border
        row.BorderSizePixel = 1
        row.Parent = body

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -12, 0, 16)
        lbl.Position = UDim2.fromOffset(10, 2)
        lbl.BackgroundTransparency = 1
        lbl.Font = Enum.Font.Code
        lbl.TextSize = 12
        lbl.TextColor3 = CONFIG.Palette.Text
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Text = string.format("%s: %d", text, initial)
        lbl.Parent = row

        local bar = Instance.new("Frame")
        bar.Size = UDim2.new(1, -20, 0, 8)
        bar.Position = UDim2.new(0, 10, 0, 24)
        bar.BackgroundColor3 = Color3.fromRGB(48, 50, 54)
        bar.BorderColor3 = CONFIG.Palette.Border
        bar.BorderSizePixel = 1
        bar.Parent = row

        local fill = Instance.new("Frame")
        fill.Size = UDim2.new((initial - minV) / (maxV - minV), 0, 1, 0)
        fill.BackgroundColor3 = Color3.fromRGB(170, 172, 178)
        fill.BorderSizePixel = 0
        fill.Parent = bar

        local dragging = false
        local function upd(x)
            local a, w = bar.AbsolutePosition.X, bar.AbsoluteSize.X
            local r = math.clamp((x - a) / w, 0, 1)
            local v = math.floor(minV + (maxV - minV) * r + 0.5)
            fill.Size = UDim2.new(r, 0, 1, 0)
            lbl.Text = string.format("%s: %d", text, v)
            if onChange then onChange(v) end
        end

        bar.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = true
                upd(i.Position.X)
            end
        end)
        UserInputService.InputChanged:Connect(function(i)
            if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
                upd(i.Position.X)
            end
        end)
        UserInputService.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end)
    end

    makeToggle("ESP PLAYERS", 6, CONFIG.ESP.Enabled, function(v) CONFIG.ESP.Enabled = v end)
    makeSlider("DISTÂNCIA", 46, 50, 1000, CONFIG.ESP.Dist, function(v) CONFIG.ESP.Dist = v end)
    makeToggle("FULLBRIGHT", 100, CONFIG.Fullbright.Enabled, function(v) setFB(v) end)

    local hint = Instance.new("TextLabel")
    hint.Size = UDim2.new(1, 0, 0, 24)
    hint.Position = UDim2.new(0, 0, 1, -26)
    hint.BackgroundTransparency = 1
    hint.Font = Enum.Font.Code
    hint.TextSize = 10
    hint.TextColor3 = CONFIG.Palette.Dim
    hint.TextXAlignment = Enum.TextXAlignment.Left
    hint.Text = "RightShift: painel | End: fullbright"
    hint.Parent = body

    closeBtn.MouseButton1Click:Connect(function() gui:Destroy() end)
    return gui, main
end

local gui, mainFrame = makeGui()

UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightShift and mainFrame then
        mainFrame.Visible = not mainFrame.Visible
    elseif input.KeyCode == Enum.KeyCode.End then
        setFB(not CONFIG.Fullbright.Enabled)
    end
end)

task.spawn(function()
    while gui.Parent do
        pcall(updateESP)
        task.wait(0.4)
    end
end)

gui.Destroying:Connect(function()
    clearESP()
    disableFB()
end)
