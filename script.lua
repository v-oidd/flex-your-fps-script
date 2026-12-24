-- Services
local Players         = game:GetService("Players")
local RunService      = game:GetService("RunService")
local StarterGui      = game:GetService("StarterGui")
local TweenService    = game:GetService("TweenService")
local CoreGui         = game:GetService("CoreGui")
local Stats           = game:GetService("Stats")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Constants
local PLACE_ID = 18667984660
local MIN_FPS  = 1
local MAX_FPS  = 3500
local MIN_RAM  = 32.0
local MAX_RAM  = 8192.0
local MIN_RES  = 1
local MAX_RES  = 10240
local NAN      = 0/0

local BAD_FUNCTIONS = { "Crash", "HardCrash", "GPUCrash", "RAMCrash", "KillClient", "SetFPS" }

local ADONIS_URL = "https://raw.githubusercontent.com/Pixeluted/adoniscries/main/Source.lua"

-- OS spoof presets (device fingerprint; saved choice applies next run).
local OS_FILE  = "flexer_os.txt"
local OS_ORDER = { "Off", "Windows", "MacOS", "Linux", "Mobile", "Console", "VR", "Unknown" }
local OS_PRESETS = {
    Windows = { vr = false, tenFoot = false, isWindows = true,  sensors = false, touch = false, keyboard = true,  mouse = true,  apple = false, version = false         },
    MacOS   = { vr = false, tenFoot = false, isWindows = false, sensors = false, touch = false, keyboard = true,  mouse = true,  apple = true,  version = false         },
    Linux   = { vr = false, tenFoot = false, isWindows = false, sensors = false, touch = false, keyboard = true,  mouse = true,  apple = false, version = "2.744.1081"   },
    Mobile  = { vr = false, tenFoot = false, isWindows = false, sensors = true,  touch = true,  keyboard = false, mouse = false, apple = false, version = "2.744.1081"   },
    Console = { vr = false, tenFoot = true,  isWindows = false, sensors = false, touch = false, keyboard = false, mouse = false, apple = false, version = "1.744.1081"   },
    VR      = { vr = true,  tenFoot = false, isWindows = true,  sensors = false, touch = false, keyboard = true,  mouse = true,  apple = false, version = false         },
    Unknown = { vr = false, tenFoot = false, isWindows = false, sensors = false, touch = false, keyboard = true,  mouse = true,  apple = false, version = ""            },
}

local UI = {
    enabledToggle      = nil,
    realisticToggle    = nil,
    fpsInput           = nil,
    rangeInput         = nil,
    hideToggle         = nil,
    ramToggle          = nil,
    ramInput           = nil,
    ramRealisticToggle = nil,
    ramRangeInput      = nil,
    resToggle          = nil,
    resWidthInput      = nil,
    resHeightInput     = nil,
    gfxToggle          = nil,
    gfxDropdown        = nil,
    osDropdown         = nil,
}

-- Utilities
local function notify(title: string, text: string, icon: string?)
    StarterGui:SetCore("SendNotification", {
        Title    = title,
        Text     = text,
        Icon     = icon,
        Duration = 5,
    })
end

-- Guards
if getgenv and getgenv().FLEXER_LOADED then
    return notify("Warning", "Flexer is already loaded")
end

if game.PlaceId ~= PLACE_ID then
    return notify("Error", "Unsupported game")
end

-- Capability probe (each feature enables only if its functions exist)
local caps = {
    getconnections = getconnections ~= nil,
    getupvalue     = getupvalue ~= nil,
    getgc          = getgc ~= nil,
    hookfunction   = hookfunction ~= nil,
    hookmetamethod = hookmetamethod ~= nil,
    writefile      = writefile ~= nil,
    readfile       = readfile ~= nil,
    isfile         = isfile ~= nil,
}

local features = {
    fps       = caps.getconnections and caps.getupvalue,
    anticrash = caps.getgc and caps.hookfunction,
    ram       = caps.hookfunction,
    display   = caps.hookmetamethod,
    os        = caps.getgc and caps.hookfunction and caps.writefile and caps.readfile and caps.isfile,
}

