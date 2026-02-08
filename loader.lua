-- starscripts loader v1.0.0

--------------------------------------------------------------------------------
-- CONFIG
--------------------------------------------------------------------------------

local REPO_OWNER     = "azureblueday"
local REPO_NAME      = "universalloader"
local REPO_BRANCH    = "main"
local SCRIPTS_PATH   = "scripts"
local INDEX_FILE     = "index.json"
local CHANGELOG_FILE = "CHANGELOG.md"

local RAW_BASE = string.format(
    "https://raw.githubusercontent.com/%s/%s/%s",
    REPO_OWNER, REPO_NAME, REPO_BRANCH
)
local API_BASE = string.format(
    "https://api.github.com/repos/%s/%s/contents",
    REPO_OWNER, REPO_NAME
)

local LOADER_VERSION = "1.0.0"
local CACHE_FOLDER   = "starscripts_cache"

--------------------------------------------------------------------------------
-- THEME PRESETS
--------------------------------------------------------------------------------

local ThemePresets = {
    Midnight = {
        Background   = Color3.fromRGB(8, 8, 12),
        Surface      = Color3.fromRGB(14, 14, 20),
        SurfaceHover = Color3.fromRGB(20, 20, 28),
        SurfaceActive= Color3.fromRGB(24, 24, 34),
        Panel        = Color3.fromRGB(12, 12, 18),
        Border       = Color3.fromRGB(30, 30, 42),
        Text         = Color3.fromRGB(210, 210, 220),
        TextMuted    = Color3.fromRGB(120, 120, 140),
        TextDim      = Color3.fromRGB(70, 70, 88),
        Accent       = Color3.fromRGB(90, 100, 180),
        AccentHover  = Color3.fromRGB(110, 120, 200),
        AccentDim    = Color3.fromRGB(45, 50, 100),
        Success      = Color3.fromRGB(60, 170, 100),
        Error        = Color3.fromRGB(190, 60, 60),
        Warning      = Color3.fromRGB(200, 160, 50),
    },
    Abyss = {
        Background   = Color3.fromRGB(4, 4, 8),
        Surface      = Color3.fromRGB(10, 10, 16),
        SurfaceHover = Color3.fromRGB(16, 16, 24),
        SurfaceActive= Color3.fromRGB(20, 20, 30),
        Panel        = Color3.fromRGB(8, 8, 14),
        Border       = Color3.fromRGB(24, 24, 36),
        Text         = Color3.fromRGB(200, 200, 214),
        TextMuted    = Color3.fromRGB(100, 100, 124),
        TextDim      = Color3.fromRGB(56, 56, 74),
        Accent       = Color3.fromRGB(70, 90, 200),
        AccentHover  = Color3.fromRGB(90, 110, 220),
        AccentDim    = Color3.fromRGB(35, 45, 110),
        Success      = Color3.fromRGB(50, 160, 90),
        Error        = Color3.fromRGB(180, 50, 50),
        Warning      = Color3.fromRGB(190, 150, 40),
    },
    Void = {
        Background   = Color3.fromRGB(2, 2, 4),
        Surface      = Color3.fromRGB(8, 8, 12),
        SurfaceHover = Color3.fromRGB(14, 14, 20),
        SurfaceActive= Color3.fromRGB(18, 18, 26),
        Panel        = Color3.fromRGB(6, 6, 10),
        Border       = Color3.fromRGB(20, 20, 32),
        Text         = Color3.fromRGB(195, 195, 210),
        TextMuted    = Color3.fromRGB(90, 90, 112),
        TextDim      = Color3.fromRGB(50, 50, 66),
        Accent       = Color3.fromRGB(130, 80, 200),
        AccentHover  = Color3.fromRGB(150, 100, 220),
        AccentDim    = Color3.fromRGB(65, 40, 110),
        Success      = Color3.fromRGB(50, 160, 90),
        Error        = Color3.fromRGB(180, 50, 50),
        Warning      = Color3.fromRGB(190, 150, 40),
    },
    Blood = {
        Background   = Color3.fromRGB(6, 4, 4),
        Surface      = Color3.fromRGB(12, 8, 8),
        SurfaceHover = Color3.fromRGB(20, 12, 12),
        SurfaceActive= Color3.fromRGB(26, 16, 16),
        Panel        = Color3.fromRGB(10, 6, 6),
        Border       = Color3.fromRGB(36, 20, 20),
        Text         = Color3.fromRGB(210, 200, 200),
        TextMuted    = Color3.fromRGB(130, 100, 100),
        TextDim      = Color3.fromRGB(80, 56, 56),
        Accent       = Color3.fromRGB(200, 50, 60),
        AccentHover  = Color3.fromRGB(220, 70, 80),
        AccentDim    = Color3.fromRGB(110, 25, 30),
        Success      = Color3.fromRGB(60, 170, 100),
        Error        = Color3.fromRGB(200, 40, 40),
        Warning      = Color3.fromRGB(200, 150, 40),
    },
}

-- Active theme (defaults to Midnight, loaded from settings later)
local Theme = {}
local CurrentThemeName = "Midnight"

local function applyTheme(name)
    local preset = ThemePresets[name]
    if not preset then return end
    CurrentThemeName = name
    for k, v in pairs(preset) do
        Theme[k] = v
    end
    Theme.CornerRadius   = UDim.new(0, 4)
    Theme.CornerRadiusLg = UDim.new(0, 6)
    Theme.Font           = Enum.Font.Code
    Theme.FontBold       = Enum.Font.Code
end

applyTheme("Midnight")

--------------------------------------------------------------------------------
-- SERVICES
--------------------------------------------------------------------------------

local Players          = game:GetService("Players")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService      = game:GetService("HttpService")
local RunService       = game:GetService("RunService")
local CoreGui          = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Camera      = workspace.CurrentCamera

local Settings = {
    AutoUpdate   = true,
    CacheLocally = true,
    ThemeName    = "Midnight",
}

local ScriptCache   = {}
local ScriptList    = {}
local ChangelogText = ""
local RepoOnline    = false

--------------------------------------------------------------------------------
-- HTTP WRAPPER
--------------------------------------------------------------------------------

local httpRequest = (function()
    if syn and syn.request then return syn.request end
    if http_request then return http_request end
    if request then return request end
    if fluxus and fluxus.request then return fluxus.request end
    if http and http.request then return http.request end
    return nil
end)()

local function HttpGet(url, retries)
    retries = retries or 3
    for attempt = 1, retries do
        local ok, result = pcall(function()
            if httpRequest then
                local response = httpRequest({
                    Url = url,
                    Method = "GET",
                    Headers = {
                        ["User-Agent"] = "StarScripts/" .. LOADER_VERSION,
                        ["Accept"] = "application/vnd.github.v3+json",
                    },
                })
                if response.StatusCode == 200 then
                    return response.Body
                else
                    error("HTTP " .. tostring(response.StatusCode))
                end
            else
                return game:HttpGet(url, true)
            end
        end)
        if ok and result then
            return result
        end
        if attempt < retries then
            task.wait(0.5 * attempt)
        end
    end
    return nil
end

local function HttpGetJSON(url, retries)
    local body = HttpGet(url, retries)
    if not body then return nil end
    local ok, data = pcall(HttpService.JSONDecode, HttpService, body)
    if ok then return data end
    return nil
end

--------------------------------------------------------------------------------
-- FILE SYSTEM
--------------------------------------------------------------------------------

local FS = {}

function FS.supported()
    return writefile ~= nil and readfile ~= nil and isfile ~= nil
end

function FS.ensureFolder(path)
    if makefolder and not isfolder(path) then
        pcall(makefolder, path)
    end
end

function FS.write(path, content)
    if writefile then pcall(writefile, path, content) end
end

function FS.read(path)
    if readfile and isfile and isfile(path) then
        local ok, data = pcall(readfile, path)
        if ok then return data end
    end
    return nil
end

function FS.exists(path)
    if isfile then return isfile(path) end
    return false
end

function FS.delete(path)
    if delfile then pcall(delfile, path) end
end

function FS.listFiles(path)
    if listfiles then
        local ok, files = pcall(listfiles, path)
        if ok then return files end
    end
    return {}
end

--------------------------------------------------------------------------------
-- CACHE MANAGER
--------------------------------------------------------------------------------

local CacheManager = {}

function CacheManager.init()
    if FS.supported() and Settings.CacheLocally then
        FS.ensureFolder(CACHE_FOLDER)
        FS.ensureFolder(CACHE_FOLDER .. "/scripts")
        FS.ensureFolder(CACHE_FOLDER .. "/configs")
    end
end

function CacheManager.cacheScript(name, code)
    if FS.supported() and Settings.CacheLocally then
        FS.write(CACHE_FOLDER .. "/scripts/" .. name .. ".lua", code)
    end
    ScriptCache[name] = code
end

function CacheManager.getScript(name)
    if ScriptCache[name] then return ScriptCache[name] end
    if FS.supported() and Settings.CacheLocally then
        local data = FS.read(CACHE_FOLDER .. "/scripts/" .. name .. ".lua")
        if data then
            ScriptCache[name] = data
            return data
        end
    end
    return nil
end

function CacheManager.cacheConfig(name, configData)
    if FS.supported() and Settings.CacheLocally then
        local json = HttpService:JSONEncode(configData)
        FS.write(CACHE_FOLDER .. "/configs/" .. name .. ".json", json)
    end
end

function CacheManager.getConfig(name)
    if FS.supported() and Settings.CacheLocally then
        local data = FS.read(CACHE_FOLDER .. "/configs/" .. name .. ".json")
        if data then
            local ok, parsed = pcall(HttpService.JSONDecode, HttpService, data)
            if ok then return parsed end
        end
    end
    return nil
end

function CacheManager.clearAll()
    if FS.supported() then
        for _, f in ipairs(FS.listFiles(CACHE_FOLDER .. "/scripts")) do FS.delete(f) end
        for _, f in ipairs(FS.listFiles(CACHE_FOLDER .. "/configs")) do FS.delete(f) end
    end
    ScriptCache = {}
