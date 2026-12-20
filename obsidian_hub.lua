-- language: Luau, file: obsidian_hub.lua, target: Roblox Studio (LocalScript em StarterPlayerScripts — ambiente de teste próprio)
-- *Demonstração funcional de UI premium: dados simulados, sem RemoteEvents/executors/injeção. Recursos de vantagem competitiva ficam como controles visuais.*
-- *Arquitetura: Theme -> Util -> Components (Card/Toggle/Slider/Dropdown) -> Pages -> Router -> Notify. Tudo em ScreenGui com Scaled UDim2 para responsividade.*

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LocalPlayer = Players.LocalPlayer

-- ============================================================
-- THEME
-- ============================================================
local Theme = {
    Charcoal   = Color3.fromRGB(16, 17, 22),      -- #101116
    Graphite   = Color3.fromRGB(25, 28, 36),      -- #191C24
    PurpleDeep = Color3.fromRGB(118, 85, 217),    -- #7655D9
    PurpleGlow = Color3.fromRGB(167, 139, 250),   -- #A78BFA
    White      = Color3.fromRGB(232, 232, 240),   -- #E8E8F0
    Gray       = Color3.fromRGB(133, 135, 149),   -- #858795
    Success    = Color3.fromRGB(72, 190, 120),
    Danger     = Color3.fromRGB(220, 72, 92),
    Font       = Enum.Font.Gotham,
    FontBold   = Enum.Font.GothamBold,
    FontMono   = Enum.Font.Code,
    Radius     = UDim.new(0, 10),
    RadiusSm   = UDim.new(0, 6),
}

-- ============================================================
-- STATE / CONFIG
-- ============================================================
local State = {
    Version = "v1.0.4",
    Tab = "Home",
    Search = "",
    Flags = {},         -- [id] = bool / number / string
    Pages = {},         -- [name] = { title, subtitle, items = {...} }
    Profiles = {},
    ProfileName = "default",
    Notifications = {},
}

-- ============================================================
-- UTIL
-- ============================================================
local function tween(inst, props, time, style)
    local t = TweenService:Create(inst, TweenInfo.new(time or 0.2, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out), props)
    t:Play()
    return t
end