-- OS Spoof (rewrites + re-signs the one-time device report at the remote boundary)
local savedOsChoice = "Off"
if features.os and isfile(OS_FILE) then
    local saved = readfile(OS_FILE)
    local T = saved and OS_PRESETS[saved]
    if T then
        savedOsChoice = saved
        local signer, state
        local function resolve()
            if signer and state then return true end
            for _, o in ipairs(getgc(true)) do
                if type(o) == "table" then
                    if not signer and type(rawget(o, "sign")) == "function"
                        and type(rawget(o, "b")) == "function"
                        and type(rawget(o, "strNum")) == "function" then
                        signer = o
                    elseif not state and rawget(o, "secret") ~= nil
                        and rawget(o, "variant") ~= nil then
                        state = o
                    end
                    if signer and state then break end
                end
            end
            return signer ~= nil and state ~= nil
        end

        local function signDevice(tbl, token)
            return signer.sign(state.variant, state.secret, token,
                signer.b(tbl.A), signer.b(tbl.B), signer.b(tbl.C),
                signer.strNum(tbl.D), signer.b(tbl.E), signer.b(tbl.F),
                signer.b(tbl.G), signer.b(tbl.H), signer.b(tbl.I))
        end

        local realFire
        realFire = hookfunction(Instance.new("RemoteEvent").FireServer, function(self, payload, ...)
            if type(payload) == "table" and payload.t == "device" and type(payload.tbl) == "table" then
                if resolve() then
                    local nt = {
                        A = T.vr, B = T.tenFoot, C = T.isWindows,
                        D = T.version or payload.tbl.D,
                        E = T.sensors, F = T.touch, G = T.keyboard, H = T.mouse, I = T.apple,
                    }
                    local np = { t = "device", token = payload.token, tbl = nt, sig = signDevice(nt, payload.token) }
                    return realFire(self, np, ...)
                else
                    warn("[OS Spoof] signer/state not found at device report; sent real")
                end
            end
            return realFire(self, payload, ...)
        end)
    end
end

local suppressNotif = false
do
    local realSetCore
    realSetCore = hookfunction(StarterGui.SetCore, function(self, coreName, ...)
        if suppressNotif and coreName == "SendNotification" then return end
        return realSetCore(self, coreName, ...)
    end)
end

-- Run Adonis bypass (abort if it fails). Runs after the OS hook is installed so the
-- device report is already protected before this HttpGet yields.
suppressNotif = true
local adonisOk, adonisErr = pcall(function()
    loadstring(game:HttpGet(ADONIS_URL))()
end)
suppressNotif = false
if not adonisOk then
    warn("[adoniscries] failed to run:", adonisErr)
    return notify("Error", "Adonis bypass failed to run — aborting")
end

-- Default graphics level (Automatic is common and signs as max)
local DEFAULT_GFX = Enum.SavedQualitySetting.Automatic

-- Configuration
local Config = {
    enabled        = false,
    value          = 60,
    realistic      = false,
    realisticRange = 10,
    hide           = false,
    ramSpoof          = false,
    ramValue          = 1400.0,                         -- MB; clamped 32..8192
    ramRealistic      = false,
    ramRealisticRange = 5,                              -- MB of downward jitter
    resSpoof          = false,
    resWidth       = 1920,                              -- each axis clamped 1..10240
    resHeight      = 1080,
    gfxSpoof       = false,
    gfxValue       = DEFAULT_GFX,  -- must be an EnumItem
}

local alertActive = false
local hideAlertFn: (() -> ())? = nil

local isForcedLow = false
local savedConfig: {
    enabled: boolean,
    value: number,
    realistic: boolean,
    realisticRange: number,
    hide: boolean,
}? = nil

local function hideBigAlert()
    if hideAlertFn then
        hideAlertFn()
        hideAlertFn = nil
    end
end

