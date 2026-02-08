--[[
    ██████╗  █████╗ ███████╗████████╗██╗ ██████╗ ███╗   ██╗
    ██╔══██╗██╔══██╗██╔════╝╚══██╔══╝██║██╔═══██╗████╗  ██║
    ██████╔╝███████║███████╗   ██║   ██║██║   ██║██╔██╗ ██║
    ██╔══██╗██╔══██║╚════██║   ██║   ██║██║   ██║██║╚██╗██║
    ██████╔╝██║  ██║███████║   ██║   ██║╚██████╔╝██║ ╚████║
    ╚═════╝ ╚═╝  ╚═╝╚══════╝   ╚═╝   ╚═╝ ╚═════╝ ╚═╝  ╚═══╝

    Bastion Script Loader v1.0.0
    A modern, fast script loader for Roblox executors.
    Pulls scripts from a GitHub repository automatically.

    Usage:
      1. Set REPO_OWNER, REPO_NAME, REPO_BRANCH below.
      2. Structure your repo as described in README.md.
      3. Execute this script in your executor.
]]

--------------------------------------------------------------------------------
-- SECTION 1: USER CONFIGURATION
--------------------------------------------------------------------------------

local REPO_OWNER   = "azureblueday"             -- GitHub username or org
local REPO_NAME    = "universalloader"          -- Repository name
local REPO_BRANCH  = "main"                     -- Branch to pull from
local SCRIPTS_PATH = "scripts"                  -- Folder containing script dirs
local INDEX_FILE   = "index.json"               -- Optional index manifest
local CHANGELOG_FILE = "CHANGELOG.md"           -- Changelog file path

-- Built automatically from the above:
local RAW_BASE = string.format(
    "https://raw.githubusercontent.com/%s/%s/%s",
    REPO_OWNER, REPO_NAME, REPO_BRANCH
)
local API_BASE = string.format(
    "https://api.github.com/repos/%s/%s/contents",
    REPO_OWNER, REPO_NAME
)

-- Example: Replace the above with your own repo:
-- REPO_OWNER = "myuser"
-- REPO_NAME  = "my-scripts"
-- REPO_BRANCH = "main"

local LOADER_VERSION = "1.0.0"
local CACHE_FOLDER = "bastion_cache"

--------------------------------------------------------------------------------
-- SECTION 2: THEME
--------------------------------------------------------------------------------

local Theme = {
    Background      = Color3.fromRGB(18, 18, 22),
    Surface         = Color3.fromRGB(24, 24, 30),
    SurfaceHover    = Color3.fromRGB(30, 30, 38),
    SurfaceActive   = Color3.fromRGB(34, 34, 44),
    Panel           = Color3.fromRGB(28, 28, 36),
    Border          = Color3.fromRGB(42, 42, 54),
    BorderLight     = Color3.fromRGB(52, 52, 66),
    Text            = Color3.fromRGB(220, 220, 228),
    TextMuted       = Color3.fromRGB(140, 140, 158),
    TextDim         = Color3.fromRGB(90, 90, 108),
    Accent          = Color3.fromRGB(100, 108, 190),
    AccentHover     = Color3.fromRGB(120, 128, 210),
    AccentDim       = Color3.fromRGB(60, 66, 120),
    Success         = Color3.fromRGB(72, 180, 110),
    Error           = Color3.fromRGB(200, 72, 72),
    Warning         = Color3.fromRGB(210, 170, 60),
    Shadow          = Color3.fromRGB(0, 0, 0),
    Transparent     = Color3.fromRGB(0, 0, 0),
    CornerRadius    = UDim.new(0, 4),
    CornerRadiusLg  = UDim.new(0, 6),
    Font            = Enum.Font.Code,
    FontBold        = Enum.Font.Code,
}

-- Accent presets for settings
local AccentPresets = {
    Purple = Color3.fromRGB(100, 108, 190),
    Blue   = Color3.fromRGB(70, 130, 200),
    Gray   = Color3.fromRGB(120, 120, 140),
}

--------------------------------------------------------------------------------
-- SECTION 3: SERVICES & ENVIRONMENT DETECTION
--------------------------------------------------------------------------------

local Players         = game:GetService("Players")
local TweenService    = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService     = game:GetService("HttpService")
local RunService      = game:GetService("RunService")
local CoreGui         = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

-- Settings state
local Settings = {
    AutoUpdate = true,
    CacheLocally = true,
    AccentName = "Purple",
}

-- Script cache
local ScriptCache = {}
local ScriptList = {}
local ChangelogText = ""
local RepoOnline = false

--------------------------------------------------------------------------------
-- SECTION 4: HTTP WRAPPER (EXECUTOR COMPATIBILITY)
--------------------------------------------------------------------------------

local httpRequest = (function()
    if syn and syn.request then return syn.request end
    if http_request then return http_request end
    if request then return request end
    if fluxus and fluxus.request then return fluxus.request end
    if http and http.request then return http.request end
    -- Fallback wrapper around game:HttpGet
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
                        ["User-Agent"] = "BastionLoader/" .. LOADER_VERSION,
                        ["Accept"] = "application/vnd.github.v3+json",
                    },
                })
                if response.StatusCode == 200 then
                    return response.Body
                else
                    error("HTTP " .. tostring(response.StatusCode))
                end
            else
                -- Fallback: game:HttpGet (may be blocked)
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
-- SECTION 5: FILE SYSTEM WRAPPER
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
    if writefile then
        pcall(writefile, path, content)
    end
end

function FS.read(path)
    if readfile and isfile and isfile(path) then
        local ok, data = pcall(readfile, path)
        if ok then return data end
    end
    return nil
end

function FS.exists(path)
    if isfile then
        return isfile(path)
    end
    return false
end

function FS.delete(path)
    if delfile then
        pcall(delfile, path)
    end
end

function FS.listFiles(path)
    if listfiles then
        local ok, files = pcall(listfiles, path)
        if ok then return files end
    end
    return {}
end

--------------------------------------------------------------------------------
-- SECTION 6: CACHE MANAGER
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
    if ScriptCache[name] then
        return ScriptCache[name]
    end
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
        local scripts = FS.listFiles(CACHE_FOLDER .. "/scripts")
        for _, f in ipairs(scripts) do
            FS.delete(f)
        end
        local configs = FS.listFiles(CACHE_FOLDER .. "/configs")
        for _, f in ipairs(configs) do
            FS.delete(f)
        end
    end
    ScriptCache = {}
end

function CacheManager.saveSettings()
    if FS.supported() then
        FS.ensureFolder(CACHE_FOLDER)
        local json = HttpService:JSONEncode(Settings)
        FS.write(CACHE_FOLDER .. "/settings.json", json)
    end
end

function CacheManager.loadSettings()
    if FS.supported() then
        local data = FS.read(CACHE_FOLDER .. "/settings.json")
        if data then
            local ok, parsed = pcall(HttpService.JSONDecode, HttpService, data)
            if ok and type(parsed) == "table" then
                for k, v in pairs(parsed) do
                    Settings[k] = v
                end
            end
        end
    end
    -- Apply accent
    if AccentPresets[Settings.AccentName] then
        Theme.Accent = AccentPresets[Settings.AccentName]
        Theme.AccentHover = Color3.fromRGB(
            math.min(255, Theme.Accent.R * 255 + 20),
            math.min(255, Theme.Accent.G * 255 + 20),
            math.min(255, Theme.Accent.B * 255 + 20)
        )
        Theme.AccentDim = Color3.fromRGB(
            Theme.Accent.R * 255 * 0.6,
            Theme.Accent.G * 255 * 0.6,
            Theme.Accent.B * 255 * 0.6
        )
    end
end

--------------------------------------------------------------------------------
-- SECTION 7: REPO FETCHER
--------------------------------------------------------------------------------

local RepoFetcher = {}

function RepoFetcher.fetchIndex()
    local url = RAW_BASE .. "/" .. INDEX_FILE
    local data = HttpGetJSON(url, 2)
    if data and type(data) == "table" and #data > 0 then
        return data
    end
    return nil
end

function RepoFetcher.discoverScripts()
    local url = API_BASE .. "/" .. SCRIPTS_PATH .. "?ref=" .. REPO_BRANCH
    local data = HttpGetJSON(url, 2)
    if not data or type(data) ~= "table" then
        return nil
    end
    local discovered = {}
    for _, item in ipairs(data) do
        if item.type == "dir" then
            table.insert(discovered, {
                name = item.name,
                folder = item.name,
                description = "Auto-discovered script",
                tags = {},
                category = "Uncategorized",
            })
        end
    end
    return #discovered > 0 and discovered or nil