local function safeCall(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then warn("[OBSIDIAN] " .. tostring(err)) end
    return ok
end

local function copy(t)
    if type(t) ~= "table" then return t end
    local r = {}
    for k, v in pairs(t) do r[k] = copy(v) end
    return r
end

local function make(className, props, children)
    local inst = Instance.new(className)
    for k, v in pairs(props or {}) do
        if k ~= "Parent" then inst[k] = v end
    end
    for _, ch in ipairs(children or {}) do ch.Parent = inst end
    if props and props.Parent then inst.Parent = props.Parent end
    return inst
end

-- fibra de carbono sutil via UIGradient + GridPattern? Roblox não tem pattern nativo:
-- usamos ImageLabel com textura pública opcional + fallback de listras via UIGradient.
local CARBON_ID = "rbxassetid://9968347127" -- textura pública genérica (pode trocar por asset seu)
local METAL_ID  = "rbxassetid://9968347127"

local function addGlassStroke(parent)
    local stroke = Instance.new("UIStroke")
    stroke.Color = Theme.PurpleGlow
    stroke.Transparency = 0.65
    stroke.Thickness = 1
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Parent = parent
    return stroke
end

local function addRound(parent, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = r or Theme.Radius
    c.Parent = parent
    return c
end

local function addGradient(parent, c1, c2, rot)
    local g = Instance.new("UIGradient")
    g.Color = ColorSequence.new(c1, c2)
    g.Rotation = rot or 90
    g.Parent = parent
    return g
end

-- ============================================================
-- NOTIFICAÇÕES
-- ============================================================
local NotifyLayer

local function Notify(title, text, kind)
    if not NotifyLayer then return end
    local color = kind == "success" and Theme.Success or (kind == "danger" and Theme.Danger or Theme.PurpleGlow)
    local n = make("Frame", {
        Size = UDim2.new(0, 280, 0, 64),
        Position = UDim2.new(1, 20, 1, -80 - (#State.Notifications * 74)),
        BackgroundColor3 = Theme.Graphite,
        BackgroundTransparency = 0.08,
        BorderSizePixel = 0,
        Parent = NotifyLayer,
    })
    addRound(n, Theme.Radius)
    addGlassStroke(n)
    local bar = make("Frame", {
        Size = UDim2.new(0, 4, 1, -16),
        Position = UDim2.new(0, 8, 0, 8),
        BackgroundColor3 = color,
        BorderSizePixel = 0,
        Parent = n,
    })
    addRound(bar, UDim.new(0, 2))
    make("TextLabel", {
        Size = UDim2.new(1, -28, 0, 20),
        Position = UDim2.new(0, 20, 0, 10),
        BackgroundTransparency = 1,
        Font = Theme.FontBold,
        TextSize = 13,
        TextColor3 = Theme.White,
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = title,
        Parent = n,
    })
    make("TextLabel", {
        Size = UDim2.new(1, -28, 0, 26),
        Position = UDim2.new(0, 20, 0, 30),
        BackgroundTransparency = 1,
        Font = Theme.Font,
        TextSize = 11,
        TextColor3 = Theme.Gray,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextWrapped = true,
        Text = text or "",
        Parent = n,
    })
    table.insert(State.Notifications, n)
    tween(n, { Position = UDim2.new(1, -300, 1, -80 - ((#State.Notifications - 1) * 74)) }, 0.25)
    task.delay(3.2, function()
        tween(n, { Position = UDim2.new(1, 20, 1, n.Position.Y.Offset), BackgroundTransparency = 1 }, 0.25)
        task.wait(0.3)
        for i, v in ipairs(State.Notifications) do
            if v == n then table.remove(State.Notifications, i) break end
        end
        n:Destroy()
    end)
end

-- ============================================================
-- COMPONENTES
-- ============================================================
local Components = {}

-- Toggle
function Components.Toggle(parent, id, label, desc, initial, onChange)
    State.Flags[id] = initial == true
    local card = make("Frame", {
        Size = UDim2.new(1, 0, 0, 64),
        BackgroundColor3 = Theme.Graphite,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        Parent = parent,
    })
    addRound(card, Theme.Radius)
    addGlassStroke(card)

    local stripe = make("Frame", {
        Size = UDim2.new(0, 3, 1, -20),
        Position = UDim2.new(0, 10, 0, 10),
        BackgroundColor3 = Theme.PurpleDeep,
        BackgroundTransparency = State.Flags[id] and 0 or 0.75,
        BorderSizePixel = 0,
        Parent = card,
    })
    addRound(stripe, UDim.new(0, 2))

    make("TextLabel", {
        Size = UDim2.new(1, -110, 0, 20),
        Position = UDim2.new(0, 24, 0, 10),
        BackgroundTransparency = 1,
        Font = Theme.FontBold, TextSize = 13, TextColor3 = Theme.White,
        TextXAlignment = Enum.TextXAlignment.Left, Text = label, Parent = card,
    })
    make("TextLabel", {
        Size = UDim2.new(1, -110, 0, 24),
        Position = UDim2.new(0, 24, 0, 30),
        BackgroundTransparency = 1,
        Font = Theme.Font, TextSize = 11, TextColor3 = Theme.Gray,
        TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Text = desc or "", Parent = card,
    })

    local track = make("Frame", {
        Size = UDim2.new(0, 44, 0, 22),
        Position = UDim2.new(1, -60, 0.5, -11),
        BackgroundColor3 = Color3.fromRGB(40, 42, 52),
        BorderSizePixel = 0,
        Parent = card,
    })
    addRound(track, UDim.new(1, 0))
    local knob = make("Frame", {
        Size = UDim2.new(0, 16, 0, 16),
        Position = UDim2.new(0, 3, 0.5, -8),
        BackgroundColor3 = Theme.Gray,
        BorderSizePixel = 0,
        Parent = track,
    })
    addRound(knob, UDim.new(1, 0))

    local function render()
        local on = State.Flags[id]
        tween(track, { BackgroundColor3 = on and Theme.PurpleDeep or Color3.fromRGB(40, 42, 52) }, 0.18)
        tween(knob, { Position = on and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8),
                      BackgroundColor3 = on and Theme.White or Theme.Gray }, 0.18)
        tween(stripe, { BackgroundTransparency = on and 0 or 0.75 }, 0.18)
    end
    render()

    local btn = make("TextButton", {
        Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, Text = "", Parent = card,
    })
    btn.MouseButton1Click:Connect(function()
        State.Flags[id] = not State.Flags[id]
        render()
        if onChange then safeCall(onChange, State.Flags[id]) end
    end)
    return card
end

-- Slider
function Components.Slider(parent, id, label, minV, maxV, initial, suffix, onChange)
    State.Flags[id] = initial
    local card = make("Frame", {
        Size = UDim2.new(1, 0, 0, 58),
        BackgroundColor3 = Theme.Graphite,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        Parent = parent,
    })
    addRound(card, Theme.Radius)
    addGlassStroke(card)

    make("TextLabel", {
        Size = UDim2.new(1, -110, 0, 18),
        Position = UDim2.new(0, 14, 0, 8),
        BackgroundTransparency = 1, Font = Theme.FontBold, TextSize = 12,
        TextColor3 = Theme.White, TextXAlignment = Enum.TextXAlignment.Left, Text = label, Parent = card,
    })
    local valLbl = make("TextLabel", {
        Size = UDim2.new(0, 70, 0, 18),
        Position = UDim2.new(1, -84, 0, 8),
        BackgroundTransparency = 1, Font = Theme.FontMono, TextSize = 12,
        TextColor3 = Theme.PurpleGlow, TextXAlignment = Enum.TextXAlignment.Right,
        Text = tostring(initial) .. (suffix or ""), Parent = card,
    })

    local bar = make("Frame", {
        Size = UDim2.new(1, -28, 0, 8),
        Position = UDim2.new(0, 14, 0, 36),
        BackgroundColor3 = Color3.fromRGB(36, 38, 48),
        BorderSizePixel = 0, Parent = card,
    })
    addRound(bar, UDim.new(1, 0))
    local fill = make("Frame", {
        Size = UDim2.new((initial - minV) / (maxV - minV), 0, 1, 0),
        BackgroundColor3 = Theme.PurpleDeep, BorderSizePixel = 0, Parent = bar,
    })
    addRound(fill, UDim.new(1, 0))
    addGradient(fill, Theme.PurpleDeep, Theme.PurpleGlow, 0)

    local dragging = false
    local function setFromX(x)
        local a, w = bar.AbsolutePosition.X, bar.AbsoluteSize.X
        local r = math.clamp((x - a) / w, 0, 1)
        local v = math.floor(minV + (maxV - minV) * r + 0.5)
        State.Flags[id] = v
        fill.Size = UDim2.new(r, 0, 1, 0)
        valLbl.Text = tostring(v) .. (suffix or "")
        if onChange then safeCall(onChange, v) end
    end
    bar.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true; setFromX(i.Position.X)
        end
    end)
    UserInputService.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            setFromX(i.Position.X)
        end
    end)
    UserInputService.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    return card
end

-- Dropdown
function Components.Dropdown(parent, id, label, options, initial, onChange)
    State.Flags[id] = initial
    local card = make("Frame", {
        Size = UDim2.new(1, 0, 0, 52),
        BackgroundColor3 = Theme.Graphite,
        BackgroundTransparency = 0.15,
        BorderSizePixel = 0,
        Parent = parent,
    })
    addRound(card, Theme.Radius)
    addGlassStroke(card)

    make("TextLabel", {
        Size = UDim2.new(0, 140, 1, 0), Position = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1, Font = Theme.FontBold, TextSize = 12,
        TextColor3 = Theme.White, TextXAlignment = Enum.TextXAlignment.Left, Text = label, Parent = card,
    })

    local current = 1
    for i, o in ipairs(options) do if o == initial then current = i break end end

    local btn = make("TextButton", {
        Size = UDim2.new(0, 150, 0, 30),
        Position = UDim2.new(1, -164, 0.5, -15),
        BackgroundColor3 = Color3.fromRGB(36, 38, 48),
        BorderSizePixel = 0, Text = "", Parent = card,
    })
    addRound(btn, Theme.RadiusSm)
    local txt = make("TextLabel", {
        Size = UDim2.new(1, -20, 1, 0), Position = UDim2.new(0, 10, 0, 0),
        BackgroundTransparency = 1, Font = Theme.Font, TextSize = 12,
        TextColor3 = Theme.White, TextXAlignment = Enum.TextXAlignment.Left,
        Text = options[current] or "", Parent = btn,
    })
    local arrow = make("TextLabel", {
        Size = UDim2.new(0, 20, 1, 0), Position = UDim2.new(1, -22, 0, 0),
        BackgroundTransparency = 1, Font = Theme.FontBold, TextSize = 12,
        TextColor3 = Theme.PurpleGlow, Text = "▾", Parent = btn,
    })

    local menu = make("Frame", {
        Size = UDim2.new(0, 150, 0, #options * 26 + 8),
        Position = UDim2.new(1, -164, 1, 4),
        BackgroundColor3 = Theme.Graphite,
        BorderSizePixel = 0, Visible = false, ZIndex = 20, Parent = card,
    })
    addRound(menu, Theme.RadiusSm)
    addGlassStroke(menu)
    for i, o in ipairs(options) do
        local it = make("TextButton", {
            Size = UDim2.new(1, -8, 0, 24),
            Position = UDim2.new(0, 4, 0, 4 + (i - 1) * 26),
            BackgroundTransparency = 1, Font = Theme.Font, TextSize = 12,
            TextColor3 = Theme.White, TextXAlignment = Enum.TextXAlignment.Left,
            Text = " " .. o, Parent = menu, ZIndex = 21,
        })
        it.MouseButton1Click:Connect(function()
            current = i
            State.Flags[id] = o
            txt.Text = o
            menu.Visible = false
            if onChange then safeCall(onChange, o) end
        end)
    end
    btn.MouseButton1Click:Connect(function()
        menu.Visible = not menu.Visible
        arrow.Text = menu.Visible and "▴" or "▾"
    end)
    return card
end

-- Action button
function Components.Button(parent, label, kind, onClick)
    local color = kind == "danger" and Theme.Danger or (kind == "success" and Theme.Success or Theme.PurpleDeep)
    local b = make("TextButton", {
        Size = UDim2.new(1, 0, 0, 38),
        BackgroundColor3 = color,
        BorderSizePixel = 0, Font = Theme.FontBold, TextSize = 12,
        TextColor3 = Theme.White, Text = label, Parent = parent,
    })
    addRound(b, Theme.RadiusSm)
    b.MouseEnter:Connect(function() tween(b, { BackgroundTransparency = 0.15 }, 0.12) end)
    b.MouseLeave:Connect(function() tween(b, { BackgroundTransparency = 0 }, 0.12) end)
    b.MouseButton1Click:Connect(function() if onClick then safeCall(onClick) end end)
    return b
end

-- ============================================================
-- PÁGINAS (Hide & Block — dados demonstrativos)
-- ============================================================
local function buildPages()
    State.Pages = {
        Home = { title = "HOME", subtitle = "Welcome to your Hide & Block Control Center", items = {} },

        Visual = {
            title = "VISUAL — ESP & VISION",
            subtitle = "Visualização demonstrativa de entidades em ambiente de teste",
            items = {
                { type = "toggle", id = "esp_player",    label = "Player ESP",        desc = "Destaca jogadores na cena de teste" },
                { type = "toggle", id = "esp_name",      label = "Name ESP",          desc = "Exibe o nome acima do alvo" },
                { type = "toggle", id = "esp_distance",  label = "Distance ESP",      desc = "Mostra a distância em studs" },
                { type = "toggle", id = "esp_highlight", label = "Highlight ESP",     desc = "Contorno luminoso no modelo" },
                { type = "toggle", id = "esp_teamcheck", label = "Team Check",        desc = "Ignora aliados (simulado)" },
                { type = "toggle", id = "visual_freecam",label = "Freecam",           desc = "Câmera livre para inspeção" },
                { type = "toggle", id = "visual_xray",   label = "X-Ray Highlights",  desc = "Realce através de blocos" },
            },
        },

        Movement = {
            title = "MOVEMENT",
            subtitle = "Controles de mobilidade (demonstrativos)",
            items = {
                { type = "toggle", id = "mov_fly",   label = "Fly",           desc = "Voo livre no ambiente de teste" },
                { type = "toggle", id = "mov_air",   label = "Air Walk",      desc = "Caminhada no ar" },
                { type = "toggle", id = "mov_speed", label = "Speed Boost",   desc = "Aumento de velocidade" },
                { type = "toggle", id = "mov_fall",  label = "No Fall Damage",desc = "Sem dano de queda" },
                { type = "slider", id = "mov_speed_val", label = "Movement Speed", min = 16, max = 200, initial = 32, suffix = " st/s" },
                { type = "slider", id = "mov_fly_val",   label = "Fly Speed",      min = 20, max = 300, initial = 80, suffix = " st/s" },
                { type = "dropdown", id = "mov_mode",    label = "Movement Mode",  options = { "Default", "Linear", "Arcade" }, initial = "Default" },
            },
        },

        Combat = {
            title = "COMBAT",
            subtitle = "Controles de combate (demonstração visual)",
            items = {
                { type = "toggle", id = "cb_aura",  label = "Kill Aura",   desc = "Aura de alcance (visual)" },
                { type = "toggle", id = "cb_silent",label = "Silent Aim",  desc = "Correção de mira (simulada)" },
                { type = "toggle", id = "cb_360",   label = "360° Melee",  desc = "Golpe em 360 graus" },
                { type = "slider", id = "cb_reach", label = "Attack Reach",min = 5, max = 60, initial = 12, suffix = " st" },
            },
        },

        Blocks = {
            title = "BLOCKS",
            subtitle = "Construção e destruição de blocos",
            items = {
                { type = "toggle", id = "bl_instant", label = "Instant Break", desc = "Quebra instantânea de bloco" },
                { type = "toggle", id = "bl_fast",    label = "Fast Break",    desc = "Quebra acelerada" },
                { type = "slider", id = "bl_reach",   label = "Block Reach",   min = 5, max = 80, initial = 16, suffix = " st" },
                { type = "slider", id = "bl_speed",   label = "Break Speed",   min = 1, max = 20,  initial = 6,  suffix = "x" },
            },
        },

        Utility = {
            title = "UTILITY",
            subtitle = "Perfis e utilidades de sessão",
            items = {
                { type = "toggle", id = "ut_chests", label = "Auto Chests", desc = "Marca baús próximos (visual)" },
                { type = "toggle", id = "ut_saved",  label = "Config Saved", desc = "Salvar automaticamente" },
                { type = "button", id = "ut_save",   label = "Save Configuration",  kind = "success" },
                { type = "button", id = "ut_load",   label = "Load Configuration",  kind = "primary" },
                { type = "button", id = "ut_reset",  label = "Reset Configuration", kind = "danger" },
            },
        },
    }
end
buildPages()

-- ============================================================
-- ROUTER / UI BUILD
-- ============================================================
local RootGui
local PageHost, Sidebar, Header, SearchBox
local TabButtons = {}
local CurrentPageFrame

local function clearPage()
    if CurrentPageFrame then CurrentPageFrame:Destroy(); CurrentPageFrame = nil end
end

local function renderPage(pageName)
    State.Tab = pageName
    clearPage()
    local page = State.Pages[pageName]
    if not page then return end

    local frame = make("ScrollingFrame", {
        Size = UDim2.new(1, -28, 1, -28),
        Position = UDim2.new(0, 14, 0, 14),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = Theme.PurpleGlow,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
        Parent = PageHost,
    })
    CurrentPageFrame = frame

    if pageName == "Home" then
        -- Home page custom
        local hero = make("Frame", {
            Size = UDim2.new(1, 0, 0, 170),
            BackgroundColor3 = Theme.Graphite,
            BackgroundTransparency = 0.1,
            BorderSizePixel = 0,
            Parent = frame,
        })
        addRound(hero, UDim.new(0, 14))
        addGlassStroke(hero)
        local glow = make("Frame", {
            Size = UDim2.new(0, 240, 0, 240),
            Position = UDim2.new(0.5, -120, 0.5, -120),
            BackgroundColor3 = Theme.PurpleDeep,
            BackgroundTransparency = 0.85,
            BorderSizePixel = 0,
            Parent = hero,
        })
        addRound(glow, UDim.new(1, 0))

        make("TextLabel", {
            Size = UDim2.new(1, 0, 0, 44), Position = UDim2.new(0, 0, 0, 28),
            BackgroundTransparency = 1, Font = Theme.FontBold, TextSize = 32,
            TextColor3 = Theme.White, Text = "OBSIDIAN HUB", Parent = hero,
        })
        make("TextLabel", {
            Size = UDim2.new(1, 0, 0, 22), Position = UDim2.new(0, 0, 0, 74),
            BackgroundTransparency = 1, Font = Theme.Font, TextSize = 14,
            TextColor3 = Theme.PurpleGlow, Text = "WELCOME TO OBSIDIAN", Parent = hero,
        })
        make("TextLabel", {
            Size = UDim2.new(1, 0, 0, 20), Position = UDim2.new(0, 0, 0, 98),
            BackgroundTransparency = 1, Font = Theme.Font, TextSize = 12,
            TextColor3 = Theme.Gray, Text = "Your Hide & Block Control Center.", Parent = hero,
        })
        make("TextLabel", {
            Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 0, 126),
            BackgroundTransparency = 1, Font = Theme.FontMono, TextSize = 11,
            TextColor3 = Theme.Gray, Text = string.format("HIDE & BLOCK  •  %s  •  %s", State.Version, State.ProfileName), Parent = hero,
        })

        local cards = {
            { "Status", "Online", Theme.Success },
            { "Categorias", "5 ativas", Theme.PurpleGlow },
            { "Recursos", "26", Theme.PurpleGlow },
            { "Perfil", State.ProfileName, Theme.White },
        }
        local row = make("Frame", {
            Size = UDim2.new(1, 0, 0, 90),
            Position = UDim2.new(0, 0, 0, 186),
            BackgroundTransparency = 1, Parent = frame,
        })
        for i, c in ipairs(cards) do
            local w = 0.25
            local card = make("Frame", {
                Size = UDim2.new(w, -10, 1, 0),
                Position = UDim2.new((i - 1) * w, (i - 1) * 10 + 4, 0, 0),
                BackgroundColor3 = Theme.Graphite,
                BackgroundTransparency = 0.12,
                BorderSizePixel = 0, Parent = row,
            })
            addRound(card, Theme.Radius)
            addGlassStroke(card)
            make("TextLabel", {
                Size = UDim2.new(1, -20, 0, 18), Position = UDim2.new(0, 12, 0, 12),
                BackgroundTransparency = 1, Font = Theme.Font, TextSize = 11,
                TextColor3 = Theme.Gray, TextXAlignment = Enum.TextXAlignment.Left,
                Text = c[1], Parent = card,
            })
            make("TextLabel", {
                Size = UDim2.new(1, -20, 0, 30), Position = UDim2.new(0, 12, 0, 36),
                BackgroundTransparency = 1, Font = Theme.FontBold, TextSize = 18,
                TextColor3 = c[3], TextXAlignment = Enum.TextXAlignment.Left,
                Text = c[2], Parent = card,
            })
        end
        return
    end

    -- Header da página
    make("TextLabel", {
        Size = UDim2.new(1, 0, 0, 26), Position = UDim2.new(0, 0, 0, 0),
        BackgroundTransparency = 1, Font = Theme.FontBold, TextSize = 18,
        TextColor3 = Theme.White, TextXAlignment = Enum.TextXAlignment.Left,
        Text = page.title, Parent = frame,
    })
    make("TextLabel", {
        Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 0, 28),
        BackgroundTransparency = 1, Font = Theme.Font, TextSize = 11,
        TextColor3 = Theme.Gray, TextXAlignment = Enum.TextXAlignment.Left,
        Text = page.subtitle, Parent = frame,
    })

    local y = 58
    local filter = string.lower(State.Search or "")
    for _, item in ipairs(page.items) do
        local hay = string.lower(item.label .. " " .. (item.desc or ""))
        if filter == "" or hay:find(filter, 1, true) then
            local holder = make("Frame", {
                Size = UDim2.new(1, 0, 0, 0),
                Position = UDim2.new(0, 0, 0, y),
                BackgroundTransparency = 1,
                AutomaticSize = Enum.AutomaticSize.Y,
                Parent = frame,
            })
            local c
            if item.type == "toggle" then
                c = Components.Toggle(holder, item.id, item.label, item.desc, State.Flags[item.id] or false, function(v)
                    Notify(item.label, v and "Ativado (demonstração)" or "Desativado", v and "success" or nil)
                end)
            elseif item.type == "slider" then
                c = Components.Slider(holder, item.id, item.label, item.min, item.max, State.Flags[item.id] or item.initial, item.suffix)
            elseif item.type == "dropdown" then
                c = Components.Dropdown(holder, item.id, item.label, item.options, State.Flags[item.id] or item.initial)
            elseif item.type == "button" then
                c = Components.Button(holder, item.label, item.kind, function()
                    if item.id == "ut_save" then
                        State.Profiles[State.ProfileName] = copy(State.Flags)
                        Notify("Configuração", "Perfil '" .. State.ProfileName .. "' salvo", "success")
                    elseif item.id == "ut_load" then
                        if State.Profiles[State.ProfileName] then
                            State.Flags = copy(State.Profiles[State.ProfileName])
                            renderPage(pageName)
                            Notify("Configuração", "Perfil carregado", "success")
                        else
                            Notify("Configuração", "Nenhum perfil salvo ainda", "danger")
                        end
                    elseif item.id == "ut_reset" then
                        State.Profiles[State.ProfileName] = nil
                        Notify("Configuração", "Perfil resetado", "danger")
                    end
                end)
            end
            if c then
                c.Position = UDim2.new(0, 0, 0, 0)
                c.Size = UDim2.new(1, 0, c.Size.Y.Offset, 0)
                y = y + c.Size.Y.Offset + 8
            end
        end
    end
    frame.CanvasSize = UDim2.new(0, 0, 0, y + 20)
end

local function makeSidebarButton(name, y)
    local b = make("TextButton", {
        Size = UDim2.new(1, -16, 0, 40),
        Position = UDim2.new(0, 8, 0, y),
        BackgroundColor3 = Theme.Graphite,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        Parent = Sidebar,
    })
    addRound(b, Theme.RadiusSm)
    local marker = make("Frame", {
        Size = UDim2.new(0, 3, 0, 22),
        Position = UDim2.new(0, 0, 0.5, -11),
        BackgroundColor3 = Theme.PurpleGlow,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Parent = b,
    })
    addRound(marker, UDim.new(0, 2))
    local lbl = make("TextLabel", {
        Size = UDim2.new(1, -24, 1, 0), Position = UDim2.new(0, 18, 0, 0),
        BackgroundTransparency = 1, Font = Theme.Font, TextSize = 13,
        TextColor3 = Theme.Gray, TextXAlignment = Enum.TextXAlignment.Left,
        Text = name, Parent = b,
    })
    b.MouseEnter:Connect(function()
        tween(b, { BackgroundTransparency = 0.55 }, 0.12)
    end)
    b.MouseLeave:Connect(function()
        if State.Tab ~= name then
            tween(b, { BackgroundTransparency = 1 }, 0.12)
            tween(lbl, { TextColor3 = Theme.Gray }, 0.12)
        end
    end)
    b.MouseButton1Click:Connect(function()
        State.Tab = name
        for tab, data in pairs(TabButtons) do
            local active = (tab == name)
            tween(data.btn, { BackgroundTransparency = active and 0.6 or 1 }, 0.15)
            tween(data.lbl, { TextColor3 = active and Theme.White or Theme.Gray }, 0.15)
            tween(data.marker, { BackgroundTransparency = active and 0 or 1 }, 0.15)
        end
        renderPage(name)
    end)
    TabButtons[name] = { btn = b, lbl = lbl, marker = marker }
end

local function buildUI()
    RootGui = make("ScreenGui", {
        Name = "OBSIDIAN_HUB",
        ResetOnSpawn = false,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        Parent = LocalPlayer:WaitForChild("PlayerGui"),
    })

    local root = make("Frame", {
        Name = "Root",
        Size = UDim2.new(0, 760, 0, 500),
        Position = UDim2.new(0.5, -380, 0.5, -250),
        BackgroundColor3 = Theme.Charcoal,
        BorderSizePixel = 0,
        Active = true,
        Draggable = true,
        Parent = RootGui,
    })
    addRound(root, UDim.new(0, 16))
    local stroke = addGlassStroke(root)
    stroke.Thickness = 1.5
    stroke.Transparency = 0.5
    addGradient(root, Color3.fromRGB(20, 22, 30), Color3.fromRGB(14, 15, 20), 90)

    -- header
    Header = make("Frame", {
        Size = UDim2.new(1, 0, 0, 52),
        BackgroundColor3 = Theme.Graphite,
        BackgroundTransparency = 0.1,
        BorderSizePixel = 0,
        Parent = root,
    })
    addRound(Header, UDim.new(0, 14))
    local headerMask = make("Frame", {
        Size = UDim2.new(1, 0, 0, 20),
        Position = UDim2.new(0, 0, 1, -20),
        BackgroundColor3 = Theme.Graphite,
        BackgroundTransparency = 0.1,
        BorderSizePixel = 0,
        Parent = Header,
    })

    local logo = make("Frame", {
        Size = UDim2.new(0, 28, 0, 28),
        Position = UDim2.new(0, 14, 0.5, -14),
        BackgroundColor3 = Theme.PurpleDeep,
        BorderSizePixel = 0,
        Parent = Header,
    })
    addRound(logo, UDim.new(0, 6))
    addGradient(logo, Theme.PurpleDeep, Theme.PurpleGlow, 45)

    make("TextLabel", {
        Size = UDim2.new(0, 200, 0, 20), Position = UDim2.new(0, 52, 0, 8),
        BackgroundTransparency = 1, Font = Theme.FontBold, TextSize = 15,
        TextColor3 = Theme.White, TextXAlignment = Enum.TextXAlignment.Left,
        Text = "OBSIDIAN HUB", Parent = Header,
    })
    make("TextLabel", {
        Size = UDim2.new(0, 200, 0, 16), Position = UDim2.new(0, 52, 0, 28),
        BackgroundTransparency = 1, Font = Theme.Font, TextSize = 10,
        TextColor3 = Theme.PurpleGlow, TextXAlignment = Enum.TextXAlignment.Left,
        Text = "HIDE & BLOCK EDITION", Parent = Header,
    })

    -- search
    local searchBg = make("Frame", {
        Size = UDim2.new(0, 180, 0, 28),
        Position = UDim2.new(1, -250, 0.5, -14),
        BackgroundColor3 = Color3.fromRGB(20, 22, 28),
        BorderSizePixel = 0,
        Parent = Header,
    })
    addRound(searchBg, Theme.RadiusSm)
    addGlassStroke(searchBg)
    SearchBox = make("TextBox", {
        Size = UDim2.new(1, -12, 1, 0), Position = UDim2.new(0, 6, 0, 0),
        BackgroundTransparency = 1, Font = Theme.Font, TextSize = 11,
        TextColor3 = Theme.White, PlaceholderText = "Search resources...",
        PlaceholderColor3 = Theme.Gray, Text = "", ClearTextOnFocus = false,
        TextXAlignment = Enum.TextXAlignment.Left, Parent = searchBg,
    })
    SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
        State.Search = SearchBox.Text
        if State.Tab ~= "Home" then renderPage(State.Tab) end
    end)

    local function headerBtn(text, x, color)
        local b = make("TextButton", {
            Size = UDim2.new(0, 26, 0, 26), Position = UDim2.new(1, x, 0.5, -13),
            BackgroundColor3 = Color3.fromRGB(30, 32, 40),
            BorderSizePixel = 0, Font = Theme.FontBold, TextSize = 14,
            TextColor3 = Theme.White, Text = text, Parent = Header,
        })
        addRound(b, Theme.RadiusSm)
        b.MouseEnter:Connect(function() tween(b, { BackgroundColor3 = color }, 0.12) end)
        b.MouseLeave:Connect(function() tween(b, { BackgroundColor3 = Color3.fromRGB(30, 32, 40) }, 0.12) end)
        return b
    end
    local minBtn = headerBtn("–", -72, Theme.PurpleDeep)
    local closeBtn = headerBtn("×", -40, Theme.Danger)

    -- sidebar
    Sidebar = make("Frame", {
        Size = UDim2.new(0, 150, 1, -52),
        Position = UDim2.new(0, 0, 0, 52),
        BackgroundColor3 = Theme.Graphite,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        Parent = root,
    })

    -- page host
    PageHost = make("Frame", {
        Size = UDim2.new(1, -150, 1, -52),
        Position = UDim2.new(0, 150, 0, 52),
        BackgroundColor3 = Theme.Charcoal,
        BackgroundTransparency = 0.2,
        BorderSizePixel = 0,
        Parent = root,
    })

    -- footer
    make("TextLabel", {
        Size = UDim2.new(1, -16, 0, 18), Position = UDim2.new(0, 156, 1, -22),
        BackgroundTransparency = 1, Font = Theme.FontMono, TextSize = 10,
        TextColor3 = Theme.Gray, TextXAlignment = Enum.TextXAlignment.Left,
        Text = string.format("OBSIDIAN HUB %s  •  Hide & Block  •  Demo Mode", State.Version),
        Parent = root,
    })

    -- notifications layer
    NotifyLayer = make("Frame", {
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        ZIndex = 100,
        Parent = RootGui,
    })

    -- tabs
    local tabs = { "Home", "Visual", "Movement", "Combat", "Blocks", "Utility" }
    for i, t in ipairs(tabs) do
        makeSidebarButton(t, 10 + (i - 1) * 46)
    end
    -- marca Home inicial
    if TabButtons.Home then
        TabButtons.Home.btn.BackgroundTransparency = 0.6
        TabButtons.Home.lbl.TextColor3 = Theme.White
        TabButtons.Home.marker.BackgroundTransparency = 0
    end

    minBtn.MouseButton1Click:Connect(function()
        root.Size = UDim2.new(0, 760, 0, 52)
        PageHost.Visible = false
        Sidebar.Visible = false
    end)
    closeBtn.MouseButton1Click:Connect(function()
        RootGui:Destroy()
    end)

    renderPage("Home")
end

-- ============================================================
-- BOOT
-- ============================================================
safeCall(buildUI)
Notify("OBSIDIAN HUB", "Interface carregada em modo demonstração", "success")
