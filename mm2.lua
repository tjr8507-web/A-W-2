-- ==========================================
-- SINGLETON GUARD
-- ==========================================
if _G.AWMM2_Cleanup then
    pcall(_G.AWMM2_Cleanup)
    task.wait(0.15)
end
-- ==========================================
-- SERVICES
-- ==========================================
local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CoreGui          = game:GetService("CoreGui")
local Workspace        = game:GetService("Workspace")
local camera      = Workspace.CurrentCamera
local localPlayer = Players.LocalPlayer
local mouse       = localPlayer:GetMouse()
-- ==========================================
-- FLUENT UI
-- ==========================================
local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
local Window = Fluent:CreateWindow({
    Title       = "AW MM2 HUB",
    SubTitle    = "Credit: aimxxz",
    TabWidth    = 160,
    Size        = UDim2.fromOffset(580, 500),
    Acrylic     = true,
    Theme       = "Dark",
    Minimizable = true
})
-- Grab direct reference to Fluent ScreenGui
local fluentGui = nil
for _, gui in ipairs(CoreGui:GetChildren()) do
    if gui:IsA("ScreenGui") and gui.Name == "Fluent" then
        fluentGui = gui
        break
    end
end
if not fluentGui then
    local pg = localPlayer:FindFirstChildOfClass("PlayerGui")
    if pg then
        for _, gui in ipairs(pg:GetChildren()) do
            if gui:IsA("ScreenGui") and gui.Name == "Fluent" then
                fluentGui = gui
                break
            end
        end
    end
end
local Tabs = {
    ESP  = Window:AddTab({ Title = "ESP",   Icon = "eye"       }),
    LOCK = Window:AddTab({ Title = "Combat", Icon = "crosshair" })
}
-- ==========================================
-- RANDOM IDs
-- ==========================================
local GUN_ESP_ID    = "G_" .. tostring(math.random(10000, 99999))
local PLAYER_ESP_ID = "P_" .. tostring(math.random(10000, 99999))
-- ==========================================
-- STATE FLAGS
-- ==========================================
local gunDropESP_Enabled = false
local playerESP_Enabled  = false
local silentAim_Enabled  = false
local noclipEnabled      = false
-- ==========================================
-- CONNECTION REGISTRY
-- ==========================================
local _connections = {}
local function track(conn)
    table.insert(_connections, conn)
    return conn
end
-- ==========================================
-- GUN DROP ESP
-- ==========================================
local gunDropConnections = {}
local function isGunDropInstance(object)
    if not object then return false end
    if object.Name == "GunDrop" then return true end
    if object:FindFirstChild("GunDropClips") or object.Name == "GunDropClips" then return true end
    if string.find(string.lower(object.Name), "gundrop") then return true end
    return false
end
local function applyGunESP(child)
    if not child or not child.Parent then return end
    if child:FindFirstChild(GUN_ESP_ID) then return end
    local highlight               = Instance.new("Highlight")
    highlight.Name                = GUN_ESP_ID
    highlight.FillColor           = Color3.fromRGB(0, 255, 0)
    highlight.OutlineColor        = Color3.fromRGB(255, 255, 255)
    highlight.FillTransparency    = 0.40
    highlight.OutlineTransparency = 0
    highlight.Adornee             = child
    highlight.Parent              = child
end
local function watchForGunDrop(parent)
    if not parent then return end
    for _, child in ipairs(parent:GetChildren()) do
        if isGunDropInstance(child) then applyGunESP(child) end
    end
    local c1 = parent.ChildAdded:Connect(function(child)
        task.wait(0.1)
        if not child or not child.Parent then return end
        if isGunDropInstance(child) then
            applyGunESP(child)
        elseif child:IsA("Model") or child:IsA("Folder") then
            for _, sub in ipairs(child:GetChildren()) do
                if isGunDropInstance(sub) then applyGunESP(sub) end
            end
        end
    end)
    table.insert(gunDropConnections, c1)
    local c2 = parent.DescendantAdded:Connect(function(desc)
        if not desc or not desc.Parent then return end
        if desc.Name == "GunDropClips" then
            applyGunESP(desc.Parent)
        elseif desc.Name == "GunDrop" then
            applyGunESP(desc)
        end
    end)
    table.insert(gunDropConnections, c2)
end
local function enableGunDropESP()
    watchForGunDrop(Workspace)
    for _, folder in ipairs(Workspace:GetChildren()) do
        if folder:IsA("Folder") or folder:IsA("Model") then
            watchForGunDrop(folder)
        end
    end
end
local function disableGunDropESP()
    for _, conn in ipairs(gunDropConnections) do conn:Disconnect() end
    gunDropConnections = {}
    for _, child in ipairs(Workspace:GetDescendants()) do
        if child:IsA("Highlight") and child.Name == GUN_ESP_ID then
            child:Destroy()
        end
    end