end

function CacheManager.saveSettings()
    if FS.supported() then
        FS.ensureFolder(CACHE_FOLDER)
        FS.write(CACHE_FOLDER .. "/settings.json", HttpService:JSONEncode(Settings))
    end
end

function CacheManager.loadSettings()
    if FS.supported() then
        local data = FS.read(CACHE_FOLDER .. "/settings.json")
        if data then
            local ok, parsed = pcall(HttpService.JSONDecode, HttpService, data)
            if ok and type(parsed) == "table" then
                for k, v in pairs(parsed) do Settings[k] = v end
            end
        end
    end
    if ThemePresets[Settings.ThemeName] then
        applyTheme(Settings.ThemeName)
    end
end

--------------------------------------------------------------------------------
-- REPO FETCHER
--------------------------------------------------------------------------------

local RepoFetcher = {}

function RepoFetcher.fetchIndex()
    local data = HttpGetJSON(RAW_BASE .. "/" .. INDEX_FILE, 2)
    if data and type(data) == "table" and #data > 0 then return data end
    return nil
end

function RepoFetcher.discoverScripts()
    local data = HttpGetJSON(API_BASE .. "/" .. SCRIPTS_PATH .. "?ref=" .. REPO_BRANCH, 2)
    if not data or type(data) ~= "table" then return nil end
    local discovered = {}
    for _, item in ipairs(data) do
        if item.type == "dir" then
            table.insert(discovered, {
                name = item.name,
                folder = item.name,
                description = "",
                tags = {},
                category = "Uncategorized",
            })
        end
    end
    return #discovered > 0 and discovered or nil
end

function RepoFetcher.fetchConfig(folderName)
    local data = HttpGetJSON(RAW_BASE .. "/" .. SCRIPTS_PATH .. "/" .. folderName .. "/config.json", 1)
    if data then return data end

    local body = HttpGet(RAW_BASE .. "/" .. SCRIPTS_PATH .. "/" .. folderName .. "/config.lua", 1)
    if body then
        local config = {}
        local ok = pcall(function()
            config.name        = body:match('name%s*=%s*"(.-)"') or folderName
            config.description = body:match('description%s*=%s*"(.-)"') or ""
            config.author      = body:match('author%s*=%s*"(.-)"') or "Unknown"
            config.version     = body:match('version%s*=%s*"(.-)"') or "1.0"
            config.category    = body:match('category%s*=%s*"(.-)"') or "Uncategorized"
            config.entrypoint  = body:match('entrypoint%s*=%s*"(.-)"') or "script.lua"
            local tagsStr = body:match('tags%s*=%s*{(.-)}')
            config.tags = {}
            if tagsStr then
                for tag in tagsStr:gmatch('"(.-)"') do table.insert(config.tags, tag) end
            end
        end)
        if ok then return config end
    end
    return nil
end

function RepoFetcher.fetchScriptCode(folderName, entrypoint)
    entrypoint = entrypoint or "script.lua"
    return HttpGet(RAW_BASE .. "/" .. SCRIPTS_PATH .. "/" .. folderName .. "/" .. entrypoint, 2)
end

function RepoFetcher.fetchChangelog()
    local body = HttpGet(RAW_BASE .. "/" .. CHANGELOG_FILE, 1)
    if body then return body end
    return HttpGet(RAW_BASE .. "/changelog.txt", 1)
end

function RepoFetcher.loadAllScripts()
    local index = RepoFetcher.fetchIndex()
    if not index then index = RepoFetcher.discoverScripts() end
    if not index then
        RepoOnline = false
        return {}
    end

    RepoOnline = true
    local scripts = {}
    for _, entry in ipairs(index) do
        local folder = entry.folder or entry.name
        local config = RepoFetcher.fetchConfig(folder)
        local s = {
            name        = (config and config.name) or entry.name or folder,
            folder      = folder,
            description = (config and config.description) or entry.description or "",
            tags        = (config and config.tags) or entry.tags or {},
            author      = (config and config.author) or entry.author or "Unknown",
            version     = (config and config.version) or entry.version or "1.0",
            category    = (config and config.category) or entry.category or "Uncategorized",
            entrypoint  = (config and config.entrypoint) or entry.entrypoint or "script.lua",
            lastUpdate  = entry.lastUpdate or (config and config.lastUpdate) or "",
            enabled     = true,
        }
        if config then CacheManager.cacheConfig(folder, config) end
        table.insert(scripts, s)
    end

    ChangelogText = RepoFetcher.fetchChangelog() or "No changelog available."
    return scripts
end

--------------------------------------------------------------------------------
-- UI SETUP
--------------------------------------------------------------------------------

if CoreGui:FindFirstChild("StarScripts") then
    CoreGui:FindFirstChild("StarScripts"):Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "StarScripts"
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true

pcall(function() ScreenGui.Parent = CoreGui end)
if not ScreenGui.Parent then
    ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

-- viewport scaling
local ViewportSize = Camera.ViewportSize
local IsMobile = ViewportSize.X < 800
local Scale = IsMobile and 0.78 or 1.0

local WINDOW_WIDTH      = math.floor(680 * Scale)
local WINDOW_HEIGHT     = math.floor(480 * Scale)
local SIDEBAR_WIDTH     = math.floor(IsMobile and 110 or 140 * Scale)
local TOPBAR_HEIGHT     = math.floor(36 * Scale)
local SEARCHBAR_HEIGHT  = math.floor(32 * Scale)
local CARD_HEIGHT       = math.floor(72 * Scale)
local FONT_SIZE_NORMAL  = math.floor(13 * Scale)
local FONT_SIZE_SMALL   = math.floor(11 * Scale)
local FONT_SIZE_TITLE   = math.floor(14 * Scale)
local FONT_SIZE_HEADER  = math.floor(16 * Scale)
local FONT_SIZE_LOADING = math.floor(22 * Scale)

-- helpers
local function tween(inst, props, dur, style)
    dur = dur or 0.2
    style = style or Enum.EasingStyle.Quad
    TweenService:Create(inst, TweenInfo.new(dur, style, Enum.EasingDirection.Out), props):Play()
end