local function showBigAlert(message: string)
    if alertActive then return end
    alertActive = true

    local parent = (gethui and gethui()) or CoreGui

    local gui = Instance.new("ScreenGui")
    gui.Name = "FlexerAlert"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.Parent = parent

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0.65, 0, 0, 110)
    frame.Position = UDim2.new(0.5, 0, 0.25, 0)
    frame.AnchorPoint = Vector2.new(0.5, 0.5)
    frame.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
    frame.BackgroundTransparency = 0.15
    frame.BorderSizePixel = 0
    frame.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 12)
    corner.Parent = frame

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(255, 85, 85)
    stroke.Thickness = 2
    stroke.Parent = frame

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -32, 1, -24)
    label.Position = UDim2.new(0.5, 0, 0.5, 0)
    label.AnchorPoint = Vector2.new(0.5, 0.5)
    label.BackgroundTransparency = 1
    label.Text = message
    label.TextColor3 = Color3.fromRGB(255, 255, 255)
    label.Font = Enum.Font.GothamBold
    label.TextSize = 22
    label.TextWrapped = true
    label.Parent = frame

    hideAlertFn = function()
        alertActive = false
        task.spawn(function()
            local fade = TweenService:Create(frame, TweenInfo.new(0.4), { BackgroundTransparency = 1 })
            TweenService:Create(label, TweenInfo.new(0.4), { TextTransparency = 1 }):Play()
            TweenService:Create(stroke, TweenInfo.new(0.4), { Transparency = 1 }):Play()
            fade:Play()
            fade.Completed:Wait()
            gui:Destroy()
        end)
    end
end

local function syncUI()
    if UI.enabledToggle   then UI.enabledToggle:Set(Config.enabled) end
    if UI.realisticToggle then UI.realisticToggle:Set(Config.realistic) end
    if UI.fpsInput        then UI.fpsInput:Set(tostring(Config.value)) end
    if UI.rangeInput      then UI.rangeInput:Set(tostring(Config.realisticRange)) end
    if UI.hideToggle      then UI.hideToggle:Set(Config.hide) end
end

local function forceLowFPS()
    if not isForcedLow then
        isForcedLow = true
        savedConfig = {
            enabled        = Config.enabled,
            value          = Config.value,
            realistic      = Config.realistic,
            realisticRange = Config.realisticRange,
        }
    end

    Config.enabled        = true
    Config.value          = 4
    Config.realistic      = true
    Config.realisticRange = 3

    syncUI()

    showBigAlert(
        "An admin is currently lagging you to check if you're spoofing. The script has temporarily decreased your FPS to make your FPS look real."
    )
end

local function restoreFPS()
    if not isForcedLow then return end
    isForcedLow = false

    if savedConfig then
        Config.enabled        = savedConfig.enabled
        Config.value          = savedConfig.value
        Config.realistic      = savedConfig.realistic
        Config.realisticRange = savedConfig.realisticRange
        savedConfig = nil
    end

    syncUI()
    hideBigAlert()
end

-- Anti-Crash / Function Hooks (needs getgc + hookfunction)
if features.anticrash then
    local wantLow, wantRestore = false, false

    task.spawn(function()
        while task.wait(0.1) do
            if wantLow then wantLow = false; forceLowFPS() end
            if wantRestore then wantRestore = false; restoreFPS() end
        end
    end)

    for _, v in pairs(getgc()) do
        if type(v) == "function" then
            local info = debug.getinfo(v)
            local functionName = info and info.name
            if info and info.source and info.source:find("=.Client.Core.Functions", 1, true) then
                if table.find(BAD_FUNCTIONS, functionName) then
                    hookfunction(v, function()
                        wantLow = true
                    end)
                elseif functionName == "RestoreFPS" then
                    hookfunction(v, function()
                        wantRestore = true
                    end)
                end
            end
        end
    end
end

-- RAM (needs hookfunction)
if features.ram then
    local realMemory
    realMemory = hookfunction(Stats.GetTotalMemoryUsageMb, function(self, ...)
        if Config.ramSpoof then
            local base = math.clamp(Config.ramValue, MIN_RAM, MAX_RAM)
            if Config.ramRealistic then
                local range = math.max(0, Config.ramRealisticRange)
                base -= math.random() * range
            end
            return math.clamp(base, MIN_RAM, MAX_RAM)
        end
        return realMemory(self, ...)
    end)