end
-- ==========================================
-- PLAYER ESP
-- ==========================================
local function hasWeapon(player, weaponName)
    if player.Character and player.Character:FindFirstChild(weaponName) then return true end
    if player:FindFirstChild("Backpack") and player.Backpack:FindFirstChild(weaponName) then return true end
    return false
end
local function addHighlight(player)
    if not player.Character then return end
    local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 then return end
    local highlight = player.Character:FindFirstChild(PLAYER_ESP_ID)
    if not highlight then
        highlight                     = Instance.new("Highlight")
        highlight.Name                = PLAYER_ESP_ID
        highlight.Parent              = player.Character
        highlight.OutlineTransparency = 0.50
        highlight.FillTransparency    = 0.50
        highlight.OutlineColor        = Color3.fromRGB(255, 255, 255)
    end
    if hasWeapon(player, "Knife") then
        highlight.FillColor = Color3.fromRGB(255, 0, 0)
    elseif hasWeapon(player, "Gun") then
        highlight.FillColor = Color3.fromRGB(150, 0, 255)
    else
        highlight.FillColor = Color3.fromRGB(255, 255, 255)
    end
end
local function removeAllPlayerESP()
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Character and player.Character:FindFirstChild(PLAYER_ESP_ID) then
            player.Character[PLAYER_ESP_ID]:Destroy()
        end
    end
end
-- ==========================================
-- SILENT AIM
-- Redirects Mouse.Hit to the nearest valid target
-- without moving the camera. Your crosshair stays
-- where it is but bullets go to the target.
-- ==========================================
local FOV_RADIUS        = 150
local MAX_DISTANCE      = 200
local PREDICTION_FACTOR = 0.20
-- FOV Drawing circle
local fovCircle        = Drawing.new("Circle")
fovCircle.Visible      = false
fovCircle.Color        = Color3.fromRGB(255, 255, 255)
fovCircle.Thickness    = 1
fovCircle.NumSides     = 64
fovCircle.Radius       = FOV_RADIUS
fovCircle.Filled       = false
fovCircle.Transparency = 0.5
-- Prediction state
local lastTargetPos  = nil
local lastTargetTime = nil
local function isValidPlayerTarget(model)
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= localPlayer and p.Character == model then return true end
    end
    return false
end
local function getMousePosition()
    return UserInputService:GetMouseLocation()
end
local function getNearestTargetInFOV()
    local character = localPlayer.Character
    if not character then return nil end
    local rootPart = character:FindFirstChild("HumanoidRootPart")
    if not rootPart then return nil end
    local mousePos     = getMousePosition()
    local nearest      = nil
    local shortestDist = FOV_RADIUS  -- screen-distance based selection
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= localPlayer and player.Character then
            local targetRoot = player.Character:FindFirstChild("HumanoidRootPart")
            local humanoid   = player.Character:FindFirstChildOfClass("Humanoid")
            if targetRoot and humanoid and humanoid.Health > 0 then
                local worldDist = (rootPart.Position - targetRoot.Position).Magnitude
                if worldDist <= MAX_DISTANCE then
                    local screenPos, onScreen = camera:WorldToViewportPoint(targetRoot.Position)
                    if onScreen then
                        local targetCoord = Vector2.new(screenPos.X, screenPos.Y)
                        local mouseDist   = (mousePos - targetCoord).Magnitude
                        if mouseDist < shortestDist then
                            shortestDist = mouseDist
                            nearest      = targetRoot
                        end
                    end
                end
            end
        end
    end
    return nearest
end
-- Returns the predicted aim position for the current best target
local function getSilentAimPosition()
    local target = getNearestTargetInFOV()
    if not target then
        lastTargetPos  = nil
        lastTargetTime = nil
        return nil
    end
    local now         = tick()
    local aimPosition = target.Position
    if lastTargetPos and lastTargetTime then
        local dt = now - lastTargetTime
        if dt > 0 and dt < 0.5 then
            local velocity = (target.Position - lastTargetPos) / dt
            aimPosition    = target.Position + velocity * PREDICTION_FACTOR
        end
    end
    lastTargetPos  = target.Position
    lastTargetTime = now
    return aimPosition
end
-- Mouse.Hit metatable hook for silent aim
local mouseMetaHooked = false
local originalIndex   = nil
local function hookMouse()
    if mouseMetaHooked then return end
    mouseMetaHooked = true
    local mt = getrawmetatable(mouse)
    originalIndex = mt.__index
    if setreadonly then setreadonly(mt, false) end
    if make_writeable then make_writeable(mt) end
    mt.__index = newcclosure(function(self, key)
        if silentAim_Enabled and (key == "Hit" or key == "Target") then
            local aimPos = getSilentAimPosition()
            if aimPos then
                if key == "Hit" then
                    return CFrame.new(aimPos)
                elseif key == "Target" then
                    local target = getNearestTargetInFOV()
                    if target then return target end
                end
            end
        end
        return originalIndex(self, key)
    end)
end
local function unhookMouse()
    if not mouseMetaHooked then return end
    mouseMetaHooked = false
    local mt = getrawmetatable(mouse)
    if setreadonly then setreadonly(mt, false) end
    if make_writeable then make_writeable(mt) end
    if originalIndex then
        mt.__index = originalIndex
        originalIndex = nil
    end