local function addCorner(p, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = r or Theme.CornerRadius
    c.Parent = p
    return c
end

local function addStroke(p, col, th)
    local s = Instance.new("UIStroke")
    s.Color = col or Theme.Border
    s.Thickness = th or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = p
    return s
end

local function addPadding(p, t, b, l, r)
    local pad = Instance.new("UIPadding")
    pad.PaddingTop    = UDim.new(0, t or 6)
    pad.PaddingBottom = UDim.new(0, b or 6)
    pad.PaddingLeft   = UDim.new(0, l or 8)
    pad.PaddingRight  = UDim.new(0, r or 8)
    pad.Parent = p
    return pad
end

--------------------------------------------------------------------------------
-- LOADING SCREEN
--------------------------------------------------------------------------------

local LoadScreen = Instance.new("Frame")
LoadScreen.Name = "LoadScreen"
LoadScreen.Size = UDim2.new(1, 0, 1, 0)
LoadScreen.BackgroundColor3 = Color3.fromRGB(4, 4, 8)
LoadScreen.BorderSizePixel = 0
LoadScreen.ZIndex = 100
LoadScreen.Parent = ScreenGui

local loadTitle = Instance.new("TextLabel")
loadTitle.Size = UDim2.new(1, 0, 0, 40)
loadTitle.Position = UDim2.new(0, 0, 0.38, 0)
loadTitle.BackgroundTransparency = 1
loadTitle.Text = "STARSCRIPTS"
loadTitle.TextColor3 = Color3.fromRGB(200, 200, 216)
loadTitle.Font = Enum.Font.Code
loadTitle.TextSize = FONT_SIZE_LOADING + 6
loadTitle.ZIndex = 101
loadTitle.Parent = LoadScreen

local loadSub = Instance.new("TextLabel")
loadSub.Size = UDim2.new(1, 0, 0, 20)
loadSub.Position = UDim2.new(0, 0, 0.38, 40)
loadSub.BackgroundTransparency = 1
loadSub.Text = "loading..."
loadSub.TextColor3 = Color3.fromRGB(80, 80, 100)
loadSub.Font = Enum.Font.Code
loadSub.TextSize = FONT_SIZE_SMALL
loadSub.ZIndex = 101
loadSub.Parent = LoadScreen

-- progress bar
local loadBarBg = Instance.new("Frame")
loadBarBg.Size = UDim2.new(0, 200, 0, 3)
loadBarBg.Position = UDim2.new(0.5, -100, 0.38, 68)
loadBarBg.BackgroundColor3 = Color3.fromRGB(20, 20, 30)
loadBarBg.BorderSizePixel = 0
loadBarBg.ZIndex = 101
addCorner(loadBarBg, UDim.new(0, 2))
loadBarBg.Parent = LoadScreen

local loadBarFill = Instance.new("Frame")
loadBarFill.Size = UDim2.new(0, 0, 1, 0)
loadBarFill.BackgroundColor3 = Color3.fromRGB(90, 100, 180)
loadBarFill.BorderSizePixel = 0
loadBarFill.ZIndex = 102
addCorner(loadBarFill, UDim.new(0, 2))
loadBarFill.Parent = loadBarBg

local function setLoadProgress(pct, statusText)
    tween(loadBarFill, {Size = UDim2.new(0, 200 * pct, 1, 0)}, 0.3)
    if statusText then loadSub.Text = statusText end
end

local function dismissLoadScreen()
    tween(loadTitle, {TextTransparency = 1}, 0.4)
    tween(loadSub, {TextTransparency = 1}, 0.4)
    tween(loadBarBg, {BackgroundTransparency = 1}, 0.4)
    tween(loadBarFill, {BackgroundTransparency = 1}, 0.4)
    tween(LoadScreen, {BackgroundTransparency = 1}, 0.5)
    task.delay(0.55, function()
        LoadScreen:Destroy()
    end)
end

--------------------------------------------------------------------------------
-- TOAST SYSTEM
--------------------------------------------------------------------------------

local ToastContainer = Instance.new("Frame")
ToastContainer.Name = "Toasts"
ToastContainer.Size = UDim2.new(0, 260, 1, 0)
ToastContainer.Position = UDim2.new(1, -270, 0, 0)
ToastContainer.BackgroundTransparency = 1
ToastContainer.ZIndex = 90
ToastContainer.Parent = ScreenGui

local toastLayout = Instance.new("UIListLayout")
toastLayout.SortOrder = Enum.SortOrder.LayoutOrder
toastLayout.Padding = UDim.new(0, 6)
toastLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
toastLayout.Parent = ToastContainer

local function showToast(message, toastType, duration)
    duration = duration or 3
    local color = Theme.Accent
    if toastType == "success" then color = Theme.Success
    elseif toastType == "error" then color = Theme.Error
    elseif toastType == "warning" then color = Theme.Warning end

    local toast = Instance.new("Frame")
    toast.Size = UDim2.new(0, 250, 0, 34)
    toast.BackgroundColor3 = Theme.Surface
    toast.BackgroundTransparency = 1
    toast.BorderSizePixel = 0
    toast.ZIndex = 91
    addCorner(toast, Theme.CornerRadius)
    addStroke(toast, color, 1)

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(0, 3, 1, -8)
    bar.Position = UDim2.new(0, 4, 0, 4)
    bar.BackgroundColor3 = color
    bar.BackgroundTransparency = 1
    bar.BorderSizePixel = 0
    bar.ZIndex = 92
    addCorner(bar, UDim.new(0, 2))
    bar.Parent = toast

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, -20, 1, 0)
    lbl.Position = UDim2.new(0, 14, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = message
    lbl.TextColor3 = Theme.Text
    lbl.Font = Theme.Font
    lbl.TextSize = FONT_SIZE_SMALL
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextTruncate = Enum.TextTruncate.AtEnd
    lbl.TextTransparency = 1
    lbl.ZIndex = 92
    lbl.Parent = toast

    toast.Parent = ToastContainer
    tween(toast, {BackgroundTransparency = 0.05}, 0.3)
    tween(lbl, {TextTransparency = 0}, 0.3)
    tween(bar, {BackgroundTransparency = 0}, 0.3)

    task.delay(duration, function()
        tween(toast, {BackgroundTransparency = 1}, 0.4)
        tween(lbl, {TextTransparency = 1}, 0.4)
        tween(bar, {BackgroundTransparency = 1}, 0.4)
        task.delay(0.5, function() toast:Destroy() end)
    end)
end

--------------------------------------------------------------------------------
-- MAIN WINDOW (hidden until load screen finishes)
--------------------------------------------------------------------------------

local MainFrame = Instance.new("Frame")
MainFrame.Name = "Main"
MainFrame.Size = UDim2.new(0, WINDOW_WIDTH, 0, WINDOW_HEIGHT)
MainFrame.Position = UDim2.new(0.5, -WINDOW_WIDTH / 2, 0.5, -WINDOW_HEIGHT / 2)
MainFrame.BackgroundColor3 = Theme.Background
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Visible = false
addCorner(MainFrame, Theme.CornerRadiusLg)
addStroke(MainFrame, Theme.Border, 1)
MainFrame.Parent = ScreenGui

local shadow = Instance.new("ImageLabel")
shadow.Name = "Shadow"
shadow.Size = UDim2.new(1, 30, 1, 30)
shadow.Position = UDim2.new(0, -15, 0, -15)
shadow.BackgroundTransparency = 1
shadow.ImageTransparency = 0.5
shadow.Image = "rbxassetid://5554236805"
shadow.ScaleType = Enum.ScaleType.Slice
shadow.SliceCenter = Rect.new(23, 23, 277, 277)
shadow.ZIndex = -1
shadow.Parent = MainFrame

-- dragging
local dragging = false
local dragStart, startPos

MainFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or
       input.UserInputType == Enum.UserInputType.Touch then
        local relY = input.Position.Y - MainFrame.AbsolutePosition.Y
        if relY <= TOPBAR_HEIGHT then
            dragging = true
            dragStart = input.Position
            startPos = MainFrame.Position
        end
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or
                     input.UserInputType == Enum.UserInputType.Touch) then
        local d = input.Position - dragStart
        MainFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                                        startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or
       input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

--------------------------------------------------------------------------------
-- TOP BAR
--------------------------------------------------------------------------------

local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.new(1, 0, 0, TOPBAR_HEIGHT)
TopBar.BackgroundColor3 = Theme.Surface
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local topLine = Instance.new("Frame")
topLine.Size = UDim2.new(1, 0, 0, 1)
topLine.Position = UDim2.new(0, 0, 1, -1)
topLine.BackgroundColor3 = Theme.Border
topLine.BorderSizePixel = 0
topLine.Parent = TopBar

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(0, 130, 1, 0)
TitleLabel.Position = UDim2.new(0, 12, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "starscripts"
TitleLabel.TextColor3 = Theme.Text
TitleLabel.Font = Theme.FontBold
TitleLabel.TextSize = FONT_SIZE_HEADER
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = TopBar

local VersionBadge = Instance.new("TextLabel")
VersionBadge.Size = UDim2.new(0, 36, 0, 14)
VersionBadge.Position = UDim2.new(0, 108, 0.5, -7)
VersionBadge.BackgroundColor3 = Theme.AccentDim
VersionBadge.BackgroundTransparency = 0.4
VersionBadge.BorderSizePixel = 0
VersionBadge.Text = "v" .. LOADER_VERSION
VersionBadge.TextColor3 = Theme.Accent
VersionBadge.Font = Theme.Font
VersionBadge.TextSize = FONT_SIZE_SMALL - 2
addCorner(VersionBadge, UDim.new(0, 3))
VersionBadge.Parent = TopBar

local StatusPill = Instance.new("TextLabel")
StatusPill.Name = "StatusPill"
StatusPill.Size = UDim2.new(0, 62, 0, 16)
StatusPill.Position = UDim2.new(0, 150, 0.5, -8)
StatusPill.BackgroundColor3 = Theme.AccentDim
StatusPill.BackgroundTransparency = 0.5
StatusPill.BorderSizePixel = 0
StatusPill.Text = "      ..."
StatusPill.TextColor3 = Theme.TextMuted
StatusPill.Font = Theme.Font
StatusPill.TextSize = FONT_SIZE_SMALL - 2
StatusPill.TextXAlignment = Enum.TextXAlignment.Left
addCorner(StatusPill, UDim.new(0, 8))
StatusPill.Parent = TopBar

local statusDot = Instance.new("Frame")
statusDot.Size = UDim2.new(0, 5, 0, 5)
statusDot.Position = UDim2.new(0, 5, 0.5, -2)
statusDot.BackgroundColor3 = Theme.Warning
statusDot.BorderSizePixel = 0
addCorner(statusDot, UDim.new(1, 0))
statusDot.Parent = StatusPill

local function updateStatus(online)
    if online then
        StatusPill.Text = "      online"
        statusDot.BackgroundColor3 = Theme.Success
        StatusPill.TextColor3 = Theme.Success
    else
        StatusPill.Text = "      offline"
        statusDot.BackgroundColor3 = Theme.Error
        StatusPill.TextColor3 = Theme.Error
    end
end

-- close
local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, TOPBAR_HEIGHT, 0, TOPBAR_HEIGHT)
CloseBtn.Position = UDim2.new(1, -TOPBAR_HEIGHT, 0, 0)
CloseBtn.BackgroundTransparency = 1
CloseBtn.Text = "x"
CloseBtn.TextColor3 = Theme.TextMuted
CloseBtn.Font = Theme.Font
CloseBtn.TextSize = 16
CloseBtn.BorderSizePixel = 0
CloseBtn.Parent = TopBar

CloseBtn.MouseEnter:Connect(function() tween(CloseBtn, {TextColor3 = Theme.Error}, 0.15) end)
CloseBtn.MouseLeave:Connect(function() tween(CloseBtn, {TextColor3 = Theme.TextMuted}, 0.15) end)
CloseBtn.MouseButton1Click:Connect(function()
    CacheManager.saveSettings()
    tween(MainFrame, {Size = UDim2.new(0, WINDOW_WIDTH, 0, 0)}, 0.3, Enum.EasingStyle.Back)
    task.delay(0.35, function() ScreenGui:Destroy() end)
end)

-- minimize
local MinBtn = Instance.new("TextButton")
MinBtn.Size = UDim2.new(0, TOPBAR_HEIGHT, 0, TOPBAR_HEIGHT)
MinBtn.Position = UDim2.new(1, -TOPBAR_HEIGHT * 2, 0, 0)
MinBtn.BackgroundTransparency = 1
MinBtn.Text = "-"
MinBtn.TextColor3 = Theme.TextMuted
MinBtn.Font = Theme.Font
MinBtn.TextSize = 16
MinBtn.BorderSizePixel = 0
MinBtn.Parent = TopBar

local minimized = false

MinBtn.MouseEnter:Connect(function() tween(MinBtn, {TextColor3 = Theme.Warning}, 0.15) end)
MinBtn.MouseLeave:Connect(function() tween(MinBtn, {TextColor3 = Theme.TextMuted}, 0.15) end)

-- mobile toggle button
local MobileToggle = Instance.new("TextButton")
MobileToggle.Size = UDim2.new(0, 44, 0, 44)
MobileToggle.Position = UDim2.new(1, -54, 1, -54)
MobileToggle.BackgroundColor3 = Theme.Accent
MobileToggle.BackgroundTransparency = 0.1
MobileToggle.Text = "S"
MobileToggle.TextColor3 = Theme.Text
MobileToggle.Font = Theme.FontBold
MobileToggle.TextSize = 18
MobileToggle.BorderSizePixel = 0
MobileToggle.Visible = false
MobileToggle.ZIndex = 50
addCorner(MobileToggle, UDim.new(1, 0))
addStroke(MobileToggle, Theme.AccentDim, 2)
MobileToggle.Parent = ScreenGui