end

-- Resolution + Graphics (needs hookmetamethod)
if features.display then
    local realIndex
    realIndex = hookmetamethod(game, "__index", function(self, key)
        if Config.gfxSpoof and key == "SavedQualityLevel" then
            return Config.gfxValue
        end
        if Config.resSpoof and key == "ViewportSize"
            and typeof(self) == "Instance" and self:IsA("Camera") then
            return Vector2.new(
                math.clamp(Config.resWidth, MIN_RES, MAX_RES),
                math.clamp(Config.resHeight, MIN_RES, MAX_RES)
            )
        end
        return realIndex(self, key)
    end)
end

-- FPS Hook (PreRender upvalue injection)
local function findFpsTable()
    for _, conn in getconnections(RunService.PreRender) do
        local fn = conn.Function
        if not fn then continue end

        for i = 1, 20 do
            local ok, val = pcall(getupvalue, fn, i)
            if ok and type(val) == "table" and val.est ~= nil and val.secret ~= nil then
                return val
            end
        end
    end
    return nil
end

-- Resolved lazily; under Auto Execute the reporter may not exist yet at load.
local fpsUpvalueTable = nil

local function getTargetFPS(): number
    if Config.hide then return NAN end

    local base = math.clamp(Config.value, MIN_FPS, MAX_FPS)
    if Config.realistic then
        local range = math.max(0, Config.realisticRange)
        base -= math.random(0, range)
    end

    return math.clamp(base, MIN_FPS, MAX_FPS)
end

if features.fps then
    local function pin()
        if Config.enabled or Config.hide then
            if not fpsUpvalueTable then fpsUpvalueTable = findFpsTable() end
            if fpsUpvalueTable then
                fpsUpvalueTable.est = getTargetFPS()
            end
        end
    end
    RunService.PreRender:Connect(pin)
    RunService.PreSimulation:Connect(pin)
    RunService.PostSimulation:Connect(pin)
end

-- UI
getgenv().DISABLE_RAYFIELD_REQUESTS = true
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

-- Rayfield has no width option. Its "Main" frame is a fixed 500px (and tweens back
-- to 500 on minimise/restore), and its "Topbar" has its OWN fixed 500px width that
-- doesn't follow Main. Clamp the RENDERED width of both with a UISizeConstraint:
-- Rayfield can tween Size freely, but the width stays fixed and only the height
-- animates (so no minimise jitter). Capped at WINDOW_WIDTH but never wider than the
-- screen (minus a margin) so it fits phones. The watcher is installed BEFORE
-- CreateWindow and clamps Main the instant it is created -- so even Rayfield's
-- open/reveal animation runs at the final width, with no 500px flash.
local WINDOW_WIDTH  = 675
local SCREEN_MARGIN = 24
do
    local root = (gethui and gethui()) or CoreGui
    local done, conn = false, nil

    local function clampWidth(obj, w)
        local c = obj:FindFirstChild("DevWidthConstraint")
        if not c then
            c = Instance.new("UISizeConstraint")
            c.Name = "DevWidthConstraint"
            c.Parent = obj
        end
        c.MinSize = Vector2.new(w, 0)
        c.MaxSize = Vector2.new(w, math.huge)
    end

    local function setup(main)
        if done then return end
        if not (main:IsA("GuiObject") and main.Name == "Main") then return end
        local gui = main.Parent
        if not (gui and gui:IsA("ScreenGui")) then return end
        done = true
        if conn then conn:Disconnect() end

        local function apply()
            local screenW = gui.AbsoluteSize.X
            local w = WINDOW_WIDTH
            if screenW > 0 then
                w = math.min(WINDOW_WIDTH, math.max(300, screenW - SCREEN_MARGIN))
            end
            clampWidth(main, w)
            local topbar = main:FindFirstChild("Topbar")
            if topbar then clampWidth(topbar, w) end
        end

        apply()
        gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply)
        main.ChildAdded:Connect(function(ch)
            if ch.Name == "Topbar" then apply() end
        end)
    end

    -- Catch an already-open window, otherwise the one CreateWindow is about to build.
    for _, sg in ipairs(root:GetChildren()) do
        if sg:IsA("ScreenGui") then
            local m = sg:FindFirstChild("Main")
            if m then setup(m) end
        end
    end
    if not done then conn = root.DescendantAdded:Connect(setup) end
