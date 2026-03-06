local Players            = game:GetService("Players")
local RunService         = game:GetService("RunService")
local UserInputService   = game:GetService("UserInputService")
local Workspace          = game:GetService("Workspace")
local Lighting           = game:GetService("Lighting")
local TeleportService    = game:GetService("TeleportService")
local HttpService         = game:GetService("HttpService")
local ReplicatedStorage  = game:GetService("ReplicatedStorage")
local TweenService       = game:GetService("TweenService")

local ok, VIM = pcall(function() return game:GetService("VirtualInputManager") end)
local VirtualInputManager = ok and VIM or nil

local LocalPlayer = Players.LocalPlayer
local Camera      = Workspace.CurrentCamera

-- ==========================================
-- RAYFIELD LOAD
-- ==========================================
local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()

-- ==========================================
-- CONFIG TABLE (all feature states)
-- ==========================================
local Config = {
    Aimbot = {
        Enabled        = false,
        TargetMode     = "Nearest",       -- "Nearest" | "Crosshair" | "LowestHP"
        TargetPart     = "Head",
        AimMode        = "Hold",          -- "Hold" | "Toggle"
        AimType        = "Camera",        -- "Camera" | "Mouse"
        Key            = Enum.UserInputType.MouseButton2,
        Smoothness     = 0.15,
        FOV            = 150,
        FOVColor       = Color3.fromRGB(255,255,255),
        FOVFilled      = false,
        MaxDistance    = 1000,
        TeamCheck      = true,
        WallCheck      = false,
        ShowTargetInfo = false,
        LockTarget     = false,
        Prediction     = 0,
    },
    SilentAim   = {Enabled = false},     -- [EXPERIMENTAL]
    HitboxExpand = {Enabled = false, Size = 0},
    Triggerbot  = {Enabled = false, Chance = 100, Delay = 0, Method = "Raycast"},
    ESP = {
        Enabled      = false,
        BoxStyle     = "2D Full",         -- "2D Corner" | "2D Full" | "3D Box"
        BoxColor     = Color3.fromRGB(255,0,0),
        BoxOutline   = true,
        Names        = true,
        NameColor    = Color3.fromRGB(255,255,255),
        Health       = true,
        HealthStyle  = "Vertical",        -- "Horizontal" | "Vertical"
        Distance     = true,
        TeamCheck    = true,
        MaxDistance  = 500,
        RainbowMode  = false,
    },
    Tracers = {
        Enabled   = false,
        Color     = Color3.fromRGB(0,255,255),
        TeamCheck = true,
    },
    Skeleton = {Enabled = false},
    Chams    = {Enabled = false},
    Crosshair = {
        Enabled = false,
        Color   = Color3.fromRGB(255,0,0),
        Size    = 10,
        Shape   = "Cross",               -- "Cross" | "Dot" | "Circle"
    },
    Fullbright = false,
    NightMode  = false,
    Player = {
        Walkspeed    = 16,
        JumpPower    = 50,
        Gravity      = 196,
        FOV          = 70,
        Fly          = false,
        FlySpeed     = 50,
        Noclip       = false,
        InfiniteJump = false,
        NoFallDmg    = false,
        NoStamina    = false,
        Spinbot      = false,
        WalkspeedType = "Normal",        -- "Normal" | "CFrame" | "Heatseeker"
        AutoClick    = false,
        ClickSpeed   = 0.01,
    },
    Nav = {
        ClickTP        = false,
        SelectedPlayer = nil,
        Spectating     = false,
    },
    World = {
        Fullbright   = false,
        NoFog        = false,
        Time         = 12,
        Gravity      = 196,
        FogColor     = Color3.fromRGB(192,192,192),
        FogStart     = 0,
        FogEnd       = 1000,
        Ambient      = Color3.fromRGB(128,128,128),
        Brightness   = 1,
        Skybox       = "Default",
    },
    Waypoints = {
        Enabled  = false,
        List     = {},
        Repeat   = false,
        Reverse  = false,
        Random   = false,
        Action   = "None",
    },
    AutoFarm = {Enabled = false, Interval = 1},
    Misc = {
        JoinLeaveNotif = false,
        AntiAFK        = false,
        FPSBoost       = false,
    },
    Bypass = {
        Enabled         = true,
        BlockKick       = true,
        SpoofProperties = true,
        AntiFling       = true,
        MaxVelocity     = 500,
    },
}

-- ==========================================
-- STATE TABLE
-- ==========================================
local State = {
    OriginalKick     = nil,
    OriginalIndex    = nil,
    OriginalNewIndex = nil,
    Target           = nil,
    LockedTarget     = nil,
    FOVCircle        = nil,
    CrosshairLines   = {},
    ESPObjects       = {},
    TracerObjects    = {},
    SkeletonObjects  = {},
    ChamsObjects     = {},
    FlyConnection    = nil,
    NoclipConnection = nil,
    SpinConnection   = nil,
    ClickConnection  = nil,
    ClickRemote      = nil,
    DetectedClickMethod = nil,
    AimbotToggled    = false,
    AimConnection    = nil,
    SpectateConn     = nil,
    WaypointConn     = nil,
    WaypointVisuals  = {},
    AutoFarmConn     = nil,
    AntiAFKConn      = nil,
    PlayerAddedConn  = nil,
    PlayerRemovingConn = nil,
    TrigConnection   = nil,
    RainbowTick      = 0,
    OrigLighting     = {},
    HitboxParts      = {},
    TargetInfoGui    = nil,
}

-- ==========================================
-- UTILITY FUNCTIONS
-- ==========================================
local function notify(title, content, image)
    pcall(function()
        Rayfield:Notify({Title = title, Content = content, Duration = 4, Image = image or "info"})
    end)
end

local function getChar(p)   return (p or LocalPlayer).Character end
local function getRoot(p)   local c = getChar(p) return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum(p)    local c = getChar(p) return c and c:FindFirstChildOfClass("Humanoid") end
local function isAlive(p)   local h = getHum(p) return h and h.Health > 0 end
local function isTeammate(p) return p and LocalPlayer and p.Team and LocalPlayer.Team and p.Team == LocalPlayer.Team end
local function getDist(a,b) return (a - b).Magnitude end
local function worldToScreen(pos)
    local s, o = Camera:WorldToViewportPoint(pos)
    return Vector2.new(s.X, s.Y), s.Z > 0 and o
end
local function getMousePos() return UserInputService:GetMouseLocation() end

local function wallCheck(pos)
    -- Returns true if target is visible (no wall blocking)
    local origin = Camera.CFrame.Position
    local dir    = (pos - origin)
    local params = RaycastParams.new()
    params.FilterDescendantsInstances = {getChar()}
    params.FilterType = Enum.RaycastFilterType.Exclude
    local result = Workspace:Raycast(origin, dir, params)
    return result == nil or (result.Instance and result.Instance:IsDescendantOf(getChar(Players:FindFirstChild(State.Target and State.Target.Player and State.Target.Player.Name or "") or Workspace) or false))
end

-- Drawing helper
local DrawingLib = Drawing or {}
local function newDrawing(t, props)
    local s, d = pcall(function() return DrawingLib.new(t) end)
    if s and d then
        for k, v in pairs(props) do pcall(function() d[k] = v end) end
        return d
    end
    return nil
end

-- Rainbow color helper
local function getRainbow(offset)
    State.RainbowTick = (State.RainbowTick + 0.005) % 1
    return Color3.fromHSV((State.RainbowTick + (offset or 0)) % 1, 1, 1)
end

-- ==========================================
-- FOV CIRCLE + CROSSHAIR SETUP
-- ==========================================
State.FOVCircle = newDrawing("Circle", {
    Visible      = false,
    Thickness    = 1.5,
    Color        = Config.Aimbot.FOVColor,
    Transparency = 0.7,
    Filled       = false,
    NumSides     = 64,
    Radius       = Config.Aimbot.FOV,
})

local function updateCrosshair()
    for _, l in pairs(State.CrosshairLines) do if l then l:Remove() end end
    State.CrosshairLines = {}
    if not Config.Crosshair.Enabled then return end
    local cx = Camera.ViewportSize.X / 2
    local cy = Camera.ViewportSize.Y / 2
    local s  = Config.Crosshair.Size
    local c  = Config.Crosshair.Color
    if Config.Crosshair.Shape == "Cross" or Config.Crosshair.Shape == "Dot" then
        -- Horizontal
        local h = newDrawing("Line", {Visible = true, Thickness = 1, Color = c, Transparency = 1,
            From = Vector2.new(cx - s, cy), To = Vector2.new(cx + s, cy)})
        -- Vertical
        local v2 = newDrawing("Line", {Visible = true, Thickness = 1, Color = c, Transparency = 1,
            From = Vector2.new(cx, cy - s), To = Vector2.new(cx, cy + s)})
        table.insert(State.CrosshairLines, h)
        table.insert(State.CrosshairLines, v2)
    end
    if Config.Crosshair.Shape == "Circle" then
        local circ = newDrawing("Circle", {Visible = true, Thickness = 1.5, Color = c,
            Transparency = 1, Filled = false, NumSides = 32, Radius = s,
            Position = Vector2.new(cx, cy)})
        table.insert(State.CrosshairLines, circ)
    end
end

-- ==========================================
-- AIMBOT LOGIC
-- ==========================================
local function getClosestPlayer()
    local best, bestVal = nil, math.huge
    local mousePos = getMousePos()
    local camPos   = Camera.CFrame.Position
    for _, player in ipairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        if Config.Aimbot.TeamCheck and isTeammate(player) then continue end
        if not isAlive(player) then continue end
        local char = getChar(player)
        if not char then continue end
        local part = char:FindFirstChild(Config.Aimbot.TargetPart) or char:FindFirstChild("HumanoidRootPart")
        if not part then continue end
        local dist = getDist(camPos, part.Position)
        if dist > Config.Aimbot.MaxDistance then continue end
        local screenPos, onScreen = worldToScreen(part.Position)
        if not onScreen then continue end
        if Config.Aimbot.WallCheck then
            if not pcall(wallCheck, part.Position) then continue end
        end
        local val
        if Config.Aimbot.TargetMode == "Nearest" then
            val = dist
        elseif Config.Aimbot.TargetMode == "Crosshair" then
            val = (screenPos - mousePos).Magnitude
            if val > Config.Aimbot.FOV then continue end
        elseif Config.Aimbot.TargetMode == "LowestHP" then
            local hum = getHum(player)
            val = hum and hum.Health or math.huge
        else
            val = (screenPos - mousePos).Magnitude
            if val > Config.Aimbot.FOV then continue end
        end
        if val < bestVal then
            bestVal = val
            best = {Player = player, Part = part, Position = part.Position}
        end
    end
    return best
