-- Services
local Players         = game:GetService("Players")
local RunService      = game:GetService("RunService")
local StarterGui      = game:GetService("StarterGui")
local TweenService    = game:GetService("TweenService")
local CoreGui         = game:GetService("CoreGui")
local Stats           = game:GetService("Stats")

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

local UI = {
    enabledToggle   = nil,
    realisticToggle = nil,
    fpsInput        = nil,
    rangeInput      = nil,
    hideToggle      = nil,
    ramToggle          = nil,
    ramInput           = nil,
    ramRealisticToggle = nil,
    ramRangeInput      = nil,
    resToggle          = nil,
    resWidthInput   = nil,
    resHeightInput  = nil,
    gfxToggle       = nil,
    gfxDropdown     = nil,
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
    return notify("Warning", "Flexer V3 is already loaded")
end

if game.PlaceId ~= PLACE_ID then
    return notify("Error", "Unsupported game")
end

-- Adonis Bypass
local adonisOk, adonisErr = pcall(function()
    loadstring(game:HttpGet(ADONIS_URL))()
end)
if not adonisOk then
    warn("[adoniscries] failed to run:", adonisErr)
    return notify("Error", "Adonis bypass failed to run — aborting")
end

-- Capability probe (each feature enables only if its functions exist)
local caps = {
    getconnections = getconnections ~= nil,
    getupvalue     = getupvalue ~= nil,
    getgc          = getgc ~= nil,
    hookfunction   = hookfunction ~= nil,
    hookmetamethod = hookmetamethod ~= nil,
}

local features = {
    fps       = caps.getconnections and caps.getupvalue,
    anticrash = caps.getgc and caps.hookfunction,
    ram       = caps.hookfunction,
    display   = caps.hookmetamethod,
}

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
    for _, v in pairs(getgc()) do
        if type(v) == "function" then
            local info = debug.getinfo(v)
            local functionName = info and info.name

            if info and info.source and info.source:find("=.Client.Core.Functions", 1, true) then
                if table.find(BAD_FUNCTIONS, functionName) then
                    hookfunction(v, function()
                        forceLowFPS()
                    end)
                elseif functionName == "RestoreFPS" then
                    hookfunction(v, function()
                        restoreFPS()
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

local fpsUpvalueTable = nil
if features.fps then
    fpsUpvalueTable = findFpsTable()
    if not fpsUpvalueTable then
        features.fps = false          -- table not found
    end
end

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
    RunService.PostSimulation:Connect(function()
        if Config.enabled or Config.hide then
            fpsUpvalueTable.est = getTargetFPS()
        end
    end)
end

-- UI
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
    Name = "Flexer V3",
    LoadingTitle = "Flexer V3",
    LoadingSubtitle = "by .void__",
    ConfigurationSaving = { Enabled = false },
    KeySystem = false,
})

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
            Config.value = tonumber(text) or Config.value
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
    if caps.getconnections and caps.getupvalue then
        table.insert(disabled, "FPS Spoof (FPS table not found)")
    else
        table.insert(disabled, "FPS Spoof (needs " .. missingFns({ "getconnections", "getupvalue" }) .. ")")
    end
end
if not features.anticrash then
    table.insert(disabled, "Anti-Lag (needs " .. missingFns({ "getgc", "hookfunction" }) .. ")")
end
if not features.ram then
    table.insert(disabled, "RAM Spoof (needs hookfunction)")
end
if not features.display then
    table.insert(disabled, "Resolution/Graphics Spoof (needs hookmetamethod)")
end

if #disabled > 0 then
    Rayfield:Notify({
        Title = "Features Disabled",
        Content = table.concat(disabled, "\n"),
        Duration = 10,
        Image = "alert-triangle",
    })
end