end
-- ==========================================
-- NOCLIP
-- ==========================================
local noclipConn = nil
local function enableNoclip()
    if noclipConn then return end
    noclipConn = RunService.Stepped:Connect(function()
        local char = localPlayer.Character
        if not char then return end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = false
            end
        end
    end)
end
local function disableNoclip()
    if noclipConn then
        noclipConn:Disconnect()
        noclipConn = nil
    end
    local char = localPlayer.Character
    if char then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                part.CanCollide = true
            end
        end
    end
end
-- ==========================================
-- UI VISIBILITY TOGGLE  (Left Ctrl)
-- ==========================================
local isUIVisible   = true
local UI_TOGGLE_KEY = Enum.KeyCode.LeftControl
local function toggleUI()
    isUIVisible = not isUIVisible
    if fluentGui then
        fluentGui.Enabled = isUIVisible
        return
    end
    -- Fallback search
    local searchIn = { CoreGui, localPlayer:FindFirstChildOfClass("PlayerGui") }
    for _, container in ipairs(searchIn) do
        if container then
            for _, gui in ipairs(container:GetChildren()) do
                if gui:IsA("ScreenGui") and gui.Name == "Fluent" then
                    gui.Enabled = isUIVisible
                    fluentGui   = gui
                end
            end
        end
    end
end
-- ==========================================
-- INPUT HANDLER
-- ==========================================
track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == UI_TOGGLE_KEY then
        toggleUI()
    end
end))
-- ==========================================
-- RENDER LOOP  (FOV circle update only)
-- ==========================================
track(RunService.RenderStepped:Connect(function()
    if not silentAim_Enabled then
        fovCircle.Visible = false
        return
    end
    fovCircle.Visible  = true
    fovCircle.Position = getMousePosition()
    -- Green when a valid target is inside FOV, white otherwise
    local target = getNearestTargetInFOV()
    if target then
        fovCircle.Color = Color3.fromRGB(0, 255, 100)
    else
        fovCircle.Color = Color3.fromRGB(255, 255, 255)
    end
end))
-- ==========================================
-- BACKGROUND ESP LOOP
-- ==========================================
local _espRunning = true
task.spawn(function()
    while _espRunning do
        task.wait(0.5)
        if playerESP_Enabled then
            for _, player in ipairs(Players:GetPlayers()) do
                if player ~= localPlayer then
                    addHighlight(player)
                end
            end
        end
    end
end)
-- ==========================================
-- GUI TOGGLES
-- ==========================================
-- ESP Tab
Tabs.ESP:AddToggle("GunDropToggle", {Title = "Gun Drop ESP", Default = false}):OnChanged(function(value)
    gunDropESP_Enabled = value
    if value then enableGunDropESP() else disableGunDropESP() end
end)
Tabs.ESP:AddToggle("PlayerESPToggle", {Title = "Player ESP", Default = false}):OnChanged(function(value)
    playerESP_Enabled = value
    if not value then removeAllPlayerESP() end
end)
-- Combat Tab
Tabs.LOCK:AddToggle("SilentAimToggle", {Title = "Silent Aim", Default = false}):OnChanged(function(value)
    silentAim_Enabled = value
    if value then
        hookMouse()
    else
        fovCircle.Visible = false
        lastTargetPos     = nil
        lastTargetTime    = nil
    end
end)
Tabs.LOCK:AddToggle("NoclipToggle", {Title = "Noclip", Default = false}):OnChanged(function(value)
    noclipEnabled = value
    if value then enableNoclip() else disableNoclip() end
end)
-- ==========================================
-- CLEANUP  (registered for next run)
-- ==========================================
_G.AWMM2_Cleanup = function()
    _espRunning = false
    for _, conn in ipairs(_connections) do
        pcall(function() conn:Disconnect() end)
    end
    _connections = {}
    for _, conn in ipairs(gunDropConnections) do
        pcall(function() conn:Disconnect() end)
    end
    gunDropConnections = {}
    pcall(disableNoclip)
    pcall(unhookMouse)
    pcall(disableGunDropESP)
    pcall(removeAllPlayerESP)
    pcall(function() fovCircle:Remove() end)
    if fluentGui then
        pcall(function() fluentGui:Destroy() end)
        fluentGui = nil
    else
        local searchIn = { CoreGui, localPlayer:FindFirstChildOfClass("PlayerGui") }
        for _, container in ipairs(searchIn) do
            if container then
                for _, gui in ipairs(container:GetChildren()) do
                    if gui:IsA("ScreenGui") and gui.Name == "Fluent" then
                        pcall(function() gui:Destroy() end)
                    end
                end
            end
        end
    end
end
-- ==========================================
-- INIT
-- ==========================================
Window:SelectTab(1)
Fluent:Notify({
    Title    = "AW MM2 HUB",
    Content  = "Credits: aimxxz",
    Duration = 5
})