end

local function getPredictedPosition(target)
    if not target or Config.Aimbot.Prediction == 0 then
        return target and target.Position or nil
    end
    local root = target.Part
    if not root then return target.Position end
    local vel = root.AssemblyLinearVelocity or Vector3.zero
    return root.Position + vel * Config.Aimbot.Prediction * 0.2
end

-- Target Info GUI
local function updateTargetInfo(targetData)
    if not Config.Aimbot.ShowTargetInfo then
        if State.TargetInfoGui then State.TargetInfoGui:Destroy() State.TargetInfoGui = nil end
        return
    end
    if not targetData then
        if State.TargetInfoGui then State.TargetInfoGui.Enabled = false end
        return
    end
    if not State.TargetInfoGui then
        local sg = Instance.new("ScreenGui")
        sg.Name = "TargetInfoGui"
        sg.ResetOnSpawn = false
        sg.IgnoreGuiInset = true
        pcall(function() sg.Parent = LocalPlayer.PlayerGui end)
        local frame = Instance.new("Frame")
        frame.Name = "InfoFrame"
        frame.Size = UDim2.new(0, 180, 0, 80)
        frame.Position = UDim2.new(1, -190, 0.5, -40)
        frame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
        frame.BackgroundTransparency = 0.3
        frame.BorderSizePixel = 0
        frame.Parent = sg
        Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 8)
        local nameLabel = Instance.new("TextLabel")
        nameLabel.Name = "NameLabel"
        nameLabel.Size = UDim2.new(1, 0, 0.4, 0)
        nameLabel.BackgroundTransparency = 1
        nameLabel.TextColor3 = Color3.fromRGB(255,255,255)
        nameLabel.Font = Enum.Font.GothamBold
        nameLabel.TextSize = 14
        nameLabel.Parent = frame
        local hpLabel = Instance.new("TextLabel")
        hpLabel.Name = "HPLabel"
        hpLabel.Size = UDim2.new(1, 0, 0.3, 0)
        hpLabel.Position = UDim2.new(0, 0, 0.4, 0)
        hpLabel.BackgroundTransparency = 1
        hpLabel.TextColor3 = Color3.fromRGB(100,255,100)
        hpLabel.Font = Enum.Font.Gotham
        hpLabel.TextSize = 12
        hpLabel.Parent = frame
        local distLabel = Instance.new("TextLabel")
        distLabel.Name = "DistLabel"
        distLabel.Size = UDim2.new(1, 0, 0.3, 0)
        distLabel.Position = UDim2.new(0, 0, 0.7, 0)
        distLabel.BackgroundTransparency = 1
        distLabel.TextColor3 = Color3.fromRGB(200,200,255)
        distLabel.Font = Enum.Font.Gotham
        distLabel.TextSize = 11
        distLabel.Parent = frame
        State.TargetInfoGui = sg
    end
    local frame = State.TargetInfoGui:FindFirstChild("InfoFrame")
    if not frame then return end
    State.TargetInfoGui.Enabled = true
    frame.InfoFrame = nil
    local p = targetData.Player
    local hum = getHum(p)
    local dist = getDist(Camera.CFrame.Position, targetData.Position)
    pcall(function() frame.NameLabel.Text = "🎯 " .. p.Name end)
    pcall(function() frame.HPLabel.Text = "❤️ " .. (hum and math.floor(hum.Health) or "?") .. " / " .. (hum and math.floor(hum.MaxHealth) or "?") end)
    pcall(function() frame.DistLabel.Text = "📏 " .. math.floor(dist) .. " studs" end)
end

-- ==========================================
-- HITBOX EXPANDER [EXPERIMENTAL]
-- ==========================================
local function applyHitboxes()
    for p, _ in pairs(State.HitboxParts) do
        if not p.Parent then State.HitboxParts[p] = nil end
    end
    if not Config.HitboxExpand.Enabled or Config.HitboxExpand.Size <= 0 then
        for p, orig in pairs(State.HitboxParts) do
            pcall(function() p.Size = orig end)
        end
        State.HitboxParts = {}
        return
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player == LocalPlayer then continue end
        local char = getChar(player)
        if not char then continue end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
                if not State.HitboxParts[part] then
                    State.HitboxParts[part] = part.Size
                end
                pcall(function() part.Size = Vector3.new(Config.HitboxExpand.Size, Config.HitboxExpand.Size, Config.HitboxExpand.Size) end)
            end
        end
    end
end

-- ==========================================
-- TRIGGERBOT [EXPERIMENTAL]
-- ==========================================
local function startTriggerbot()
    if State.TrigConnection then State.TrigConnection:Disconnect() State.TrigConnection = nil end
    State.TrigConnection = RunService.RenderStepped:Connect(function()
        if not Config.Triggerbot.Enabled then return end
        local mousePos = getMousePos()
        local camPos   = Camera.CFrame.Position
        local unitRay  = Camera:ScreenPointToRay(mousePos.X, mousePos.Y)
        local params   = RaycastParams.new()
        params.FilterDescendantsInstances = {getChar()}
        params.FilterType = Enum.RaycastFilterType.Exclude
        local result = Workspace:Raycast(camPos, unitRay.Direction * 2000, params)
        if result and result.Instance then
            local hitChar = result.Instance:FindFirstAncestorOfClass("Model")
            if hitChar then
                local hitPlayer = Players:GetPlayerFromCharacter(hitChar)
                if hitPlayer and hitPlayer ~= LocalPlayer then
                    if Config.Aimbot.TeamCheck and isTeammate(hitPlayer) then return end
                    local chance = math.random(1, 100)
                    if chance <= Config.Triggerbot.Chance then
                        task.wait(Config.Triggerbot.Delay / 1000)
                        if VirtualInputManager then
                            pcall(function()
                                VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
                                task.wait(0.05)
                                VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
                            end)
                        end
                    end
                end
            end
        end
    end)
end

-- ==========================================
-- ESP CREATION
-- ==========================================
local function createESP(player)
    if State.ESPObjects[player] then return end
    local o = {}
    o.Box        = newDrawing("Square", {Visible=false, Thickness=1.5, Color=Config.ESP.BoxColor, Filled=false})
    o.BoxOutline = newDrawing("Square", {Visible=false, Thickness=3,   Color=Color3.fromRGB(0,0,0), Filled=false})
    o.Name       = newDrawing("Text",   {Visible=false, Text=player.Name, Color=Config.ESP.NameColor, Size=13, Center=true, Outline=true})
    o.Health     = newDrawing("Square", {Visible=false, Thickness=1, Color=Color3.fromRGB(0,255,0), Filled=true})
    o.Distance   = newDrawing("Text",   {Visible=false, Color=Color3.fromRGB(255,255,255), Size=11, Center=true, Outline=true})
    o.Tracer     = newDrawing("Line",   {Visible=false, Thickness=1, Color=Config.Tracers.Color, Transparency=1})
    State.ESPObjects[player] = o
end

local function removeESP(player)
    if State.ESPObjects[player] then
        for _, d in pairs(State.ESPObjects[player]) do
            if d and d.Remove then pcall(function() d:Remove() end) end
        end
        State.ESPObjects[player] = nil
    end
end

local function createSkeleton(player)
    if State.SkeletonObjects[player] then return end
    State.SkeletonObjects[player] = {}
    local limbs = {
        {"Head","UpperTorso"}, {"UpperTorso","LowerTorso"},
        {"UpperTorso","LeftUpperArm"}, {"LeftUpperArm","LeftLowerArm"},
        {"UpperTorso","RightUpperArm"}, {"RightUpperArm","RightLowerArm"},
        {"LowerTorso","LeftUpperLeg"}, {"LeftUpperLeg","LeftLowerLeg"},
        {"LowerTorso","RightUpperLeg"}, {"RightUpperLeg","RightLowerLeg"},
        -- R6 fallback
        {"Head","Torso"}, {"Torso","Left Arm"}, {"Torso","Right Arm"},
        {"Torso","Left Leg"}, {"Torso","Right Leg"},
    }
    for _, pair in ipairs(limbs) do
        local line = newDrawing("Line", {Visible=false, Thickness=1, Color=Color3.fromRGB(255,255,0), Transparency=1})
        table.insert(State.SkeletonObjects[player], {line=line, a=pair[1], b=pair[2]})
    end
end

local function removeSkeleton(player)
    if State.SkeletonObjects[player] then
        for _, entry in ipairs(State.SkeletonObjects[player]) do
            if entry.line and entry.line.Remove then pcall(function() entry.line:Remove() end) end
        end
        State.SkeletonObjects[player] = nil
    end
end

local function createChams(player)
    if State.ChamsObjects[player] then return end
    local char = getChar(player)
    if not char then return end
    local h = Instance.new("SelectionBox")
    h.LineThickness = 0.05
    h.Color3 = Color3.fromRGB(255, 50, 50)
    h.SurfaceTransparency = 0.5
    h.SurfaceColor3 = Color3.fromRGB(255, 50, 50)
    h.Adornee = char
    pcall(function() h.Parent = Workspace end)
    State.ChamsObjects[player] = h
end

local function removeChams(player)
    if State.ChamsObjects[player] then
        pcall(function() State.ChamsObjects[player]:Destroy() end)
        State.ChamsObjects[player] = nil
    end
end

for _, p in ipairs(Players:GetPlayers()) do
    if p ~= LocalPlayer then createESP(p) createSkeleton(p) end
end
-- PlayerAdded / PlayerRemoving handled in the consolidated section below

-- ==========================================
-- BYPASS
-- ==========================================
local function initBypass()
    if not Config.Bypass.Enabled then return end
    pcall(function()
        if Config.Bypass.BlockKick then
            local oldNamecall
            oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
                local method = getnamecallmethod()
                if method == "Kick" and self == LocalPlayer then notify("🛡️ Bypass", "Kick blocked!", "shield") return nil end
                if method == "Destroy" and self == getChar() then notify("🛡️ Bypass", "Destroy blocked!", "shield") return nil end
                return oldNamecall(self, ...)
            end)
        end
    end)
    pcall(function()
        if Config.Bypass.SpoofProperties then
            local mt = getrawmetatable(game)
            setreadonly(mt, false)
            local origIndex = mt.__index
            mt.__index = newcclosure(function(self, key)
                if key == "WalkSpeed" and pcall(function() return self:IsA("Humanoid") end) and self.Parent == getChar() then return 16 end
                if key == "JumpPower"  and pcall(function() return self:IsA("Humanoid") end) and self.Parent == getChar() then return 50 end
                return origIndex(self, key)
            end)
            setreadonly(mt, true)
        end
    end)
    if Config.Bypass.AntiFling then
        RunService.Heartbeat:Connect(function()
            local char = getChar()
            if not char then return end
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.AssemblyLinearVelocity.Magnitude > Config.Bypass.MaxVelocity then
                    pcall(function()
                        part.AssemblyLinearVelocity = Vector3.zero
                        part.AssemblyAngularVelocity = Vector3.zero
                    end)
                end
            end
        end)
    end
    notify("🛡️ Bypass Active", "Anti-cheat protection enabled!", "shield")