end

function RepoFetcher.fetchConfig(folderName)
    -- Try config.json first
    local url = RAW_BASE .. "/" .. SCRIPTS_PATH .. "/" .. folderName .. "/config.json"
    local data = HttpGetJSON(url, 1)
    if data then return data end

    -- Try config.lua (parse simple key=value)
    url = RAW_BASE .. "/" .. SCRIPTS_PATH .. "/" .. folderName .. "/config.lua"
    local body = HttpGet(url, 1)
    if body then
        local config = {}
        -- Parse simple return table
        local ok, result = pcall(function()
            -- Try to extract fields from Lua table syntax
            config.name = body:match('name%s*=%s*"(.-)"') or folderName
            config.description = body:match('description%s*=%s*"(.-)"') or ""
            config.author = body:match('author%s*=%s*"(.-)"') or "Unknown"
            config.version = body:match('version%s*=%s*"(.-)"') or "1.0"
            config.category = body:match('category%s*=%s*"(.-)"') or "Uncategorized"
            config.entrypoint = body:match('entrypoint%s*=%s*"(.-)"') or "script.lua"
            local tagsStr = body:match('tags%s*=%s*{(.-)}')
            if tagsStr then
                config.tags = {}
                for tag in tagsStr:gmatch('"(.-)"') do
                    table.insert(config.tags, tag)
                end
            else
                config.tags = {}
            end
            return config
        end)
        if ok then return result end
    end

    return nil
end

function RepoFetcher.fetchScriptCode(folderName, entrypoint)
    entrypoint = entrypoint or "script.lua"
    local url = RAW_BASE .. "/" .. SCRIPTS_PATH .. "/" .. folderName .. "/" .. entrypoint
    return HttpGet(url, 2)
end

function RepoFetcher.fetchChangelog()
    local url = RAW_BASE .. "/" .. CHANGELOG_FILE
    local body = HttpGet(url, 1)
    if body then return body end

    -- Try changelog.txt
    url = RAW_BASE .. "/changelog.txt"
    body = HttpGet(url, 1)
    return body
end