MobileToggle.MouseButton1Click:Connect(function()
    MainFrame.Visible = true
    MobileToggle.Visible = false
    minimized = false
    tween(MainFrame, {Size = UDim2.new(0, WINDOW_WIDTH, 0, WINDOW_HEIGHT)}, 0.3)
end)

MinBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    if minimized then
        tween(MainFrame, {Size = UDim2.new(0, WINDOW_WIDTH, 0, TOPBAR_HEIGHT)}, 0.25)
        if IsMobile then
            task.delay(0.3, function()
                MainFrame.Visible = false
                MobileToggle.Visible = true
            end)
        end
    else
        tween(MainFrame, {Size = UDim2.new(0, WINDOW_WIDTH, 0, WINDOW_HEIGHT)}, 0.25)
    end
end)

--------------------------------------------------------------------------------
-- SIDEBAR
--------------------------------------------------------------------------------

local Sidebar = Instance.new("Frame")
Sidebar.Name = "Sidebar"
Sidebar.Size = UDim2.new(0, SIDEBAR_WIDTH, 1, -TOPBAR_HEIGHT)
Sidebar.Position = UDim2.new(0, 0, 0, TOPBAR_HEIGHT)
Sidebar.BackgroundColor3 = Theme.Surface
Sidebar.BorderSizePixel = 0
Sidebar.Parent = MainFrame

local sidebarLine = Instance.new("Frame")
sidebarLine.Size = UDim2.new(0, 1, 1, 0)
sidebarLine.Position = UDim2.new(1, -1, 0, 0)
sidebarLine.BackgroundColor3 = Theme.Border
sidebarLine.BorderSizePixel = 0
sidebarLine.Parent = Sidebar

local sidebarLayout = Instance.new("UIListLayout")
sidebarLayout.SortOrder = Enum.SortOrder.LayoutOrder
sidebarLayout.Padding = UDim.new(0, 2)
sidebarLayout.Parent = Sidebar

addPadding(Sidebar, 8, 8, 6, 6)

local ActiveTab = "Scripts"
local TabButtons = {}
local TabPanels = {}

local TabDefs = {
    {name = "Scripts",   icon = ">", order = 1},
    {name = "Changelog", icon = "~", order = 2},
    {name = "Settings",  icon = "*", order = 3},
    {name = "Theme",     icon = "#", order = 4},
}

local function switchTab(tabName)
    ActiveTab = tabName
    for name, btn in pairs(TabButtons) do
        local active = name == tabName
        tween(btn, {
            BackgroundColor3 = active and Theme.AccentDim or Color3.fromRGB(0, 0, 0),
            BackgroundTransparency = active and 0.5 or 1,
        }, 0.2)
        local l = btn:FindFirstChild("Label")
        if l then tween(l, {TextColor3 = active and Theme.Text or Theme.TextMuted}, 0.2) end
        local ind = btn:FindFirstChild("Indicator")
        if ind then tween(ind, {BackgroundTransparency = active and 0 or 1}, 0.2) end
    end
    for name, panel in pairs(TabPanels) do
        panel.Visible = name == tabName
    end
end

for _, def in ipairs(TabDefs) do
    local btn = Instance.new("TextButton")
    btn.Name = "Tab_" .. def.name
    btn.Size = UDim2.new(1, 0, 0, 28)
    btn.BackgroundColor3 = Theme.AccentDim
    btn.BackgroundTransparency = def.name == "Scripts" and 0.5 or 1
    btn.BorderSizePixel = 0
    btn.Text = ""
    btn.LayoutOrder = def.order
    btn.AutoButtonColor = false
    addCorner(btn, Theme.CornerRadius)
    btn.Parent = Sidebar

    local indicator = Instance.new("Frame")
    indicator.Name = "Indicator"
    indicator.Size = UDim2.new(0, 3, 0.6, 0)
    indicator.Position = UDim2.new(0, 0, 0.2, 0)
    indicator.BackgroundColor3 = Theme.Accent
    indicator.BackgroundTransparency = def.name == "Scripts" and 0 or 1
    indicator.BorderSizePixel = 0
    addCorner(indicator, UDim.new(0, 2))
    indicator.Parent = btn

    local icon = Instance.new("TextLabel")
    icon.Size = UDim2.new(0, 16, 1, 0)
    icon.Position = UDim2.new(0, 8, 0, 0)
    icon.BackgroundTransparency = 1
    icon.Text = def.icon
    icon.TextColor3 = Theme.Accent
    icon.Font = Theme.Font
    icon.TextSize = FONT_SIZE_SMALL
    icon.TextXAlignment = Enum.TextXAlignment.Left
    icon.Parent = btn

    local label = Instance.new("TextLabel")
    label.Name = "Label"
    label.Size = UDim2.new(1, -28, 1, 0)
    label.Position = UDim2.new(0, 26, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = def.name
    label.TextColor3 = def.name == "Scripts" and Theme.Text or Theme.TextMuted
    label.Font = Theme.Font
    label.TextSize = FONT_SIZE_SMALL
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = btn

    btn.MouseEnter:Connect(function()
        if ActiveTab ~= def.name then tween(btn, {BackgroundTransparency = 0.7}, 0.15) end
    end)
    btn.MouseLeave:Connect(function()
        if ActiveTab ~= def.name then tween(btn, {BackgroundTransparency = 1}, 0.15) end
    end)
    btn.MouseButton1Click:Connect(function() switchTab(def.name) end)

    TabButtons[def.name] = btn
end

--------------------------------------------------------------------------------
-- CONTENT AREA
--------------------------------------------------------------------------------

local ContentArea = Instance.new("Frame")
ContentArea.Name = "Content"
ContentArea.Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, -TOPBAR_HEIGHT)
ContentArea.Position = UDim2.new(0, SIDEBAR_WIDTH, 0, TOPBAR_HEIGHT)
ContentArea.BackgroundColor3 = Theme.Background
ContentArea.BorderSizePixel = 0
ContentArea.ClipsDescendants = true
ContentArea.Parent = MainFrame

--------------------------------------------------------------------------------
-- SCRIPTS TAB
--------------------------------------------------------------------------------

local ScriptsPanel = Instance.new("Frame")
ScriptsPanel.Name = "ScriptsPanel"
ScriptsPanel.Size = UDim2.new(1, 0, 1, 0)
ScriptsPanel.BackgroundTransparency = 1
ScriptsPanel.Parent = ContentArea
TabPanels["Scripts"] = ScriptsPanel

-- search
local SearchContainer = Instance.new("Frame")
SearchContainer.Size = UDim2.new(1, -16, 0, SEARCHBAR_HEIGHT)
SearchContainer.Position = UDim2.new(0, 8, 0, 8)
SearchContainer.BackgroundColor3 = Theme.Surface
SearchContainer.BorderSizePixel = 0
addCorner(SearchContainer, Theme.CornerRadius)
addStroke(SearchContainer, Theme.Border, 1)
SearchContainer.Parent = ScriptsPanel

local SearchIcon = Instance.new("TextLabel")
SearchIcon.Size = UDim2.new(0, 28, 1, 0)
SearchIcon.BackgroundTransparency = 1
SearchIcon.Text = " /"
SearchIcon.TextColor3 = Theme.TextDim
SearchIcon.Font = Theme.Font
SearchIcon.TextSize = FONT_SIZE_NORMAL
SearchIcon.TextXAlignment = Enum.TextXAlignment.Center
SearchIcon.Parent = SearchContainer

local SearchBox = Instance.new("TextBox")
SearchBox.Size = UDim2.new(1, -36, 1, 0)
SearchBox.Position = UDim2.new(0, 28, 0, 0)
SearchBox.BackgroundTransparency = 1
SearchBox.Text = ""
SearchBox.PlaceholderText = "search scripts..."
SearchBox.PlaceholderColor3 = Theme.TextDim
SearchBox.TextColor3 = Theme.Text
SearchBox.Font = Theme.Font
SearchBox.TextSize = FONT_SIZE_NORMAL
SearchBox.TextXAlignment = Enum.TextXAlignment.Left
SearchBox.ClearTextOnFocus = false
SearchBox.Parent = SearchContainer

SearchBox.Focused:Connect(function()
    tween(SearchContainer, {BackgroundColor3 = Theme.SurfaceActive}, 0.15)
    local s = SearchContainer:FindFirstChildWhichIsA("UIStroke")
    if s then tween(s, {Color = Theme.Accent}, 0.15) end
end)
SearchBox.FocusLost:Connect(function()
    tween(SearchContainer, {BackgroundColor3 = Theme.Surface}, 0.15)
    local s = SearchContainer:FindFirstChildWhichIsA("UIStroke")
    if s then tween(s, {Color = Theme.Border}, 0.15) end
end)

-- categories
local CategoryBar = Instance.new("ScrollingFrame")
CategoryBar.Size = UDim2.new(1, -16, 0, 22)
CategoryBar.Position = UDim2.new(0, 8, 0, SEARCHBAR_HEIGHT + 14)
CategoryBar.BackgroundTransparency = 1
CategoryBar.BorderSizePixel = 0
CategoryBar.ScrollBarThickness = 0
CategoryBar.ScrollingDirection = Enum.ScrollingDirection.X
CategoryBar.CanvasSize = UDim2.new(0, 0, 0, 22)
CategoryBar.Parent = ScriptsPanel

local catLayout = Instance.new("UIListLayout")
catLayout.FillDirection = Enum.FillDirection.Horizontal
catLayout.SortOrder = Enum.SortOrder.LayoutOrder
catLayout.Padding = UDim.new(0, 4)
catLayout.Parent = CategoryBar

local ActiveCategory = "All"
local CategoryButtons = {}