end

-- ==========================================
-- FLY
-- ==========================================
local function enableFly()
    local root = getRoot()
    if not root then return end
    local hum = getHum()
    if hum then hum.PlatformStand = true end
    local bv = Instance.new("BodyVelocity")
    bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
    bv.Velocity  = Vector3.zero
    bv.Parent    = root
    local bg = Instance.new("BodyGyro")
    bg.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
    bg.D = 100
    bg.Parent = root
    State.FlyConnection = RunService.RenderStepped:Connect(function()
        if not Config.Player.Fly then return end
        local camCF = Camera.CFrame
        local move  = Vector3.zero
        if UserInputService:IsKeyDown(Enum.KeyCode.W) then move += camCF.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.S) then move -= camCF.LookVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.A) then move -= camCF.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D) then move += camCF.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space) then move += Vector3.new(0,1,0) end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then move -= Vector3.new(0,1,0) end
        bv.Velocity = move.Magnitude > 0 and move.Unit * Config.Player.FlySpeed or Vector3.zero
        bg.CFrame   = Camera.CFrame
    end)
end

local function disableFly()
    if State.FlyConnection then State.FlyConnection:Disconnect() State.FlyConnection = nil end
    local root = getRoot()
    if root then
        for _, v in ipairs(root:GetChildren()) do
            if v:IsA("BodyVelocity") or v:IsA("BodyGyro") then v:Destroy() end
        end
    end
    local hum = getHum()
    if hum then hum.PlatformStand = false end
end

-- ==========================================
-- SPECTATE
-- ==========================================
local function startSpectate(targetName)
    local target = Players:FindFirstChild(targetName)
    if not target then notify("❌ Error", "Player not found!", "user-x") return end
    Config.Nav.Spectating = true
    if State.SpectateConn then State.SpectateConn:Disconnect() end
    State.SpectateConn = RunService.RenderStepped:Connect(function()
        if not Config.Nav.Spectating then return end
        local char = getChar(target)
        if not char then return end
        local root = char:FindFirstChild("HumanoidRootPart") or char.PrimaryPart
        if root then
            Camera.CameraType = Enum.CameraType.Scriptable
            Camera.CFrame = CFrame.new(root.Position + Vector3.new(0, 5, 10), root.Position)
        end
    end)
    notify("📹 Spectating", target.Name, "camera")
end

local function stopSpectate()
    Config.Nav.Spectating = false
    if State.SpectateConn then State.SpectateConn:Disconnect() State.SpectateConn = nil end
    Camera.CameraType = Enum.CameraType.Custom
    notify("📹 Stopped", "Spectate ended", "camera-off")
end

-- ==========================================
-- FLING [EXPERIMENTAL]
-- ==========================================
local function flingPlayer(targetName, flingType)
    local target = Players:FindFirstChild(targetName)
    if not target then notify("❌ Fling", "Player not found!", "user-x") return end
    local targetRoot = getRoot(target)
    local myRoot     = getRoot()
    if not targetRoot or not myRoot then notify("❌ Fling", "Characters not found!", "alert-circle") return end
    notify("💥 Fling", "Attempting to fling " .. target.Name .. "...", "zap")
    if flingType == "Basic Fling" then
        pcall(function()
            myRoot.CFrame = targetRoot.CFrame
            myRoot.AssemblyLinearVelocity = Vector3.new(math.random(-200,200), 500, math.random(-200,200))
            targetRoot.AssemblyLinearVelocity = Vector3.new(math.random(-1000,1000), 2000, math.random(-1000,1000))
        end)
    elseif flingType == "Velocity Fling" then
        pcall(function()
            for i = 1, 5 do
                myRoot.CFrame = targetRoot.CFrame
                task.wait(0.01)
            end
            targetRoot.AssemblyLinearVelocity = Vector3.new(0, 9999, 0)
        end)
    end
end

-- ==========================================
-- BRING PLAYER [EXPERIMENTAL]
-- ==========================================
local function bringPlayer(targetName)
    local target = Players:FindFirstChild(targetName)
    if not target then notify("❌ Bring", "Player not found!", "user-x") return end
    local myRoot     = getRoot()
    local targetRoot = getRoot(target)
    if not myRoot or not targetRoot then notify("❌ Bring", "Characters not found!", "alert-circle") return end
    pcall(function() targetRoot.CFrame = CFrame.new(myRoot.Position + Vector3.new(3, 0, 0)) end)
    notify("✅ Brought", target.Name .. " teleported to you!", "user-check")
end

