-- ==========================================
-- SINGLETON GUARD
-- Kills any previous instance before starting fresh.
-- Prevents duplicate GUIs, double loops, stacked keybinds.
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
-- ==========================================
-- FLUENT UI
-- ==========================================
local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()
local Window = Fluent:CreateWindow({
    Title       = "A&W's MM2 HUB",
    SubTitle    = "Credit: aimxxz",
    TabWidth    = 160,
    Size        = UDim2.fromOffset(580, 500),
    Acrylic     = true,
    Theme       = "Blue",
    Minimizable = true
})
-- Grab a DIRECT reference to Fluent's ScreenGui right after creation.
-- Searching by name later is unreliable — this is always accurate.
local fluentGui = nil
do
    local function findFluentGui(container)
        if not container then return nil end
        for _, gui in ipairs(container:GetChildren()) do
            if gui:IsA("ScreenGui") and gui.Name == "Fluent" then
                return gui
            end
        end
        return nil
    end
    fluentGui = findFluentGui(CoreGui)
           or findFluentGui(localPlayer:FindFirstChildOfClass("PlayerGui"))
end
local Tabs = {
    ESP  = Window:AddTab({ Title = ";)",  Icon = "eye"       }),
    LOCK = Window:AddTab({ Title = ";D",  Icon = "crosshair" }),
}
-- ==========================================
-- RANDOM IDs  (bypass simple string scans)
-- ==========================================
local GUN_ESP_ID    = "G_" .. tostring(math.random(10000, 99999))
local PLAYER_ESP_ID = "P_" .. tostring(math.random(10000, 99999))
-- ==========================================
-- STATE FLAGS
-- ==========================================
local gunDropESP_Enabled = false
local playerESP_Enabled  = false
local playerLOCK_Enabled = false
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
-- AIMBOT / PLAYER LOCK
-- ==========================================
local FOV_RADIUS        = 150
local MAX_DISTANCE      = 200
local LOCK_ON_SPEED     = 0.4
local TRACKING_SPEED    = 0.08
local TOGGLE_KEY        = Enum.KeyCode.E
local PREDICTION_FACTOR = 0.20  -- seconds ahead to predict (raise for faster targets)
local fovCircle           = Drawing.new("Circle")
fovCircle.Visible         = false
fovCircle.Color           = Color3.fromRGB(255, 255, 255)
fovCircle.Thickness       = 1
fovCircle.NumSides        = 64
fovCircle.Radius          = FOV_RADIUS
fovCircle.Filled          = false
fovCircle.Transparency    = 0.5
local isTracking     = false
local currentTarget  = nil
local currentSpeed   = LOCK_ON_SPEED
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
    local shortestDist = MAX_DISTANCE
    for _, object in ipairs(Workspace:GetChildren()) do
        if object:IsA("Model") and object ~= character and isValidPlayerTarget(object) then
            local targetRoot = object:FindFirstChild("HumanoidRootPart")
            local humanoid   = object:FindFirstChildOfClass("Humanoid")
            if targetRoot and humanoid and humanoid.Health > 0 then
                local worldDist = (rootPart.Position - targetRoot.Position).Magnitude
                if worldDist < shortestDist then
                    local screenPos, onScreen = camera:WorldToViewportPoint(targetRoot.Position)
                    if onScreen then
                        local targetCoord = Vector2.new(screenPos.X, screenPos.Y)
                        local mouseDist   = (mousePos - targetCoord).Magnitude
                        if mouseDist <= FOV_RADIUS then
                            shortestDist = worldDist
                            nearest      = targetRoot
                        end
                    end
                end
            end
        end
    end
    return nearest
end
-- ==========================================
-- NOCLIP
-- ==========================================
local noclipConn = nil
local function enableNoclip()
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
    -- Restore collision on all character parts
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
    local containers = {
        CoreGui,
        localPlayer:FindFirstChild("PlayerGui"),
    }
    -- Use the direct reference captured at startup — always works
    if fluentGui then
        fluentGui.Enabled = isUIVisible
        return
    end
    -- Fallback: search both containers in case executor moved it
    local containers = { CoreGui, localPlayer:FindFirstChildOfClass("PlayerGui") }
    for _, container in ipairs(containers) do
        if container then
            for _, gui in ipairs(container:GetChildren()) do
                if gui:IsA("ScreenGui") and gui.Name == "Fluent" then
                    gui.Enabled = isUIVisible
                    fluentGui   = gui  -- cache it for next time
                end
            end
        end
    end
end
-- ==========================================
-- INPUT HANDLER  (single tracked connection)
-- ==========================================
track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == UI_TOGGLE_KEY then
        toggleUI()
        return
    end
    if input.KeyCode == TOGGLE_KEY and playerLOCK_Enabled then
        isTracking = not isTracking
        if isTracking then
            currentTarget = getNearestTargetInFOV()
            currentSpeed  = LOCK_ON_SPEED
        else
            currentTarget = nil
        end
    end