end

local Window = Rayfield:CreateWindow({
    Name = "Flexer",
    LoadingTitle = "Flexer",
    LoadingSubtitle = "by .void__",
    ConfigurationSaving = { Enabled = false },
    KeySystem = false,
    DisableRayfieldPrompts = true,
})

-- Hide Rayfield's faint element-type indicator labels ("button", etc.). They are
-- covered by the right-side control on toggles/dropdowns/inputs, but show through
-- on plain buttons. Rayfield re-shows them on minimise/restore, so clearing the
-- Text (and keeping it cleared) is more robust than toggling Visible.
-- Deferred so it runs after all tabs/elements are built.
task.defer(function()
    local root = (gethui and gethui()) or CoreGui
    local gui  = root:FindFirstChild("Rayfield")
    local main = gui and gui:FindFirstChild("Main")
    if not main then return end
    local function kill(lbl)
        lbl.Text = ""
        lbl:GetPropertyChangedSignal("Text"):Connect(function()
            if lbl.Text ~= "" then lbl.Text = "" end
        end)
    end
    for _, d in ipairs(main:GetDescendants()) do
        if d:IsA("TextLabel") and d.Name == "ElementIndicator" then
            kill(d)
        end
    end
end)

if features.fps then
    local tab = Window:CreateTab("FPS Spoof", "gauge")

    UI.enabledToggle = tab:CreateToggle({
        Name = "Spoof FPS",
        CurrentValue = Config.enabled,
        Callback = function(state)
            Config.enabled = state
        end,
    })

    UI.fpsInput = tab:CreateInput({
        Name = "FPS",
        PlaceholderText = tostring(Config.value),
        RemoveTextAfterFocusLost = false,
        Callback = function(text)
            local n = tonumber(text)
            if n then
                Config.value = n
                if n > 240 and savedOsChoice == "Mobile" then
                    Rayfield:Notify({
                        Title = "Mobile FPS Cap",
                        Content = "The game caps Mobile devices at 240 FPS. Set your OS to a non-mobile platform (OS Spoof tab) to report higher.",
                        Duration = 7,
                        Image = "alert-triangle",
                    })
                end
            end
        end,
    })

    UI.realisticToggle = tab:CreateToggle({
        Name = "Realistic Variance",
        CurrentValue = Config.realistic,
        Callback = function(state)
            Config.realistic = state
        end,
    })

    UI.rangeInput = tab:CreateInput({
        Name = "Variance Range",
        PlaceholderText = tostring(Config.realisticRange),
        RemoveTextAfterFocusLost = false,
        Callback = function(text)
            Config.realisticRange = tonumber(text) or Config.realisticRange
        end,
    })

    UI.hideToggle = tab:CreateToggle({
        Name = "Hide FPS",
        CurrentValue = Config.hide,
        Callback = function(state)
            Config.hide = state
        end,
    })
end

if features.ram then
    local tab = Window:CreateTab("RAM Spoof", "cpu")

    UI.ramToggle = tab:CreateToggle({
        Name = "Spoof RAM",
        CurrentValue = Config.ramSpoof,
        Callback = function(state)
            Config.ramSpoof = state
        end,
    })

    UI.ramInput = tab:CreateInput({
        Name = "RAM (MB)",
        PlaceholderText = tostring(Config.ramValue),
        RemoveTextAfterFocusLost = false,
        Callback = function(text)
            Config.ramValue = tonumber(text) or Config.ramValue
        end,
    })

    UI.ramRealisticToggle = tab:CreateToggle({
        Name = "Realistic Variance",
        CurrentValue = Config.ramRealistic,
        Callback = function(state)
            Config.ramRealistic = state
        end,
    })

    UI.ramRangeInput = tab:CreateInput({
        Name = "Variance Range (MB)",
        PlaceholderText = tostring(Config.ramRealisticRange),
        RemoveTextAfterFocusLost = false,
        Callback = function(text)
            Config.ramRealisticRange = tonumber(text) or Config.ramRealisticRange
        end,
    })