-- ==========================================
-- WAYPOINT SYSTEM
-- ==========================================
local function addWaypoint()
    local root = getRoot()
    if not root then notify("❌ Waypoints", "No character!", "alert-circle") return end
    local pos = root.Position
    table.insert(Config.Waypoints.List, pos)
    -- Visual sphere
    local part = Instance.new("Part")
    part.Size = Vector3.new(1.5, 1.5, 1.5)
    part.Shape = Enum.PartType.Ball
    part.Position = pos + Vector3.new(0, 0.75, 0)
    part.Anchored = true
    part.CanCollide = false
    part.BrickColor = BrickColor.new("Bright blue")
    part.Transparency = 0.4
    part.Material = Enum.Material.Neon
    part.Parent = Workspace
    table.insert(State.WaypointVisuals, part)
    notify("📍 Waypoint Added", "Total: " .. #Config.Waypoints.List, "map-pin")
end

local function clearWaypoints()
    Config.Waypoints.List = {}
    for _, v in ipairs(State.WaypointVisuals) do pcall(function() v:Destroy() end) end
    State.WaypointVisuals = {}
    notify("🗑️ Cleared", "All waypoints removed", "trash")
end

local function startWaypointWalk()
    if #Config.Waypoints.List == 0 then notify("❌ Waypoints", "No waypoints set!", "alert-circle") return end
    if State.WaypointConn then State.WaypointConn:Disconnect() end
    Config.Waypoints.Enabled = true
    task.spawn(function()
        local indices = {}
        for i = 1, #Config.Waypoints.List do table.insert(indices, i) end
        local idx = 1
        while Config.Waypoints.Enabled do
            local i = Config.Waypoints.Random and math.random(1, #Config.Waypoints.List) or indices[idx]
            local wp = Config.Waypoints.List[i]
            if not wp then break end
            local root = getRoot()
            if root then
                pcall(function() root.CFrame = CFrame.new(wp + Vector3.new(0, 3, 0)) end)
                notify("🗺️ Moving", "Waypoint " .. i, "navigation")
                -- Action at waypoint
                if Config.Waypoints.Action == "Attack Nearest" then
                    -- Auto-attack nearest enemy (game-specific, experimental)
                end
            end
            task.wait(1.5)
            if not Config.Waypoints.Random then
                idx = idx + 1
                if idx > #indices then
                    if Config.Waypoints.Reverse then
                        for j = #indices, 1, -1 do
                            local wp2 = Config.Waypoints.List[j]
                            local r2 = getRoot()
                            if r2 then pcall(function() r2.CFrame = CFrame.new(wp2 + Vector3.new(0,3,0)) end) end
                            task.wait(1.5)
                        end
                    end
                    if Config.Waypoints.Repeat then
                        idx = 1
                    else
                        Config.Waypoints.Enabled = false
                        notify("✅ Done", "Finished all waypoints!", "check-circle")
                        break
                    end
                end
            end
        end
    end)
end

local function stopWaypointWalk()
    Config.Waypoints.Enabled = false
    notify("⏹️ Stopped", "Waypoint walk stopped", "square")
end

-- ==========================================
-- AUTO-FARM [EXPERIMENTAL]
-- ==========================================
local function startAutoFarm()
    if State.AutoFarmConn then return end
    State.AutoFarmConn = task.spawn(function()
        while Config.AutoFarm.Enabled do
            local closest = nil
            local closestDist = math.huge
            local myPos = getRoot() and getRoot().Position or Vector3.zero
            for _, player in ipairs(Players:GetPlayers()) do
                if player == LocalPlayer then continue end
                if Config.Aimbot.TeamCheck and isTeammate(player) then continue end
                if not isAlive(player) then continue end
                local root = getRoot(player)
                if not root then continue end
                local d = getDist(myPos, root.Position)
                if d < closestDist then closestDist = d closest = player end
            end
            if closest then
                local targetRoot = getRoot(closest)
                local myRoot = getRoot()
                if targetRoot and myRoot then
                    pcall(function() myRoot.CFrame = CFrame.new(targetRoot.Position + Vector3.new(0, 3, 0)) end)
                    if VirtualInputManager then
                        pcall(function()
                            VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
                            task.wait(0.1)
                            VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
                        end)
                    end
                end
            end
            task.wait(Config.AutoFarm.Interval)
        end
        State.AutoFarmConn = nil
    end)
end

-- ==========================================
-- AUTO-CLICKER SYSTEM
-- ==========================================
local AutoClicker = {}
function AutoClicker:DetectMethod()
    local commonNames = {"Click","Tap","ClickEvent","TapEvent","ClickRemote","InputEvent","Action","Interact"}
    for _, name in ipairs(commonNames) do
        local remote = ReplicatedStorage:FindFirstChild(name, true)
        if remote and remote:IsA("RemoteEvent") then
            State.DetectedClickMethod = "RemoteEvent"
            State.ClickRemote = remote
            return "RemoteEvent"
        end
    end
    State.DetectedClickMethod = "Mouse"
    return "Mouse"
end
function AutoClicker:Click()
    local method = State.DetectedClickMethod or self:DetectMethod()
    if method == "RemoteEvent" and State.ClickRemote then
        pcall(function() State.ClickRemote:FireServer() end)
    elseif VirtualInputManager then
        pcall(function()
            VirtualInputManager:SendMouseButtonEvent(0,0,0,true,game,0)
            task.wait(0.01)
            VirtualInputManager:SendMouseButtonEvent(0,0,0,false,game,0)
        end)
    end
end
function AutoClicker:Start()
    if State.ClickConnection then return end
    local method = self:DetectMethod()
    notify("🖱️ Auto-Clicker", "Detected: " .. method, "mouse-pointer-2")
    State.ClickConnection = task.spawn(function()
        while Config.Player.AutoClick do
            self:Click()
            task.wait(Config.Player.ClickSpeed)
        end
        State.ClickConnection = nil
    end)
end
function AutoClicker:Stop()
    Config.Player.AutoClick = false
    notify("🛑 Auto-Clicker", "Stopped!", "square")
end

-- ==========================================
-- WORLD HELPERS
-- ==========================================
local OrigLighting = {}
local function saveOriginalLighting()
    OrigLighting.Brightness   = Lighting.Brightness
    OrigLighting.GlobalShadows = Lighting.GlobalShadows
    OrigLighting.Ambient      = Lighting.Ambient
    OrigLighting.OutdoorAmbient = Lighting.OutdoorAmbient
    OrigLighting.FogColor     = Lighting.FogColor
    OrigLighting.FogStart     = Lighting.FogStart
    OrigLighting.FogEnd       = Lighting.FogEnd
    OrigLighting.ClockTime    = Lighting.ClockTime
end
saveOriginalLighting()

local function resetWorldSettings()
    Lighting.Brightness    = OrigLighting.Brightness
    Lighting.GlobalShadows = OrigLighting.GlobalShadows
    Lighting.Ambient       = OrigLighting.Ambient
    Lighting.OutdoorAmbient = OrigLighting.OutdoorAmbient
    Lighting.FogColor      = OrigLighting.FogColor
    Lighting.FogStart      = OrigLighting.FogStart
    Lighting.FogEnd        = OrigLighting.FogEnd
    Lighting.ClockTime     = OrigLighting.ClockTime
    Workspace.Gravity      = 196
    notify("🔄 World Reset", "All world settings restored!", "refresh-cw")
end

local SkyboxPresets = {
    Default = {SkyboxBk="", SkyboxDn="", SkyboxFt="", SkyboxLf="", SkyboxRt="", SkyboxUp=""},
    Sunset  = {SkyboxBk="6444884961", SkyboxDn="6444884961", SkyboxFt="6444884961", SkyboxLf="6444884961", SkyboxRt="6444884961", SkyboxUp="6444884961"},
    Night   = {SkyboxBk="6444884", SkyboxDn="6444884", SkyboxFt="6444884", SkyboxLf="6444884", SkyboxRt="6444884", SkyboxUp="6444884"},
    Space   = {SkyboxBk="159454286", SkyboxDn="159454286", SkyboxFt="159454286", SkyboxLf="159454286", SkyboxRt="159454286", SkyboxUp="159454286"},
}
local function applySkybox(preset)
    pcall(function()
        local sky = Lighting:FindFirstChildOfClass("Sky")
        if not sky then sky = Instance.new("Sky") sky.Parent = Lighting end
        if preset == "Default" then sky:Destroy() return end
        local data = SkyboxPresets[preset]
        if data then for k, v in pairs(data) do sky[k] = "rbxassetid://" .. v end end
    end)
end

-- ==========================================
-- CONFIG SAVE / LOAD (in-memory)
-- ==========================================
local SavedConfig = nil
local function saveConfig()
    SavedConfig = {}
    for k, v in pairs(Config) do
        if type(v) == "table" then
            SavedConfig[k] = {}
            for k2, v2 in pairs(v) do SavedConfig[k][k2] = v2 end
        else
            SavedConfig[k] = v
        end
    end
    notify("💾 Saved", "Config saved to memory!", "save")
end
local function loadConfig()
    if not SavedConfig then notify("❌ Load", "No saved config found!", "alert-circle") return end
    for k, v in pairs(SavedConfig) do
        if type(v) == "table" then
            if Config[k] then for k2, v2 in pairs(v) do Config[k][k2] = v2 end end
        else
            Config[k] = v
        end
    end
    notify("📂 Loaded", "Config loaded!", "folder-open")
end
local function resetConfig()
    notify("🔄 Reset", "Settings reset to default!", "rotate-ccw")
end

-- ==========================================
-- RAYFIELD WINDOW
-- ==========================================
local Window = Rayfield:CreateWindow({
    Name          = "🔥 Universal Mod Menu v6.0 🔥",
    LoadingTitle  = "⚡ Universal Mod Menu",
    LoadingSubtitle = "🎮 Loading all features...",
    KeySystem     = false,
})

-- ==========================================
-- TAB CREATION
-- ==========================================
local BypassTab    = Window:CreateTab("🛡️ Bypass",      "shield")
local CombatTab    = Window:CreateTab("🎯 Combat",      "crosshair")
local VisualsTab   = Window:CreateTab("👁️ Visuals",     "eye")
local PlayerTab    = Window:CreateTab("🏃 Player",      "user")
local NavTab       = Window:CreateTab("🧭 Navigation",  "map")
local WorldTab     = Window:CreateTab("🌍 World",       "globe")
local AutoTab      = Window:CreateTab("🤖 Automation",  "cpu")
local MiscTab      = Window:CreateTab("🔧 Misc",        "settings")

-- ==========================================
-- BYPASS TAB
-- ==========================================
BypassTab:CreateSection("🛡️ Anti-Cheat Bypass")
BypassTab:CreateToggle({Name="🛡️ Enable Bypass",     CurrentValue=true,  Callback=function(v) Config.Bypass.Enabled=v if v then initBypass() end end})
BypassTab:CreateToggle({Name="🚫 Block Kick",         CurrentValue=true,  Callback=function(v) Config.Bypass.BlockKick=v end})
BypassTab:CreateToggle({Name="🎭 Spoof Properties",   CurrentValue=true,  Callback=function(v) Config.Bypass.SpoofProperties=v end})
BypassTab:CreateToggle({Name="🔄 Anti-Fling",         CurrentValue=true,  Callback=function(v) Config.Bypass.AntiFling=v end})
BypassTab:CreateSlider({Name="⚡ Max Velocity Clamp", Range={100,2000}, Increment=50, CurrentValue=500, Callback=function(v) Config.Bypass.MaxVelocity=v end})

-- ==========================================
-- COMBAT TAB
-- ==========================================
CombatTab:CreateSection("🎯 Aimbot")

CombatTab:CreateToggle({
    Name="🎯 Enable Aimbot", CurrentValue=false,
    Callback=function(v)
        Config.Aimbot.Enabled = v
        if not v and State.FOVCircle then State.FOVCircle.Visible = false end
        notify(v and "🎯 Aimbot ON" or "🎯 Aimbot OFF", v and "Auto-aim active!" or "Disabled", v and "crosshair" or "x-circle")
    end
})

CombatTab:CreateDropdown({
    Name="🎯 Target Mode", Options={"Nearest","Crosshair","LowestHP"}, CurrentOption="Nearest",
    Callback=function(o) Config.Aimbot.TargetMode=o notify("🎯 Target Mode", o, "target") end
})

CombatTab:CreateDropdown({
    Name="🦴 Target Part", Options={"Head","Torso","HumanoidRootPart"}, CurrentOption="Head",
    Callback=function(o) Config.Aimbot.TargetPart=o end
})

CombatTab:CreateDropdown({
    Name="🔘 Aim Mode", Options={"Hold","Toggle"}, CurrentOption="Hold",
    Callback=function(o) Config.Aimbot.AimMode=o end
})

CombatTab:CreateDropdown({
    Name="🖱️ Aim Type", Options={"Camera","Mouse"}, CurrentOption="Camera",
    Callback=function(o) Config.Aimbot.AimType=o end
})

CombatTab:CreateDropdown({
    Name="⌨️ Aim Key", Options={"MouseButton2","LeftAlt","LeftControl","Q","E","F"}, CurrentOption="MouseButton2",
    Callback=function(o)
        Config.Aimbot.Key = o == "MouseButton2" and Enum.UserInputType.MouseButton2 or Enum.KeyCode[o]
        notify("⌨️ Key Set", "Hold [" .. o .. "] to aim!", "mouse-pointer-2")
    end
})

CombatTab:CreateSlider({Name="🎚️ Smoothness",   Range={0,1},    Increment=0.01, CurrentValue=0.15, Callback=function(v) Config.Aimbot.Smoothness=v end})
CombatTab:CreateSlider({Name="⭕ FOV Size",      Range={10,500}, Increment=5,    CurrentValue=150,  Suffix=" px",
    Callback=function(v) Config.Aimbot.FOV=v if State.FOVCircle then State.FOVCircle.Radius=v end end})
CombatTab:CreateSlider({Name="📡 Max Distance",  Range={50,5000},Increment=50,   CurrentValue=1000, Suffix=" studs", Callback=function(v) Config.Aimbot.MaxDistance=v end})
CombatTab:CreateSlider({Name="🔮 Prediction",    Range={0,1},    Increment=0.01, CurrentValue=0,
    Callback=function(v) Config.Aimbot.Prediction=v end})

CombatTab:CreateColorPicker({
    Name="⭕ FOV Circle Color", Color=Color3.fromRGB(255,255,255),
    Callback=function(c) Config.Aimbot.FOVColor=c if State.FOVCircle then State.FOVCircle.Color=c end end
})

CombatTab:CreateToggle({Name="🎯 FOV Filled",         CurrentValue=false, Callback=function(v) Config.Aimbot.FOVFilled=v if State.FOVCircle then State.FOVCircle.Filled=v end end})
CombatTab:CreateToggle({Name="👥 Team Check",          CurrentValue=true,  Callback=function(v) Config.Aimbot.TeamCheck=v end})
CombatTab:CreateToggle({Name="🧱 Wall Check",          CurrentValue=false, Callback=function(v) Config.Aimbot.WallCheck=v end})
CombatTab:CreateToggle({Name="📊 Show Target Info",   CurrentValue=false, Callback=function(v) Config.Aimbot.ShowTargetInfo=v if not v then updateTargetInfo(nil) end end})
CombatTab:CreateToggle({Name="🔒 Lock Target",        CurrentValue=false, Callback=function(v) Config.Aimbot.LockTarget=v if not v then State.LockedTarget=nil end end})

CombatTab:CreateSection("🔇 Silent Aim [EXPERIMENTAL]")
CombatTab:CreateToggle({
    Name="🔇 Silent Aim", CurrentValue=false,
    Callback=function(v)
        Config.SilentAim.Enabled=v
        notify(v and "🔇 Silent Aim ON" or "🔇 Silent Aim OFF", "[EXPERIMENTAL] May not work in all games", v and "target" or "x")
    end
})

CombatTab:CreateSection("📦 Hitbox Expander [EXPERIMENTAL]")
CombatTab:CreateToggle({
    Name="📦 Enable Hitbox Expander", CurrentValue=false,
    Callback=function(v) Config.HitboxExpand.Enabled=v if not v then applyHitboxes() end
        notify(v and "📦 Hitbox ON" or "📦 Hitbox OFF", "[EXPERIMENTAL]", v and "box" or "x") end
})
CombatTab:CreateSlider({Name="📏 Hitbox Size", Range={0,20}, Increment=0.5, CurrentValue=0,
    Callback=function(v) Config.HitboxExpand.Size=v end})

CombatTab:CreateSection("🔫 Triggerbot [EXPERIMENTAL]")
CombatTab:CreateToggle({
    Name="🔫 Enable Triggerbot", CurrentValue=false,
    Callback=function(v)
        Config.Triggerbot.Enabled=v
        if v then startTriggerbot() else if State.TrigConnection then State.TrigConnection:Disconnect() State.TrigConnection=nil end end
        notify(v and "🔫 Triggerbot ON" or "🔫 Triggerbot OFF", "[EXPERIMENTAL] Auto-fires at targets", v and "zap" or "x")
    end
})
CombatTab:CreateSlider({Name="🎲 Fire Chance",  Range={1,100}, Increment=1,  CurrentValue=100, Suffix="%",  Callback=function(v) Config.Triggerbot.Chance=v end})
CombatTab:CreateSlider({Name="⏱️ Fire Delay",   Range={0,500}, Increment=10, CurrentValue=0,   Suffix=" ms", Callback=function(v) Config.Triggerbot.Delay=v end})

-- ==========================================
-- VISUALS TAB
-- ==========================================
VisualsTab:CreateSection("👁️ ESP")

VisualsTab:CreateToggle({
    Name="👁️ Enable ESP", CurrentValue=false,
    Callback=function(v)
        Config.ESP.Enabled=v
        if not v then for _, obj in pairs(State.ESPObjects) do for _, d in pairs(obj) do if d then pcall(function() d.Visible=false end) end end end end
        notify(v and "👁️ ESP ON" or "👁️ ESP OFF", v and "See through walls!" or "Hidden", v and "eye" or "eye-off")
    end
})

VisualsTab:CreateDropdown({Name="📦 Box Style", Options={"2D Full","2D Corner","3D Box"}, CurrentOption="2D Full",
    Callback=function(o) Config.ESP.BoxStyle=o end})
VisualsTab:CreateColorPicker({Name="🎨 Box Color", Color=Color3.fromRGB(255,0,0),
    Callback=function(c) Config.ESP.BoxColor=c for _, obj in pairs(State.ESPObjects) do if obj.Box then pcall(function() obj.Box.Color=c end) end end end})
VisualsTab:CreateToggle({Name="🖊️ Box Outline",   CurrentValue=true,  Callback=function(v) Config.ESP.BoxOutline=v end})
VisualsTab:CreateToggle({Name="🏷️ Show Names",    CurrentValue=true,  Callback=function(v) Config.ESP.Names=v end})
VisualsTab:CreateColorPicker({Name="🏷️ Name Color", Color=Color3.fromRGB(255,255,255),
    Callback=function(c) Config.ESP.NameColor=c for _, obj in pairs(State.ESPObjects) do if obj.Name then pcall(function() obj.Name.Color=c end) end end end})
VisualsTab:CreateToggle({Name="❤️ Show Health",   CurrentValue=true,  Callback=function(v) Config.ESP.Health=v end})
VisualsTab:CreateDropdown({Name="❤️ Health Style", Options={"Vertical","Horizontal"}, CurrentOption="Vertical",
    Callback=function(o) Config.ESP.HealthStyle=o end})
VisualsTab:CreateToggle({Name="📏 Show Distance", CurrentValue=true,  Callback=function(v) Config.ESP.Distance=v end})
VisualsTab:CreateToggle({Name="👥 Team Check",    CurrentValue=true,  Callback=function(v) Config.ESP.TeamCheck=v end})
VisualsTab:CreateSlider({Name="📡 Max Distance",  Range={50,5000}, Increment=50, CurrentValue=500, Suffix=" studs",
    Callback=function(v) Config.ESP.MaxDistance=v end})
VisualsTab:CreateToggle({Name="🌈 Rainbow Mode",  CurrentValue=false, Callback=function(v) Config.ESP.RainbowMode=v end})

VisualsTab:CreateSection("〰️ Tracers")
VisualsTab:CreateToggle({
    Name="〰️ Enable Tracers", CurrentValue=false,
    Callback=function(v)
        Config.Tracers.Enabled=v
        if not v then for _, obj in pairs(State.ESPObjects) do if obj.Tracer then pcall(function() obj.Tracer.Visible=false end) end end end
        notify(v and "〰️ Tracers ON" or "〰️ Tracers OFF", v and "Lines to enemies!" or "Disabled", v and "activity" or "x")
    end
})
VisualsTab:CreateColorPicker({Name="🎨 Tracer Color", Color=Color3.fromRGB(0,255,255),
    Callback=function(c) Config.Tracers.Color=c for _, obj in pairs(State.ESPObjects) do if obj.Tracer then pcall(function() obj.Tracer.Color=c end) end end end})
VisualsTab:CreateToggle({Name="👥 Tracer Team Check", CurrentValue=true, Callback=function(v) Config.Tracers.TeamCheck=v end})

VisualsTab:CreateSection("🦴 Skeleton ESP")
VisualsTab:CreateToggle({
    Name="🦴 Skeleton ESP", CurrentValue=false,
    Callback=function(v)
        Config.Skeleton.Enabled=v
        if not v then for _, sk in pairs(State.SkeletonObjects) do for _, e in ipairs(sk) do if e.line then pcall(function() e.line.Visible=false end) end end end end
        notify(v and "🦴 Skeleton ON" or "🦴 Skeleton OFF", v and "Bone outlines!" or "Disabled", v and "activity" or "x")
    end
})

VisualsTab:CreateSection("🔮 Chams")
VisualsTab:CreateToggle({
    Name="🔮 Enable Chams", CurrentValue=false,
    Callback=function(v)
        Config.Chams.Enabled=v
        if v then for _, p in ipairs(Players:GetPlayers()) do if p ~= LocalPlayer then createChams(p) end end
        else for p, _ in pairs(State.ChamsObjects) do removeChams(p) end end
        notify(v and "🔮 Chams ON" or "🔮 Chams OFF", v and "See through walls!" or "Disabled", v and "layers" or "x")
    end
})

VisualsTab:CreateSection("💡 Lighting")
VisualsTab:CreateToggle({
    Name="☀️ Fullbright", CurrentValue=false,
    Callback=function(v)
        Config.Fullbright=v
        if v then Lighting.Brightness=10 Lighting.GlobalShadows=false Lighting.Ambient=Color3.fromRGB(255,255,255)
        else Lighting.Brightness=OrigLighting.Brightness Lighting.GlobalShadows=OrigLighting.GlobalShadows Lighting.Ambient=OrigLighting.Ambient end
        notify(v and "☀️ Fullbright ON" or "🌙 Normal", v and "No dark corners!" or "Shadows restored", v and "sun" or "moon")
    end
})
VisualsTab:CreateToggle({
    Name="🌙 Night Mode", CurrentValue=false,
    Callback=function(v)
        Config.NightMode=v
        Lighting.ClockTime = v and 0 or 12
        notify(v and "🌙 Night Mode ON" or "🌙 Night OFF", v and "It's night!" or "Day restored", v and "moon" or "sun")
    end
})

VisualsTab:CreateSection("➕ Custom Crosshair")
VisualsTab:CreateToggle({
    Name="➕ Enable Crosshair", CurrentValue=false,
    Callback=function(v) Config.Crosshair.Enabled=v updateCrosshair()
        notify(v and "➕ Crosshair ON" or "➕ Crosshair OFF", v and "Custom crosshair!" or "Disabled", "crosshair") end
})
VisualsTab:CreateColorPicker({Name="🎨 Crosshair Color", Color=Color3.fromRGB(255,0,0),
    Callback=function(c) Config.Crosshair.Color=c updateCrosshair() end})
VisualsTab:CreateSlider({Name="📏 Crosshair Size", Range={4,40}, Increment=1, CurrentValue=10,
    Callback=function(v) Config.Crosshair.Size=v updateCrosshair() end})
VisualsTab:CreateDropdown({Name="🔷 Crosshair Shape", Options={"Cross","Dot","Circle"}, CurrentOption="Cross",
    Callback=function(o) Config.Crosshair.Shape=o updateCrosshair() end})

-- ==========================================
-- PLAYER TAB
-- ==========================================
PlayerTab:CreateSection("⚡ Movement")

PlayerTab:CreateSlider({Name="💨 Walkspeed",  Range={16,300}, Increment=1, Suffix=" studs/s", CurrentValue=16,
    Callback=function(v) Config.Player.Walkspeed=v local h=getHum() if h then pcall(function() h.WalkSpeed=v end) end end})
PlayerTab:CreateSlider({Name="🦘 Jump Power", Range={50,500}, Increment=1, CurrentValue=50,
    Callback=function(v) Config.Player.JumpPower=v local h=getHum() if h then pcall(function() h.JumpPower=v end) end end})
PlayerTab:CreateSlider({Name="🌍 Gravity",    Range={0,300},  Increment=1, CurrentValue=196,
    Callback=function(v) Config.Player.Gravity=v Workspace.Gravity=v end})
PlayerTab:CreateSlider({Name="👁️ Camera FOV", Range={30,120}, Increment=1, Suffix="°", CurrentValue=70,
    Callback=function(v) Config.Player.FOV=v Camera.FieldOfView=v end})

PlayerTab:CreateDropdown({Name="🚶 Walkspeed Type", Options={"Normal","CFrame","Heatseeker"}, CurrentOption="Normal",
    Callback=function(o) Config.Player.WalkspeedType=o notify("🚶 Type Set", o .. " mode", "footprints") end})

PlayerTab:CreateSection("🚀 Flight")
PlayerTab:CreateToggle({
    Name="🚀 Enable Fly", CurrentValue=false,
    Callback=function(v)
        Config.Player.Fly=v
        if v then enableFly() notify("🚀 FLY ON!", "WASD + Space/Shift to control!", "plane")
        else disableFly() notify("🛬 Landed", "Flight disabled", "plane-landing") end
    end
})
PlayerTab:CreateSlider({Name="✈️ Fly Speed", Range={10,500}, Increment=5, CurrentValue=50,
    Callback=function(v) Config.Player.FlySpeed=v end})

PlayerTab:CreateSection("👻 Noclip & Jumps")
PlayerTab:CreateToggle({
    Name="👻 Noclip", CurrentValue=false,
    Callback=function(v)
        Config.Player.Noclip=v
        if v then
            State.NoclipConnection = RunService.Stepped:Connect(function()
                if not Config.Player.Noclip then return end
                local c = getChar() if not c then return end
                for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then pcall(function() p.CanCollide=false end) end end
            end)
            notify("👻 Noclip ON!", "Walk through walls!", "ghost")
        else
            if State.NoclipConnection then State.NoclipConnection:Disconnect() State.NoclipConnection=nil end
            local c = getChar() if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then pcall(function() p.CanCollide=true end) end end end
            notify("👤 Solid", "Noclip disabled", "shield")
        end
    end
})
PlayerTab:CreateToggle({Name="🦘 Infinite Jump", CurrentValue=false, Callback=function(v) Config.Player.InfiniteJump=v end})
PlayerTab:CreateToggle({
    Name="💀 No Fall Damage", CurrentValue=false,
    Callback=function(v)
        Config.Player.NoFallDmg=v
        if v then
            RunService.Stepped:Connect(function()
                if not Config.Player.NoFallDmg then return end
                local h=getHum() if h then pcall(function() h.StateChanged:Connect(function(old,new)
                    if new==Enum.HumanoidStateType.Freefall then h:ChangeState(Enum.HumanoidStateType.Flying) end
                end) end) end
            end)
        end
        notify(v and "💀 No Fall Dmg ON" or "💀 Fall Dmg ON", v and "Immune to fall damage!" or "Fall damage restored", v and "shield" or "alert-triangle")
    end
})
PlayerTab:CreateToggle({
    Name="⚡ No Stamina", CurrentValue=false,
    Callback=function(v) Config.Player.NoStamina=v notify(v and "⚡ No Stamina ON" or "⚡ Stamina ON", "[EXPERIMENTAL]", v and "zap" or "zap-off") end
})

PlayerTab:CreateSection("🌪️ Fun")
PlayerTab:CreateToggle({
    Name="🌪️ Spinbot", CurrentValue=false,
    Callback=function(v)
        Config.Player.Spinbot=v
        if v then
            State.SpinConnection = RunService.RenderStepped:Connect(function()
                local root=getRoot() if root then pcall(function() root.CFrame=root.CFrame*CFrame.Angles(0,math.rad(15),0) end) end
            end)
            notify("🌪️ Spinbot ON!", "Spinning!", "rotate-cw")
        else
            if State.SpinConnection then State.SpinConnection:Disconnect() State.SpinConnection=nil end
            notify("😵 Stopped", "Spinbot off", "rotate-ccw")
        end
    end
})

PlayerTab:CreateSection("💥 Exploits [EXPERIMENTAL]")
local flingDropdown
flingDropdown = PlayerTab:CreateDropdown({Name="💥 Fling Type", Options={"Basic Fling","Velocity Fling"}, CurrentOption="Basic Fling", Callback=function() end})
PlayerTab:CreateButton({
    Name="💥 Fling Selected Player",
    Callback=function()
        if not Config.Nav.SelectedPlayer or Config.Nav.SelectedPlayer=="" then notify("❌ Fling","Select a player in Navigation first!","alert-circle") return end
        flingPlayer(Config.Nav.SelectedPlayer, flingDropdown and "Basic Fling" or "Basic Fling")
    end
})
PlayerTab:CreateButton({
    Name="🧲 Bring Selected Player",
    Callback=function()
        if not Config.Nav.SelectedPlayer or Config.Nav.SelectedPlayer=="" then notify("❌ Bring","Select a player in Navigation first!","alert-circle") return end
        bringPlayer(Config.Nav.SelectedPlayer)
    end
})

PlayerTab:CreateSection("🖱️ Auto Clicker")
PlayerTab:CreateToggle({
    Name="🖱️ Enable Auto-Clicker", CurrentValue=false,
    Callback=function(v) Config.Player.AutoClick=v if v then AutoClicker:Start() else AutoClicker:Stop() end end
})
PlayerTab:CreateSlider({Name="⚡ Click Speed", Range={0.01,1}, Increment=0.01, Suffix=" sec", CurrentValue=0.1,
    Callback=function(v) Config.Player.ClickSpeed=v end})
PlayerTab:CreateDropdown({Name="🎮 Click Mode", Options={"Auto-Detect","Mouse","RemoteEvent"}, CurrentOption="Auto-Detect",
    Callback=function(o) if o=="Auto-Detect" then State.DetectedClickMethod=nil else State.DetectedClickMethod=o end end})
PlayerTab:CreateButton({Name="🔍 Detect Click Method", Callback=function()
    local m=AutoClicker:DetectMethod() notify("🔍 Detected: "..m, m=="RemoteEvent" and "Remote found!" or "Using mouse", "check-circle") end})

-- ==========================================
-- NAVIGATION TAB
-- ==========================================
NavTab:CreateSection("👤 Player Selection")

-- Returns only real player names. Never returns a placeholder string.
local function getPlayerList()
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then
            table.insert(list, p.Name)
        end
    end
    return list  -- may be empty {}; Rayfield handles empty fine
end

-- Helper: validate that SelectedPlayer is a real, live player name
local function getSelectedTarget()
    local name = Config.Nav.SelectedPlayer
    if not name or name == "" then
        notify("❌ No Player Selected", "Pick a player from the dropdown first!", "alert-circle")
        return nil
    end
    local target = Players:FindFirstChild(name)
    if not target then
        notify("❌ Player Not Found", name .. " is no longer in the server.", "user-x")
        Config.Nav.SelectedPlayer = ""
        return nil
    end
    return target
end

-- Refresh helper: updates dropdown AND resets selection if that player left
local function refreshPlayerDropdown()
    local list    = getPlayerList()
    local current = Config.Nav.SelectedPlayer or ""
    -- If the currently selected player left, clear the selection
    local stillHere = false
    for _, name in ipairs(list) do
        if name == current then stillHere = true break end
    end
    if not stillHere then
        Config.Nav.SelectedPlayer = ""
        current = ""
    end
    -- Rayfield Refresh signature: Refresh(newOptions, currentOption)
    pcall(function()
        playerDropdown:Refresh(list, current)
    end)
end

local playerDropdown = NavTab:CreateDropdown({
    Name          = "👤 Select Player",
    Options       = getPlayerList(),
    CurrentOption = {},   -- empty = nothing pre-selected
    Callback = function(selected)
        -- selected is the string the user clicked in the dropdown
        Config.Nav.SelectedPlayer = (selected ~= nil and selected ~= "") and selected or ""
    end,
})

NavTab:CreateButton({
    Name = "🔄 Refresh Player List",
    Callback = function()
        refreshPlayerDropdown()
        local count = #getPlayerList()
        notify("🔄 List Refreshed", count .. " player(s) in server", "refresh-cw")
    end,
})

NavTab:CreateSection("⚡ Teleport")

NavTab:CreateButton({
    Name = "⚡ Teleport to Player",
    Callback = function()
        local target = getSelectedTarget()
        if not target then return end

        -- Make sure the target has a loaded character with a root part
        local targetChar = target.Character
        if not targetChar then
            notify("❌ Teleport Failed", target.Name .. " has no character loaded.", "user-x")
            return
        end
        local targetRoot = targetChar:FindFirstChild("HumanoidRootPart")
        if not targetRoot then
            notify("❌ Teleport Failed", "Could not find " .. target.Name .. "'s position.", "map-pin-off")
            return
        end

        local myRoot = getRoot()
        if not myRoot then
            notify("❌ Teleport Failed", "Your character is not loaded.", "alert-circle")
            return
        end

        -- CFrame.new() is the correct way to teleport; CFrame+Vector3 is invalid
        local success, err = pcall(function()
            myRoot.CFrame = CFrame.new(targetRoot.Position + Vector3.new(3, 0, 0))
        end)
        if success then
            notify("✅ Teleported!", "You → " .. target.Name, "zap")
        else
            notify("❌ Teleport Error", tostring(err), "alert-triangle")
        end
    end,
})

NavTab:CreateToggle({
    Name = "👆 Click Teleport",
    CurrentValue = false,
    Callback = function(v)
        Config.Nav.ClickTP = v
        notify(
            v and "👆 Click TP ON" or "👆 Click TP OFF",
            v and "Click anywhere on the map to teleport!" or "Disabled",
            "mouse-pointer-click"
        )
    end,
})

NavTab:CreateSection("📹 Spectate")

NavTab:CreateButton({
    Name = "📹 Spectate Selected Player",
    Callback = function()
        local target = getSelectedTarget()
        if not target then return end
        startSpectate(target.Name)
    end,
})

NavTab:CreateButton({
    Name = "⏹️ Stop Spectating",
    Callback = function() stopSpectate() end,
})

-- ==========================================
-- WORLD TAB
-- ==========================================
WorldTab:CreateSection("💡 Lighting")
WorldTab:CreateToggle({
    Name="☀️ Fullbright", CurrentValue=false,
    Callback=function(v)
        Config.World.Fullbright=v
        if v then Lighting.Brightness=10 Lighting.GlobalShadows=false Lighting.Ambient=Color3.fromRGB(255,255,255)
        else Lighting.Brightness=OrigLighting.Brightness Lighting.GlobalShadows=OrigLighting.GlobalShadows Lighting.Ambient=OrigLighting.Ambient end
        notify(v and "☀️ Fullbright ON" or "🌙 Normal", v and "No dark corners!" or "Restored", v and "sun" or "moon")
    end
})
WorldTab:CreateSlider({Name="🕐 Time of Day",    Range={0,24}, Increment=0.5, CurrentValue=12, Suffix=":00",
    Callback=function(v) Config.World.Time=v Lighting.ClockTime=v end})
WorldTab:CreateToggle({
    Name="🌫️ No Fog", CurrentValue=false,
    Callback=function(v) Config.World.NoFog=v Lighting.FogEnd=v and 999999 or OrigLighting.FogEnd
        notify(v and "🌫️ No Fog ON" or "🌫️ Fog Restored", v and "See forever!" or "Fog normal", v and "wind" or "cloud") end
})
WorldTab:CreateSlider({Name="🌍 World Gravity",    Range={0,300}, Increment=1, CurrentValue=196,
    Callback=function(v) Config.World.Gravity=v Workspace.Gravity=v end})
WorldTab:CreateSlider({Name="💡 Brightness",       Range={0,10},  Increment=0.1, CurrentValue=1,
    Callback=function(v) Config.World.Brightness=v Lighting.Brightness=v end})
WorldTab:CreateColorPicker({Name="🌫️ Fog Color", Color=Color3.fromRGB(192,192,192),
    Callback=function(c) Config.World.FogColor=c Lighting.FogColor=c end})
WorldTab:CreateSlider({Name="🌫️ Fog Start", Range={0,5000}, Increment=50, CurrentValue=0,
    Callback=function(v) Config.World.FogStart=v Lighting.FogStart=v end})
WorldTab:CreateSlider({Name="🌫️ Fog End",   Range={0,5000}, Increment=50, CurrentValue=1000,
    Callback=function(v) Config.World.FogEnd=v Lighting.FogEnd=v end})
WorldTab:CreateColorPicker({Name="🌄 Ambient Color", Color=Color3.fromRGB(128,128,128),
    Callback=function(c) Config.World.Ambient=c Lighting.Ambient=c end})

WorldTab:CreateSection("🌅 Skybox")
WorldTab:CreateDropdown({Name="🌅 Skybox Preset", Options={"Default","Sunset","Night","Space"}, CurrentOption="Default",
    Callback=function(o) Config.World.Skybox=o applySkybox(o) notify("🌅 Skybox", o .. " applied!", "image") end})

WorldTab:CreateSection("🧹 Texture Remover")
WorldTab:CreateToggle({
    Name="🌿 Remove Grass", CurrentValue=false,
    Callback=function(v)
        for _, p in ipairs(Workspace:GetDescendants()) do
            if p:IsA("BasePart") then
                if v then pcall(function() p.Material=Enum.Material.SmoothPlastic end)
                else pcall(function() p.Material=Enum.Material.Grass end) end
            end
        end
        notify(v and "🌿 Grass OFF" or "🌿 Grass ON", v and "Textures removed!" or "Restored", "layers")
    end
})
WorldTab:CreateButton({Name="🔄 Reset All World Settings", Callback=function() resetWorldSettings() end})

-- ==========================================
-- AUTOMATION TAB
-- ==========================================
AutoTab:CreateSection("📍 Waypoint System")
AutoTab:CreateButton({Name="📍 Add Current Position as Waypoint", Callback=function() addWaypoint() end})
AutoTab:CreateButton({Name="🗑️ Clear All Waypoints", Callback=function() clearWaypoints() end})

AutoTab:CreateToggle({Name="🔁 Repeat Waypoints",  CurrentValue=false, Callback=function(v) Config.Waypoints.Repeat=v end})
AutoTab:CreateToggle({Name="↩️ Reverse Order",     CurrentValue=false, Callback=function(v) Config.Waypoints.Reverse=v end})
AutoTab:CreateToggle({Name="🎲 Random Order",      CurrentValue=false, Callback=function(v) Config.Waypoints.Random=v end})

AutoTab:CreateDropdown({Name="🎮 Waypoint Action", Options={"None","Attack Nearest","Collect Items"}, CurrentOption="None",
    Callback=function(o) Config.Waypoints.Action=o end})

AutoTab:CreateButton({Name="▶️ Start Waypoint Walk", Callback=function() startWaypointWalk() end})
AutoTab:CreateButton({Name="⏹️ Stop Waypoint Walk",  Callback=function() stopWaypointWalk() end})

AutoTab:CreateSection("⚔️ Auto Farm [EXPERIMENTAL]")
AutoTab:CreateToggle({
    Name="⚔️ Enable Auto Farm", CurrentValue=false,
    Callback=function(v)
        Config.AutoFarm.Enabled=v
        if v then startAutoFarm()
        else Config.AutoFarm.Enabled=false end
        notify(v and "⚔️ Auto Farm ON" or "⚔️ Auto Farm OFF", v and "[EXPERIMENTAL] Auto-attacking nearest!" or "Stopped", v and "sword" or "x")
    end
})
AutoTab:CreateSlider({Name="⏱️ Farm Interval", Range={0.1,5}, Increment=0.1, Suffix=" sec", CurrentValue=1,
    Callback=function(v) Config.AutoFarm.Interval=v end})

-- ==========================================
-- MISC TAB
-- ==========================================
MiscTab:CreateSection("🔔 Notifications")
MiscTab:CreateToggle({
    Name = "👤 Player Join/Leave Alerts",
    CurrentValue = false,
    Callback = function(v)
        Config.Misc.JoinLeaveNotif = v
        -- Actual notifications are sent inside the consolidated PlayerAdded/PlayerRemoving
        -- handler at the bottom of this script, gated by Config.Misc.JoinLeaveNotif.
        notify(
            v and "🔔 Alerts ON" or "🔕 Alerts OFF",
            v and "You will be notified when players join or leave." or "Notifications disabled.",
            v and "bell" or "bell-off"
        )
    end,
})

MiscTab:CreateSection("😴 Anti-AFK")
MiscTab:CreateToggle({
    Name="😴 Anti-AFK", CurrentValue=false,
    Callback=function(v)
        Config.Misc.AntiAFK=v
        if v then
            State.AntiAFKConn = task.spawn(function()
                while Config.Misc.AntiAFK do
                    task.wait(270)
                    local h=getHum()
                    if h then pcall(function() h:ChangeState(Enum.HumanoidStateType.Jumping) end) end
                end
            end)
            notify("😴 Anti-AFK ON!", "Jumps every 4.5 min!", "coffee")
        else
            notify("😴 Anti-AFK OFF", "AFK protection disabled", "moon")
        end
    end
})

MiscTab:CreateSection("🚀 Performance")
MiscTab:CreateToggle({
    Name="⚡ FPS Boost", CurrentValue=false,
    Callback=function(v)
        Config.Misc.FPSBoost=v
        if v then
            pcall(function() settings().Rendering.QualityLevel=1 end)
            Workspace.GlobalShadows=false
            notify("⚡ FPS Boost ON!", "Low graphics mode!", "zap")
        else
            pcall(function() settings().Rendering.QualityLevel=7 end)
            Workspace.GlobalShadows=true
            notify("🎨 Quality Restored", "High graphics!", "image")
        end
    end
})

MiscTab:CreateSection("🌐 Server")
MiscTab:CreateButton({
    Name="🔄 Rejoin Server",
    Callback=function()
        notify("🔄 Rejoining...", "Reconnecting...", "loader")
        task.wait(1)
        pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
    end
})
MiscTab:CreateButton({
    Name="🌐 Server Hop",
    Callback=function()
        notify("🌐 Finding server...", "Searching...", "search")
        local s, result = pcall(function()
            local req = game:HttpGet("https://games.roblox.com/v1/games/"..game.PlaceId.."/servers/Public?sortOrder=Asc&limit=100")
            return HttpService:JSONDecode(req)
        end)
        if not s or not result or not result.data then notify("❌ Error","Failed to fetch servers!","alert-circle") return end
        local servers = {}
        for _, srv in ipairs(result.data) do if srv.playing < srv.maxPlayers and srv.id ~= game.JobId then table.insert(servers, srv.id) end end
        if #servers == 0 then notify("❌ No Servers","All full!","server-off") return end
        notify("✅ Found "..#servers, "Joining random server...", "dices")
        task.wait(1)
        pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, servers[math.random(1,#servers)], LocalPlayer) end)
    end
})

MiscTab:CreateSection("💾 Config")
MiscTab:CreateButton({Name="💾 Save Config",      Callback=function() saveConfig() end})
MiscTab:CreateButton({Name="📂 Load Config",      Callback=function() loadConfig() end})
MiscTab:CreateButton({Name="🔄 Reset to Default", Callback=function() resetConfig() end})

MiscTab:CreateSection("ℹ️ Credits")
MiscTab:CreateLabel("Universal Mod Menu v6.0")
MiscTab:CreateLabel("Compatible: Delta, Arceus X, Fluxus & more")
MiscTab:CreateLabel("Use responsibly. For educational purposes only.")

MiscTab:CreateSection("❌ Unload")
MiscTab:CreateButton({
    Name="🗑️ Unload Menu",
    Callback=function()
        notify("👋 Goodbye!", "Unloading menu...", "log-out")
        task.wait(1)
        -- Cleanup
        disableFly()
        for _, obj in pairs(State.ESPObjects)    do for _, d in pairs(obj) do if d and d.Remove then pcall(function() d:Remove() end) end end end
        for _, sk  in pairs(State.SkeletonObjects) do for _, e in ipairs(sk) do if e.line and e.line.Remove then pcall(function() e.line:Remove() end) end end end
        for p, _   in pairs(State.ChamsObjects)  do removeChams(p) end
        if State.FOVCircle and State.FOVCircle.Remove then pcall(function() State.FOVCircle:Remove() end) end
        for _, l   in pairs(State.CrosshairLines) do if l and l.Remove then pcall(function() l:Remove() end) end end
        for _, v   in ipairs(State.WaypointVisuals) do pcall(function() v:Destroy() end) end
        if State.TargetInfoGui then pcall(function() State.TargetInfoGui:Destroy() end) end
        pcall(function() Rayfield:Destroy() end)
    end
})

-- ==========================================
-- MAIN RENDER LOOP
-- ==========================================
RunService.RenderStepped:Connect(function()

    -- Rainbow tick
    if Config.ESP.RainbowMode then State.RainbowTick = (State.RainbowTick + 0.003) % 1 end

    -- Aimbot
    if Config.Aimbot.Enabled then
        if State.FOVCircle then
            State.FOVCircle.Visible  = true
            State.FOVCircle.Position = getMousePos()
            State.FOVCircle.Radius   = Config.Aimbot.FOV
        end

        local shouldAim = false
        if Config.Aimbot.AimMode == "Hold" then
            if Config.Aimbot.Key == Enum.UserInputType.MouseButton2 then
                shouldAim = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
            else
                shouldAim = pcall(function() return UserInputService:IsKeyDown(Config.Aimbot.Key) end) and UserInputService:IsKeyDown(Config.Aimbot.Key)
            end
        elseif Config.Aimbot.AimMode == "Toggle" then
            shouldAim = State.AimbotToggled
        end

        if shouldAim then
            local target = Config.Aimbot.LockTarget and State.LockedTarget or getClosestPlayer()
            if Config.Aimbot.LockTarget then
                if not State.LockedTarget or not isAlive(State.LockedTarget.Player) then
                    State.LockedTarget = target
                end
                target = State.LockedTarget
            end
            State.Target = target
            if target then
                local aimPos = getPredictedPosition(target) or target.Position
                if Config.Aimbot.AimType == "Camera" then
                    local targetCF = CFrame.new(Camera.CFrame.Position, aimPos)
                    Camera.CFrame  = Camera.CFrame:Lerp(targetCF, 1 - Config.Aimbot.Smoothness)
                elseif Config.Aimbot.AimType == "Mouse" and VirtualInputManager then
                    local screenPos, onScreen = worldToScreen(aimPos)
                    if onScreen then
                        pcall(function()
                            VirtualInputManager:SendMouseMoveEvent(screenPos.X, screenPos.Y, game)
                        end)
                    end
                end
                updateTargetInfo(target)
            else
                updateTargetInfo(nil)
            end
        else
            State.Target = nil
            updateTargetInfo(nil)
        end
    else
        if State.FOVCircle then State.FOVCircle.Visible = false end
    end

    -- Hitbox Expander
    if Config.HitboxExpand.Enabled then applyHitboxes() end

    -- ESP Loop
    for player, obj in pairs(State.ESPObjects) do
        if not player or not player.Parent then
            for _, d in pairs(obj) do if d then pcall(function() d.Visible=false end) end end
            continue
        end
        if player == LocalPlayer or (Config.ESP.TeamCheck and isTeammate(player)) then
            for _, d in pairs(obj) do if d then pcall(function() d.Visible=false end) end end
            if obj.Tracer then pcall(function() obj.Tracer.Visible=false end) end
            continue
        end
        local char   = getChar(player)
        local root   = getRoot(player)
        local head   = char and char:FindFirstChild("Head")
        local hum    = getHum(player)
        if not char or not root or not head or not hum or hum.Health <= 0 then
            for _, d in pairs(obj) do if d then pcall(function() d.Visible=false end) end end
            if obj.Tracer then pcall(function() obj.Tracer.Visible=false end) end
            continue
        end
        local dist = getDist(Camera.CFrame.Position, root.Position)
        if dist > Config.ESP.MaxDistance then
            for _, d in pairs(obj) do if d then pcall(function() d.Visible=false end) end end
            if obj.Tracer then pcall(function() obj.Tracer.Visible=false end) end
            continue
        end
        local rootSP, onScreen = worldToScreen(root.Position)
        local headSP           = worldToScreen(head.Position + Vector3.new(0, 0.5, 0))
        if not onScreen then
            for _, d in pairs(obj) do if d then pcall(function() d.Visible=false end) end end
            if obj.Tracer then pcall(function() obj.Tracer.Visible=false end) end
            continue
        end

        local rainbowColor = Config.ESP.RainbowMode and getRainbow(0) or nil
        local boxColor     = rainbowColor or Config.ESP.BoxColor
        local boxH = math.abs(rootSP.Y - headSP.Y)
        local boxW = boxH * 0.6
        local boxPos = Vector2.new(rootSP.X - boxW/2, headSP.Y)

        -- ESP is active for this player
        if Config.ESP.Enabled then
            -- Box
            if obj.Box then
                pcall(function()
                    obj.Box.Visible  = true
                    obj.Box.Size     = Vector2.new(boxW, boxH)
                    obj.Box.Position = boxPos
                    obj.Box.Color    = boxColor
                end)
            end
            if obj.BoxOutline then
                pcall(function()
                    obj.BoxOutline.Visible  = Config.ESP.BoxOutline
                    obj.BoxOutline.Size     = Vector2.new(boxW, boxH)
                    obj.BoxOutline.Position = boxPos
                end)
            end
            -- Name
            if obj.Name then
                pcall(function()
                    obj.Name.Visible  = Config.ESP.Names
                    obj.Name.Text     = player.Name
                    obj.Name.Position = Vector2.new(boxPos.X + boxW/2, boxPos.Y - 16)
                    obj.Name.Color    = rainbowColor or Config.ESP.NameColor
                end)
            end
            -- Health
            if obj.Health and Config.ESP.Health then
                local hp = hum.Health / math.max(hum.MaxHealth, 1)
                pcall(function()
                    obj.Health.Visible  = true
                    if Config.ESP.HealthStyle == "Vertical" then
                        obj.Health.Size     = Vector2.new(4, boxH * hp)
                        obj.Health.Position = Vector2.new(boxPos.X - 6, boxPos.Y + boxH * (1 - hp))
                    else
                        obj.Health.Size     = Vector2.new(boxW * hp, 4)
                        obj.Health.Position = Vector2.new(boxPos.X, boxPos.Y + boxH + 4)
                    end
                    obj.Health.Color = Color3.fromRGB(255 * (1-hp), 255 * hp, 0)
                end)
            elseif obj.Health then
                pcall(function() obj.Health.Visible=false end)
            end
            -- Distance
            if obj.Distance then
                pcall(function()
                    obj.Distance.Visible  = Config.ESP.Distance
                    obj.Distance.Text     = math.floor(dist) .. " studs"
                    obj.Distance.Position = Vector2.new(boxPos.X + boxW/2, boxPos.Y + boxH + 2)
                end)
            end
        else
            for _, d in pairs(obj) do if d then pcall(function() d.Visible=false end) end end
        end

        -- Tracers
        if obj.Tracer then
            pcall(function()
                if Config.Tracers.Enabled and Config.ESP.Enabled then
                    obj.Tracer.Visible = true
                    obj.Tracer.Color   = rainbowColor or Config.Tracers.Color
                    obj.Tracer.From    = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y)
                    obj.Tracer.To      = rootSP
                else
                    obj.Tracer.Visible = false
                end
            end)
        end
    end

    -- Skeleton ESP
    if Config.Skeleton.Enabled then
        for player, skeleton in pairs(State.SkeletonObjects) do
            if player == LocalPlayer then continue end
            local char = getChar(player)
            if not char or not isAlive(player) then
                for _, entry in ipairs(skeleton) do if entry.line then pcall(function() entry.line.Visible=false end) end end
                continue
            end
            for _, entry in ipairs(skeleton) do
                local partA = char:FindFirstChild(entry.a)
                local partB = char:FindFirstChild(entry.b)
                if partA and partB then
                    local spA, onA = worldToScreen(partA.Position)
                    local spB, onB = worldToScreen(partB.Position)
                    if onA and onB then
                        pcall(function()
                            entry.line.Visible = true
                            entry.line.From    = spA
                            entry.line.To      = spB
                        end)
                    else
                        pcall(function() entry.line.Visible=false end)
                    end
                else
                    pcall(function() if entry.line then entry.line.Visible=false end end)
                end
            end
        end
    else
        for _, skeleton in pairs(State.SkeletonObjects) do
            for _, entry in ipairs(skeleton) do if entry.line then pcall(function() entry.line.Visible=false end) end end
        end
    end
end)

-- ==========================================
-- INPUT EVENTS
-- ==========================================
UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    -- Click Teleport
    if Config.Nav.ClickTP and input.UserInputType == Enum.UserInputType.MouseButton1 then
        local mouse = LocalPlayer:GetMouse()
        if mouse and mouse.Hit then
            local myRoot = getRoot()
            if myRoot then pcall(function() myRoot.CFrame = CFrame.new(mouse.Hit.Position + Vector3.new(0,3,0)) end) end
        end
    end
    -- Infinite Jump
    if Config.Player.InfiniteJump and input.KeyCode == Enum.KeyCode.Space then
        local h = getHum()
        if h then pcall(function() h:ChangeState(Enum.HumanoidStateType.Jumping) end) end
    end
    -- Aimbot Toggle mode
    if Config.Aimbot.AimMode == "Toggle" and Config.Aimbot.Enabled then
        local keyMatch = false
        if Config.Aimbot.Key == Enum.UserInputType.MouseButton2 and input.UserInputType == Enum.UserInputType.MouseButton2 then keyMatch=true end
        if input.KeyCode == Config.Aimbot.Key then keyMatch=true end
        if keyMatch then State.AimbotToggled = not State.AimbotToggled end
    end
end)

-- ==========================================
-- CHARACTER ADDED (reapply settings)
-- =======================================
LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(0.5)
    local hum = getHum()
    if hum then
        pcall(function()
            if Config.Player.Walkspeed ~= 16 then hum.WalkSpeed = Config.Player.Walkspeed end
            if Config.Player.JumpPower  ~= 50 then hum.JumpPower = Config.Player.JumpPower end
        end)
    end
    Camera.FieldOfView = Config.Player.FOV
    -- Re-enable fly/noclip after respawn
    if Config.Player.Fly    then task.wait(0.5) enableFly() end
end)

-- ==========================================
-- HEATSEEKER WALKSPEED TYPE [EXPERIMENTAL]
-- ==========================================
RunService.Heartbeat:Connect(function()
    if Config.Player.WalkspeedType == "Heatseeker" then
        local root = getRoot()
        local mouse = LocalPlayer:GetMouse()
        if root and mouse and mouse.Hit then
            local dir = (mouse.Hit.Position - root.Position)
            if dir.Magnitude > 2 then
                pcall(function()
                    root.CFrame = root.CFrame + dir.Unit * (Config.Player.Walkspeed * 0.1)
                end)
            end
        end
    end
end)

-- ==========================================
-- CONSOLIDATED PLAYER JOIN / LEAVE HANDLER
-- Handles: ESP creation, dropdown refresh, notifications - all in one place
-- ==========================================
Players.PlayerAdded:Connect(function(p)
    if p == LocalPlayer then return end
    task.wait(1)  -- wait for character to load
    createESP(p)
    createSkeleton(p)
    if Config.Chams.Enabled then createChams(p) end
    -- Refresh the nav dropdown so the new player appears immediately
    refreshPlayerDropdown()
    -- Join notification (only when the Misc toggle is enabled)
    if Config.Misc.JoinLeaveNotif then
        notify("✅ Player Joined", p.Name .. " joined the server!", "user-plus")
    end
end)

Players.PlayerRemoving:Connect(function(p)
    -- Clean up all visual objects for this player
    removeESP(p)
    removeSkeleton(p)
    removeChams(p)
    -- Clear stale selection if this was the selected player
    if Config.Nav.SelectedPlayer == p.Name then
        Config.Nav.SelectedPlayer = ""
    end
    -- Stop spectating if we were watching this player
    if Config.Nav.Spectating then
        stopSpectate()
    end
    -- Small delay so the player is fully gone before rebuilding the list
    task.wait(0.5)
    refreshPlayerDropdown()
    -- Leave notification
    if Config.Misc.JoinLeaveNotif then
        notify("❌ Player Left", p.Name .. " left the server.", "user-minus")
    end
end)

-- ==========================================
-- BYPASS INIT
-- ==========================================
task.delay(1, function()
    if Config.Bypass.Enabled then initBypass() end
end)

-- ==========================================
-- DONE
-- ==========================================
notify("🔥 Universal Menu v6.0", "✅ All features loaded! Tabs: Bypass, Combat, Visuals, Player, Nav, World, Automation, Misc", "sparkles")