local function buildCategoryButtons(categories)
    for _, c in ipairs(CategoryBar:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    CategoryButtons = {}
    local allCats = {"All"}
    local seen = {All = true}
    for _, cat in ipairs(categories) do
        if not seen[cat] then seen[cat] = true; table.insert(allCats, cat) end
    end
    local totalW = 0
    for i, cat in ipairs(allCats) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(0, #cat * 7 + 16, 0, 20)
        b.BackgroundColor3 = cat == ActiveCategory and Theme.Accent or Theme.Surface
        b.BackgroundTransparency = cat == ActiveCategory and 0.3 or 0.2
        b.BorderSizePixel = 0
        b.Text = cat
        b.TextColor3 = cat == ActiveCategory and Theme.Text or Theme.TextMuted
        b.Font = Theme.Font
        b.TextSize = FONT_SIZE_SMALL - 1
        b.LayoutOrder = i
        b.AutoButtonColor = false
        addCorner(b, UDim.new(0, 3))
        b.Parent = CategoryBar
        totalW = totalW + b.Size.X.Offset + 4
        b.MouseButton1Click:Connect(function()
            ActiveCategory = cat
            for cn, cb in pairs(CategoryButtons) do
                local a = cn == cat
                tween(cb, {
                    BackgroundColor3 = a and Theme.Accent or Theme.Surface,
                    BackgroundTransparency = a and 0.3 or 0.2,
                    TextColor3 = a and Theme.Text or Theme.TextMuted,
                }, 0.15)
            end
            filterScripts()
        end)
        CategoryButtons[cat] = b
    end
    CategoryBar.CanvasSize = UDim2.new(0, totalW, 0, 22)
end

-- script list
local ScriptListFrame = Instance.new("ScrollingFrame")
ScriptListFrame.Size = UDim2.new(1, -16, 1, -(SEARCHBAR_HEIGHT + 50))
ScriptListFrame.Position = UDim2.new(0, 8, 0, SEARCHBAR_HEIGHT + 40)
ScriptListFrame.BackgroundTransparency = 1
ScriptListFrame.BorderSizePixel = 0
ScriptListFrame.ScrollBarThickness = 3
ScriptListFrame.ScrollBarImageColor3 = Theme.Accent
ScriptListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
ScriptListFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
ScriptListFrame.Parent = ScriptsPanel

local scriptListLayout = Instance.new("UIListLayout")
scriptListLayout.SortOrder = Enum.SortOrder.LayoutOrder
scriptListLayout.Padding = UDim.new(0, 4)
scriptListLayout.Parent = ScriptListFrame

local EmptyLabel = Instance.new("TextLabel")
EmptyLabel.Size = UDim2.new(1, 0, 0, 60)
EmptyLabel.BackgroundTransparency = 1
EmptyLabel.Text = "loading scripts..."
EmptyLabel.TextColor3 = Theme.TextDim
EmptyLabel.Font = Theme.Font
EmptyLabel.TextSize = FONT_SIZE_NORMAL
EmptyLabel.Parent = ScriptListFrame

-- config overlay
local ConfigOverlay = Instance.new("Frame")
ConfigOverlay.Size = UDim2.new(1, 0, 1, 0)
ConfigOverlay.BackgroundColor3 = Theme.Background
ConfigOverlay.BackgroundTransparency = 0.3
ConfigOverlay.Visible = false
ConfigOverlay.ZIndex = 10
ConfigOverlay.Parent = ContentArea

local ConfigPanel = Instance.new("Frame")
ConfigPanel.Size = UDim2.new(0, 280, 0, 260)
ConfigPanel.Position = UDim2.new(0.5, -140, 0.5, -130)
ConfigPanel.BackgroundColor3 = Theme.Panel
ConfigPanel.BorderSizePixel = 0
ConfigPanel.ZIndex = 11
addCorner(ConfigPanel, Theme.CornerRadiusLg)
addStroke(ConfigPanel, Theme.Accent, 1)
ConfigPanel.Parent = ConfigOverlay

local cfgTitle = Instance.new("TextLabel")
cfgTitle.Size = UDim2.new(1, -40, 0, 28)
cfgTitle.Position = UDim2.new(0, 12, 0, 6)
cfgTitle.BackgroundTransparency = 1
cfgTitle.Text = "Config"
cfgTitle.TextColor3 = Theme.Text
cfgTitle.Font = Theme.FontBold
cfgTitle.TextSize = FONT_SIZE_TITLE
cfgTitle.TextXAlignment = Enum.TextXAlignment.Left
cfgTitle.ZIndex = 12
cfgTitle.Parent = ConfigPanel

local cfgClose = Instance.new("TextButton")
cfgClose.Size = UDim2.new(0, 26, 0, 26)
cfgClose.Position = UDim2.new(1, -30, 0, 4)
cfgClose.BackgroundTransparency = 1
cfgClose.Text = "x"
cfgClose.TextColor3 = Theme.TextMuted
cfgClose.Font = Theme.Font
cfgClose.TextSize = 14
cfgClose.ZIndex = 12
cfgClose.Parent = ConfigPanel
cfgClose.MouseButton1Click:Connect(function() ConfigOverlay.Visible = false end)

local cfgScroll = Instance.new("ScrollingFrame")
cfgScroll.Size = UDim2.new(1, -16, 1, -40)
cfgScroll.Position = UDim2.new(0, 8, 0, 36)
cfgScroll.BackgroundTransparency = 1
cfgScroll.BorderSizePixel = 0
cfgScroll.ScrollBarThickness = 2
cfgScroll.ScrollBarImageColor3 = Theme.Accent
cfgScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
cfgScroll.ZIndex = 12
cfgScroll.Parent = ConfigPanel

local cfgLayout = Instance.new("UIListLayout")
cfgLayout.Padding = UDim.new(0, 3)
cfgLayout.SortOrder = Enum.SortOrder.LayoutOrder
cfgLayout.Parent = cfgScroll

local function showConfigPanel(name, config)
    cfgTitle.Text = name
    for _, c in ipairs(cfgScroll:GetChildren()) do
        if c:IsA("TextLabel") then c:Destroy() end
    end
    local ord = 0
    for k, v in pairs(config) do
        ord = ord + 1
        local f = Instance.new("TextLabel")
        f.Size = UDim2.new(1, 0, 0, 16)
        f.BackgroundTransparency = 1
        f.RichText = true
        local val = type(v) == "table" and HttpService:JSONEncode(v) or tostring(v)
        f.Text = string.format('<font color="#%s">%s:</font> <font color="#%s">%s</font>',
            "6666780", k, "C8C8D4", val)
        f.TextColor3 = Theme.Text
        f.Font = Theme.Font
        f.TextSize = FONT_SIZE_SMALL
        f.TextXAlignment = Enum.TextXAlignment.Left
        f.LayoutOrder = ord
        f.ZIndex = 12
        f.Parent = cfgScroll
    end
    ConfigOverlay.Visible = true
end

-- card builder
local SelectedCard = nil
local CardInstances = {}

local function createScriptCard(scriptData, idx)
    local card = Instance.new("TextButton")
    card.Name = "Card_" .. scriptData.folder
    card.Size = UDim2.new(1, 0, 0, CARD_HEIGHT)
    card.BackgroundColor3 = Theme.Surface
    card.BorderSizePixel = 0
    card.Text = ""
    card.AutoButtonColor = false
    card.LayoutOrder = idx
    addCorner(card, Theme.CornerRadius)
    addStroke(card, Theme.Border, 1)

    local accentBar = Instance.new("Frame")
    accentBar.Name = "AccentBar"
    accentBar.Size = UDim2.new(0, 3, 0.8, 0)
    accentBar.Position = UDim2.new(0, 0, 0.1, 0)
    accentBar.BackgroundColor3 = Theme.Accent
    accentBar.BackgroundTransparency = 1
    accentBar.BorderSizePixel = 0
    addCorner(accentBar, UDim.new(0, 2))
    accentBar.Parent = card

    local nameL = Instance.new("TextLabel")
    nameL.Size = UDim2.new(0.55, -10, 0, 18)
    nameL.Position = UDim2.new(0, 10, 0, 6)
    nameL.BackgroundTransparency = 1
    nameL.Text = scriptData.name
    nameL.TextColor3 = Theme.Text
    nameL.Font = Theme.FontBold
    nameL.TextSize = FONT_SIZE_TITLE
    nameL.TextXAlignment = Enum.TextXAlignment.Left
    nameL.TextTruncate = Enum.TextTruncate.AtEnd
    nameL.Parent = card

    local descL = Instance.new("TextLabel")
    descL.Size = UDim2.new(0.7, -10, 0, 14)
    descL.Position = UDim2.new(0, 10, 0, 26)
    descL.BackgroundTransparency = 1
    descL.Text = scriptData.description
    descL.TextColor3 = Theme.TextMuted
    descL.Font = Theme.Font
    descL.TextSize = FONT_SIZE_SMALL
    descL.TextXAlignment = Enum.TextXAlignment.Left
    descL.TextTruncate = Enum.TextTruncate.AtEnd
    descL.Parent = card

    -- tags
    local tagX = 10
    if scriptData.tags and #scriptData.tags > 0 then
        for _, tag in ipairs(scriptData.tags) do
            if tagX > WINDOW_WIDTH * 0.45 then break end
            local tw = #tag * 6 + 12
            local tl = Instance.new("TextLabel")
            tl.Size = UDim2.new(0, tw, 0, 14)
            tl.Position = UDim2.new(0, tagX, 0, 44)
            tl.BackgroundColor3 = Theme.AccentDim
            tl.BackgroundTransparency = 0.5
            tl.BorderSizePixel = 0
            tl.Text = tag
            tl.TextColor3 = Theme.Accent
            tl.Font = Theme.Font
            tl.TextSize = FONT_SIZE_SMALL - 2
            addCorner(tl, UDim.new(0, 3))
            tl.Parent = card
            tagX = tagX + tw + 4
        end
    end

    -- meta
    if scriptData.version or (scriptData.lastUpdate and scriptData.lastUpdate ~= "") then
        local mt = ""
        if scriptData.version then mt = "v" .. scriptData.version end
        if scriptData.lastUpdate and scriptData.lastUpdate ~= "" then
            mt = mt .. (mt ~= "" and " | " or "") .. scriptData.lastUpdate
        end
        local ml = Instance.new("TextLabel")
        ml.Size = UDim2.new(0, 100, 0, 12)
        ml.Position = UDim2.new(0, tagX + 4, 0, 45)
        ml.BackgroundTransparency = 1
        ml.Text = mt
        ml.TextColor3 = Theme.TextDim
        ml.Font = Theme.Font
        ml.TextSize = FONT_SIZE_SMALL - 2
        ml.TextXAlignment = Enum.TextXAlignment.Left
        ml.Parent = card
    end

    -- buttons
    local bY = 8

    local loadBtn = Instance.new("TextButton")
    loadBtn.Size = UDim2.new(0, 44, 0, 20)
    loadBtn.Position = UDim2.new(1, -162, 0, bY)
    loadBtn.BackgroundColor3 = Theme.Accent
    loadBtn.BackgroundTransparency = 0.15
    loadBtn.BorderSizePixel = 0
    loadBtn.Text = "Load"
    loadBtn.TextColor3 = Theme.Text
    loadBtn.Font = Theme.Font
    loadBtn.TextSize = FONT_SIZE_SMALL
    loadBtn.AutoButtonColor = false
    addCorner(loadBtn, UDim.new(0, 3))
    loadBtn.Parent = card

    loadBtn.MouseEnter:Connect(function() tween(loadBtn, {BackgroundTransparency = 0}, 0.12) end)
    loadBtn.MouseLeave:Connect(function() tween(loadBtn, {BackgroundTransparency = 0.15}, 0.12) end)
    loadBtn.MouseButton1Click:Connect(function()
        showToast("loading " .. scriptData.name .. "...", "warning", 2)
        task.spawn(function()
            local code = CacheManager.getScript(scriptData.folder)
            if not code or Settings.AutoUpdate then
                code = RepoFetcher.fetchScriptCode(scriptData.folder, scriptData.entrypoint)
                if code then CacheManager.cacheScript(scriptData.folder, code) end
            end
            if not code then
                showToast("failed to fetch " .. scriptData.name, "error")
                return
            end
            local fn, err = loadstring(code)
            if not fn then
                showToast("compile error: " .. tostring(err):sub(1, 80), "error", 5)
                return
            end
            local ok, runErr = pcall(fn)
            if ok then
                showToast(scriptData.name .. " loaded", "success")
            else
                showToast("runtime error: " .. tostring(runErr):sub(1, 80), "error", 5)
            end
        end)
    end)

    local copyBtn = Instance.new("TextButton")
    copyBtn.Size = UDim2.new(0, 50, 0, 20)
    copyBtn.Position = UDim2.new(1, -114, 0, bY)
    copyBtn.BackgroundColor3 = Theme.Surface
    copyBtn.BorderSizePixel = 0
    copyBtn.Text = "Copy"
    copyBtn.TextColor3 = Theme.TextMuted
    copyBtn.Font = Theme.Font
    copyBtn.TextSize = FONT_SIZE_SMALL
    copyBtn.AutoButtonColor = false
    addCorner(copyBtn, UDim.new(0, 3))
    addStroke(copyBtn, Theme.Border, 1)
    copyBtn.Parent = card

    copyBtn.MouseEnter:Connect(function() tween(copyBtn, {BackgroundColor3 = Theme.SurfaceHover}, 0.12) end)
    copyBtn.MouseLeave:Connect(function() tween(copyBtn, {BackgroundColor3 = Theme.Surface}, 0.12) end)
    copyBtn.MouseButton1Click:Connect(function()
        local rawUrl = RAW_BASE .. "/" .. SCRIPTS_PATH .. "/" .. scriptData.folder .. "/" .. (scriptData.entrypoint or "script.lua")
        if setclipboard then
            setclipboard(rawUrl)
            showToast("url copied", "success", 2)
        elseif toclipboard then
            toclipboard(rawUrl)
            showToast("url copied", "success", 2)
        else
            showToast("clipboard not supported", "warning", 2)
        end
    end)

    local cfgBtn = Instance.new("TextButton")
    cfgBtn.Size = UDim2.new(0, 54, 0, 20)
    cfgBtn.Position = UDim2.new(1, -60, 0, bY)
    cfgBtn.BackgroundColor3 = Theme.Surface
    cfgBtn.BorderSizePixel = 0
    cfgBtn.Text = "Config"
    cfgBtn.TextColor3 = Theme.TextMuted
    cfgBtn.Font = Theme.Font
    cfgBtn.TextSize = FONT_SIZE_SMALL
    cfgBtn.AutoButtonColor = false
    addCorner(cfgBtn, UDim.new(0, 3))
    addStroke(cfgBtn, Theme.Border, 1)
    cfgBtn.Parent = card

    cfgBtn.MouseEnter:Connect(function() tween(cfgBtn, {BackgroundColor3 = Theme.SurfaceHover}, 0.12) end)
    cfgBtn.MouseLeave:Connect(function() tween(cfgBtn, {BackgroundColor3 = Theme.Surface}, 0.12) end)
    cfgBtn.MouseButton1Click:Connect(function()
        task.spawn(function()
            local cfg = CacheManager.getConfig(scriptData.folder)
            if not cfg then
                cfg = RepoFetcher.fetchConfig(scriptData.folder)
                if cfg then CacheManager.cacheConfig(scriptData.folder, cfg) end
            end
            if cfg then
                showConfigPanel(scriptData.name, cfg)
            else
                showToast("no config for " .. scriptData.name, "warning", 2)
            end
        end)
    end)

    -- author
    local authL = Instance.new("TextLabel")
    authL.Size = UDim2.new(0.4, 0, 0, 12)
    authL.Position = UDim2.new(1, -162, 1, -16)
    authL.BackgroundTransparency = 1
    authL.Text = "by " .. (scriptData.author or "Unknown")
    authL.TextColor3 = Theme.TextDim
    authL.Font = Theme.Font
    authL.TextSize = FONT_SIZE_SMALL - 2
    authL.TextXAlignment = Enum.TextXAlignment.Left
    authL.Parent = card

    -- hover
    card.MouseEnter:Connect(function()
        tween(card, {BackgroundColor3 = Theme.SurfaceHover}, 0.12)
        tween(accentBar, {BackgroundTransparency = 0.3}, 0.12)
    end)
    card.MouseLeave:Connect(function()
        if SelectedCard ~= card then
            tween(card, {BackgroundColor3 = Theme.Surface}, 0.12)
            tween(accentBar, {BackgroundTransparency = 1}, 0.12)
        end
    end)
    card.MouseButton1Click:Connect(function()
        if SelectedCard and SelectedCard ~= card then
            tween(SelectedCard, {BackgroundColor3 = Theme.Surface}, 0.12)
            local ob = SelectedCard:FindFirstChild("AccentBar")
            if ob then tween(ob, {BackgroundTransparency = 1}, 0.12) end
            local os = SelectedCard:FindFirstChildWhichIsA("UIStroke")
            if os then tween(os, {Color = Theme.Border}, 0.12) end
        end
        SelectedCard = card
        tween(card, {BackgroundColor3 = Theme.SurfaceActive}, 0.12)
        tween(accentBar, {BackgroundTransparency = 0}, 0.12)
        local st = card:FindFirstChildWhichIsA("UIStroke")
        if st then tween(st, {Color = Theme.Accent}, 0.12) end
    end)

    return card
end

-- filter
function filterScripts()
    local q = SearchBox.Text:lower()
    local vis = 0
    for _, cd in ipairs(CardInstances) do
        local s = cd.scriptData
        local match = q == ""
        if not match then
            if s.name:lower():find(q, 1, true) then match = true
            elseif s.description:lower():find(q, 1, true) then match = true
            else
                for _, t in ipairs(s.tags or {}) do
                    if t:lower():find(q, 1, true) then match = true; break end
                end
            end
        end
        local catMatch = ActiveCategory == "All" or s.category == ActiveCategory
        local show = match and catMatch
        cd.card.Visible = show
        if show then vis = vis + 1 end
    end
    EmptyLabel.Visible = vis == 0 and #CardInstances > 0
    if vis == 0 and #CardInstances > 0 then EmptyLabel.Text = "no scripts match." end
end

local searchDebounce = nil
SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
    if searchDebounce then task.cancel(searchDebounce) end
    searchDebounce = task.delay(0.2, function()
        filterScripts()
        searchDebounce = nil
    end)
end)

--------------------------------------------------------------------------------
-- CHANGELOG TAB
--------------------------------------------------------------------------------

local ChangelogPanel = Instance.new("Frame")
ChangelogPanel.Size = UDim2.new(1, 0, 1, 0)
ChangelogPanel.BackgroundTransparency = 1
ChangelogPanel.Visible = false
ChangelogPanel.Parent = ContentArea
TabPanels["Changelog"] = ChangelogPanel

local clHeader = Instance.new("TextLabel")
clHeader.Size = UDim2.new(1, -16, 0, 26)
clHeader.Position = UDim2.new(0, 10, 0, 8)
clHeader.BackgroundTransparency = 1
clHeader.Text = "changelog"
clHeader.TextColor3 = Theme.Text
clHeader.Font = Theme.FontBold
clHeader.TextSize = FONT_SIZE_HEADER
clHeader.TextXAlignment = Enum.TextXAlignment.Left
clHeader.Parent = ChangelogPanel

local clScroll = Instance.new("ScrollingFrame")
clScroll.Size = UDim2.new(1, -16, 1, -42)
clScroll.Position = UDim2.new(0, 8, 0, 38)
clScroll.BackgroundColor3 = Theme.Surface
clScroll.BackgroundTransparency = 0.5
clScroll.BorderSizePixel = 0
clScroll.ScrollBarThickness = 3
clScroll.ScrollBarImageColor3 = Theme.Accent
clScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
addCorner(clScroll, Theme.CornerRadius)
addStroke(clScroll, Theme.Border, 1)
clScroll.Parent = ChangelogPanel

local clText = Instance.new("TextLabel")
clText.Size = UDim2.new(1, -16, 0, 0)
clText.Position = UDim2.new(0, 8, 0, 8)
clText.BackgroundTransparency = 1
clText.Text = "loading..."
clText.TextColor3 = Theme.TextMuted
clText.Font = Theme.Font
clText.TextSize = FONT_SIZE_SMALL
clText.TextXAlignment = Enum.TextXAlignment.Left
clText.TextYAlignment = Enum.TextYAlignment.Top
clText.TextWrapped = true
clText.AutomaticSize = Enum.AutomaticSize.Y
clText.Parent = clScroll

--------------------------------------------------------------------------------
-- SETTINGS TAB (includes credits)
--------------------------------------------------------------------------------

local SettingsPanel = Instance.new("Frame")
SettingsPanel.Size = UDim2.new(1, 0, 1, 0)
SettingsPanel.BackgroundTransparency = 1
SettingsPanel.Visible = false
SettingsPanel.Parent = ContentArea
TabPanels["Settings"] = SettingsPanel

local stHeader = Instance.new("TextLabel")
stHeader.Size = UDim2.new(1, -16, 0, 26)
stHeader.Position = UDim2.new(0, 10, 0, 8)
stHeader.BackgroundTransparency = 1
stHeader.Text = "settings"
stHeader.TextColor3 = Theme.Text
stHeader.Font = Theme.FontBold
stHeader.TextSize = FONT_SIZE_HEADER
stHeader.TextXAlignment = Enum.TextXAlignment.Left
stHeader.Parent = SettingsPanel

local stScroll = Instance.new("ScrollingFrame")
stScroll.Size = UDim2.new(1, -16, 1, -42)
stScroll.Position = UDim2.new(0, 8, 0, 38)
stScroll.BackgroundTransparency = 1
stScroll.BorderSizePixel = 0
stScroll.ScrollBarThickness = 2
stScroll.ScrollBarImageColor3 = Theme.Accent
stScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
stScroll.Parent = SettingsPanel

local stLayout = Instance.new("UIListLayout")
stLayout.SortOrder = Enum.SortOrder.LayoutOrder
stLayout.Padding = UDim.new(0, 6)
stLayout.Parent = stScroll

-- toggle builder
local function createToggle(parent, text, default, order, callback)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 30)
    row.BackgroundColor3 = Theme.Surface
    row.BackgroundTransparency = 0.3
    row.BorderSizePixel = 0
    row.LayoutOrder = order
    addCorner(row, Theme.CornerRadius)
    row.Parent = parent

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(0.7, 0, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = Theme.Text
    lbl.Font = Theme.Font
    lbl.TextSize = FONT_SIZE_NORMAL
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = row

    local bg = Instance.new("Frame")
    bg.Size = UDim2.new(0, 36, 0, 18)
    bg.Position = UDim2.new(1, -48, 0.5, -9)
    bg.BackgroundColor3 = default and Theme.Accent or Theme.Border
    bg.BorderSizePixel = 0
    addCorner(bg, UDim.new(1, 0))
    bg.Parent = row

    local knob = Instance.new("Frame")
    knob.Size = UDim2.new(0, 14, 0, 14)
    knob.Position = UDim2.new(0, default and 20 or 2, 0.5, -7)
    knob.BackgroundColor3 = Theme.Text
    knob.BorderSizePixel = 0
    addCorner(knob, UDim.new(1, 0))
    knob.Parent = bg

    local state = default
    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 1, 0)
    btn.BackgroundTransparency = 1
    btn.Text = ""
    btn.Parent = row
    btn.MouseButton1Click:Connect(function()
        state = not state
        tween(bg, {BackgroundColor3 = state and Theme.Accent or Theme.Border}, 0.2)
        tween(knob, {Position = UDim2.new(0, state and 20 or 2, 0.5, -7)}, 0.2)
        if callback then callback(state) end
    end)
    return row