end

if features.display then
    local tab = Window:CreateTab("Display Spoof", "monitor")

    -- Resolution
    UI.resToggle = tab:CreateToggle({
        Name = "Spoof Resolution",
        CurrentValue = Config.resSpoof,
        Callback = function(state)
            Config.resSpoof = state
        end,
    })

    UI.resWidthInput = tab:CreateInput({
        Name = "Width",
        PlaceholderText = tostring(Config.resWidth),
        RemoveTextAfterFocusLost = false,
        Callback = function(text)
            Config.resWidth = tonumber(text) or Config.resWidth
        end,
    })

    UI.resHeightInput = tab:CreateInput({
        Name = "Height",
        PlaceholderText = tostring(Config.resHeight),
        RemoveTextAfterFocusLost = false,
        Callback = function(text)
            Config.resHeight = tonumber(text) or Config.resHeight
        end,
    })

    -- Graphics quality
    local function gfxLabel(item): string
        if item == Enum.SavedQualitySetting.Automatic then return "Auto" end
        return tostring(item.Value)
    end

    local gfxOptions = {}
    local gfxByLabel = {}
    for _, item in Enum.SavedQualitySetting:GetEnumItems() do
        local label = gfxLabel(item)
        table.insert(gfxOptions, label)
        gfxByLabel[label] = item
    end

    UI.gfxToggle = tab:CreateToggle({
        Name = "Spoof Graphics Quality",
        CurrentValue = Config.gfxSpoof,
        Callback = function(state)
            Config.gfxSpoof = state
        end,
    })

    UI.gfxDropdown = tab:CreateDropdown({
        Name = "Graphics Level",
        Options = gfxOptions,
        CurrentOption = { gfxLabel(Config.gfxValue) },
        MultipleOptions = false,
        Callback = function(options)
            local item = options[1] and gfxByLabel[options[1]]
            if item then
                Config.gfxValue = item
            end
        end,
    })
end

if features.os then
    local tab = Window:CreateTab("OS Spoof", "smartphone")

    tab:CreateParagraph({
        Title = "Applies next run",
        Content = "Put this script in Auto Execute. A saved OS takes effect on your next join.",
    })

    local osSelection = savedOsChoice

    UI.osDropdown = tab:CreateDropdown({
        Name = "Target OS",
        Options = OS_ORDER,
        CurrentOption = { savedOsChoice },
        MultipleOptions = false,
        Callback = function(options)
            osSelection = options[1] or "Off"
        end,
    })

    tab:CreateButton({
        Name = "Save OS Choice and Rejoin",
        Callback = function()
            writefile(OS_FILE, osSelection)
            Rayfield:Notify({
                Title = "OS Spoof",
                Content = "Saved '" .. osSelection .. "' — rejoining...",
                Duration = 5,
                Image = "circle-check",
            })
            TeleportService:Teleport(game.PlaceId, Players.LocalPlayer)
        end,
    })
end

