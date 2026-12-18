-- Services
local Players         = game:GetService("Players")
local RunService      = game:GetService("RunService")
local StarterGui      = game:GetService("StarterGui")
local TeleportService = game:GetService("TeleportService")
local TweenService    = game:GetService("TweenService")
local CoreGui         = game:GetService("CoreGui")

-- Constants
local PLACE_ID = 18667984660
local MIN_FPS  = 1
local MAX_FPS  = 3500
local NAN      = 0/0

local BAD_FUNCTIONS = { "Crash", "HardCrash", "GPUCrash", "RAMCrash", "KillClient", "SetFPS" }

local UI = {
    enabledToggle   = nil,
    realisticToggle = nil,
    copyToggle      = nil,
    fpsInput        = nil,
    rangeInput      = nil,
    hideToggle         = nil,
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

local function readPlayerFPS(player: Player?): number?
    local char  = player and player.Character
    local head  = char and char:FindFirstChild("Head")
    local gui   = head and head:FindFirstChild("fpsGui")
    local label = gui and gui:FindFirstChild("FPS")

    return label and tonumber(label.Text:match("%d+")) or nil
end

local function getPlayerNames(): { string }
    local names = {}
    for _, player in Players:GetPlayers() do
        table.insert(names, player.Name)
    end
    return names
end

-- Guards
if getgenv and getgenv().FLEXER_LOADED then
    return notify("Warning", "Flexer V3 is already loaded")
end

if game.PlaceId ~= PLACE_ID then
    return notify("Error", "Unsupported game")
end

if not getconnections then
    return notify("Error", "Executor missing getconnections")
end

if not getupvalue then
    return notify("Error", "Executor missing getupvalue")
end

if not getgc then
    return notify("Error", "Executor missing getgc")
end

if not hookfunction then
    return notify("Error", "Executor missing hookfunction")
end

-- Configuration
local Config = {
    enabled        = false,
    value          = 60,
    realistic      = false,
    realisticRange = 10,
    copy           = false,
    copyTarget     = nil :: string?,
    hide           = false,
}

local alertActive = false
local hideAlertFn: (() -> ())? = nil

local isForcedLow = false
local savedConfig: {
    enabled: boolean,
    copy: boolean,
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
    if UI.copyToggle      then UI.copyToggle:Set(Config.copy) end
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
            copy           = Config.copy,
            value          = Config.value,
            realistic      = Config.realistic,
            realisticRange = Config.realisticRange,
        }
    end

    Config.enabled        = true
    Config.copy           = false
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
        Config.copy           = savedConfig.copy
        Config.value          = savedConfig.value
        Config.realistic      = savedConfig.realistic
        Config.realisticRange = savedConfig.realisticRange
        savedConfig = nil
    end

    syncUI()
    hideBigAlert()
end

-- Anti-Crash / Function Hooks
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

local fpsUpvalueTable = findFpsTable()
if not fpsUpvalueTable then
    return notify("Error", "Could not locate FPS upvalue table")
end

local function getTargetFPS(): number
    if Config.hide then return NAN end 

    if Config.copy and Config.copyTarget then
        local target = Players:FindFirstChild(Config.copyTarget)
        local val = readPlayerFPS(target)
        if val then
            return math.clamp(val, MIN_FPS, MAX_FPS)
        end
    end

    local base = math.clamp(Config.value, MIN_FPS, MAX_FPS)
    if Config.realistic then
        local range = math.max(0, Config.realisticRange)
        base -= math.random(0, range)
    end

    return math.clamp(base, MIN_FPS, MAX_FPS)
end

RunService.PostSimulation:Connect(function()
    if Config.enabled or Config.hide or Config.copy then
        fpsUpvalueTable.est = getTargetFPS()
    end
end)

-- UI
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

local Window = Rayfield:CreateWindow({
    Name = "Flexer V3",
    LoadingTitle = "Flexer V3",
    LoadingSubtitle = "by .void__",
    ConfigurationSaving = { Enabled = false },
    KeySystem = false,
})

do
    local tab = Window:CreateTab("FPS Modifier", "gauge")

    UI.enabledToggle = tab:CreateToggle({
        Name = "Enable FPS Spoof",
        CurrentValue = Config.enabled,
        Callback = function(state)
            Config.enabled = state
        end,
    })

    UI.fpsInput = tab:CreateInput({
        Name = "Target FPS",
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

do
    local tab = Window:CreateTab("FPS Copier", "users")

    UI.copyToggle = tab:CreateToggle({
        Name = "Copy Player FPS",
        CurrentValue = Config.copy,
        Callback = function(state)
            Config.copy = state
        end,
    })

    local dropdown = tab:CreateDropdown({
        Name = "Target Player",
        Options = getPlayerNames(),
        CurrentOption = {},
        MultipleOptions = false,
        Callback = function(options)
            Config.copyTarget = options[1]
        end,
    })

    local function refreshPlayers()
        task.defer(function()
            dropdown:Refresh(getPlayerNames())
        end)
    end

    Players.PlayerAdded:Connect(refreshPlayers)
    Players.PlayerRemoving:Connect(refreshPlayers)
end

do
    local tab = Window:CreateTab("Misc", "settings")

    tab:CreateButton({
        Name = "Rejoin Server",
        Callback = function()
            local lp = Players.LocalPlayer
            if #Players:GetPlayers() <= 1 then
                lp:Kick("\nRejoining...")
                task.wait()
                TeleportService:Teleport(game.PlaceId, lp)
            else
                TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, lp)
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
    Image = 18911834990,
})