end))
-- ==========================================
-- RENDER LOOP  (tracked)
-- ==========================================
track(RunService.RenderStepped:Connect(function(deltaTime)
    if not playerLOCK_Enabled then
        fovCircle.Visible = false
        return
    end
    fovCircle.Visible  = true
    fovCircle.Position = getMousePosition()
    fovCircle.Color    = isTracking
        and Color3.fromRGB(0, 255, 100)
        or  Color3.fromRGB(255, 255, 255)
    if not isTracking then return end
    if not currentTarget then
        currentTarget = getNearestTargetInFOV()
        return
    end
    local character = localPlayer.Character
    local humanoid  = currentTarget.Parent and currentTarget.Parent:FindFirstChildOfClass("Humanoid")
    if not humanoid or humanoid.Health <= 0 or not character then
        currentTarget  = nil
        currentSpeed   = LOCK_ON_SPEED
        lastTargetPos  = nil
        lastTargetTime = nil
        return
    end
    if not isValidPlayerTarget(currentTarget.Parent) then
        currentTarget  = nil
        currentSpeed   = LOCK_ON_SPEED
        lastTargetPos  = nil
        lastTargetTime = nil
        return
    end
    local rootPart = character:FindFirstChild("HumanoidRootPart")
    if rootPart and (rootPart.Position - currentTarget.Position).Magnitude > MAX_DISTANCE then
        currentTarget = nil
        return
    end
    -- Velocity prediction
    local now         = tick()
    local aimPosition = currentTarget.Position
    if lastTargetPos and lastTargetTime then
        local dt = now - lastTargetTime
        if dt > 0 and dt < 0.5 then
            local velocity = (currentTarget.Position - lastTargetPos) / dt
            aimPosition    = currentTarget.Position + velocity * PREDICTION_FACTOR
        end
    end
    lastTargetPos  = currentTarget.Position
    lastTargetTime = now
    local targetCFrame = CFrame.lookAt(camera.CFrame.Position, aimPosition)
    camera.CFrame      = camera.CFrame:Lerp(targetCFrame, currentSpeed)
    if currentSpeed > TRACKING_SPEED then
        currentSpeed = math.max(TRACKING_SPEED, currentSpeed - (2 * deltaTime))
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
local ToggleGunDrop = Tabs.ESP:AddToggle("GunDropToggle", {Title = "Enable Gun Drop ESP", Default = false})
ToggleGunDrop:OnChanged(function()
    gunDropESP_Enabled = ToggleGunDrop.Value
    if gunDropESP_Enabled then enableGunDropESP() else disableGunDropESP() end
end)
local TogglePlayerESP = Tabs.ESP:AddToggle("PlayerESPToggle", {Title = "Enable Player ESP", Default = false})
TogglePlayerESP:OnChanged(function()
    playerESP_Enabled = TogglePlayerESP.Value
    if not playerESP_Enabled then removeAllPlayerESP() end
end)
local ToggleAimbot = Tabs.LOCK:AddToggle("PlayerLOCKToggle", {Title = "Enable Player Lock", Default = false})
ToggleAimbot:OnChanged(function()
    playerLOCK_Enabled = ToggleAimbot.Value
    if not playerLOCK_Enabled then
        isTracking        = false
        currentTarget     = nil
        fovCircle.Visible = false
    end
end)
local ToggleNoclip = Tabs.LOCK:AddToggle("NoclipToggle", {Title = "Enable Noclip", Default = false})
ToggleNoclip:OnChanged(function()
    noclipEnabled = ToggleNoclip.Value
    if noclipEnabled then
        enableNoclip()
    else
        disableNoclip()
    end
end)
-- ==========================================
-- CLEANUP FUNCTION  (registered for next run)
-- ==========================================
_G.AWMM2_Cleanup = function()
    _espRunning = false
    -- Disconnect tracked connections (RenderStepped, InputBegan)
    for _, conn in ipairs(_connections) do pcall(function() conn:Disconnect() end) end
    _connections = {}
    -- Disconnect gun drop watchers
    for _, conn in ipairs(gunDropConnections) do pcall(function() conn:Disconnect() end) end
    gunDropConnections = {}
    -- Stop noclip
    pcall(disableNoclip)
    -- Remove ESP
    disableGunDropESP()
    removeAllPlayerESP()
    -- Destroy FOV circle
    pcall(function() fovCircle:Remove() end)
    local containers = { CoreGui, localPlayer:FindFirstChild("PlayerGui") }
    for _, container in ipairs(containers) do
        if container then
if gui:IsA("ScreenGui") and gui.Name == "Fluent" then
    pcall(function() gui:Destroy() end)
    -- Destroy Fluent GUI using direct reference first, then fallback search
    if fluentGui then
        pcall(function() fluentGui:Destroy() end)
        fluentGui = nil
    else
        local containers = { CoreGui, localPlayer:FindFirstChildOfClass("PlayerGui") }
        for _, container in ipairs(containers) do
            if container then
                for _, gui in ipairs(container:GetChildren()) do
                    if gui:IsA("ScreenGui") and gui.Name == "Fluent" then
                        pcall(function() gui:Destroy() end)
                    end
                end
            end
        end
    end
end -- This closes the 'if fluentGui then' block
end -- This fixes the error by closing the first 'if gui:IsA("ScreenGui")' block

-- ==========================================
-- INIT        for _, gui in ipairs(container:GetChildren()) do
-- ==========================================
Window:SelectTab(1)
Fluent:Notify({
    Title    = "A&W's MM2 HUB",
    Content  = "Credits: aimxxz",
    Duration = 5
})
end
end