-- Obby Badges
do
    local tab = Window:CreateTab("Obby Badges", "award")

    local OBBY_LIST = { "Easy", "Medium", "Hard", "Extreme", "Terrifying" }

    tab:CreateButton({
        Name = "Get Badges",
        Callback = function()
            local obbyRemote = ReplicatedStorage:FindFirstChild("Obby")
            local homeRemote = ReplicatedStorage:FindFirstChild("Home")
            local map        = workspace:FindFirstChild("Map")
            local obbies     = map and map:FindFirstChild("Obbies")

            if not (obbyRemote and obbies and firetouchinterest) then
                Rayfield:Notify({
                    Title = "Obby Badges",
                    Content = "Missing Obby remote / Map.Obbies folder — can't run.",
                    Duration = 6,
                    Image = "triangle-alert",
                })
                return
            end

            task.spawn(function()
                Rayfield:Notify({
                    Title = "Obby Badges",
                    Content = "Running — teleporting through each stage...",
                    Duration = 4,
                    Image = "loader",
                })

                -- Obby:FireServer(stage) teleports you to that stage, but has a short
                -- (~1s) cooldown: a fire during cooldown is dropped, not queued. The
                -- stage streams in afterwards (StreamingEnabled). So re-fire until the
                -- stage's own 'badge' part loads (it only exists on us once we're there),
                -- then touch it to trigger the server-side badge-grant Script.
                local function reach(stage, timeout)
                    local folder = obbies:FindFirstChild(stage)
                    if not folder then return nil, nil end
                    local t0, lastFire = os.clock(), -10
                    while os.clock() - t0 < timeout do
                        if os.clock() - lastFire >= 1.1 then
                            obbyRemote:FireServer(stage)
                            lastFire = os.clock()
                        end
                        task.wait(0.1)
                        local badge = folder:FindFirstChild("badge")
                        local char  = Players.LocalPlayer.Character
                        local hrp   = char and char:FindFirstChild("HumanoidRootPart")
                        if badge and hrp then
                            return badge, hrp
                        end
                    end
                    return nil, nil
                end

                local granted = 0
                for _, v in ipairs(OBBY_LIST) do
                    local badge, hrp = reach(v, 15)
                    if badge and hrp then
                        firetouchinterest(badge, hrp, 0)
                        firetouchinterest(badge, hrp, 1)
                        granted += 1
                    end
                end

                -- Home:FireServer() returns you to the lobby, but shares the teleport
                -- cooldown, so re-fire until we actually leave the last stage.
                if homeRemote then
                    local char = Players.LocalPlayer.Character
                    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
                    local from = hrp and hrp.Position
                    local t0, lastFire = os.clock(), -10
                    while os.clock() - t0 < 10 do
                        if os.clock() - lastFire >= 1.1 then
                            homeRemote:FireServer()
                            lastFire = os.clock()
                        end
                        task.wait(0.1)
                        char = Players.LocalPlayer.Character
                        hrp  = char and char:FindFirstChild("HumanoidRootPart")
                        if hrp and from and (hrp.Position - from).Magnitude > 50 then
                            break
                        end
                    end
                end

                Rayfield:Notify({
                    Title = "Obby Badges",
                    Content = "Touched " .. granted .. "/" .. #OBBY_LIST .. " badges, returned to lobby.",
                    Duration = 6,
                    Image = (granted == #OBBY_LIST) and "circle-check" or "triangle-alert",
                })
            end)
        end,
    })
end

-- Ready
if getgenv then
    getgenv().FLEXER_LOADED = true
end

Rayfield:Notify({
    Title = "Flexer V3 Loaded",
    Content = "Created by .void__",
    Duration = 5,
    Image = "circle-check",
})

-- Report disabled features
local function missingFns(names: { string }): string
    local out = {}
    for _, n in ipairs(names) do
        if not caps[n] then table.insert(out, n) end
    end
    return table.concat(out, ", ")
end

local disabled = {}
if not features.fps then
    table.insert(disabled, "FPS Spoof (needs " .. missingFns({ "getconnections", "getupvalue" }) .. ")")
end
if not features.anticrash then
    table.insert(disabled, "Anti-Lag (needs " .. missingFns({ "getgc", "hookfunction" }) .. ")")
end
if not features.ram then
    table.insert(disabled, "RAM Spoof (needs hookfunction)")
end
if not features.display then
    table.insert(disabled, "Display Spoof (needs hookmetamethod)")
end
if not features.os then
    table.insert(disabled, "OS Spoof (needs " .. missingFns({ "getgc", "hookfunction", "writefile", "readfile", "isfile" }) .. ")")
end

if #disabled > 0 then
    Rayfield:Notify({
        Title = "Features Disabled",
        Content = table.concat(disabled, "\n"),
        Duration = 10,
        Image = "alert-triangle",
    })
end