end

createToggle(stScroll, "auto update scripts", Settings.AutoUpdate, 1, function(v)
    Settings.AutoUpdate = v
    CacheManager.saveSettings()
end)

createToggle(stScroll, "cache scripts locally", Settings.CacheLocally, 2, function(v)
    Settings.CacheLocally = v
    CacheManager.saveSettings()
end)

-- clear cache
local ccRow = Instance.new("Frame")
ccRow.Size = UDim2.new(1, 0, 0, 34)
ccRow.BackgroundTransparency = 1
ccRow.LayoutOrder = 3
ccRow.Parent = stScroll

local ccBtn = Instance.new("TextButton")
ccBtn.Size = UDim2.new(0, 110, 0, 26)
ccBtn.Position = UDim2.new(0, 0, 0, 4)
ccBtn.BackgroundColor3 = Theme.Error
ccBtn.BackgroundTransparency = 0.6
ccBtn.BorderSizePixel = 0
ccBtn.Text = "clear cache"
ccBtn.TextColor3 = Theme.Text
ccBtn.Font = Theme.Font
ccBtn.TextSize = FONT_SIZE_NORMAL
ccBtn.AutoButtonColor = false
addCorner(ccBtn, Theme.CornerRadius)
ccBtn.Parent = ccRow

ccBtn.MouseEnter:Connect(function() tween(ccBtn, {BackgroundTransparency = 0.3}, 0.12) end)
ccBtn.MouseLeave:Connect(function() tween(ccBtn, {BackgroundTransparency = 0.6}, 0.12) end)
ccBtn.MouseButton1Click:Connect(function()
    CacheManager.clearAll()
    showToast("cache cleared", "success", 2)
end)