function RepoFetcher.loadAllScripts()
    -- Try index.json first
    local index = RepoFetcher.fetchIndex()
    if not index then
        -- Auto-discover
        index = RepoFetcher.discoverScripts()
    end

    if not index then
        RepoOnline = false
        return {}
    end

    RepoOnline = true
    local scripts = {}

    for _, entry in ipairs(index) do
        local folder = entry.folder or entry.name
        local config = RepoFetcher.fetchConfig(folder)
        local scriptData = {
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
        if config then
            CacheManager.cacheConfig(folder, config)
        end
        table.insert(scripts, scriptData)
    end

    -- Fetch changelog
    ChangelogText = RepoFetcher.fetchChangelog() or "No changelog available."

    return scripts
end

--------------------------------------------------------------------------------
-- SECTION 8: UI BUILDER
--------------------------------------------------------------------------------

-- Cleanup previous instance
if CoreGui:FindFirstChild("BastionLoader") then
    CoreGui:FindFirstChild("BastionLoader"):Destroy()
end

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "BastionLoader"
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true

pcall(function()
    ScreenGui.Parent = CoreGui
end)
if not ScreenGui.Parent then
    ScreenGui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

-- Viewport sizing
local ViewportSize = Camera.ViewportSize
local IsMobile = ViewportSize.X < 800
local Scale = IsMobile and 0.85 or 1.0

local WINDOW_WIDTH = math.floor(680 * Scale)
local WINDOW_HEIGHT = math.floor(480 * Scale)
local SIDEBAR_WIDTH = math.floor(140 * Scale)
local TOPBAR_HEIGHT = math.floor(36 * Scale)
local SEARCHBAR_HEIGHT = math.floor(32 * Scale)
local CARD_HEIGHT = math.floor(72 * Scale)
local FONT_SIZE_NORMAL = math.floor(13 * Scale)
local FONT_SIZE_SMALL = math.floor(11 * Scale)
local FONT_SIZE_TITLE = math.floor(14 * Scale)
local FONT_SIZE_HEADER = math.floor(16 * Scale)

-- Tween helper
local function tween(instance, props, duration, style)
    duration = duration or 0.2
    style = style or Enum.EasingStyle.Quad
    local ti = TweenInfo.new(duration, style, Enum.EasingDirection.Out)
    TweenService:Create(instance, ti, props):Play()
end

-- Corner helper
local function addCorner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = radius or Theme.CornerRadius
    c.Parent = parent
    return c
end

-- Stroke helper
local function addStroke(parent, color, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color or Theme.Border
    s.Thickness = thickness or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = parent
    return s
end

-- Padding helper
local function addPadding(parent, t, b, l, r)
    local p = Instance.new("UIPadding")
    p.PaddingTop = UDim.new(0, t or 6)
    p.PaddingBottom = UDim.new(0, b or 6)
    p.PaddingLeft = UDim.new(0, l or 8)
    p.PaddingRight = UDim.new(0, r or 8)
    p.Parent = parent
    return p
end

-- Toast system
local ToastContainer = Instance.new("Frame")
ToastContainer.Name = "Toasts"
ToastContainer.Size = UDim2.new(0, 260, 1, 0)
ToastContainer.Position = UDim2.new(1, -270, 0, 0)
ToastContainer.BackgroundTransparency = 1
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
    elseif toastType == "warning" then color = Theme.Warning
    end

    local toast = Instance.new("Frame")
    toast.Size = UDim2.new(0, 250, 0, 36)
    toast.BackgroundColor3 = Theme.Surface
    toast.BackgroundTransparency = 0.05
    toast.BorderSizePixel = 0
    addCorner(toast, Theme.CornerRadius)
    addStroke(toast, color, 1)

    -- Accent bar on left
    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(0, 3, 1, -8)
    bar.Position = UDim2.new(0, 4, 0, 4)
    bar.BackgroundColor3 = color
    bar.BorderSizePixel = 0
    addCorner(bar, UDim.new(0, 2))
    bar.Parent = toast

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(1, -20, 1, 0)
    label.Position = UDim2.new(0, 14, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = message
    label.TextColor3 = Theme.Text
    label.Font = Theme.Font
    label.TextSize = FONT_SIZE_SMALL
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextTruncate = Enum.TextTruncate.AtEnd
    label.Parent = toast

    toast.BackgroundTransparency = 1
    label.TextTransparency = 1
    bar.BackgroundTransparency = 1
    toast.Parent = ToastContainer

    tween(toast, {BackgroundTransparency = 0.05}, 0.3)
    tween(label, {TextTransparency = 0}, 0.3)
    tween(bar, {BackgroundTransparency = 0}, 0.3)

    task.delay(duration, function()
        tween(toast, {BackgroundTransparency = 1}, 0.4)
        tween(label, {TextTransparency = 1}, 0.4)
        tween(bar, {BackgroundTransparency = 1}, 0.4)
        task.delay(0.5, function()
            toast:Destroy()
        end)
    end)
end

--------------------------------------------------------------------------------
-- SECTION 9: MAIN WINDOW
--------------------------------------------------------------------------------

local MainFrame = Instance.new("Frame")
MainFrame.Name = "Main"
MainFrame.Size = UDim2.new(0, WINDOW_WIDTH, 0, WINDOW_HEIGHT)
MainFrame.Position = UDim2.new(0.5, -WINDOW_WIDTH / 2, 0.5, -WINDOW_HEIGHT / 2)
MainFrame.BackgroundColor3 = Theme.Background
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
addCorner(MainFrame, Theme.CornerRadiusLg)
addStroke(MainFrame, Theme.Border, 1)
MainFrame.Parent = ScreenGui

-- Drop shadow (subtle)
local shadow = Instance.new("ImageLabel")
shadow.Name = "Shadow"
shadow.Size = UDim2.new(1, 30, 1, 30)
shadow.Position = UDim2.new(0, -15, 0, -15)
shadow.BackgroundTransparency = 1
shadow.ImageTransparency = 0.6
shadow.Image = "rbxassetid://5554236805"
shadow.ScaleType = Enum.ScaleType.Slice
shadow.SliceCenter = Rect.new(23, 23, 277, 277)
shadow.ZIndex = -1
shadow.Parent = MainFrame

-- Dragging
local dragging = false
local dragStart, startPos

MainFrame.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or
       input.UserInputType == Enum.UserInputType.Touch then
        local absPos = MainFrame.AbsolutePosition
        local relY = input.Position.Y - absPos.Y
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
        local delta = input.Position - dragStart
        MainFrame.Position = UDim2.new(
            startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y
        )
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or
       input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

--------------------------------------------------------------------------------
-- SECTION 10: TOP BAR
--------------------------------------------------------------------------------

local TopBar = Instance.new("Frame")
TopBar.Name = "TopBar"
TopBar.Size = UDim2.new(1, 0, 0, TOPBAR_HEIGHT)
TopBar.BackgroundColor3 = Theme.Surface
TopBar.BorderSizePixel = 0
TopBar.Parent = MainFrame

local topBarBottom = Instance.new("Frame")
topBarBottom.Size = UDim2.new(1, 0, 0, 1)
topBarBottom.Position = UDim2.new(0, 0, 1, -1)
topBarBottom.BackgroundColor3 = Theme.Border
topBarBottom.BorderSizePixel = 0
topBarBottom.Parent = TopBar

-- Title
local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(0, 120, 1, 0)
TitleLabel.Position = UDim2.new(0, 12, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "BASTION"
TitleLabel.TextColor3 = Theme.Text
TitleLabel.Font = Theme.FontBold
TitleLabel.TextSize = FONT_SIZE_HEADER
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = TopBar

-- Version badge
local VersionBadge = Instance.new("TextLabel")
VersionBadge.Size = UDim2.new(0, 40, 0, 16)
VersionBadge.Position = UDim2.new(0, 86, 0.5, -8)
VersionBadge.BackgroundColor3 = Theme.AccentDim
VersionBadge.BackgroundTransparency = 0.4
VersionBadge.BorderSizePixel = 0
VersionBadge.Text = "v" .. LOADER_VERSION
VersionBadge.TextColor3 = Theme.Accent
VersionBadge.Font = Theme.Font
VersionBadge.TextSize = FONT_SIZE_SMALL - 1
addCorner(VersionBadge, UDim.new(0, 3))
VersionBadge.Parent = TopBar

-- Status pill
local StatusPill = Instance.new("TextLabel")
StatusPill.Name = "StatusPill"
StatusPill.Size = UDim2.new(0, 70, 0, 18)
StatusPill.Position = UDim2.new(0, 132, 0.5, -9)
StatusPill.BackgroundColor3 = Theme.AccentDim
StatusPill.BackgroundTransparency = 0.5
StatusPill.BorderSizePixel = 0
StatusPill.Text = "  loading..."
StatusPill.TextColor3 = Theme.TextMuted
StatusPill.Font = Theme.Font
StatusPill.TextSize = FONT_SIZE_SMALL - 1
StatusPill.TextXAlignment = Enum.TextXAlignment.Left
addCorner(StatusPill, UDim.new(0, 9))
StatusPill.Parent = TopBar

local statusDot = Instance.new("Frame")
statusDot.Size = UDim2.new(0, 6, 0, 6)
statusDot.Position = UDim2.new(0, 5, 0.5, -3)
statusDot.BackgroundColor3 = Theme.Warning
statusDot.BorderSizePixel = 0
addCorner(statusDot, UDim.new(1, 0))
statusDot.Parent = StatusPill

local function updateStatus(online)
    if online then
        StatusPill.Text = "  online"
        statusDot.BackgroundColor3 = Theme.Success
        StatusPill.TextColor3 = Theme.Success
    else
        StatusPill.Text = "  offline"
        statusDot.BackgroundColor3 = Theme.Error
        StatusPill.TextColor3 = Theme.Error
    end
end

-- Close button
local CloseBtn = Instance.new("TextButton")
CloseBtn.Name = "Close"
CloseBtn.Size = UDim2.new(0, TOPBAR_HEIGHT, 0, TOPBAR_HEIGHT)
CloseBtn.Position = UDim2.new(1, -TOPBAR_HEIGHT, 0, 0)
CloseBtn.BackgroundTransparency = 1
CloseBtn.Text = "×"
CloseBtn.TextColor3 = Theme.TextMuted
CloseBtn.Font = Theme.Font
CloseBtn.TextSize = 20
CloseBtn.BorderSizePixel = 0
CloseBtn.Parent = TopBar

CloseBtn.MouseEnter:Connect(function()
    tween(CloseBtn, {TextColor3 = Theme.Error}, 0.15)
end)
CloseBtn.MouseLeave:Connect(function()
    tween(CloseBtn, {TextColor3 = Theme.TextMuted}, 0.15)
end)
CloseBtn.MouseButton1Click:Connect(function()
    tween(MainFrame, {Size = UDim2.new(0, WINDOW_WIDTH, 0, 0)}, 0.3, Enum.EasingStyle.Back)
    task.delay(0.35, function()
        ScreenGui:Destroy()
    end)
end)

-- Minimize button
local MinBtn = Instance.new("TextButton")
MinBtn.Name = "Minimize"
MinBtn.Size = UDim2.new(0, TOPBAR_HEIGHT, 0, TOPBAR_HEIGHT)
MinBtn.Position = UDim2.new(1, -TOPBAR_HEIGHT * 2, 0, 0)
MinBtn.BackgroundTransparency = 1
MinBtn.Text = "—"
MinBtn.TextColor3 = Theme.TextMuted
MinBtn.Font = Theme.Font
MinBtn.TextSize = 14
MinBtn.BorderSizePixel = 0
MinBtn.Parent = TopBar

local minimized = false

MinBtn.MouseEnter:Connect(function()
    tween(MinBtn, {TextColor3 = Theme.Warning}, 0.15)
end)
MinBtn.MouseLeave:Connect(function()
    tween(MinBtn, {TextColor3 = Theme.TextMuted}, 0.15)
end)

-- Mobile open button (floating)
local MobileOpenBtn
if IsMobile then
    MobileOpenBtn = Instance.new("TextButton")
    MobileOpenBtn.Size = UDim2.new(0, 48, 0, 48)
    MobileOpenBtn.Position = UDim2.new(1, -60, 1, -60)
    MobileOpenBtn.BackgroundColor3 = Theme.Accent
    MobileOpenBtn.Text = "B"
    MobileOpenBtn.TextColor3 = Theme.Text
    MobileOpenBtn.Font = Theme.FontBold
    MobileOpenBtn.TextSize = 20
    MobileOpenBtn.BorderSizePixel = 0
    MobileOpenBtn.Visible = false
    addCorner(MobileOpenBtn, UDim.new(1, 0))
    addStroke(MobileOpenBtn, Theme.AccentDim, 2)
    MobileOpenBtn.Parent = ScreenGui

    MobileOpenBtn.MouseButton1Click:Connect(function()
        MainFrame.Visible = true
        MobileOpenBtn.Visible = false
        tween(MainFrame, {
            Size = UDim2.new(0, WINDOW_WIDTH, 0, WINDOW_HEIGHT)
        }, 0.3)
    end)
end

MinBtn.MouseButton1Click:Connect(function()
    minimized = not minimized
    if minimized then
        tween(MainFrame, {
            Size = UDim2.new(0, WINDOW_WIDTH, 0, TOPBAR_HEIGHT)
        }, 0.25)
        if MobileOpenBtn then
            task.delay(0.3, function()
                MainFrame.Visible = false
                MobileOpenBtn.Visible = true
            end)
        end
    else
        tween(MainFrame, {
            Size = UDim2.new(0, WINDOW_WIDTH, 0, WINDOW_HEIGHT)
        }, 0.25)
    end
end)

--------------------------------------------------------------------------------
-- SECTION 11: SIDEBAR (TABS)
--------------------------------------------------------------------------------

local Sidebar = Instance.new("Frame")
Sidebar.Name = "Sidebar"
Sidebar.Size = UDim2.new(0, SIDEBAR_WIDTH, 1, -TOPBAR_HEIGHT)
Sidebar.Position = UDim2.new(0, 0, 0, TOPBAR_HEIGHT)
Sidebar.BackgroundColor3 = Theme.Surface
Sidebar.BorderSizePixel = 0
Sidebar.Parent = MainFrame

local sidebarRight = Instance.new("Frame")
sidebarRight.Size = UDim2.new(0, 1, 1, 0)
sidebarRight.Position = UDim2.new(1, -1, 0, 0)
sidebarRight.BackgroundColor3 = Theme.Border
sidebarRight.BorderSizePixel = 0
sidebarRight.Parent = Sidebar

local sidebarLayout = Instance.new("UIListLayout")
sidebarLayout.SortOrder = Enum.SortOrder.LayoutOrder
sidebarLayout.Padding = UDim.new(0, 2)
sidebarLayout.Parent = Sidebar

local sidebarPad = Instance.new("UIPadding")
sidebarPad.PaddingTop = UDim.new(0, 8)
sidebarPad.PaddingLeft = UDim.new(0, 6)
sidebarPad.PaddingRight = UDim.new(0, 6)
sidebarPad.Parent = Sidebar

local ActiveTab = "Scripts"
local TabButtons = {}
local TabPanels = {}

local TabDefs = {
    {name = "Scripts",  icon = ">>", order = 1},
    {name = "Updates",  icon = "~",  order = 2},
    {name = "Settings", icon = "*",  order = 3},
    {name = "Credits",  icon = "@",  order = 4},
}

local function switchTab(tabName)
    ActiveTab = tabName
    for name, btn in pairs(TabButtons) do
        local isActive = name == tabName
        tween(btn, {
            BackgroundColor3 = isActive and Theme.AccentDim or Theme.Transparent,
            BackgroundTransparency = isActive and 0.5 or 1,
        }, 0.2)
        local label = btn:FindFirstChild("Label")
        if label then
            tween(label, {
                TextColor3 = isActive and Theme.Text or Theme.TextMuted
            }, 0.2)
        end
        local indicator = btn:FindFirstChild("Indicator")
        if indicator then
            tween(indicator, {
                BackgroundTransparency = isActive and 0 or 1
            }, 0.2)
        end
    end
    for name, panel in pairs(TabPanels) do
        panel.Visible = name == tabName
    end
end

for _, def in ipairs(TabDefs) do
    local btn = Instance.new("TextButton")
    btn.Name = "Tab_" .. def.name
    btn.Size = UDim2.new(1, 0, 0, 30)
    btn.BackgroundColor3 = Theme.AccentDim
    btn.BackgroundTransparency = def.name == "Scripts" and 0.5 or 1
    btn.BorderSizePixel = 0
    btn.Text = ""
    btn.LayoutOrder = def.order
    addCorner(btn, Theme.CornerRadius)
    btn.Parent = Sidebar

    -- Accent indicator
    local indicator = Instance.new("Frame")
    indicator.Name = "Indicator"
    indicator.Size = UDim2.new(0, 3, 0.6, 0)
    indicator.Position = UDim2.new(0, 0, 0.2, 0)
    indicator.BackgroundColor3 = Theme.Accent
    indicator.BackgroundTransparency = def.name == "Scripts" and 0 or 1
    indicator.BorderSizePixel = 0
    addCorner(indicator, UDim.new(0, 2))
    indicator.Parent = btn

    local iconLabel = Instance.new("TextLabel")
    iconLabel.Size = UDim2.new(0, 20, 1, 0)
    iconLabel.Position = UDim2.new(0, 8, 0, 0)
    iconLabel.BackgroundTransparency = 1
    iconLabel.Text = def.icon
    iconLabel.TextColor3 = Theme.Accent
    iconLabel.Font = Theme.Font
    iconLabel.TextSize = FONT_SIZE_SMALL
    iconLabel.TextXAlignment = Enum.TextXAlignment.Left
    iconLabel.Parent = btn

    local label = Instance.new("TextLabel")
    label.Name = "Label"
    label.Size = UDim2.new(1, -32, 1, 0)
    label.Position = UDim2.new(0, 30, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = def.name
    label.TextColor3 = def.name == "Scripts" and Theme.Text or Theme.TextMuted
    label.Font = Theme.Font
    label.TextSize = FONT_SIZE_SMALL
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = btn

    btn.MouseEnter:Connect(function()
        if ActiveTab ~= def.name then
            tween(btn, {BackgroundTransparency = 0.7}, 0.15)
        end
    end)
    btn.MouseLeave:Connect(function()
        if ActiveTab ~= def.name then
            tween(btn, {BackgroundTransparency = 1}, 0.15)
        end
    end)
    btn.MouseButton1Click:Connect(function()
        switchTab(def.name)
    end)

    TabButtons[def.name] = btn
end

--------------------------------------------------------------------------------
-- SECTION 12: CONTENT AREA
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
-- SECTION 13: SCRIPTS TAB
--------------------------------------------------------------------------------

local ScriptsPanel = Instance.new("Frame")
ScriptsPanel.Name = "ScriptsPanel"
ScriptsPanel.Size = UDim2.new(1, 0, 1, 0)
ScriptsPanel.BackgroundTransparency = 1
ScriptsPanel.Parent = ContentArea
TabPanels["Scripts"] = ScriptsPanel

-- Search bar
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
SearchIcon.Position = UDim2.new(0, 0, 0, 0)
SearchIcon.BackgroundTransparency = 1
SearchIcon.Text = " /"
SearchIcon.TextColor3 = Theme.TextDim
SearchIcon.Font = Theme.Font
SearchIcon.TextSize = FONT_SIZE_NORMAL
SearchIcon.TextXAlignment = Enum.TextXAlignment.Center
SearchIcon.Parent = SearchContainer

local SearchBox = Instance.new("TextBox")
SearchBox.Name = "SearchBox"
SearchBox.Size = UDim2.new(1, -36, 1, 0)
SearchBox.Position = UDim2.new(0, 28, 0, 0)
SearchBox.BackgroundTransparency = 1
SearchBox.Text = ""
SearchBox.PlaceholderText = "Search scripts..."
SearchBox.PlaceholderColor3 = Theme.TextDim
SearchBox.TextColor3 = Theme.Text
SearchBox.Font = Theme.Font
SearchBox.TextSize = FONT_SIZE_NORMAL
SearchBox.TextXAlignment = Enum.TextXAlignment.Left
SearchBox.ClearTextOnFocus = false
SearchBox.Parent = SearchContainer

SearchBox.Focused:Connect(function()
    tween(SearchContainer, {BackgroundColor3 = Theme.SurfaceActive}, 0.15)
    local stroke = SearchContainer:FindFirstChildWhichIsA("UIStroke")
    if stroke then tween(stroke, {Color = Theme.Accent}, 0.15) end
end)
SearchBox.FocusLost:Connect(function()
    tween(SearchContainer, {BackgroundColor3 = Theme.Surface}, 0.15)
    local stroke = SearchContainer:FindFirstChildWhichIsA("UIStroke")
    if stroke then tween(stroke, {Color = Theme.Border}, 0.15) end
end)

-- Category filter bar
local CategoryBar = Instance.new("ScrollingFrame")
CategoryBar.Name = "CategoryBar"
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
    for _, child in ipairs(CategoryBar:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    CategoryButtons = {}

    local allCats = {"All"}
    local seen = {All = true}
    for _, cat in ipairs(categories) do
        if not seen[cat] then
            seen[cat] = true
            table.insert(allCats, cat)
        end
    end

    local totalWidth = 0
    for i, cat in ipairs(allCats) do
        local catBtn = Instance.new("TextButton")
        catBtn.Name = "Cat_" .. cat
        catBtn.Size = UDim2.new(0, #cat * 7 + 16, 0, 20)
        catBtn.BackgroundColor3 = cat == ActiveCategory and Theme.Accent or Theme.Surface
        catBtn.BackgroundTransparency = cat == ActiveCategory and 0.3 or 0.2
        catBtn.BorderSizePixel = 0
        catBtn.Text = cat
        catBtn.TextColor3 = cat == ActiveCategory and Theme.Text or Theme.TextMuted
        catBtn.Font = Theme.Font
        catBtn.TextSize = FONT_SIZE_SMALL - 1
        catBtn.LayoutOrder = i
        addCorner(catBtn, UDim.new(0, 3))
        catBtn.Parent = CategoryBar

        totalWidth = totalWidth + catBtn.Size.X.Offset + 4

        catBtn.MouseButton1Click:Connect(function()
            ActiveCategory = cat
            for cName, cBtn in pairs(CategoryButtons) do
                local isActive = cName == cat
                tween(cBtn, {
                    BackgroundColor3 = isActive and Theme.Accent or Theme.Surface,
                    BackgroundTransparency = isActive and 0.3 or 0.2,
                    TextColor3 = isActive and Theme.Text or Theme.TextMuted,
                }, 0.15)
            end
            -- Trigger filter
            filterScripts()
        end)

        CategoryButtons[cat] = catBtn
    end
    CategoryBar.CanvasSize = UDim2.new(0, totalWidth, 0, 22)
end

-- Script list
local ScriptListFrame = Instance.new("ScrollingFrame")
ScriptListFrame.Name = "ScriptList"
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

-- Loading label
local LoadingLabel = Instance.new("TextLabel")
LoadingLabel.Name = "Loading"
LoadingLabel.Size = UDim2.new(1, 0, 0, 60)
LoadingLabel.BackgroundTransparency = 1
LoadingLabel.Text = "Loading scripts..."
LoadingLabel.TextColor3 = Theme.TextDim
LoadingLabel.Font = Theme.Font
LoadingLabel.TextSize = FONT_SIZE_NORMAL
LoadingLabel.Parent = ScriptListFrame

-- Script card builder
local SelectedCard = nil

local function createScriptCard(scriptData, index)
    local card = Instance.new("TextButton")
    card.Name = "Card_" .. scriptData.folder
    card.Size = UDim2.new(1, 0, 0, CARD_HEIGHT)
    card.BackgroundColor3 = Theme.Surface
    card.BorderSizePixel = 0
    card.Text = ""
    card.AutoButtonColor = false
    card.LayoutOrder = index
    addCorner(card, Theme.CornerRadius)
    addStroke(card, Theme.Border, 1)

    -- Left accent bar (hidden by default)
    local accentBar = Instance.new("Frame")
    accentBar.Name = "AccentBar"
    accentBar.Size = UDim2.new(0, 3, 0.8, 0)
    accentBar.Position = UDim2.new(0, 0, 0.1, 0)
    accentBar.BackgroundColor3 = Theme.Accent
    accentBar.BackgroundTransparency = 1
    accentBar.BorderSizePixel = 0
    addCorner(accentBar, UDim.new(0, 2))
    accentBar.Parent = card

    -- Name
    local nameLabel = Instance.new("TextLabel")
    nameLabel.Size = UDim2.new(0.6, -10, 0, 18)
    nameLabel.Position = UDim2.new(0, 10, 0, 6)
    nameLabel.BackgroundTransparency = 1
    nameLabel.Text = scriptData.name
    nameLabel.TextColor3 = Theme.Text
    nameLabel.Font = Theme.FontBold
    nameLabel.TextSize = FONT_SIZE_TITLE
    nameLabel.TextXAlignment = Enum.TextXAlignment.Left
    nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
    nameLabel.Parent = card

    -- Description
    local descLabel = Instance.new("TextLabel")
    descLabel.Size = UDim2.new(0.75, -10, 0, 14)
    descLabel.Position = UDim2.new(0, 10, 0, 26)
    descLabel.BackgroundTransparency = 1
    descLabel.Text = scriptData.description
    descLabel.TextColor3 = Theme.TextMuted
    descLabel.Font = Theme.Font
    descLabel.TextSize = FONT_SIZE_SMALL
    descLabel.TextXAlignment = Enum.TextXAlignment.Left
    descLabel.TextTruncate = Enum.TextTruncate.AtEnd
    descLabel.Parent = card

    -- Tags row
    local tagX = 10
    if scriptData.tags and #scriptData.tags > 0 then
        for _, tag in ipairs(scriptData.tags) do
            if tagX > WINDOW_WIDTH * 0.5 then break end
            local tagLabel = Instance.new("TextLabel")
            local tagWidth = #tag * 6 + 12
            tagLabel.Size = UDim2.new(0, tagWidth, 0, 14)
            tagLabel.Position = UDim2.new(0, tagX, 0, 44)
            tagLabel.BackgroundColor3 = Theme.AccentDim
            tagLabel.BackgroundTransparency = 0.5
            tagLabel.BorderSizePixel = 0
            tagLabel.Text = tag
            tagLabel.TextColor3 = Theme.Accent
            tagLabel.Font = Theme.Font
            tagLabel.TextSize = FONT_SIZE_SMALL - 2
            addCorner(tagLabel, UDim.new(0, 3))
            tagLabel.Parent = card
            tagX = tagX + tagWidth + 4
        end
    end

    -- Version / update
    if scriptData.version or scriptData.lastUpdate then
        local metaText = ""
        if scriptData.version then metaText = "v" .. scriptData.version end
        if scriptData.lastUpdate and scriptData.lastUpdate ~= "" then
            metaText = metaText .. (metaText ~= "" and " · " or "") .. scriptData.lastUpdate
        end
        local metaLabel = Instance.new("TextLabel")
        metaLabel.Size = UDim2.new(0, 100, 0, 12)
        metaLabel.Position = UDim2.new(0, tagX + 4, 0, 45)
        metaLabel.BackgroundTransparency = 1
        metaLabel.Text = metaText
        metaLabel.TextColor3 = Theme.TextDim
        metaLabel.Font = Theme.Font
        metaLabel.TextSize = FONT_SIZE_SMALL - 2
        metaLabel.TextXAlignment = Enum.TextXAlignment.Left
        metaLabel.Parent = card
    end

    -- Buttons container
    local btnY = 8
    local btnSpacing = 4

    -- Load button
    local loadBtn = Instance.new("TextButton")
    loadBtn.Name = "LoadBtn"
    loadBtn.Size = UDim2.new(0, 48, 0, 20)
    loadBtn.Position = UDim2.new(1, -170, 0, btnY)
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

    loadBtn.MouseEnter:Connect(function()
        tween(loadBtn, {BackgroundTransparency = 0}, 0.12)
    end)
    loadBtn.MouseLeave:Connect(function()
        tween(loadBtn, {BackgroundTransparency = 0.15}, 0.12)
    end)
    loadBtn.MouseButton1Click:Connect(function()
        showToast("Loading " .. scriptData.name .. "...", "warning", 2)
        task.spawn(function()
            -- Check cache first
            local code = CacheManager.getScript(scriptData.folder)
            if not code or Settings.AutoUpdate then
                code = RepoFetcher.fetchScriptCode(scriptData.folder, scriptData.entrypoint)
                if code then
                    CacheManager.cacheScript(scriptData.folder, code)
                end
            end

            if not code then
                showToast("Failed to fetch " .. scriptData.name, "error")
                return
            end

            local fn, compileErr = loadstring(code)
            if not fn then
                showToast("Compile error: " .. tostring(compileErr):sub(1, 80), "error", 5)
                return
            end

            local success, runErr = pcall(fn)
            if success then
                showToast(scriptData.name .. " loaded!", "success")
            else
                showToast("Runtime error: " .. tostring(runErr):sub(1, 80), "error", 5)
            end
        end)
    end)

    -- Copy URL button
    local copyBtn = Instance.new("TextButton")
    copyBtn.Name = "CopyBtn"
    copyBtn.Size = UDim2.new(0, 54, 0, 20)
    copyBtn.Position = UDim2.new(1, -118, 0, btnY)
    copyBtn.BackgroundColor3 = Theme.Surface
    copyBtn.BackgroundTransparency = 0
    copyBtn.BorderSizePixel = 0
    copyBtn.Text = "Copy"
    copyBtn.TextColor3 = Theme.TextMuted
    copyBtn.Font = Theme.Font
    copyBtn.TextSize = FONT_SIZE_SMALL
    copyBtn.AutoButtonColor = false
    addCorner(copyBtn, UDim.new(0, 3))
    addStroke(copyBtn, Theme.Border, 1)
    copyBtn.Parent = card

    copyBtn.MouseEnter:Connect(function()
        tween(copyBtn, {BackgroundColor3 = Theme.SurfaceHover}, 0.12)
    end)
    copyBtn.MouseLeave:Connect(function()
        tween(copyBtn, {BackgroundColor3 = Theme.Surface}, 0.12)
    end)
    copyBtn.MouseButton1Click:Connect(function()
        local rawUrl = RAW_BASE .. "/" .. SCRIPTS_PATH .. "/" .. scriptData.folder .. "/" .. (scriptData.entrypoint or "script.lua")
        if setclipboard then
            setclipboard(rawUrl)
            showToast("URL copied!", "success", 2)
        elseif toclipboard then
            toclipboard(rawUrl)
            showToast("URL copied!", "success", 2)
        else
            showToast("Clipboard not supported", "warning", 2)
        end
    end)

    -- Config button
    local configBtn = Instance.new("TextButton")
    configBtn.Name = "ConfigBtn"
    configBtn.Size = UDim2.new(0, 54, 0, 20)
    configBtn.Position = UDim2.new(1, -60, 0, btnY)
    configBtn.BackgroundColor3 = Theme.Surface
    configBtn.BackgroundTransparency = 0
    configBtn.BorderSizePixel = 0
    configBtn.Text = "Config"
    configBtn.TextColor3 = Theme.TextMuted
    configBtn.Font = Theme.Font
    configBtn.TextSize = FONT_SIZE_SMALL
    configBtn.AutoButtonColor = false
    addCorner(configBtn, UDim.new(0, 3))
    addStroke(configBtn, Theme.Border, 1)
    configBtn.Parent = card

    configBtn.MouseEnter:Connect(function()
        tween(configBtn, {BackgroundColor3 = Theme.SurfaceHover}, 0.12)
    end)
    configBtn.MouseLeave:Connect(function()
        tween(configBtn, {BackgroundColor3 = Theme.Surface}, 0.12)
    end)
    configBtn.MouseButton1Click:Connect(function()
        -- Lazy-load config
        task.spawn(function()
            local config = CacheManager.getConfig(scriptData.folder)
            if not config then
                config = RepoFetcher.fetchConfig(scriptData.folder)
                if config then
                    CacheManager.cacheConfig(scriptData.folder, config)
                end
            end
            if config then
                showConfigPanel(scriptData.name, config)
            else
                showToast("No config found for " .. scriptData.name, "warning", 2)
            end
        end)
    end)

    -- Author line at bottom
    local authorLabel = Instance.new("TextLabel")
    authorLabel.Size = UDim2.new(0.4, 0, 0, 12)
    authorLabel.Position = UDim2.new(1, -170, 1, -16)
    authorLabel.BackgroundTransparency = 1
    authorLabel.Text = "by " .. (scriptData.author or "Unknown")
    authorLabel.TextColor3 = Theme.TextDim
    authorLabel.Font = Theme.Font
    authorLabel.TextSize = FONT_SIZE_SMALL - 2
    authorLabel.TextXAlignment = Enum.TextXAlignment.Left
    authorLabel.Parent = card

    -- Hover effects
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
            local oldBar = SelectedCard:FindFirstChild("AccentBar")
            if oldBar then tween(oldBar, {BackgroundTransparency = 1}, 0.12) end
            local oldStroke = SelectedCard:FindFirstChildWhichIsA("UIStroke")
            if oldStroke then tween(oldStroke, {Color = Theme.Border}, 0.12) end
        end
        SelectedCard = card
        tween(card, {BackgroundColor3 = Theme.SurfaceActive}, 0.12)
        tween(accentBar, {BackgroundTransparency = 0}, 0.12)
        local stroke = card:FindFirstChildWhichIsA("UIStroke")
        if stroke then tween(stroke, {Color = Theme.Accent}, 0.12) end
    end)

    return card
end

-- Config panel overlay
local ConfigOverlay = Instance.new("Frame")
ConfigOverlay.Name = "ConfigOverlay"
ConfigOverlay.Size = UDim2.new(1, 0, 1, 0)
ConfigOverlay.BackgroundColor3 = Theme.Background
ConfigOverlay.BackgroundTransparency = 0.3
ConfigOverlay.BorderSizePixel = 0
ConfigOverlay.Visible = false
ConfigOverlay.ZIndex = 10
ConfigOverlay.Parent = ContentArea

local ConfigPanel = Instance.new("Frame")
ConfigPanel.Name = "ConfigPanel"
ConfigPanel.Size = UDim2.new(0, 300, 0, 280)
ConfigPanel.Position = UDim2.new(0.5, -150, 0.5, -140)
ConfigPanel.BackgroundColor3 = Theme.Panel
ConfigPanel.BorderSizePixel = 0
ConfigPanel.ZIndex = 11
addCorner(ConfigPanel, Theme.CornerRadiusLg)
addStroke(ConfigPanel, Theme.Accent, 1)
ConfigPanel.Parent = ConfigOverlay

local configTitle = Instance.new("TextLabel")
configTitle.Name = "Title"
configTitle.Size = UDim2.new(1, -40, 0, 30)
configTitle.Position = UDim2.new(0, 12, 0, 8)
configTitle.BackgroundTransparency = 1
configTitle.Text = "Config"
configTitle.TextColor3 = Theme.Text
configTitle.Font = Theme.FontBold
configTitle.TextSize = FONT_SIZE_TITLE
configTitle.TextXAlignment = Enum.TextXAlignment.Left
configTitle.ZIndex = 12
configTitle.Parent = ConfigPanel

local configClose = Instance.new("TextButton")
configClose.Size = UDim2.new(0, 28, 0, 28)
configClose.Position = UDim2.new(1, -32, 0, 4)
configClose.BackgroundTransparency = 1
configClose.Text = "×"
configClose.TextColor3 = Theme.TextMuted
configClose.Font = Theme.Font
configClose.TextSize = 18
configClose.ZIndex = 12
configClose.Parent = ConfigPanel
configClose.MouseButton1Click:Connect(function()
    ConfigOverlay.Visible = false
end)

local configContent = Instance.new("ScrollingFrame")
configContent.Name = "Content"
configContent.Size = UDim2.new(1, -16, 1, -44)
configContent.Position = UDim2.new(0, 8, 0, 40)
configContent.BackgroundTransparency = 1
configContent.BorderSizePixel = 0
configContent.ScrollBarThickness = 2
configContent.ScrollBarImageColor3 = Theme.Accent
configContent.AutomaticCanvasSize = Enum.AutomaticSize.Y
configContent.ZIndex = 12
configContent.Parent = ConfigPanel

local configContentLayout = Instance.new("UIListLayout")
configContentLayout.Padding = UDim.new(0, 4)
configContentLayout.SortOrder = Enum.SortOrder.LayoutOrder
configContentLayout.Parent = configContent

function showConfigPanel(scriptName, config)
    configTitle.Text = scriptName .. " Config"
    -- Clear old entries
    for _, child in ipairs(configContent:GetChildren()) do
        if child:IsA("TextLabel") then child:Destroy() end
    end

    local order = 0
    local function addField(key, value)
        order = order + 1
        local field = Instance.new("TextLabel")
        field.Size = UDim2.new(1, 0, 0, 18)
        field.BackgroundTransparency = 1
        field.RichText = true
        field.Text = string.format(
            '<font color="#%s">%s:</font> <font color="#%s">%s</font>',
            "8888A0", tostring(key),
            "DCDCE4", tostring(value)
        )
        field.TextColor3 = Theme.Text
        field.Font = Theme.Font
        field.TextSize = FONT_SIZE_SMALL
        field.TextXAlignment = Enum.TextXAlignment.Left
        field.LayoutOrder = order
        field.ZIndex = 12
        field.Parent = configContent
    end

    for key, value in pairs(config) do
        if type(value) == "table" then
            addField(key, HttpService:JSONEncode(value))
        else
            addField(key, value)
        end
    end

    ConfigOverlay.Visible = true
end

-- Filter function
local CardInstances = {}

function filterScripts()
    local query = SearchBox.Text:lower()
    local visibleCount = 0

    for _, cardData in ipairs(CardInstances) do
        local script = cardData.scriptData
        local card = cardData.card

        local matchesSearch = query == ""
        if not matchesSearch then
            if script.name:lower():find(query, 1, true) then
                matchesSearch = true
            elseif script.description:lower():find(query, 1, true) then
                matchesSearch = true
            else
                for _, tag in ipairs(script.tags or {}) do
                    if tag:lower():find(query, 1, true) then
                        matchesSearch = true
                        break
                    end
                end
            end
        end

        local matchesCategory = ActiveCategory == "All" or script.category == ActiveCategory

        local visible = matchesSearch and matchesCategory
        card.Visible = visible
        if visible then visibleCount = visibleCount + 1 end
    end

    LoadingLabel.Visible = visibleCount == 0 and #CardInstances > 0
    if visibleCount == 0 and #CardInstances > 0 then
        LoadingLabel.Text = "No scripts match your search."
    end
end

-- Debounced search
local searchDebounce = nil
SearchBox:GetPropertyChangedSignal("Text"):Connect(function()
    if searchDebounce then
        task.cancel(searchDebounce)
    end
    searchDebounce = task.delay(0.2, function()
        filterScripts()
        searchDebounce = nil
    end)
end)

--------------------------------------------------------------------------------
-- SECTION 14: UPDATES TAB
--------------------------------------------------------------------------------

local UpdatesPanel = Instance.new("Frame")
UpdatesPanel.Name = "UpdatesPanel"
UpdatesPanel.Size = UDim2.new(1, 0, 1, 0)
UpdatesPanel.BackgroundTransparency = 1
UpdatesPanel.Visible = false
UpdatesPanel.Parent = ContentArea
TabPanels["Updates"] = UpdatesPanel

local updatesHeader = Instance.new("TextLabel")
updatesHeader.Size = UDim2.new(1, -16, 0, 28)
updatesHeader.Position = UDim2.new(0, 10, 0, 8)
updatesHeader.BackgroundTransparency = 1
updatesHeader.Text = "Changelog"
updatesHeader.TextColor3 = Theme.Text
updatesHeader.Font = Theme.FontBold
updatesHeader.TextSize = FONT_SIZE_HEADER
updatesHeader.TextXAlignment = Enum.TextXAlignment.Left
updatesHeader.Parent = UpdatesPanel

local updatesScroll = Instance.new("ScrollingFrame")
updatesScroll.Size = UDim2.new(1, -16, 1, -44)
updatesScroll.Position = UDim2.new(0, 8, 0, 40)
updatesScroll.BackgroundColor3 = Theme.Surface
updatesScroll.BackgroundTransparency = 0.5
updatesScroll.BorderSizePixel = 0
updatesScroll.ScrollBarThickness = 3
updatesScroll.ScrollBarImageColor3 = Theme.Accent
updatesScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
addCorner(updatesScroll, Theme.CornerRadius)
addStroke(updatesScroll, Theme.Border, 1)
updatesScroll.Parent = UpdatesPanel

local updatesText = Instance.new("TextLabel")
updatesText.Name = "ChangelogText"
updatesText.Size = UDim2.new(1, -16, 0, 0)
updatesText.Position = UDim2.new(0, 8, 0, 8)
updatesText.BackgroundTransparency = 1
updatesText.Text = "Loading changelog..."
updatesText.TextColor3 = Theme.TextMuted
updatesText.Font = Theme.Font
updatesText.TextSize = FONT_SIZE_SMALL
updatesText.TextXAlignment = Enum.TextXAlignment.Left
updatesText.TextYAlignment = Enum.TextYAlignment.Top
updatesText.TextWrapped = true
updatesText.AutomaticSize = Enum.AutomaticSize.Y
updatesText.Parent = updatesScroll

--------------------------------------------------------------------------------
-- SECTION 15: SETTINGS TAB
--------------------------------------------------------------------------------

local SettingsPanel = Instance.new("Frame")
SettingsPanel.Name = "SettingsPanel"
SettingsPanel.Size = UDim2.new(1, 0, 1, 0)
SettingsPanel.BackgroundTransparency = 1
SettingsPanel.Visible = false
SettingsPanel.Parent = ContentArea
TabPanels["Settings"] = SettingsPanel

local settingsHeader = Instance.new("TextLabel")
settingsHeader.Size = UDim2.new(1, -16, 0, 28)
settingsHeader.Position = UDim2.new(0, 10, 0, 8)
settingsHeader.BackgroundTransparency = 1
settingsHeader.Text = "Settings"
settingsHeader.TextColor3 = Theme.Text
settingsHeader.Font = Theme.FontBold
settingsHeader.TextSize = FONT_SIZE_HEADER
settingsHeader.TextXAlignment = Enum.TextXAlignment.Left
settingsHeader.Parent = SettingsPanel

local settingsList = Instance.new("Frame")
settingsList.Size = UDim2.new(1, -16, 1, -44)
settingsList.Position = UDim2.new(0, 8, 0, 40)
settingsList.BackgroundTransparency = 1
settingsList.Parent = SettingsPanel

local settingsLayout = Instance.new("UIListLayout")
settingsLayout.SortOrder = Enum.SortOrder.LayoutOrder
settingsLayout.Padding = UDim.new(0, 6)
settingsLayout.Parent = settingsList

-- Toggle builder
local function createToggle(parent, text, default, order, callback)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 30)
    row.BackgroundColor3 = Theme.Surface
    row.BackgroundTransparency = 0.3
    row.BorderSizePixel = 0
    row.LayoutOrder = order
    addCorner(row, Theme.CornerRadius)
    row.Parent = parent

    local label = Instance.new("TextLabel")
    label.Size = UDim2.new(0.7, 0, 1, 0)
    label.Position = UDim2.new(0, 10, 0, 0)
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextColor3 = Theme.Text
    label.Font = Theme.Font
    label.TextSize = FONT_SIZE_NORMAL
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Parent = row

    local toggleBg = Instance.new("Frame")
    toggleBg.Size = UDim2.new(0, 36, 0, 18)
    toggleBg.Position = UDim2.new(1, -48, 0.5, -9)
    toggleBg.BackgroundColor3 = default and Theme.Accent or Theme.Border
    toggleBg.BorderSizePixel = 0
    addCorner(toggleBg, UDim.new(1, 0))
    toggleBg.Parent = row

    local toggleKnob = Instance.new("Frame")
    toggleKnob.Size = UDim2.new(0, 14, 0, 14)
    toggleKnob.Position = UDim2.new(0, default and 20 or 2, 0.5, -7)
    toggleKnob.BackgroundColor3 = Theme.Text
    toggleKnob.BorderSizePixel = 0
    addCorner(toggleKnob, UDim.new(1, 0))
    toggleKnob.Parent = toggleBg

    local state = default
    local toggleBtn = Instance.new("TextButton")
    toggleBtn.Size = UDim2.new(1, 0, 1, 0)
    toggleBtn.BackgroundTransparency = 1
    toggleBtn.Text = ""
    toggleBtn.Parent = row

    toggleBtn.MouseButton1Click:Connect(function()
        state = not state
        tween(toggleBg, {BackgroundColor3 = state and Theme.Accent or Theme.Border}, 0.2)
        tween(toggleKnob, {Position = UDim2.new(0, state and 20 or 2, 0.5, -7)}, 0.2)
        if callback then callback(state) end
    end)

    return row
end

createToggle(settingsList, "Auto update scripts", Settings.AutoUpdate, 1, function(val)
    Settings.AutoUpdate = val
    CacheManager.saveSettings()
end)

createToggle(settingsList, "Cache scripts locally", Settings.CacheLocally, 2, function(val)
    Settings.CacheLocally = val
    CacheManager.saveSettings()
end)

-- Accent dropdown
local accentRow = Instance.new("Frame")
accentRow.Size = UDim2.new(1, 0, 0, 30)
accentRow.BackgroundColor3 = Theme.Surface
accentRow.BackgroundTransparency = 0.3
accentRow.BorderSizePixel = 0
accentRow.LayoutOrder = 3
addCorner(accentRow, Theme.CornerRadius)
accentRow.Parent = settingsList

local accentLabel = Instance.new("TextLabel")
accentLabel.Size = UDim2.new(0.5, 0, 1, 0)
accentLabel.Position = UDim2.new(0, 10, 0, 0)
accentLabel.BackgroundTransparency = 1
accentLabel.Text = "Theme accent"
accentLabel.TextColor3 = Theme.Text
accentLabel.Font = Theme.Font
accentLabel.TextSize = FONT_SIZE_NORMAL
accentLabel.TextXAlignment = Enum.TextXAlignment.Left
accentLabel.Parent = accentRow

local accentBtnX = 0
for accentName, accentColor in pairs(AccentPresets) do
    local abtn = Instance.new("TextButton")
    abtn.Size = UDim2.new(0, 56, 0, 20)
    abtn.Position = UDim2.new(1, -180 + accentBtnX, 0.5, -10)
    abtn.BackgroundColor3 = accentColor
    abtn.BackgroundTransparency = 0.3
    abtn.BorderSizePixel = 0
    abtn.Text = accentName
    abtn.TextColor3 = Theme.Text
    abtn.Font = Theme.Font
    abtn.TextSize = FONT_SIZE_SMALL - 1
    abtn.AutoButtonColor = false
    addCorner(abtn, UDim.new(0, 3))
    if Settings.AccentName == accentName then
        addStroke(abtn, Theme.Text, 1)
    end
    abtn.Parent = accentRow

    abtn.MouseButton1Click:Connect(function()
        Settings.AccentName = accentName
        Theme.Accent = accentColor
        Theme.AccentHover = Color3.fromRGB(
            math.min(255, accentColor.R * 255 + 20),
            math.min(255, accentColor.G * 255 + 20),
            math.min(255, accentColor.B * 255 + 20)
        )
        Theme.AccentDim = Color3.fromRGB(
            accentColor.R * 255 * 0.6,
            accentColor.G * 255 * 0.6,
            accentColor.B * 255 * 0.6
        )
        CacheManager.saveSettings()
        showToast("Accent set to " .. accentName .. ". Reload to apply fully.", "success", 3)
    end)

    accentBtnX = accentBtnX + 60
end

-- Clear cache button
local clearCacheRow = Instance.new("Frame")
clearCacheRow.Size = UDim2.new(1, 0, 0, 36)
clearCacheRow.BackgroundTransparency = 1
clearCacheRow.LayoutOrder = 5
clearCacheRow.Parent = settingsList

local clearCacheBtn = Instance.new("TextButton")
clearCacheBtn.Size = UDim2.new(0, 120, 0, 28)
clearCacheBtn.Position = UDim2.new(0, 0, 0, 4)
clearCacheBtn.BackgroundColor3 = Theme.Error
clearCacheBtn.BackgroundTransparency = 0.6
clearCacheBtn.BorderSizePixel = 0
clearCacheBtn.Text = "Clear Cache"
clearCacheBtn.TextColor3 = Theme.Text
clearCacheBtn.Font = Theme.Font
clearCacheBtn.TextSize = FONT_SIZE_NORMAL
clearCacheBtn.AutoButtonColor = false
addCorner(clearCacheBtn, Theme.CornerRadius)
clearCacheBtn.Parent = clearCacheRow

clearCacheBtn.MouseEnter:Connect(function()
    tween(clearCacheBtn, {BackgroundTransparency = 0.3}, 0.12)
end)
clearCacheBtn.MouseLeave:Connect(function()
    tween(clearCacheBtn, {BackgroundTransparency = 0.6}, 0.12)
end)
clearCacheBtn.MouseButton1Click:Connect(function()
    CacheManager.clearAll()
    showToast("Cache cleared.", "success", 2)
end)

--------------------------------------------------------------------------------
-- SECTION 16: CREDITS TAB
--------------------------------------------------------------------------------

local CreditsPanel = Instance.new("Frame")
CreditsPanel.Name = "CreditsPanel"
CreditsPanel.Size = UDim2.new(1, 0, 1, 0)
CreditsPanel.BackgroundTransparency = 1
CreditsPanel.Visible = false
CreditsPanel.Parent = ContentArea
TabPanels["Credits"] = CreditsPanel

local creditsHeader = Instance.new("TextLabel")
creditsHeader.Size = UDim2.new(1, -16, 0, 28)
creditsHeader.Position = UDim2.new(0, 10, 0, 8)
creditsHeader.BackgroundTransparency = 1
creditsHeader.Text = "Credits"
creditsHeader.TextColor3 = Theme.Text
creditsHeader.Font = Theme.FontBold
creditsHeader.TextSize = FONT_SIZE_HEADER
creditsHeader.TextXAlignment = Enum.TextXAlignment.Left
creditsHeader.Parent = CreditsPanel

local creditsContent = Instance.new("Frame")
creditsContent.Size = UDim2.new(1, -16, 1, -44)
creditsContent.Position = UDim2.new(0, 8, 0, 40)
creditsContent.BackgroundColor3 = Theme.Surface
creditsContent.BackgroundTransparency = 0.5
creditsContent.BorderSizePixel = 0
addCorner(creditsContent, Theme.CornerRadius)
addStroke(creditsContent, Theme.Border, 1)
creditsContent.Parent = CreditsPanel

local creditsPad = addPadding(creditsContent, 12, 12, 14, 14)

local creditsLayout = Instance.new("UIListLayout")
creditsLayout.SortOrder = Enum.SortOrder.LayoutOrder
creditsLayout.Padding = UDim.new(0, 8)
creditsLayout.Parent = creditsContent

local function addCreditLine(text, color, size, order)
    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, 0, 0, size + 6)
    lbl.BackgroundTransparency = 1
    lbl.Text = text
    lbl.TextColor3 = color or Theme.Text
    lbl.Font = Theme.Font
    lbl.TextSize = size or FONT_SIZE_NORMAL
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.TextWrapped = true
    lbl.LayoutOrder = order or 0
    lbl.Parent = creditsContent
    return lbl
end

addCreditLine("Bastion Script Loader", Theme.Text, FONT_SIZE_TITLE, 1)
addCreditLine("Version " .. LOADER_VERSION, Theme.Accent, FONT_SIZE_SMALL, 2)
addCreditLine("", Theme.Transparent, 4, 3) -- spacer
addCreditLine("UI & Loader", Theme.TextMuted, FONT_SIZE_SMALL, 4)
addCreditLine("Built with Bastion Loader Framework", Theme.Text, FONT_SIZE_NORMAL, 5)
addCreditLine("", Theme.Transparent, 4, 6) -- spacer
addCreditLine("Repository", Theme.TextMuted, FONT_SIZE_SMALL, 7)
addCreditLine(REPO_OWNER .. "/" .. REPO_NAME, Theme.Accent, FONT_SIZE_NORMAL, 8)
addCreditLine("", Theme.Transparent, 4, 9)
addCreditLine("Environment", Theme.TextMuted, FONT_SIZE_SMALL, 10)
addCreditLine(
    (httpRequest and "HTTP: Executor API" or "HTTP: game:HttpGet (limited)") ..
    "\n" .. (FS.supported() and "FileSystem: Available" or "FileSystem: Not available"),
    Theme.Text, FONT_SIZE_SMALL, 11
)

--------------------------------------------------------------------------------
-- SECTION 17: INITIALIZATION
--------------------------------------------------------------------------------

local function initialize()
    -- Load saved settings
    CacheManager.loadSettings()
    CacheManager.init()

    -- Fetch scripts
    task.spawn(function()
        ScriptList = RepoFetcher.loadAllScripts()

        -- Update status
        updateStatus(RepoOnline)

        -- Update changelog
        updatesText.Text = ChangelogText

        -- Clear loading
        LoadingLabel.Visible = false

        if #ScriptList == 0 then
            LoadingLabel.Visible = true
            if RepoOnline then
                LoadingLabel.Text = "No scripts found in repository."
            else
                LoadingLabel.Text = "Could not connect to repository.\nCheck REPO_OWNER and REPO_NAME at the top of the script."
            end
            return
        end

        -- Build categories
        local categories = {}
        for _, s in ipairs(ScriptList) do
            table.insert(categories, s.category)
        end
        buildCategoryButtons(categories)

        -- Build cards
        for i, scriptData in ipairs(ScriptList) do
            local card = createScriptCard(scriptData, i)
            card.Parent = ScriptListFrame
            table.insert(CardInstances, {
                card = card,
                scriptData = scriptData,
            })
        end

        showToast(#ScriptList .. " scripts loaded", "success", 3)
    end)
end

-- Run
initialize()

-- Entrance animation
MainFrame.BackgroundTransparency = 1
MainFrame.Size = UDim2.new(0, WINDOW_WIDTH, 0, 0)
task.delay(0.05, function()
    tween(MainFrame, {
        Size = UDim2.new(0, WINDOW_WIDTH, 0, WINDOW_HEIGHT),
        BackgroundTransparency = 0,
    }, 0.35, Enum.EasingStyle.Back)
end)

--------------------------------------------------------------------------------
-- SECTION 18: CLEANUP ON LEAVE
--------------------------------------------------------------------------------

Players.PlayerRemoving:Connect(function(player)
    if player == LocalPlayer then
        CacheManager.saveSettings()
    end
end)