-- divider
local divider = Instance.new("Frame")
divider.Size = UDim2.new(1, 0, 0, 1)
divider.BackgroundColor3 = Theme.Border
divider.BorderSizePixel = 0
divider.LayoutOrder = 10
divider.Parent = stScroll

-- credits section
local credLabel = Instance.new("TextLabel")
credLabel.Size = UDim2.new(1, 0, 0, 22)
credLabel.BackgroundTransparency = 1
credLabel.Text = "credits"
credLabel.TextColor3 = Theme.TextMuted
credLabel.Font = Theme.FontBold
credLabel.TextSize = FONT_SIZE_NORMAL
credLabel.TextXAlignment = Enum.TextXAlignment.Left
credLabel.LayoutOrder = 11
credLabel.Parent = stScroll

local function addCreditLine(text, color, size, order)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, 0, 0, size + 4)
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextColor3 = color or Theme.Text
    l.Font = Theme.Font
    l.TextSize = size or FONT_SIZE_NORMAL
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextWrapped = true
    l.LayoutOrder = order or 0
    l.Parent = stScroll
    return l
end

addCreditLine("starscripts v" .. LOADER_VERSION, Theme.Text, FONT_SIZE_TITLE, 12)
addCreditLine("developed by @xm5l", Theme.Accent, FONT_SIZE_NORMAL, 13)
addCreditLine(REPO_OWNER .. "/" .. REPO_NAME, Theme.TextDim, FONT_SIZE_SMALL, 14)
addCreditLine(
    (httpRequest and "http: executor api" or "http: game:HttpGet") ..
    " | " .. (FS.supported() and "fs: available" or "fs: unavailable"),
    Theme.TextDim, FONT_SIZE_SMALL - 1, 15
)

--------------------------------------------------------------------------------
-- THEME TAB (full live recolor)
--------------------------------------------------------------------------------

local ThemePanel = Instance.new("Frame")
ThemePanel.Size = UDim2.new(1, 0, 1, 0)
ThemePanel.BackgroundTransparency = 1
ThemePanel.Visible = false
ThemePanel.Parent = ContentArea
TabPanels["Theme"] = ThemePanel

local thHeader = Instance.new("TextLabel")
thHeader.Size = UDim2.new(1, -16, 0, 26)
thHeader.Position = UDim2.new(0, 10, 0, 8)
thHeader.BackgroundTransparency = 1
thHeader.Text = "set theme"
thHeader.TextColor3 = Theme.Text
thHeader.Font = Theme.FontBold
thHeader.TextSize = FONT_SIZE_HEADER
thHeader.TextXAlignment = Enum.TextXAlignment.Left
thHeader.Parent = ThemePanel

local thList = Instance.new("Frame")
thList.Size = UDim2.new(1, -16, 1, -42)
thList.Position = UDim2.new(0, 8, 0, 38)
thList.BackgroundTransparency = 1
thList.Parent = ThemePanel

local thLayout = Instance.new("UIListLayout")
thLayout.SortOrder = Enum.SortOrder.LayoutOrder
thLayout.Padding = UDim.new(0, 6)
thLayout.Parent = thList

-- collect all UI elements that need recoloring
local function recolorUI()
    -- main frame
    MainFrame.BackgroundColor3 = Theme.Background
    local mainStroke = MainFrame:FindFirstChildWhichIsA("UIStroke")
    if mainStroke then mainStroke.Color = Theme.Border end

    -- topbar
    TopBar.BackgroundColor3 = Theme.Surface
    topLine.BackgroundColor3 = Theme.Border
    TitleLabel.TextColor3 = Theme.Text
    VersionBadge.BackgroundColor3 = Theme.AccentDim
    VersionBadge.TextColor3 = Theme.Accent
    CloseBtn.TextColor3 = Theme.TextMuted
    MinBtn.TextColor3 = Theme.TextMuted

    -- sidebar
    Sidebar.BackgroundColor3 = Theme.Surface
    sidebarLine.BackgroundColor3 = Theme.Border
    for name, btn in pairs(TabButtons) do
        local active = name == ActiveTab
        btn.BackgroundColor3 = active and Theme.AccentDim or Color3.fromRGB(0, 0, 0)
        local l = btn:FindFirstChild("Label")
        if l then l.TextColor3 = active and Theme.Text or Theme.TextMuted end
        local ind = btn:FindFirstChild("Indicator")
        if ind then ind.BackgroundColor3 = Theme.Accent end
        for _, ic in ipairs(btn:GetChildren()) do
            if ic:IsA("TextLabel") and ic.Name ~= "Label" and ic.Name ~= "Indicator" then
                ic.TextColor3 = Theme.Accent
            end
        end
    end

    -- content
    ContentArea.BackgroundColor3 = Theme.Background

    -- search
    SearchContainer.BackgroundColor3 = Theme.Surface
    local ss = SearchContainer:FindFirstChildWhichIsA("UIStroke")
    if ss then ss.Color = Theme.Border end
    SearchIcon.TextColor3 = Theme.TextDim
    SearchBox.TextColor3 = Theme.Text
    SearchBox.PlaceholderColor3 = Theme.TextDim

    -- script list scrollbar
    ScriptListFrame.ScrollBarImageColor3 = Theme.Accent

    -- empty label
    EmptyLabel.TextColor3 = Theme.TextDim

    -- cards
    for _, cd in ipairs(CardInstances) do
        local c = cd.card
        if c ~= SelectedCard then
            c.BackgroundColor3 = Theme.Surface
        else
            c.BackgroundColor3 = Theme.SurfaceActive
        end
        local cs = c:FindFirstChildWhichIsA("UIStroke")
        if cs then cs.Color = (c == SelectedCard) and Theme.Accent or Theme.Border end
        local ab = c:FindFirstChild("AccentBar")
        if ab then ab.BackgroundColor3 = Theme.Accent end
        for _, ch in ipairs(c:GetChildren()) do
            if ch:IsA("TextLabel") then
                -- recolor based on context
                if ch.TextSize >= FONT_SIZE_TITLE then
                    ch.TextColor3 = Theme.Text
                elseif ch.TextSize <= FONT_SIZE_SMALL - 2 then
                    -- tags or meta
                    if ch.BackgroundTransparency < 1 then
                        ch.BackgroundColor3 = Theme.AccentDim
                        ch.TextColor3 = Theme.Accent
                    else
                        ch.TextColor3 = Theme.TextDim
                    end
                else
                    ch.TextColor3 = Theme.TextMuted
                end
            elseif ch:IsA("TextButton") then
                if ch.Name == "LoadBtn" then
                    ch.BackgroundColor3 = Theme.Accent
                    ch.TextColor3 = Theme.Text
                else
                    ch.BackgroundColor3 = Theme.Surface
                    ch.TextColor3 = Theme.TextMuted
                    local bs = ch:FindFirstChildWhichIsA("UIStroke")
                    if bs then bs.Color = Theme.Border end
                end
            end
        end
    end

    -- category buttons
    for cn, cb in pairs(CategoryButtons) do
        local a = cn == ActiveCategory
        cb.BackgroundColor3 = a and Theme.Accent or Theme.Surface
        cb.TextColor3 = a and Theme.Text or Theme.TextMuted
    end

    -- changelog
    clHeader.TextColor3 = Theme.Text
    clScroll.BackgroundColor3 = Theme.Surface
    local cls = clScroll:FindFirstChildWhichIsA("UIStroke")
    if cls then cls.Color = Theme.Border end
    clScroll.ScrollBarImageColor3 = Theme.Accent
    clText.TextColor3 = Theme.TextMuted

    -- settings
    stHeader.TextColor3 = Theme.Text

    -- theme header
    thHeader.TextColor3 = Theme.Text

    -- mobile toggle
    MobileToggle.BackgroundColor3 = Theme.Accent
    MobileToggle.TextColor3 = Theme.Text
    local mts = MobileToggle:FindFirstChildWhichIsA("UIStroke")
    if mts then mts.Color = Theme.AccentDim end

    -- config overlay
    ConfigPanel.BackgroundColor3 = Theme.Panel
    local cps = ConfigPanel:FindFirstChildWhichIsA("UIStroke")
    if cps then cps.Color = Theme.Accent end
    cfgTitle.TextColor3 = Theme.Text
    cfgClose.TextColor3 = Theme.TextMuted
    cfgScroll.ScrollBarImageColor3 = Theme.Accent
end

-- build theme cards
local thOrder = 0
local themeCardRefs = {}

for themeName, preset in pairs(ThemePresets) do
    thOrder = thOrder + 1

    local tCard = Instance.new("TextButton")
    tCard.Size = UDim2.new(1, 0, 0, 56)
    tCard.BackgroundColor3 = preset.Surface
    tCard.BorderSizePixel = 0
    tCard.Text = ""
    tCard.AutoButtonColor = false
    tCard.LayoutOrder = thOrder
    addCorner(tCard, Theme.CornerRadius)

    local tCardStroke = addStroke(tCard, themeName == CurrentThemeName and preset.Accent or preset.Border, themeName == CurrentThemeName and 2 or 1)
    tCard.Parent = thList

    -- color preview dots
    local previewColors = {preset.Background, preset.Surface, preset.Accent, preset.AccentDim, preset.Success, preset.Error}
    for di, dc in ipairs(previewColors) do
        local dot = Instance.new("Frame")
        dot.Size = UDim2.new(0, 12, 0, 12)
        dot.Position = UDim2.new(0, 10 + (di - 1) * 18, 0, 32)
        dot.BackgroundColor3 = dc
        dot.BorderSizePixel = 0
        addCorner(dot, UDim.new(1, 0))
        dot.Parent = tCard
    end

    local tName = Instance.new("TextLabel")
    tName.Size = UDim2.new(1, -20, 0, 20)
    tName.Position = UDim2.new(0, 10, 0, 6)
    tName.BackgroundTransparency = 1
    tName.Text = themeName
    tName.TextColor3 = preset.Text
    tName.Font = Enum.Font.Code
    tName.TextSize = FONT_SIZE_TITLE
    tName.TextXAlignment = Enum.TextXAlignment.Left
    tName.Parent = tCard

    local tActive = Instance.new("TextLabel")
    tActive.Name = "ActiveLabel"
    tActive.Size = UDim2.new(0, 50, 0, 14)
    tActive.Position = UDim2.new(1, -60, 0, 8)
    tActive.BackgroundColor3 = preset.Accent
    tActive.BackgroundTransparency = themeName == CurrentThemeName and 0.3 or 1
    tActive.BorderSizePixel = 0
    tActive.Text = "active"
    tActive.TextColor3 = preset.Text
    tActive.TextTransparency = themeName == CurrentThemeName and 0 or 1
    tActive.Font = Enum.Font.Code
    tActive.TextSize = FONT_SIZE_SMALL - 2
    addCorner(tActive, UDim.new(0, 3))
    tActive.Parent = tCard

    themeCardRefs[themeName] = {card = tCard, stroke = tCardStroke, activeLabel = tActive, preset = preset}

    tCard.MouseEnter:Connect(function()
        tween(tCard, {BackgroundColor3 = preset.SurfaceHover}, 0.12)
    end)
    tCard.MouseLeave:Connect(function()
        tween(tCard, {BackgroundColor3 = preset.Surface}, 0.12)
    end)

    tCard.MouseButton1Click:Connect(function()
        -- apply theme
        applyTheme(themeName)
        Settings.ThemeName = themeName
        CacheManager.saveSettings()

        -- update all theme card visuals
        for tn, ref in pairs(themeCardRefs) do
            local isActive = tn == themeName
            ref.stroke.Color = isActive and ref.preset.Accent or ref.preset.Border
            ref.stroke.Thickness = isActive and 2 or 1
            ref.activeLabel.BackgroundTransparency = isActive and 0.3 or 1
            ref.activeLabel.TextTransparency = isActive and 0 or 1
        end

        -- recolor the entire UI live
        recolorUI()
        showToast("theme: " .. themeName, "success", 2)
    end)
end

--------------------------------------------------------------------------------
-- INITIALIZATION
--------------------------------------------------------------------------------

local function initialize()
    CacheManager.loadSettings()
    CacheManager.init()

    setLoadProgress(0.15, "connecting to repo...")

    task.spawn(function()
        setLoadProgress(0.3, "fetching scripts...")
        ScriptList = RepoFetcher.loadAllScripts()

        setLoadProgress(0.7, "building ui...")
        task.wait(0.2)

        updateStatus(RepoOnline)
        clText.Text = ChangelogText

        EmptyLabel.Visible = false

        if #ScriptList == 0 then
            EmptyLabel.Visible = true
            EmptyLabel.Text = RepoOnline and "no scripts in repo." or "could not connect to repo."
        else
            local cats = {}
            for _, s in ipairs(ScriptList) do table.insert(cats, s.category) end
            buildCategoryButtons(cats)
            for i, sd in ipairs(ScriptList) do
                local card = createScriptCard(sd, i)
                card.Parent = ScriptListFrame
                table.insert(CardInstances, {card = card, scriptData = sd})
            end
        end

        setLoadProgress(1.0, "ready")
        task.wait(0.5)

        -- show main, dismiss loader
        MainFrame.Visible = true
        MainFrame.BackgroundTransparency = 1
        MainFrame.Size = UDim2.new(0, WINDOW_WIDTH, 0, 0)

        dismissLoadScreen()

        task.wait(0.1)
        tween(MainFrame, {
            Size = UDim2.new(0, WINDOW_WIDTH, 0, WINDOW_HEIGHT),
            BackgroundTransparency = 0,
        }, 0.35, Enum.EasingStyle.Back)

        if #ScriptList > 0 then
            showToast(#ScriptList .. " scripts loaded", "success", 3)
        end
    end)
end

initialize()

--------------------------------------------------------------------------------
-- CLEANUP
--------------------------------------------------------------------------------

Players.PlayerRemoving:Connect(function(p)
    if p == LocalPlayer then CacheManager.saveSettings() end
end)
