-- Murder Mystery 2 Script | Neon UI Library
-- Combined & Optimized: Visuals, Combat, Auto Farm, Fling, Protection, Misc
-- Platform: PC & Mobile

local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/Elison999/Neon-Library/refs/heads/main/Neon%20Lira"))()

-- Serviços
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

-- Variáveis Locais
local LocalPlayer = Players.LocalPlayer
local Camera = Workspace.CurrentCamera
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- ============================================
-- FUNÇÃO GLOBAL: MakeDraggable (padrão Roblox)
-- ============================================
local function MakeDraggable(obj)
    local dragging = false
    local dragInput, dragStart, startPos

    obj.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos  = obj.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)

    obj.InputChanged:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
            dragInput = input
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if input == dragInput and dragging then
            local delta = input.Position - dragStart
            obj.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)

    return function() return dragging end
end

-- Criar a janela
local Window = Library:CreateWindow({
    Name = "Murder Mystery 2 | Neon",
    KeySystem = false,
    SaveKey = false
})

-- ============================================
-- SHARED FUNCTIONS (Roles & Data)
-- ============================================
local function GetPlayerData()
    local success, data = pcall(function()
        local getData = ReplicatedStorage:FindFirstChild("GetPlayerData", true)
        if getData then
            return getData:InvokeServer()
        end
        return nil
    end)
    return (success and type(data) == "table") and data or {}
end

local function GetPlayerByRole(roleName)
    local data = GetPlayerData()
    for name, info in pairs(data) do
        if info.Role == roleName and not info.Killed and not info.Dead then
            return Players:FindFirstChild(name)
        end
    end
    return nil
end

-- ============================================
-- TAB VISUALS (COMPLETA)
-- ============================================
local VisualsTab = Window:Tab("Visuals")

-- Cache de roleData com atualização a cada 1s (evita InvokeServer todo frame)
local _roleDataCache = {}
local _roleDataLastUpdate = 0
local _getPlayerDataRemote = nil

local function GetPlayerRoleData()
    local now = tick()
    if now - _roleDataLastUpdate < 1 then
        return _roleDataCache
    end
    _roleDataLastUpdate = now
    if not _getPlayerDataRemote then
        _getPlayerDataRemote = ReplicatedStorage:FindFirstChild("GetPlayerData", true)
    end
    if _getPlayerDataRemote then
        local ok, data = pcall(function() return _getPlayerDataRemote:InvokeServer() end)
        if ok and type(data) == "table" then
            _roleDataCache = data
        end
    end
    return _roleDataCache
end

local function GetColorFromRole(player, roleData)
    local role = nil
    local isDead = false
    
    for name, info in pairs(roleData) do
        if player.Name == name then
            role = info.Role
            if info.Killed or info.Dead then isDead = true end
            break
        end
    end
    
    if isDead then return Color3.fromRGB(80, 80, 80) end -- Cinza (Morto)
    if role == "Murderer" then return Color3.fromRGB(255, 0, 0) end -- Vermelho
    if role == "Sheriff" then return Color3.fromRGB(0, 0, 255) end -- Azul
    if role == "Hero" then return Color3.fromRGB(255, 255, 0) end -- Amarelo
    return Color3.fromRGB(0, 255, 0) -- Verde (Inocente)
end

-- 1. HIGHLIGHT ESP
local HighlightEnabled = false
local HighlightConnection = nil

VisualsTab:Toggle("Highlight ESP", false, function(enabled)
    HighlightEnabled = enabled
    
    if HighlightConnection then HighlightConnection:Disconnect() HighlightConnection = nil end
    
    for _, p in pairs(Players:GetPlayers()) do
        if p.Character then 
            local h = p.Character:FindFirstChild("NeonHighlight")
            if h then h:Destroy() end
        end
    end

    if enabled then
        -- Throttle: atualiza a cada 0.1s (10fps) em vez de 60fps
        local _lastHighlight = 0
        HighlightConnection = RunService.Heartbeat:Connect(function()
            local now = tick()
            if now - _lastHighlight < 0.1 then return end
            _lastHighlight = now

            local roleData = GetPlayerRoleData()
            for _, player in pairs(Players:GetPlayers()) do
                if player ~= LocalPlayer and player.Character then
                    local highlight = player.Character:FindFirstChild("NeonHighlight")
                    if not highlight then
                        highlight = Instance.new("Highlight")
                        highlight.Name = "NeonHighlight"
                        highlight.Parent = player.Character
                        highlight.FillTransparency = 0.5
                        highlight.OutlineTransparency = 0
                    end
                    highlight.FillColor = GetColorFromRole(player, roleData)
                    highlight.OutlineColor = Color3.new(0,0,0)
                end
            end
        end)
    end
end)

-- 2. ESP PARTS (BOX HANDLE ADORNMENT)
local PartsEspEnabled = false
local PartsEspConnection = nil

VisualsTab:Toggle("ESP Parts (Box)", false, function(enabled)
    PartsEspEnabled = enabled
    
    if PartsEspConnection then PartsEspConnection:Disconnect() PartsEspConnection = nil end
    
    local function ClearBoxes()
        for _, p in pairs(Players:GetPlayers()) do
            if p.Character then
                local b = p.Character:FindFirstChild("NeonESPBox")
                if b then b:Destroy() end
            end
        end
    end
    
    if not enabled then ClearBoxes() return end
    
    -- Throttle: atualiza a cada 0.1s (10fps)
    local _lastParts = 0
    PartsEspConnection = RunService.Heartbeat:Connect(function()
        local now = tick()
        if now - _lastParts < 0.1 then return end
        _lastParts = now

        local roleData = GetPlayerRoleData()
        for _, player in pairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                local root = player.Character:FindFirstChild("HumanoidRootPart")
                if root then
                    local box = player.Character:FindFirstChild("NeonESPBox")
                    if not box then
                        box = Instance.new("BoxHandleAdornment")
                        box.Name = "NeonESPBox"
                        box.Parent = player.Character
                        box.Adornee = root
                        box.Size = Vector3.new(3, 5, 3)
                        box.AlwaysOnTop = true
                        box.ZIndex = 5
                        box.Transparency = 0.6
                    end
                    box.Color3 = GetColorFromRole(player, roleData)
                end
            end
        end
    end)
end)

-- 3. ESP NAME
local NameEspEnabled = false
local NameEspConnection = nil

VisualsTab:Toggle("ESP Name", false, function(enabled)
    NameEspEnabled = enabled
    
    if NameEspConnection then NameEspConnection:Disconnect() NameEspConnection = nil end
    
    local function ClearNames()
        for _, p in pairs(Players:GetPlayers()) do
            if p.Character then
                local n = p.Character:FindFirstChild("NeonESPName")
                if n then n:Destroy() end
            end
        end
    end
    
    if not enabled then ClearNames() return end

    -- Throttle: atualiza a cada 0.1s (10fps)
    local _lastName = 0
    NameEspConnection = RunService.Heartbeat:Connect(function()
        local now = tick()
        if now - _lastName < 0.1 then return end
        _lastName = now

        local roleData = GetPlayerRoleData()
        for _, player in pairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                local head = player.Character:FindFirstChild("Head")
                if head then
                    local bg = player.Character:FindFirstChild("NeonESPName")
                    if not bg then
                        bg = Instance.new("BillboardGui")
                        bg.Name = "NeonESPName"
                        bg.Parent = player.Character
                        bg.Adornee = head
                        bg.Size = UDim2.new(0, 200, 0, 50)
                        bg.StudsOffset = Vector3.new(0, 2.5, 0)
                        bg.AlwaysOnTop = true
                        
                        local txt = Instance.new("TextLabel")
                        txt.Parent = bg
                        txt.Size = UDim2.new(1,0,1,0)
                        txt.BackgroundTransparency = 1
                        txt.TextStrokeTransparency = 0
                        txt.Font = Enum.Font.GothamBold
                        txt.TextSize = 14
                    end
                    
                    local label = bg:FindFirstChildOfClass("TextLabel")
                    if label then
                        label.Text = player.Name
                        label.TextColor3 = GetColorFromRole(player, roleData)
                    end
                end
            end
        end
    end)
end)

-- 4. ROUND TIMER
local RoundTimerGui = nil
local RoundTimerConnection = nil

VisualsTab:Toggle("Round Timer", false, function(enabled)
    if RoundTimerConnection then RoundTimerConnection:Disconnect() RoundTimerConnection = nil end
    if RoundTimerGui then RoundTimerGui:Destroy() RoundTimerGui = nil end
    
    if enabled then
        local CoreGui = game:GetService("CoreGui")
        RoundTimerGui = Instance.new("ScreenGui")
        RoundTimerGui.Name = "NeonRoundTimer"
        RoundTimerGui.Parent = CoreGui
        RoundTimerGui.ResetOnSpawn = false
        
        local Frame = Instance.new("Frame")
        Frame.Size = UDim2.new(0, 120, 0, 35)
        Frame.Position = UDim2.new(0.5, -60, 0, 10)
        Frame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
        Frame.BackgroundTransparency = 0.3
        Frame.Parent = RoundTimerGui
        
        local Corner = Instance.new("UICorner")
        Corner.Parent = Frame
        
        local Label = Instance.new("TextLabel")
        Label.Size = UDim2.new(1,0,1,0)
        Label.BackgroundTransparency = 1
        Label.TextColor3 = Color3.fromRGB(255, 255, 255)
        Label.Font = Enum.Font.GothamBold
        Label.TextSize = 18
        Label.Parent = Frame

        -- Loop a cada 0.5s (timer não muda 60x por segundo)
        local timerActive = true
        RoundTimerConnection = {Disconnect = function() timerActive = false end}
        task.spawn(function()
            while timerActive do
                if not RoundTimerGui or not RoundTimerGui.Parent then break end
                local timerPart = Workspace:FindFirstChild("RoundTimerPart")
                if timerPart and timerPart:FindFirstChild("SurfaceGui") and timerPart.SurfaceGui:FindFirstChild("Timer") then
                    Label.Text = "⏳ " .. timerPart.SurfaceGui.Timer.Text
                else
                    Label.Text = "Lobby"
                end
                task.wait(0.5)
            end
        end)
    end
end)

-- 5. ESP GUN (BoxHandleAdornment no GunDrop)
local GunEspEnabled = false
local GunEspConnection = nil

VisualsTab:Toggle("ESP Gun", false, function(enabled)
    GunEspEnabled = enabled

    if GunEspConnection then GunEspConnection:Disconnect() GunEspConnection = nil end

    local function ClearGunBoxes()
        for _, obj in pairs(Workspace:GetDescendants()) do
            if obj.Name == "NeonGunESPBox" or obj.Name == "NeonGunESPLabel" then obj:Destroy() end
        end
    end

    if not enabled then ClearGunBoxes() return end

    local function AttachGunESP(obj)
        if not (obj.Name == "GunDrop" and obj:IsA("BasePart")) then return end
        if obj:FindFirstChild("NeonGunESPBox") then return end

        local box = Instance.new("BoxHandleAdornment")
        box.Name = "NeonGunESPBox"
        box.Adornee = obj
        box.Size = obj.Size + Vector3.new(0.1, 0.1, 0.1)
        box.AlwaysOnTop = true
        box.ZIndex = 5
        box.Transparency = 0.3
        box.Color3 = Color3.fromRGB(0, 255, 255)
        box.Parent = obj

        local bg = Instance.new("BillboardGui")
        bg.Name = "NeonGunESPLabel"
        bg.Adornee = obj
        bg.Size = UDim2.new(0, 80, 0, 25)
        bg.StudsOffset = Vector3.new(0, 2, 0)
        bg.AlwaysOnTop = true
        bg.Parent = obj

        local txt = Instance.new("TextLabel")
        txt.Size = UDim2.new(1, 0, 1, 0)
        txt.BackgroundTransparency = 1
        txt.Text = "🔫 GUN"
        txt.TextColor3 = Color3.fromRGB(0, 255, 255)
        txt.Font = Enum.Font.GothamBold
        txt.TextSize = 13
        txt.TextStrokeTransparency = 0
        txt.Parent = bg
    end

    -- Aplica ESP nos GunDrops já existentes
    for _, obj in pairs(Workspace:GetDescendants()) do
        AttachGunESP(obj)
    end

    -- Apenas observa novos objetos adicionados (sem varrer todo frame)
    GunEspConnection = Workspace.DescendantAdded:Connect(AttachGunESP)
end)

-- 6. ESP COINS (BoxHandleAdornment amarelo nos Coin_Server)
local CoinEspEnabled = false
local CoinEspConnection = nil

VisualsTab:Toggle("ESP Coins", false, function(enabled)
    CoinEspEnabled = enabled

    if CoinEspConnection then CoinEspConnection:Disconnect() CoinEspConnection = nil end

    local function ClearCoinBoxes()
        for _, obj in pairs(Workspace:GetDescendants()) do
            if obj.Name == "NeonCoinESPBox" or obj.Name == "NeonCoinESPLabel" then obj:Destroy() end
        end
    end

    if not enabled then ClearCoinBoxes() return end

    local function AttachCoinESP(obj)
        if not (obj.Name == "Coin_Server" and obj:IsA("BasePart")) then return end
        if obj:FindFirstChild("NeonCoinESPBox") then return end

        local isInvisible = obj.Transparency >= 1

        local box = Instance.new("BoxHandleAdornment")
        box.Name = "NeonCoinESPBox"
        box.Adornee = obj
        box.Size = Vector3.new(1.5, 1.5, 1.5)
        box.AlwaysOnTop = true
        box.ZIndex = 5
        box.Transparency = 0.2
        box.Color3 = Color3.fromRGB(255, 220, 0)
        box.Visible = not isInvisible
        box.Parent = obj

        local bg = Instance.new("BillboardGui")
        bg.Name = "NeonCoinESPLabel"
        bg.Adornee = obj
        bg.Size = UDim2.new(0, 70, 0, 20)
        bg.StudsOffset = Vector3.new(0, 1.5, 0)
        bg.AlwaysOnTop = true
        bg.Enabled = not isInvisible
        bg.Parent = obj

        local txt = Instance.new("TextLabel")
        txt.Size = UDim2.new(1, 0, 1, 0)
        txt.BackgroundTransparency = 1
        txt.Text = "💰 COIN"
        txt.TextColor3 = Color3.fromRGB(255, 220, 0)
        txt.Font = Enum.Font.GothamBold
        txt.TextSize = 12
        txt.TextStrokeTransparency = 0
        txt.Parent = bg

        -- Observa mudança de transparência via evento (zero custo de CPU)
        obj:GetPropertyChangedSignal("Transparency"):Connect(function()
            if not CoinEspEnabled then return end
            local invisible = obj.Transparency >= 1
            box.Visible = not invisible
            bg.Enabled = not invisible
        end)
    end

    -- Aplica ESP nas moedas já existentes
    for _, obj in pairs(Workspace:GetDescendants()) do
        AttachCoinESP(obj)
    end

    -- Observa apenas novas moedas aparecendo
    CoinEspConnection = Workspace.DescendantAdded:Connect(AttachCoinESP)
end)

-- ============================================
-- TAB COMBAT (ATUALIZADA & EXPANDIDA)
-- ============================================
local CombatTab = Window:Tab("Combat")

-- >>> VARIÁVEIS E FUNÇÕES GLOBAIS DE COMBATE <<<
local PredictionDotGui = nil
local PredictionConnection = nil

-- Função Helper: Encontrar o Murderer
local function GetMurderer()
    local success, data = pcall(function()
        local getData = ReplicatedStorage:FindFirstChild("GetPlayerData", true)
        if getData then return getData:InvokeServer() end
        return nil
    end)

    if success and data and type(data) == "table" then
        for name, info in pairs(data) do
            if info.Role == "Murderer" and not info.Killed and not info.Dead then
                return Players:FindFirstChild(name)
            end
        end
    end
    return nil
end

-- Função Helper: Calcular Posição Futura (Prediction com Ping real)
local function GetPredictedPosition(target)
    if not target or not target.Character then return nil end
    local root = target.Character:FindFirstChild("HumanoidRootPart")
    if not root then return nil end

    local ping = LocalPlayer:GetNetworkPing()
    -- Fórmula original: Posição Atual + (Velocidade * (Ping + offset))
    return root.CFrame + (root.Velocity * (ping + 0.05))
end

-- ============================================
-- SPEED PREDICTION (Predição por Velocidade)
-- Usa histórico de posições para calcular
-- aceleração e predir movimento futuro
-- ============================================
local _speedPredHistory = {} -- {time, pos, vel}
local SPEED_PRED_HISTORY_SIZE = 6 -- frames guardados

local function UpdateSpeedPredHistory(target)
    if not target or not target.Character then
        _speedPredHistory = {}
        return
    end
    local root = target.Character:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local now = tick()
    local pos = root.Position
    local vel = root.AssemblyLinearVelocity ~= Vector3.new(0,0,0)
                and root.AssemblyLinearVelocity
                or root.Velocity

    table.insert(_speedPredHistory, { t = now, pos = pos, vel = vel })

    -- Mantém só os últimos N frames
    while #_speedPredHistory > SPEED_PRED_HISTORY_SIZE do
        table.remove(_speedPredHistory, 1)
    end
end

local function GetSpeedPredictedPosition(target, customTime)
    if not target or not target.Character then return nil end
    local root = target.Character:FindFirstChild("HumanoidRootPart")
    if not root then return nil end

    local ping = LocalPlayer:GetNetworkPing()
    local predTime = customTime or (ping + 0.07)

    -- Com histórico suficiente: usa aceleração média (derivada da velocidade)
    if #_speedPredHistory >= 3 then
        local newest = _speedPredHistory[#_speedPredHistory]
        local oldest = _speedPredHistory[1]
        local dt = newest.t - oldest.t

        if dt > 0 then
            -- Aceleração média: ΔVel / Δt
            local accel = (newest.vel - oldest.vel) / dt

            -- Posição predita: P + V*t + 0.5*A*t²
            local predictedPos = newest.pos
                + newest.vel * predTime
                + accel * (0.5 * predTime * predTime)

            return CFrame.new(predictedPos)
        end
    end

    -- Fallback: linear simples (sem histórico ainda)
    local vel = root.AssemblyLinearVelocity ~= Vector3.new(0,0,0)
                and root.AssemblyLinearVelocity
                or root.Velocity
    return root.CFrame + (vel * predTime)
end

-- ============================================
-- SEÇÃO: SHERIFF
-- ============================================
CombatTab:Label("Sheriff Config")

-- Tipo de predição usado em todos os tiros do Sheriff
local PredictionType = "Ping" -- "Ping" ou "Speed"

CombatTab:Dropdown("Prediction Type", {"Ping Prediction", "Speed Prediction"}, function(selected)
    if selected == "Speed Prediction" then
        PredictionType = "Speed"
    else
        PredictionType = "Ping"
    end
end)

-- Função unificada: retorna a predição de acordo com o tipo selecionado
local function GetActivePrediction(target)
    if PredictionType == "Speed" then
        return GetSpeedPredictedPosition(target)
    else
        return GetPredictedPosition(target)
    end
end

-- 1. VISUAL PREDICTION DOT (Part 3D)
local PredictionDotPart = nil

local function TogglePredictionDot(state)
    if PredictionDotGui then PredictionDotGui:Destroy() PredictionDotGui = nil end
    if PredictionConnection then PredictionConnection:Disconnect() PredictionConnection = nil end
    if PredictionDotPart then PredictionDotPart:Destroy() PredictionDotPart = nil end

    if state then
        -- Cria o Part 3D no Workspace
        local Dot = Instance.new("Part")
        Dot.Name = "NeonPredictionDotPart"
        Dot.Size = Vector3.new(0.5, 0.5, 0.5)
        Dot.Anchored = true
        Dot.CanCollide = false
        Dot.CanTouch = false
        Dot.CanQuery = false
        Dot.CastShadow = false
        Dot.BrickColor = BrickColor.new("Bright red")
        Dot.Material = Enum.Material.Neon
        Dot.Parent = Workspace
        PredictionDotPart = Dot

        PredictionConnection = RunService.RenderStepped:Connect(function()
            local murderer = GetMurderer()

            if murderer and murderer.Character then
                -- Atualiza histórico para o Speed Prediction
                UpdateSpeedPredHistory(murderer)

                local targetCFrame = GetPredictedPosition(murderer)

                if targetCFrame then
                    Dot.CFrame = targetCFrame
                    Dot.Transparency = 0
                else
                    Dot.Transparency = 1
                end
            else
                _speedPredHistory = {}
                Dot.Transparency = 1
            end
        end)
    end
end

CombatTab:Toggle("Prediction Dot (Visual)", false, function(enabled)
    TogglePredictionDot(enabled)
end)

-- 1.5 SPEED PREDICTION DOT (Part 3D por Velocidade + Aceleração)
local SpeedPredDotPart = nil
local SpeedPredConnection = nil
local SpeedPredHistoryConnection = nil

CombatTab:Toggle("Speed Prediction Dot", false, function(enabled)
    if SpeedPredConnection then SpeedPredConnection:Disconnect() SpeedPredConnection = nil end
    if SpeedPredHistoryConnection then SpeedPredHistoryConnection:Disconnect() SpeedPredHistoryConnection = nil end
    if SpeedPredDotPart then SpeedPredDotPart:Destroy() SpeedPredDotPart = nil end
    _speedPredHistory = {}

    if enabled then
        -- Part laranja neon (diferente do vermelho do Prediction Dot padrão)
        local Dot = Instance.new("Part")
        Dot.Name = "NeonSpeedPredDotPart"
        Dot.Size = Vector3.new(0.5, 0.5, 0.5)
        Dot.Anchored = true
        Dot.CanCollide = false
        Dot.CanTouch = false
        Dot.CanQuery = false
        Dot.CastShadow = false
        Dot.BrickColor = BrickColor.new("Neon orange")
        Dot.Material = Enum.Material.Neon
        Dot.Transparency = 1
        Dot.Parent = Workspace
        SpeedPredDotPart = Dot

        -- Atualiza histórico a cada ~0.05s (~20fps)
        local _lastHist = 0
        SpeedPredHistoryConnection = RunService.Heartbeat:Connect(function()
            local now = tick()
            if now - _lastHist < 0.05 then return end
            _lastHist = now
            local murderer = GetMurderer()
            if murderer then
                UpdateSpeedPredHistory(murderer)
            else
                _speedPredHistory = {}
            end
        end)

        -- Posiciona o dot a cada RenderStepped
        SpeedPredConnection = RunService.RenderStepped:Connect(function()
            local murderer = GetMurderer()

            if murderer and murderer.Character then
                local targetCFrame = GetSpeedPredictedPosition(murderer)

                if targetCFrame then
                    Dot.CFrame = targetCFrame
                    Dot.Transparency = 0
                else
                    Dot.Transparency = 1
                end
            else
                Dot.Transparency = 1
            end
        end)
    end
end)

-- 2. SHERIFF AUTO SHOOT (RAYCAST)
local AutoShootMurdererEnabled = false
local AutoShootLoop = nil

CombatTab:Toggle("Auto Shoot Murderer (Raycast)", false, function(enabled)
    AutoShootMurdererEnabled = enabled
    if AutoShootLoop then task.cancel(AutoShootLoop) AutoShootLoop = nil end

    if enabled then
        -- RaycastParams criado uma vez e reutilizado
        local rayParams = RaycastParams.new()
        rayParams.FilterType = Enum.RaycastFilterType.Exclude

        AutoShootLoop = task.spawn(function()
            while AutoShootMurdererEnabled do
                local char = LocalPlayer.Character
                if char and char:FindFirstChild("Gun") and char.Gun:FindFirstChild("Shoot") then
                    local murderer = GetMurderer()
                    if murderer and murderer.Character and murderer.Character:FindFirstChild("HumanoidRootPart") then
                        local myRoot = char:FindFirstChild("HumanoidRootPart")
                        local targetCFrame = GetActivePrediction(murderer)
                        if myRoot and targetCFrame then
                            local origin = myRoot.Position
                            local direction = targetCFrame.Position - origin
                            rayParams.FilterDescendantsInstances = {char}
                            local result = Workspace:Raycast(origin, direction, rayParams)
                            local clearShot = false
                            if result then
                                if result.Instance:IsDescendantOf(murderer.Character) then clearShot = true end
                            elseif direction.Magnitude < 200 then
                                clearShot = true
                            end
                            if clearShot then
                                pcall(function() char.Gun.Shoot:FireServer(myRoot.CFrame, targetCFrame) end)
                                task.wait(0.5)
                            end
                        end
                    end
                end
                task.wait(0.1)
            end
        end)
    end
end)

-- 3. SHERIFF SILENT AIM (MANUAL)
local SheriffSilentAimEnabled = false
local SheriffConnection = nil

CombatTab:Toggle("Sheriff Silent Aim (Click)", false, function(enabled)
    SheriffSilentAimEnabled = enabled

    if SheriffConnection then SheriffConnection:Disconnect() SheriffConnection = nil end

    if enabled then
        SheriffConnection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
            if gameProcessed then return end
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                if not SheriffSilentAimEnabled then return end
                
                local char = LocalPlayer.Character
                if char and char:FindFirstChild("Gun") then
                    local murderer = GetMurderer()
                    if murderer and murderer.Character then
                        local targetCFrame = GetActivePrediction(murderer)
                        if targetCFrame then
                            -- Auto Flick: trava câmera no murder (task.spawn para não bloquear o shot)
                            task.spawn(DoAutoFlick)
                            pcall(function()
                                local myRoot = char:FindFirstChild("HumanoidRootPart")
                                if myRoot then
                                    char.Gun.Shoot:FireServer(myRoot.CFrame, targetCFrame)
                                end
                            end)
                        end
                    end
                end
            end
        end)
    end
end)

-- 4. AUTO FLICK (forward declaration — função definida abaixo)
local AutoFlickEnabled = false
local DoAutoFlick -- será definida logo após o bloco do toggle Sheriff

-- 4b. BOTÃO SHOOT ESTILIZADO (NEON & ARRASTÁVEL)
local ShootButtonGui = nil

local function CreateNeonShootButton()
    if ShootButtonGui then ShootButtonGui:Destroy() end

    local CoreGui = game:GetService("CoreGui")
    ShootButtonGui = Instance.new("ScreenGui")
    ShootButtonGui.Name = "NeonShootButton"
    ShootButtonGui.Parent = CoreGui
    ShootButtonGui.ResetOnSpawn = false
    ShootButtonGui.DisplayOrder = 100

    -- Frame principal do botão (QUADRADO)
    local Button = Instance.new("TextButton")
    Button.Name = "ShootButton"
    Button.Size = UDim2.new(0, 70, 0, 70) -- QUADRADO
    Button.Position = UDim2.new(0.5, -35, 0.85, 0)
    Button.BackgroundColor3 = Color3.fromRGB(20, 20, 40)
    Button.BorderSizePixel = 0
    Button.Font = Enum.Font.GothamBold
    Button.Text = "🔫\nSHOOT"
    Button.TextColor3 = Color3.fromRGB(0, 255, 255)
    Button.TextSize = 14
    Button.Parent = ShootButtonGui

    -- Corner arredondado suave
    local Corner = Instance.new("UICorner")
    Corner.CornerRadius = UDim.new(0, 12)
    Corner.Parent = Button

    -- Borda neon brilhante
    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(0, 255, 255)
    Stroke.Thickness = 2.5
    Stroke.Transparency = 0.3
    Stroke.Parent = Button

    -- Efeito de brilho (gradiente)
    local Gradient = Instance.new("UIGradient")
    Gradient.Color = ColorSequence.new{
        ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 30, 60)),
        ColorSequenceKeypoint.new(0.5, Color3.fromRGB(20, 20, 40)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 30, 60))
    }
    Gradient.Rotation = 90
    Gradient.Parent = Button

    -- >>> LÓGICA DE ARRASTAR <<<
    local isButtonDragging = MakeDraggable(Button)
    -- >>> FIM LÓGICA ARRASTAR <<<

    -- ANIMAÇÃO DE HOVER
    local originalSize = Button.Size
    local hoverSize = UDim2.new(0, 76, 0, 76)

    local tweenInfoHover = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

    Button.MouseEnter:Connect(function()
        if not isButtonDragging() then
            TweenService:Create(Button, tweenInfoHover, {Size = hoverSize}):Play()
            TweenService:Create(Stroke, tweenInfoHover, {Transparency = 0, Thickness = 3.5}):Play()
            TweenService:Create(Button, tweenInfoHover, {TextColor3 = Color3.fromRGB(100, 255, 255)}):Play()
            TweenService:Create(Button, tweenInfoHover, {BackgroundColor3 = Color3.fromRGB(30, 30, 50)}):Play()
        end
    end)

    Button.MouseLeave:Connect(function()
        TweenService:Create(Button, tweenInfoHover, {Size = originalSize}):Play()
        TweenService:Create(Stroke, tweenInfoHover, {Transparency = 0.3, Thickness = 2.5}):Play()
        TweenService:Create(Button, tweenInfoHover, {TextColor3 = Color3.fromRGB(0, 255, 255)}):Play()
        TweenService:Create(Button, tweenInfoHover, {BackgroundColor3 = Color3.fromRGB(20, 20, 40)}):Play()
    end)

    -- FUNCIONALIDADE DO BOTÃO
    Button.MouseButton1Click:Connect(function()
        if isButtonDragging() then return end -- Se arrastou, não atira

        local char = LocalPlayer.Character
        if char and char:FindFirstChild("Gun") then
            local murderer = GetMurderer()
            if murderer and murderer.Character then
                local targetCFrame = GetActivePrediction(murderer)
                if targetCFrame then
                    -- Auto Flick: task.spawn para não bloquear feedback visual
                    task.spawn(DoAutoFlick)
                    pcall(function()
                        local myRoot = char:FindFirstChild("HumanoidRootPart")
                        if myRoot then
                            char.Gun.Shoot:FireServer(myRoot.CFrame, targetCFrame)
                        end
                    end)
                    
                    -- Feedback visual
                    local prevColor = Button.BackgroundColor3
                    Button.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
                    task.wait(0.1)
                    Button.BackgroundColor3 = prevColor
                end
            else
                Library:Notification({Title = "Sheriff", Content = "No murderer found!"})
            end
        else
            Library:Notification({Title = "Sheriff", Content = "Equip your gun first!"})
        end
    end)
end

-- Definição real do DoAutoFlick
-- Rotaciona a câmera para o murder e volta sem travar o controle do jogador.
DoAutoFlick = function()
    if not AutoFlickEnabled then return end
    local murderer = GetMurderer()
    if not murderer or not murderer.Character then return end
    local murdRoot = murderer.Character:FindFirstChild("HumanoidRootPart")
    if not murdRoot then return end

    local camera = Workspace.CurrentCamera
    local prevCFrame = camera.CFrame
    local prevType = camera.CameraType

    -- Aponta instantaneamente para o murder (snap)
    camera.CameraType = Enum.CameraType.Scriptable
    camera.CFrame = CFrame.new(camera.CFrame.Position, murdRoot.Position)

    -- Aguarda 1 RenderStepped para o shot capturar a direção
    RunService.RenderStepped:Wait()

    -- Tween de volta suave (0.08s) para não parecer robótico
    local snapBack = TweenService:Create(
        camera,
        TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        {CFrame = prevCFrame}
    )
    snapBack:Play()
    pcall(function() snapBack.Completed:Wait() end)

    -- Devolve controle total ao jogador imediatamente
    if camera.CameraType == Enum.CameraType.Scriptable then
        camera.CameraType = prevType
    end
end

CombatTab:Toggle("Auto Flick (Sheriff)", false, function(enabled)
    AutoFlickEnabled = enabled
    if enabled then
        Library:Notification({Title = "Auto Flick", Content = "Ativo! Camera mira no Murder ao atirar e volta."})
    end
end)

CombatTab:Toggle("Show Shoot Button", false, function(enabled)
    if enabled then
        CreateNeonShootButton()
    else
        if ShootButtonGui then ShootButtonGui:Destroy() ShootButtonGui = nil end
    end
end)

-- ============================================
-- SEÇÃO: MURDERER
-- ============================================
CombatTab:Label("Murderer Config")

-- 5. KILL TARGET (TELEPORT TO CLOSEST PLAYER)
CombatTab:Button("Kill Target", function()
    local char = LocalPlayer.Character
    if not char or not char:FindFirstChild("Knife") or not char:FindFirstChild("HumanoidRootPart") then
        Library:Notification({Title = "Error", Content = "Equip your Knife first!"})
        return
    end

    local function FindClosestPlayer()
        local mPos = UserInputService:GetMouseLocation()
        local closest, dist = nil, math.huge
        for _, p in pairs(Players:GetPlayers()) do
            if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") and p.Character.Humanoid.Health > 0 then
                local v, on = Workspace.CurrentCamera:WorldToViewportPoint(p.Character.HumanoidRootPart.Position)
                if on then
                    local d = (Vector2.new(v.X, v.Y) - mPos).Magnitude
                    if d < dist then dist = d closest = p end
                end
            end
        end
        return closest
    end

    local target = FindClosestPlayer()
    if target and target.Character and target.Character:FindFirstChild("HumanoidRootPart") then
        -- Teleporta para o alvo
        char.HumanoidRootPart.CFrame = target.Character.HumanoidRootPart.CFrame * CFrame.new(0, 0, 2)
        task.wait(0.1)
        char.Knife:Activate()
        if char.Knife:FindFirstChild("Slash") then char.Knife.Slash:FireServer() end
    else
        Library:Notification({Title = "Error", Content = "Target not found or dead."})
    end
end)

-- 6. AUTO KILL ALL (BRING PLAYERS)
local AutoKillAllEnabled = false
local AutoKillLoop = nil

CombatTab:Toggle("Auto Kill All (Bring Players)", false, function(enabled)
    AutoKillAllEnabled = enabled
    if AutoKillLoop then task.cancel(AutoKillLoop) AutoKillLoop = nil end

    if enabled then
        Library:Notification({Title = "Murderer", Content = "Equip your Knife! Players will be brought to you."})
        
        AutoKillLoop = task.spawn(function()
            while AutoKillAllEnabled do
                local char = LocalPlayer.Character
                if char and char:FindFirstChild("Knife") and char:FindFirstChild("HumanoidRootPart") then
                    local myRoot = char.HumanoidRootPart
                    local myPosition = myRoot.CFrame
                    
                    for _, target in pairs(Players:GetPlayers()) do
                        if not AutoKillAllEnabled then break end
                        
                        if target ~= LocalPlayer and target.Character and target.Character:FindFirstChild("HumanoidRootPart") and target.Character.Humanoid.Health > 0 then
                            local targetRoot = target.Character.HumanoidRootPart
                            
                            -- Bring: Traz o player
                            pcall(function()
                                targetRoot.CFrame = myPosition * CFrame.new(0, 0, -2)
                                targetRoot.Velocity = Vector3.new(0,0,0)
                                targetRoot.Anchored = false
                            end)
                            
                            task.wait(0.05)
                            
                            -- Attack
                            pcall(function()
                                char.Knife:Activate()
                                if char.Knife:FindFirstChild("Slash") then 
                                    char.Knife.Slash:FireServer() 
                                end
                            end)
                            
                            task.wait(0.25)
                        end
                    end
                end
                task.wait(0.3)
            end
        end)
    end
end)

-- 7. KNIFE SILENT AIM (HOOK)
local KnifeAimEnabled = false
local KnifeHookInstalled = false
local oldNamecall

if not KnifeHookInstalled then
    local mt = getrawmetatable(game)
    if setreadonly then setreadonly(mt, false) end

    oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
        local method = getnamecallmethod()
        local args = {...}
        
        if KnifeAimEnabled and method == "FireServer" then
            if self.Name == "Throw" or self.Name == "KnifeThrown" or self.Name == "Stab" or self.Name == "Slash" then
                local function GetClosestToMouse()
                    local mPos = UserInputService:GetMouseLocation()
                    local c, dist = nil, math.huge
                    for _, p in pairs(Players:GetPlayers()) do
                        if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                            local v, on = Workspace.CurrentCamera:WorldToViewportPoint(p.Character.HumanoidRootPart.Position)
                            if on then
                                local d = (Vector2.new(v.X, v.Y) - mPos).Magnitude
                                if d < dist then dist = d c = p end
                            end
                        end
                    end
                    return c
                end

                local target = GetClosestToMouse()
                if target and target.Character then
                    local targetRoot = target.Character:FindFirstChild("HumanoidRootPart")
                    if targetRoot then
                        if self.Name == "KnifeThrown" then
                             args[2] = targetRoot.CFrame 
                        else
                             args[1] = targetRoot.Position 
                        end
                        return oldNamecall(self, unpack(args))
                    end
                end
            end
        end
        return oldNamecall(self, ...)
    end)
    KnifeHookInstalled = true
end

CombatTab:Toggle("Knife Silent Aim", false, function(enabled)
    KnifeAimEnabled = enabled
end)

-- 8. AUTO THROW KNIFE
local AutoThrowEnabled = false
local AutoThrowLoop = nil

CombatTab:Toggle("Auto Throw (Raycast)", false, function(enabled)
    AutoThrowEnabled = enabled
    if AutoThrowLoop then task.cancel(AutoThrowLoop) AutoThrowLoop = nil end

    if enabled then
        -- RaycastParams criado uma vez
        local params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude

        AutoThrowLoop = task.spawn(function()
            while AutoThrowEnabled do
                pcall(function()
                    local char = LocalPlayer.Character
                    if char and char:FindFirstChild("Knife") and char.Knife:FindFirstChild("Events") then
                        local closest, closestMag = nil, 100
                        local myRootPos = char.HumanoidRootPart.Position
                        for _, p in pairs(Players:GetPlayers()) do
                            if p ~= LocalPlayer and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                                local hum = p.Character:FindFirstChild("Humanoid")
                                if hum and hum.Health > 0 then
                                    local dist = (myRootPos - p.Character.HumanoidRootPart.Position).Magnitude
                                    if dist < closestMag then closest = p closestMag = dist end
                                end
                            end
                        end
                        if closest then
                            local myRoot = char.HumanoidRootPart
                            local targetRoot = closest.Character.HumanoidRootPart
                            params.FilterDescendantsInstances = {char}
                            local ray = Workspace:Raycast(myRoot.Position, targetRoot.Position - myRoot.Position, params)
                            local canHit = (ray and ray.Instance and ray.Instance:IsDescendantOf(closest.Character)) or (not ray)
                            if canHit then
                                local remote = char.Knife.Events:FindFirstChild("KnifeThrown") or char.Knife.Events:FindFirstChild("Throw")
                                if remote then
                                    remote:FireServer(CFrame.lookAt(myRoot.Position, targetRoot.Position), targetRoot.CFrame)
                                end
                            end
                        end
                    end
                end)
                task.wait(0.3)
            end
        end)
    end
end)

-- 9. KNIFE HITBOX EXTENDER
local KnifeHitboxEnabled = false
local HitboxRange = 15
local _hitboxLast = 0

CombatTab:Toggle("Knife Hitbox (Reach)", false, function(enabled)
    KnifeHitboxEnabled = enabled
end)

CombatTab:Slider("Hitbox Range", 5, 50, 15, function(val)
    HitboxRange = val
end)

RunService.Heartbeat:Connect(function()
    if not KnifeHitboxEnabled then return end
    local now = tick()
    if now - _hitboxLast < 0.05 then return end -- 20fps máximo
    _hitboxLast = now

    local char = LocalPlayer.Character
    if not char then return end
    local root = char:FindFirstChild("HumanoidRootPart")
    local holdingKnife = char:FindFirstChild("Knife")
    if not root or not holdingKnife then return end

    local myPos = root.Position
    for _, p in pairs(Players:GetPlayers()) do
        if p ~= LocalPlayer and p.Character then
            local enemyRoot = p.Character:FindFirstChild("HumanoidRootPart")
            local hum = p.Character:FindFirstChild("Humanoid")
            if enemyRoot and hum and hum.Health > 0 then
                local dist = (myPos - enemyRoot.Position).Magnitude
                if dist <= HitboxRange and dist > 4 then
                    enemyRoot.CFrame = root.CFrame * CFrame.new(0, 0, -3)
                    enemyRoot.AssemblyLinearVelocity = Vector3.new(0,0,0)
                end
            end
        end
    end
end)

-- ============================================
-- TAB AUTO FARM (COIN FARM + ANTI MURDER)
-- ============================================
local FarmTab = Window:Tab("Auto Farm")

-- Variáveis de Controle
local AutoFarmEnabled = false
local AntiAFKEnabled = false
local AntiMurderEnabled = false

local collectedCoins = {}
local currentTween = nil
local noclipConnection = nil
local farmLoop = nil
local originalGravity = Workspace.Gravity

-- Configurações de Velocidade
local currentSpeed = 24
local normalSpeed = 24
local escapeSpeed = 50 -- Aumentei um pouco para garantir fuga

-- ============================================
-- FUNÇÕES AUXILIARES (HELPER FUNCTIONS)
-- ============================================

-- Função Noclip (Atravessar paredes) - otimizado com cache de partes
local _noclipParts = {}

local function RefreshNoclipParts()
    _noclipParts = {}
    if LocalPlayer.Character then
        for _, part in pairs(LocalPlayer.Character:GetDescendants()) do
            if part:IsA("BasePart") then
                table.insert(_noclipParts, part)
            end
        end
    end
end

LocalPlayer.CharacterAdded:Connect(function(char)
    task.wait(0.5)
    RefreshNoclipParts()
end)

local function SetNoclip(state)
    if state then
        if noclipConnection then return end
        RefreshNoclipParts()
        noclipConnection = RunService.Stepped:Connect(function()
            for _, part in pairs(_noclipParts) do
                if part and part.Parent then
                    part.CanCollide = false
                end
            end
        end)
    else
        if noclipConnection then
            noclipConnection:Disconnect()
            noclipConnection = nil
        end
        if LocalPlayer.Character then
            for _, part in pairs(_noclipParts) do
                if part and part.Parent and part.Name ~= "HumanoidRootPart" then
                    part.CanCollide = true
                end
            end
        end
    end
end

-- Encontrar o Murderer (Usando a lógica do script fornecido)
local function FindMurderer()
    for _, otherPlayer in pairs(Players:GetPlayers()) do
        if otherPlayer ~= LocalPlayer and otherPlayer.Character then
            local backpack = otherPlayer:FindFirstChild("Backpack")
            local char = otherPlayer.Character
            
            -- Verifica se tem faca no inventário ou equipada
            local hasKnife = (backpack and backpack:FindFirstChild("Knife")) or (char and char:FindFirstChild("Knife"))
            
            if hasKnife then
                local root = char:FindFirstChild("HumanoidRootPart")
                if root then return root end
            end
        end
    end
    return nil
end

-- Verificar se Murderer está perto da moeda OU no caminho até ela
local AvoidMurderCoinsEnabled = false

local function IsCoinDangerous(coinPosition)
    if not AvoidMurderCoinsEnabled then return false end

    local murdererRoot = FindMurderer()
    if not murdererRoot then return false end

    local mPos = murdererRoot.Position

    -- 1. Murderer está a menos de 40 studs da moeda
    if (mPos - coinPosition).Magnitude <= 40 then
        return true
    end

    -- 2. Murderer está no meio do caminho (entre o player e a moeda)
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if myRoot then
        local myPos = myRoot.Position
        local toCoin = (coinPosition - myPos)
        local coinDist = toCoin.Magnitude

        if coinDist > 0 then
            local dir = toCoin.Unit
            -- Projeção do murderer no vetor player->moeda
            local proj = (mPos - myPos):Dot(dir)
            if proj > 0 and proj < coinDist then
                -- Distância perpendicular do murderer à linha player->moeda
                local closest = myPos + dir * proj
                local perpDist = (mPos - closest).Magnitude
                if perpDist <= 15 then -- murderer dentro de 15 studs do trajeto
                    return true
                end
            end
        end
    end

    return false
end

-- Encontrar Jogador Inocente mais longe dentro de 100 studs (Para fugir o máximo possível)
local function FindFarthestPlayer()
    local farthestPlayer = nil
    local longestDistance = 0
    local murdererRoot = FindMurderer()
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not myRoot then return nil end

    for _, otherPlayer in pairs(Players:GetPlayers()) do
        if otherPlayer ~= LocalPlayer and otherPlayer.Character then
            local otherRoot = otherPlayer.Character:FindFirstChild("HumanoidRootPart")
            -- Ignora o murderer
            local isMurderer = murdererRoot and otherRoot == murdererRoot
            if otherRoot and not isMurderer then
                local distanceToMe = (otherRoot.Position - myRoot.Position).Magnitude
                -- Só considera players dentro de 100 studs de mim
                if distanceToMe <= 100 and distanceToMe > longestDistance then
                    farthestPlayer = otherRoot
                    longestDistance = distanceToMe
                end
            end
        end
    end
    return farthestPlayer
end

-- Lógica de Anti-Murder (Fuga)
local function CheckMurdererNearMe()
    if not AntiMurderEnabled then 
        currentSpeed = normalSpeed
        return 
    end
    
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end

    local murdererRoot = FindMurderer()
    
    if murdererRoot then
        local distance = (murdererRoot.Position - myRoot.Position).Magnitude
        
        if distance <= 30 then
            -- Teleporta para o jogador mais longe possível (até 100 studs) para fugir do murderer
            local farthestPlayer = FindFarthestPlayer()
            
            if farthestPlayer then
                myRoot.CFrame = farthestPlayer.CFrame + Vector3.new(0, 5, 0)
                currentSpeed = normalSpeed
            else
                -- Se não houver ninguém, corre muito rápido
                currentSpeed = escapeSpeed
            end
        else
            currentSpeed = normalSpeed
        end
    else
        currentSpeed = normalSpeed
    end
end

-- Encontrar moeda mais próxima
local function FindNearestCoin()
    local nearestCoin = nil
    local shortestDistance = 150 -- Raio de busca
    local myRoot = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    
    if not myRoot then return nil, math.huge end
    
    -- Otimização: MM2 costuma colocar moedas em CoinContainer, mas vamos varrer Descendants como pedido
    -- Limitando a busca para evitar lag extremo
    local searchCollection = Workspace:FindFirstChild("Normal", true) or Workspace
    
    for _, coin in pairs(searchCollection:GetDescendants()) do
        if coin.Name == "Coin_Server" and coin.Parent and not collectedCoins[coin] then
            local distance = (coin.Position - myRoot.Position).Magnitude
            
            if distance <= 150 and distance < shortestDistance then
                if not IsCoinDangerous(coin.Position) then
                    nearestCoin = coin
                    shortestDistance = distance
                end
            end
        end
    end
    return nearestCoin, shortestDistance
end

-- Função Principal de Coletar Moeda
local function FarmCoin(coin)
    if not coin or not coin.Parent or not LocalPlayer.Character then return end
    
    local root = LocalPlayer.Character:FindFirstChild("HumanoidRootPart")
    if not root then return end

    local distance = (coin.Position - root.Position).Magnitude
    
    -- Ativar recursos de movimento
    SetNoclip(true)
    Workspace.Gravity = 0
    
    -- Verificar perigo antes de ir
    CheckMurdererNearMe()
    
    -- Calcular tempo do Tween baseado na velocidade
    local timeToTravel = distance / currentSpeed
    local tweenInfo = TweenInfo.new(timeToTravel, Enum.EasingStyle.Linear, Enum.EasingDirection.Out)
    local goal = {CFrame = CFrame.new(coin.Position)}
    
    currentTween = TweenService:Create(root, tweenInfo, goal)
    currentTween:Play()
    
    -- Espera chegar ou cancela se desligar
    local reached = false
    local connection
    connection = currentTween.Completed:Connect(function()
        reached = true
        if connection then connection:Disconnect() end
    end)
    
    -- Loop de espera seguro (permite cancelar no meio)
    local startTime = tick()
    while not reached and AutoFarmEnabled and (tick() - startTime < timeToTravel + 0.5) do
        CheckMurdererNearMe() -- Verifica perigo durante o voo
        -- Se a velocidade mudou drasticamente (fuga), atualiza o tween? 
        -- Simplicidade: mantemos o tween atual, o teleporte de emergência do CheckMurderer cuida da fuga imediata
        RunService.Heartbeat:Wait()
    end
    
    if not AutoFarmEnabled then 
        if currentTween then currentTween:Cancel() end
    end

    -- Marca como coletada
    collectedCoins[coin] = true
    
    -- Restaura física básica
    SetNoclip(false)
    Workspace.Gravity = originalGravity
end

-- Limpeza de moedas coletadas
Workspace.DescendantRemoving:Connect(function(descendant)
    if descendant.Name == "Coin_Server" then
        collectedCoins[descendant] = true
    end
end)

LocalPlayer.CharacterAdded:Connect(function()
    collectedCoins = {}
    Workspace.Gravity = originalGravity
    SetNoclip(false)
end)

-- ============================================
-- UI ELEMENTS (TOGGLES)
-- ============================================

FarmTab:Label("Main Functions")

FarmTab:Toggle("Enable Auto Farm", false, function(enabled)
    AutoFarmEnabled = enabled
    
    if enabled then
        -- Inicia o Loop
        farmLoop = task.spawn(function()
            while AutoFarmEnabled do
                local char = LocalPlayer.Character
                if char and char:FindFirstChild("HumanoidRootPart") then
                    -- Verifica perigo
                    CheckMurdererNearMe()
                    
                    -- Busca moeda
                    local coin, _ = FindNearestCoin()
                    
                    if coin then
                        FarmCoin(coin)
                    else
                        -- Espera um pouco se não achar moedas
                        task.wait(0.5)
                    end
                end
                task.wait(0.1)
            end
        end)
    else
        -- Desliga tudo
        if farmLoop then task.cancel(farmLoop) farmLoop = nil end
        if currentTween then currentTween:Cancel() currentTween = nil end
        SetNoclip(false)
        Workspace.Gravity = originalGravity
    end
end)

FarmTab:Toggle("Anti Murder (Evade)", false, function(enabled)
    AntiMurderEnabled = enabled
    if enabled then
        Library:Notification({Title = "Anti Murder", Content = "Will avoid coins near Murderer & TP away if close"})
    end
end)

FarmTab:Toggle("Avoid Coins Near Murder", false, function(enabled)
    AvoidMurderCoinsEnabled = enabled
    if enabled then
        Library:Notification({Title = "Avoid Coins", Content = "Skipping coins within 40 studs or in the murderer's path"})
    end
end)

FarmTab:Toggle("Anti AFK", false, function(enabled)
    AntiAFKEnabled = enabled
    
    if enabled then
        local vu = game:GetService("VirtualUser")
        LocalPlayer.Idled:Connect(function()
            if AntiAFKEnabled then
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
                -- print("Anti AFK triggered")
            end
        end)
    end
end)

FarmTab:Label("Settings")
FarmTab:Slider("Escape Speed", 30, 100, 50, function(value)
    escapeSpeed = value
end)

-- ============================================
-- TAB FLING
-- ============================================
local FlingTab = Window:Tab("Fling")

-- Fling Logic (Based on KILASIK)
local FlingActive = false
local FlingTargetName = nil
local OldPos = nil

local function SkidFling(TargetPlayer)
    if not TargetPlayer then return end
    local Character = LocalPlayer.Character
    local Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
    local RootPart = Humanoid and Humanoid.RootPart
    local TCharacter = TargetPlayer.Character
    local TRootPart = TCharacter and TCharacter:FindFirstChild("HumanoidRootPart")
    
    if not Character or not Humanoid or not RootPart or not TCharacter or not TRootPart then return end
    
    -- Setup
    Workspace.FallenPartsDestroyHeight = 0/0
    local BV = Instance.new("BodyVelocity")
    BV.Parent = RootPart
    BV.Velocity = Vector3.new(0, 0, 0)
    BV.MaxForce = Vector3.new(9e9, 9e9, 9e9)
    
    if RootPart.Velocity.Magnitude < 50 then OldPos = RootPart.CFrame end
    
    -- Physics Abuse
    local function FPos(P, Ang)
        RootPart.CFrame = CFrame.new(P.Position) * Ang
        Character:SetPrimaryPartCFrame(CFrame.new(P.Position) * Ang)
        RootPart.Velocity = Vector3.new(9e7, 9e7 * 10, 9e7)
        RootPart.RotVelocity = Vector3.new(9e8, 9e8, 9e8)
    end
    
    local StartTime = tick()
    while FlingActive and (tick() - StartTime < 1.5) and TargetPlayer.Parent do
        if not TCharacter:FindFirstChild("HumanoidRootPart") then break end
        
        -- Orbit and Smash
        local angle = tick() * 20
        FPos(TRootPart, CFrame.new(0, 0, 0))
        task.wait()
    end
    
    -- Cleanup
    BV:Destroy()
    if OldPos then
        RootPart.Velocity = Vector3.new(0,0,0)
        RootPart.RotVelocity = Vector3.new(0,0,0)
        RootPart.CFrame = OldPos
    end
    Workspace.FallenPartsDestroyHeight = -500
end

local function StartFlingProcess(targetFunc)
    if FlingActive then return end
    FlingActive = true
    
    task.spawn(function()
        while FlingActive do
            local targets = targetFunc()
            if #targets > 0 then
                for _, target in ipairs(targets) do
                    if not FlingActive then break end
                    if target and target ~= LocalPlayer then
                        Library:Notification({Title = "Flinging", Content = target.Name, Duration = 2})
                        SkidFling(target)
                    end
                end
            else
                task.wait(0.5)
            end
            task.wait(0.1)
        end
    end)
end

FlingTab:Toggle("Fling Murderer", false, function(enabled)
    FlingActive = enabled
    if enabled then
        StartFlingProcess(function()
            local m = GetPlayerByRole("Murderer")
            return m and {m} or {}
        end)
    end
end)

FlingTab:Toggle("Fling Sheriff", false, function(enabled)
    FlingActive = enabled
    if enabled then
        StartFlingProcess(function()
            local s = GetPlayerByRole("Sheriff")
            return s and {s} or {}
        end)
    end
end)

FlingTab:Toggle("Fling All", false, function(enabled)
    FlingActive = enabled
    if enabled then
        StartFlingProcess(function() return Players:GetPlayers() end)
    end
end)

-- Dropdown Logic for Fling
local PlayerNames = {}
local SelectedFlingTarget = nil

local function UpdatePlayerNames()
    PlayerNames = {}
    for _, p in pairs(Players:GetPlayers()) do
        if p ~= LocalPlayer then table.insert(PlayerNames, p.Name) end
    end
    return PlayerNames
end

local PlayerDropdown = FlingTab:Dropdown("Select Player", UpdatePlayerNames(), function(selected)
    SelectedFlingTarget = Players:FindFirstChild(selected)
end)

FlingTab:Button("Refresh Players", function()
    -- Note: Neon Lib might not support dynamic update on dropdown without recreating, 
    -- but usually re-clicking dropdown works in some libs.
    -- If not, just rely on initial load.
    Library:Notification({Title = "Info", Content = "Dropdown refreshed internally"})
end)

FlingTab:Toggle("Fling Selected", false, function(enabled)
    FlingActive = enabled
    if enabled then
        if SelectedFlingTarget then
             StartFlingProcess(function() return {SelectedFlingTarget} end)
        else
            Library:Notification({Title = "Error", Content = "No player selected!"})
            FlingActive = false
        end
    end
end)

-- ============================================
-- TAB PROTECTION
-- ============================================
local ProtectTab = Window:Tab("Protection")

local AntiTrapEnabled = false
local AntiTrapConnection = nil

ProtectTab:Toggle("Anti Trap", false, function(enabled)
    AntiTrapEnabled = enabled
    if AntiTrapConnection then AntiTrapConnection:Disconnect() end
    
    local function BreakTrap(trap)
        if trap.Name == "Trap" then
            local trigger = trap:FindFirstChild("Trigger")
            if trigger then
                local touch = trigger:FindFirstChild("TouchInterest")
                if touch then 
                    touch:Destroy() 
                    -- Library:Notification({Title = "Protection", Content = "Trap Broken!"})
                end
            end
        end
    end

    if enabled then
        -- Check existing
        for _, obj in pairs(Workspace:GetDescendants()) do
            BreakTrap(obj)
        end
        -- Monitor new
        AntiTrapConnection = Workspace.DescendantAdded:Connect(BreakTrap)
    end
end)

-- Anti Fling
local AntiFlingEnabled = false
local AntiFlingConnection = nil

local function SetNoCollisionWithPlayers(state)
    local char = LocalPlayer.Character
    if not char then return end

    -- Coleta todas as parts do personagem local
    local myParts = {}
    for _, part in pairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            table.insert(myParts, part)
        end
    end

    -- Para cada outro jogador, define colisão
    for _, player in pairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            for _, part in pairs(player.Character:GetDescendants()) do
                if part:IsA("BasePart") then
                    for _, myPart in pairs(myParts) do
                        local noCollide = myPart:FindFirstChild("NoCollide_" .. player.Name)
                        if state then
                            -- Ativa no-clip: cria NoCollisionConstraint se não existir
                            if not noCollide then
                                local constraint = Instance.new("NoCollisionConstraint")
                                constraint.Name = "NoCollide_" .. player.Name
                                constraint.Part0 = myPart
                                constraint.Part1 = part
                                constraint.Parent = myPart
                            end
                        else
                            -- Remove no-clip
                            if noCollide then noCollide:Destroy() end
                        end
                    end
                end
            end
        end
    end
end

local _antiFlingThrottle = 0

ProtectTab:Toggle("Anti Fling", false, function(enabled)
    AntiFlingEnabled = enabled

    if AntiFlingConnection then
        AntiFlingConnection:Disconnect()
        AntiFlingConnection = nil
    end

    -- Limpa constraints ao desligar
    if not enabled then
        SetNoCollisionWithPlayers(false)
        return
    end

    if enabled then
        -- Aplica no-clip nos jogadores já presentes
        SetNoCollisionWithPlayers(true)

        AntiFlingConnection = RunService.Heartbeat:Connect(function()
            local char = LocalPlayer.Character
            if not char then return end
            local root = char:FindFirstChild("HumanoidRootPart")
            if not root then return end

            -- Se a velocidade estiver absurdamente alta (fling), reseta
            if root.Velocity.Magnitude > 200 then
                root.Velocity = Vector3.new(0, 0, 0)
                root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
                root.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
            end

            -- Atualiza no-clip a cada 2 segundos (evita lag de criar constraints todo frame)
            _antiFlingThrottle = _antiFlingThrottle + 1
            if _antiFlingThrottle >= 120 then
                _antiFlingThrottle = 0
                SetNoCollisionWithPlayers(true)
            end
        end)
    end
end)

-- Remove no-clip quando personagem é resetado
LocalPlayer.CharacterAdded:Connect(function()
    if AntiFlingEnabled then
        task.wait(1)
        SetNoCollisionWithPlayers(true)
    end
end)

-- Anti Void
local AntiVoidEnabled = false
local AntiVoidConnection = nil

ProtectTab:Toggle("Anti Void", false, function(enabled)
    AntiVoidEnabled = enabled

    if AntiVoidConnection then
        AntiVoidConnection:Disconnect()
        AntiVoidConnection = nil
    end

    if enabled then
        AntiVoidConnection = RunService.Heartbeat:Connect(function()
            local char = LocalPlayer.Character
            if not char then return end
            local root = char:FindFirstChild("HumanoidRootPart")
            if not root then return end

            -- Se o jogador cair abaixo de Y = -100 (void), teleporta de volta
            if root.Position.Y < -100 then
                local spawnLocation = Workspace:FindFirstChild("SpawnLocation")
                if spawnLocation then
                    root.CFrame = spawnLocation.CFrame + Vector3.new(0, 5, 0)
                else
                    root.CFrame = CFrame.new(0, 10, 0)
                end
                root.Velocity = Vector3.new(0, 0, 0)
                Library:Notification({Title = "Anti Void", Content = "Void detectado! Posição restaurada."})
            end
        end)
    end
end)

-- ============================================
-- TAB INNOCENT
-- ============================================
local InnocentTab = Window:Tab("Innocent")

local GodModeJumpGui = nil

InnocentTab:Toggle("God Mode (Invisible + Jump)", false, function(enabled)
    if GodModeJumpGui then GodModeJumpGui:Destroy() GodModeJumpGui = nil end

    if enabled then
        task.spawn(function()
            local character = LocalPlayer.Character
            if character and character:FindFirstChild("Humanoid") then
                pcall(function()
                    character.Humanoid.Name = "1"
                    local humanoidClone = character["1"]:Clone()
                    humanoidClone.Parent = character
                    humanoidClone.Name = "Humanoid"
                    task.wait(0.1)
                    character["1"]:Destroy()
                    Workspace.CurrentCamera.CameraSubject = character.Humanoid
                    character.Animate.Disabled = true
                    task.wait(0.1)
                    character.Animate.Disabled = false
                end)
                Library:Notification({Title = "God Mode", Content = "Activated!"})
            end
        end)
        
        -- JUMP BUTTON ESTILIZADO (RETÂNGULO NEON COM HOVER ANIMADO)
        local CoreGui = game:GetService("CoreGui")
        GodModeJumpGui = Instance.new("ScreenGui")
        GodModeJumpGui.Name = "GodModeJumpGUI"
        GodModeJumpGui.Parent = CoreGui
        GodModeJumpGui.ResetOnSpawn = false
        GodModeJumpGui.DisplayOrder = 100
        
        -- Frame principal do botão (QUADRADO)
        local JumpBtn = Instance.new("TextButton")
        JumpBtn.Name = "JumpButton"
        JumpBtn.Size = UDim2.new(0, 70, 0, 70) -- QUADRADO
        JumpBtn.Position = UDim2.new(0.5, -35, 0.92, 0)
        JumpBtn.BackgroundColor3 = Color3.fromRGB(40, 20, 40)
        JumpBtn.BorderSizePixel = 0
        JumpBtn.Font = Enum.Font.GothamBold
        JumpBtn.Text = "⬆\nJUMP"
        JumpBtn.TextColor3 = Color3.fromRGB(255, 0, 255)
        JumpBtn.TextSize = 14
        JumpBtn.Parent = GodModeJumpGui
        
        -- Corner arredondado suave
        local Corner = Instance.new("UICorner")
        Corner.CornerRadius = UDim.new(0, 12)
        Corner.Parent = JumpBtn
        
        -- Borda neon brilhante
        local Stroke = Instance.new("UIStroke")
        Stroke.Color = Color3.fromRGB(255, 0, 255) -- Magenta neon
        Stroke.Thickness = 2.5
        Stroke.Transparency = 0.3
        Stroke.Parent = JumpBtn
        
        -- Efeito de brilho (gradiente)
        local Gradient = Instance.new("UIGradient")
        Gradient.Color = ColorSequence.new{
            ColorSequenceKeypoint.new(0, Color3.fromRGB(60, 30, 60)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(40, 20, 40)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 30, 60))
        }
        Gradient.Rotation = 90
        Gradient.Parent = JumpBtn
        
        -- ANIMAÇÃO DE HOVER
        local originalSize = JumpBtn.Size
        local hoverSize = UDim2.new(0, 76, 0, 76)
        
        local tweenInfoHover = TweenInfo.new(
            0.2, -- Duração
            Enum.EasingStyle.Quad,
            Enum.EasingDirection.Out
        )
        
        JumpBtn.MouseEnter:Connect(function()
            -- Aumenta tamanho
            local tweenSize = TweenService:Create(JumpBtn, tweenInfoHover, {Size = hoverSize})
            tweenSize:Play()
            
            -- Brilho mais intenso
            local tweenStroke = TweenService:Create(Stroke, tweenInfoHover, {
                Transparency = 0,
                Thickness = 3.5
            })
            tweenStroke:Play()
            
            -- Texto mais brilhante
            local tweenText = TweenService:Create(JumpBtn, tweenInfoHover, {
                TextColor3 = Color3.fromRGB(255, 100, 255)
            })
            tweenText:Play()
            
            -- Background mais claro
            local tweenBg = TweenService:Create(JumpBtn, tweenInfoHover, {
                BackgroundColor3 = Color3.fromRGB(50, 30, 50)
            })
            tweenBg:Play()
        end)
        
        JumpBtn.MouseLeave:Connect(function()
            -- Volta ao normal
            local tweenSize = TweenService:Create(JumpBtn, tweenInfoHover, {Size = originalSize})
            tweenSize:Play()
            
            local tweenStroke = TweenService:Create(Stroke, tweenInfoHover, {
                Transparency = 0.3,
                Thickness = 2.5
            })
            tweenStroke:Play()
            
            local tweenText = TweenService:Create(JumpBtn, tweenInfoHover, {
                TextColor3 = Color3.fromRGB(255, 0, 255)
            })
            tweenText:Play()
            
            local tweenBg = TweenService:Create(JumpBtn, tweenInfoHover, {
                BackgroundColor3 = Color3.fromRGB(40, 20, 40)
            })
            tweenBg:Play()
        end)
        
        -- >>> LÓGICA DE ARRASTAR <<<
        local isJumpDragging = MakeDraggable(JumpBtn)
        -- >>> FIM ARRASTAR <<<

        -- FUNCIONALIDADE DO BOTÃO
        JumpBtn.MouseButton1Click:Connect(function()
            if isJumpDragging() then return end
            local char = LocalPlayer.Character
            local hum = char and char:FindFirstChild("Humanoid")
            if hum then 
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
                -- Feedback visual ao clicar
                JumpBtn.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
                task.wait(0.1)
                JumpBtn.BackgroundColor3 = Color3.fromRGB(40, 20, 40)
            end
        end)
    end
end)

-- ============================================
-- PREPARAÇÃO (Misc Locals)
-- ============================================
-- Camera e isMobile já declarados no topo do script

-- ============================================
-- TAB MISC
-- ============================================
local MiscTab = Window:Tab("Misc")

-- Variáveis de controle para Fake Lag
local RealCharacter = nil
local CloneCharacter = nil
-- Camera já declarada anteriormente (Workspace.CurrentCamera)

-- Auto Break Gun
local AutoBreakGunEnabled = false
local AutoBreakGunConnections = {}

local function BreakGun(gun)
local shootGun = gun:FindFirstChild("ShootGun", true)
if shootGun then
task.spawn(function()
while AutoBreakGunEnabled and shootGun and shootGun:IsDescendantOf(Workspace) do
pcall(function()
shootGun:InvokeServer(1, 0, "AH2")
end)
task.wait(0.05)
end
warn("Gun broke!")
end)
end
end

local function MonitorGun(character)
local function OnGunAdded(child)
if child.Name == "Gun" and AutoBreakGunEnabled then
BreakGun(child)
end
end

table.insert(AutoBreakGunConnections, character.ChildAdded:Connect(OnGunAdded))

local gun = character:FindFirstChild("Gun")
if gun then
OnGunAdded(gun)
end

end

MiscTab:Toggle("Auto Break Gun", false, function(enabled)
AutoBreakGunEnabled = enabled

for _, conn in pairs(AutoBreakGunConnections) do
if conn then conn:Disconnect() end
end
AutoBreakGunConnections = {}

if enabled then
LocalPlayer.CharacterAdded:Connect(MonitorGun)
if LocalPlayer.Character then
MonitorGun(LocalPlayer.Character)
end
end

end)

-- Fake Lag Toggle
MiscTab:Toggle("Fake Lag", false, function(state)
if state then
-- [ ATIVAR ]
RealCharacter = LocalPlayer.Character

if not RealCharacter or not RealCharacter:FindFirstChild("HumanoidRootPart") then
return
end

-- 1. Permite que o personagem seja clonado
RealCharacter.Archivable = true

-- 2. Cria o clone
CloneCharacter = RealCharacter:Clone()
CloneCharacter.Name = RealCharacter.Name .. " (Clone)"
CloneCharacter.Parent = Workspace

-- 3. Ancora o personagem REAL (para ele ficar parado simulando o lag)
for _, part in pairs(RealCharacter:GetDescendants()) do
    if part:IsA("BasePart") then
        part.CanCollide = false -- Evita colisão com o clone na saída
    end
end
RealCharacter.HumanoidRootPart.Anchored = true

-- 4. Clona as tools da mochila para o clone (sem remover do original)
if LocalPlayer.Backpack then
    for _, tool in pairs(LocalPlayer.Backpack:GetChildren()) do
        if tool:IsA("Tool") then
            local toolClone = tool:Clone()
            toolClone.Parent = CloneCharacter
        end
    end
end

-- Clona também a tool equipada (se houver)
for _, tool in pairs(RealCharacter:GetChildren()) do
    if tool:IsA("Tool") then
        local toolClone = tool:Clone()
        toolClone.Parent = CloneCharacter
    end
end

-- 5. Transfere o controle do jogador para o Clone
LocalPlayer.Character = CloneCharacter

-- 6. Ajusta a câmera para seguir o Clone
Camera.CameraSubject = CloneCharacter:FindFirstChild("Humanoid")

-- Ajuste visual opcional: Deixa o Real meio transparente
for _, part in pairs(RealCharacter:GetChildren()) do
    if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
        part.Transparency = 0.5
    end
end

else
-- [ DESATIVAR ]
if CloneCharacter and RealCharacter and CloneCharacter:FindFirstChild("HumanoidRootPart") then

-- 1. Pega a posição final do clone
    local targetCFrame = CloneCharacter.HumanoidRootPart.CFrame
    
    -- 2. Restaura o personagem REAL
    if RealCharacter:FindFirstChild("HumanoidRootPart") then
        RealCharacter.HumanoidRootPart.Anchored = false
        RealCharacter.HumanoidRootPart.CFrame = targetCFrame -- Teleporta
        
        -- Restaura colisões e transparência
        for _, part in pairs(RealCharacter:GetChildren()) do
            if part:IsA("BasePart") then
                part.CanCollide = true
                part.Transparency = 0 -- Volta ao normal
            end
        end
    end
    
    -- 3. Devolve o controle para o personagem REAL
    LocalPlayer.Character = RealCharacter
    Camera.CameraSubject = RealCharacter:FindFirstChild("Humanoid")
    
    -- 4. Deleta o clone
    CloneCharacter:Destroy()
    CloneCharacter = nil
end

end

end)

-- Instant Grab Gun
local InstantGrabGunEnabled = false
local InstantGrabGunConnection = nil
local lastGunCheck = 0
local gunCheckInterval = 0.2

local function FindGunDrop()
for _, obj in pairs(Workspace:GetDescendants()) do
if obj.Name == "GunDrop" and obj:IsA("BasePart") then
return obj
end
end
return nil
end

local function InstantGrabGun()
if not InstantGrabGunEnabled then return end

local currentTime = tick()
if currentTime - lastGunCheck < gunCheckInterval then
return
end
lastGunCheck = currentTime

local character = LocalPlayer.Character
if not character or not character:FindFirstChild("HumanoidRootPart") then
return
end

local gunDrop = FindGunDrop()
if gunDrop then
task.spawn(function()
pcall(function()
gunDrop.CFrame = character.HumanoidRootPart.CFrame
end)
end)
end

end

MiscTab:Toggle("Instant Grab Gun", false, function(enabled)
InstantGrabGunEnabled = enabled

if InstantGrabGunConnection then
InstantGrabGunConnection:Disconnect()
InstantGrabGunConnection = nil
end

if enabled then
Library:Notification({Title = "Instant Grab Gun", Content = "Enabled - Gun will be brought to you"})

InstantGrabGunConnection = RunService.Heartbeat:Connect(function()
    InstantGrabGun()
end)

else
Library:Notification({Title = "Instant Grab Gun", Content = "Disabled"})
end

end)

-- ============================================
-- GUN RANGE DETECTOR
-- ============================================

local GunRangeEnabled = false
local GunRangeDistance = 10 -- Valor padrão
local GunRangeConnection = nil
local GunRangeGui = nil

-- Slider de distância (Min: 3, Max: 20)
MiscTab:Slider("Gun Range Distance", 3, 20, 10, function(value)
    GunRangeDistance = value
end)

-- Toggle: Active Gun Range
MiscTab:Toggle("Active Gun Range", false, function(enabled)
    GunRangeEnabled = enabled

    -- Limpa conexão anterior
    if GunRangeConnection then
        GunRangeConnection:Disconnect()
        GunRangeConnection = nil
    end

    -- Remove GUI do detector se existir
    if GunRangeGui then
        GunRangeGui:Destroy()
        GunRangeGui = nil
    end

    if enabled then
        -- Cria o detector visual (GUI de range)
        local CoreGui = game:GetService("CoreGui")
        GunRangeGui = Instance.new("ScreenGui")
        GunRangeGui.Name = "GunRangeGUI"
        GunRangeGui.Parent = CoreGui
        GunRangeGui.ResetOnSpawn = false
        GunRangeGui.DisplayOrder = 99

        -- Frame do detector (HUD de status)
        local RangeFrame = Instance.new("Frame")
        RangeFrame.Name = "RangeFrame"
        RangeFrame.Size = UDim2.new(0, 220, 0, 45)
        RangeFrame.Position = UDim2.new(0.5, -110, 0.05, 0)
        RangeFrame.BackgroundColor3 = Color3.fromRGB(10, 10, 20)
        RangeFrame.BackgroundTransparency = 0.2
        RangeFrame.BorderSizePixel = 0
        RangeFrame.Parent = GunRangeGui

        local RangeCorner = Instance.new("UICorner")
        RangeCorner.CornerRadius = UDim.new(0, 10)
        RangeCorner.Parent = RangeFrame

        local RangeStroke = Instance.new("UIStroke")
        RangeStroke.Color = Color3.fromRGB(255, 200, 0)
        RangeStroke.Thickness = 2
        RangeStroke.Transparency = 0.2
        RangeStroke.Parent = RangeFrame

        -- Ícone piscante (detector)
        local RadarDot = Instance.new("Frame")
        RadarDot.Size = UDim2.new(0, 12, 0, 12)
        RadarDot.Position = UDim2.new(0, 12, 0.5, -6)
        RadarDot.BackgroundColor3 = Color3.fromRGB(0, 255, 100)
        RadarDot.BorderSizePixel = 0
        RadarDot.Parent = RangeFrame

        local DotCorner = Instance.new("UICorner")
        DotCorner.CornerRadius = UDim.new(1, 0)
        DotCorner.Parent = RadarDot

        -- Label de status
        local RangeLabel = Instance.new("TextLabel")
        RangeLabel.Name = "RangeLabel"
        RangeLabel.Size = UDim2.new(1, -35, 1, 0)
        RangeLabel.Position = UDim2.new(0, 32, 0, 0)
        RangeLabel.BackgroundTransparency = 1
        RangeLabel.TextColor3 = Color3.fromRGB(255, 220, 50)
        RangeLabel.Font = Enum.Font.GothamBold
        RangeLabel.TextSize = 13
        RangeLabel.TextXAlignment = Enum.TextXAlignment.Left
        RangeLabel.Text = "🔍 Gun Detector: ACTIVE"
        RangeLabel.Parent = RangeFrame

        -- Animação de pulso no dot
        local pulseTween = TweenService:Create(RadarDot, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
            BackgroundColor3 = Color3.fromRGB(255, 255, 0)
        })
        pulseTween:Play()

        Library:Notification({Title = "Gun Range", Content = "Detector ativo! Range: " .. GunRangeDistance .. " studs"})

        -- Cache da GunDrop: atualiza só via eventos, não GetDescendants() todo frame
        local cachedGunDrop = nil
        local strokeFlashing = false

        local function RefreshGunDropCache()
            cachedGunDrop = nil
            for _, obj in pairs(Workspace:GetDescendants()) do
                if obj.Name == "GunDrop" and obj:IsA("BasePart") then
                    cachedGunDrop = obj
                    break
                end
            end
        end

        local addConn = Workspace.DescendantAdded:Connect(function(obj)
            if obj.Name == "GunDrop" and obj:IsA("BasePart") then
                cachedGunDrop = obj
            end
        end)
        local removeConn = Workspace.DescendantRemoving:Connect(function(obj)
            if obj == cachedGunDrop then
                cachedGunDrop = nil
            end
        end)

        RefreshGunDropCache()

        -- Substituímos Heartbeat por task.spawn + task.wait(0.15)
        -- Isso roda ~6x por segundo em vez de 60x, sem travar
        local rangeLoopActive = true
        local lastLabelText = ""

        GunRangeConnection = {
            Disconnect = function()
                rangeLoopActive = false
                addConn:Disconnect()
                removeConn:Disconnect()
            end
        }

        task.spawn(function()
            while rangeLoopActive and GunRangeEnabled do
                local character = LocalPlayer.Character
                local myRoot = character and character:FindFirstChild("HumanoidRootPart")

                if myRoot and cachedGunDrop and cachedGunDrop.Parent then
                    local dist = (cachedGunDrop.Position - myRoot.Position).Magnitude
                    local newText = string.format("🔍 GunDrop: %.0f studs (max %d)", dist, GunRangeDistance)

                    -- Só atualiza label se o texto mudou (evita overhead de UI)
                    if newText ~= lastLabelText and RangeLabel and RangeLabel.Parent then
                        RangeLabel.Text = newText
                        lastLabelText = newText
                    end

                    -- Bring apenas se dentro do range
                    if dist <= GunRangeDistance then
                        pcall(function()
                            cachedGunDrop.CFrame = myRoot.CFrame * CFrame.new(0, 0, -2)
                        end)
                        -- Feedback visual sem task.delay aninhado
                        if RangeStroke and RangeStroke.Parent and not strokeFlashing then
                            strokeFlashing = true
                            RangeStroke.Color = Color3.fromRGB(0, 255, 100)
                            task.wait(0.25)
                            if RangeStroke and RangeStroke.Parent then
                                RangeStroke.Color = Color3.fromRGB(255, 200, 0)
                            end
                            strokeFlashing = false
                        end
                    end
                else
                    local newText = "🔍 Detector: Buscando..."
                    if newText ~= lastLabelText and RangeLabel and RangeLabel.Parent then
                        RangeLabel.Text = newText
                        lastLabelText = newText
                    end
                end

                task.wait(0.15) -- 150ms: suave, sem lag
            end
        end)
    else
        Library:Notification({Title = "Gun Range", Content = "Detector desativado."})
    end
end)

-- ============================================
-- Double Jump GUI (ESTILIZADO)
-- ============================================
local DoubleJumpGuiInstance = nil

MiscTab:Toggle("Double Jump (Gui)", false, function(enabled)
if DoubleJumpGuiInstance then
DoubleJumpGuiInstance:Destroy()
DoubleJumpGuiInstance = nil
end

if enabled then
local CoreGui = game:GetService("CoreGui")
DoubleJumpGuiInstance = Instance.new("ScreenGui")
DoubleJumpGuiInstance.Name = "DoubleJumpGUI"
DoubleJumpGuiInstance.Parent = CoreGui
DoubleJumpGuiInstance.ResetOnSpawn = false
DoubleJumpGuiInstance.DisplayOrder = 100

-- Frame principal do botão (QUADRADO)
local DJButton = Instance.new("TextButton")
DJButton.Name = "DJButton"
DJButton.Size = UDim2.new(0, 70, 0, 70) -- QUADRADO
DJButton.Position = UDim2.new(0.1, 0, 0.7, 0)
DJButton.BackgroundColor3 = Color3.fromRGB(20, 40, 60)
DJButton.BorderSizePixel = 0
DJButton.Font = Enum.Font.GothamBold
DJButton.Text = "✈️\nJUMP"
DJButton.TextColor3 = Color3.fromRGB(0, 200, 255)
DJButton.TextSize = 14
DJButton.Parent = DoubleJumpGuiInstance

-- Corner arredondado
local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 12)
Corner.Parent = DJButton

-- Borda neon brilhante
local Stroke = Instance.new("UIStroke")
Stroke.Color = Color3.fromRGB(0, 200, 255) -- Ciano
Stroke.Thickness = 2.5
Stroke.Transparency = 0.3
Stroke.Parent = DJButton

-- Gradiente
local Gradient = Instance.new("UIGradient")
Gradient.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(30, 50, 70)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(20, 40, 60)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(30, 50, 70))
}
Gradient.Rotation = 90
Gradient.Parent = DJButton

local originalSize = DJButton.Size
local hoverSize = UDim2.new(0, 76, 0, 76)
local tweenInfoHover = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- >>> ARRASTAR <<<
local isDJDragging = MakeDraggable(DJButton)

DJButton.MouseEnter:Connect(function()
    if not isDJDragging() then
        TweenService:Create(DJButton, tweenInfoHover, {Size = hoverSize}):Play()
        TweenService:Create(Stroke, tweenInfoHover, {Transparency = 0, Thickness = 3.5}):Play()
        TweenService:Create(DJButton, tweenInfoHover, {TextColor3 = Color3.fromRGB(100, 230, 255)}):Play()
        TweenService:Create(DJButton, tweenInfoHover, {BackgroundColor3 = Color3.fromRGB(30, 50, 70)}):Play()
    end
end)

DJButton.MouseLeave:Connect(function()
    TweenService:Create(DJButton, tweenInfoHover, {Size = originalSize}):Play()
    TweenService:Create(Stroke, tweenInfoHover, {Transparency = 0.3, Thickness = 2.5}):Play()
    TweenService:Create(DJButton, tweenInfoHover, {TextColor3 = Color3.fromRGB(0, 200, 255)}):Play()
    TweenService:Create(DJButton, tweenInfoHover, {BackgroundColor3 = Color3.fromRGB(20, 40, 60)}):Play()
end)

-- FUNCIONALIDADE
DJButton.MouseButton1Click:Connect(function()
    if isDJDragging() then return end
    
    local char = LocalPlayer.Character
    local bomb = char and char:FindFirstChild("FakeBomb")
    
    if not bomb then
        Library:Notification({Title = "Error", Content = "Equip 'FakeBomb' (Prank Bomb) first!"})
        return
    end
    
    local root = char:FindFirstChild("HumanoidRootPart")
    if root and bomb:FindFirstChild("Remote") then
        -- Lança código embaixo dos pés
        local args = { root.CFrame * CFrame.new(0, -3, 0), 50 }
        bomb.Remote:FireServer(unpack(args))
        
        -- Feedback visual
        DJButton.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
        task.wait(0.1)
        DJButton.BackgroundColor3 = Color3.fromRGB(20, 40, 60)
        
        -- Pula em 0.2s
        task.delay(0.2, function()
            if char:FindFirstChild("Humanoid") then
                char.Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
            end
        end)
    end
end)

end

end)

-- ============================================
-- Double Jump + Shoot Murder GUI (ESTILIZADO E CORRIGIDO)
-- ============================================
local DJShootGuiInstance = nil

MiscTab:Toggle("Double Jump + Shoot Murder (Gui)", false, function(enabled)
if DJShootGuiInstance then
DJShootGuiInstance:Destroy()
DJShootGuiInstance = nil
end

if enabled then
local CoreGui = game:GetService("CoreGui")
DJShootGuiInstance = Instance.new("ScreenGui")
DJShootGuiInstance.Name = "DJShootGUI"
DJShootGuiInstance.Parent = CoreGui
DJShootGuiInstance.ResetOnSpawn = false
DJShootGuiInstance.DisplayOrder = 100

-- Frame principal do botão (QUADRADO)
local DJSButton = Instance.new("TextButton")
DJSButton.Name = "DJSButton"
DJSButton.Size = UDim2.new(0, 70, 0, 70) -- QUADRADO
DJSButton.Position = UDim2.new(0.1, 0, 0.6, 0)
DJSButton.BackgroundColor3 = Color3.fromRGB(60, 20, 20)
DJSButton.BorderSizePixel = 0
DJSButton.Font = Enum.Font.GothamBold
DJSButton.Text = "✈️\n🔫"
DJSButton.TextColor3 = Color3.fromRGB(255, 80, 80)
DJSButton.TextSize = 18
DJSButton.Parent = DJShootGuiInstance

-- Corner arredondado
local Corner = Instance.new("UICorner")
Corner.CornerRadius = UDim.new(0, 12)
Corner.Parent = DJSButton

-- Borda neon brilhante
local Stroke = Instance.new("UIStroke")
Stroke.Color = Color3.fromRGB(255, 80, 80) -- Vermelho neon
Stroke.Thickness = 2.5
Stroke.Transparency = 0.3
Stroke.Parent = DJSButton

-- Gradiente
local Gradient = Instance.new("UIGradient")
Gradient.Color = ColorSequence.new{
    ColorSequenceKeypoint.new(0, Color3.fromRGB(80, 30, 30)),
    ColorSequenceKeypoint.new(0.5, Color3.fromRGB(60, 20, 20)),
    ColorSequenceKeypoint.new(1, Color3.fromRGB(80, 30, 30))
}
Gradient.Rotation = 90
Gradient.Parent = DJSButton

-- ANIMAÇÃO DE HOVER
local originalSize = DJSButton.Size
local hoverSize = UDim2.new(0, 76, 0, 76)
local tweenInfoHover = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

-- >>> ARRASTAR <<<
local isDJSDragging = MakeDraggable(DJSButton)

DJSButton.MouseEnter:Connect(function()
    if not isDJSDragging() then
        TweenService:Create(DJSButton, tweenInfoHover, {Size = hoverSize}):Play()
        TweenService:Create(Stroke, tweenInfoHover, {Transparency = 0, Thickness = 3.5}):Play()
        TweenService:Create(DJSButton, tweenInfoHover, {TextColor3 = Color3.fromRGB(255, 150, 150)}):Play()
        TweenService:Create(DJSButton, tweenInfoHover, {BackgroundColor3 = Color3.fromRGB(80, 30, 30)}):Play()
    end
end)

DJSButton.MouseLeave:Connect(function()
    TweenService:Create(DJSButton, tweenInfoHover, {Size = originalSize}):Play()
    TweenService:Create(Stroke, tweenInfoHover, {Transparency = 0.3, Thickness = 2.5}):Play()
    TweenService:Create(DJSButton, tweenInfoHover, {TextColor3 = Color3.fromRGB(255, 80, 80)}):Play()
    TweenService:Create(DJSButton, tweenInfoHover, {BackgroundColor3 = Color3.fromRGB(60, 20, 20)}):Play()
end)

-- FUNCIONALIDADE CORRIGIDA
DJSButton.MouseButton1Click:Connect(function()
    if isDJSDragging() then return end
    
    local char = LocalPlayer.Character
    local bomb = char and char:FindFirstChild("FakeBomb")
    
    if not bomb then
        Library:Notification({Title = "Error", Content = "Equip 'FakeBomb' first!"})
        return
    end

    -- Feedback visual
    DJSButton.BackgroundColor3 = Color3.fromRGB(0, 255, 0)
    task.wait(0.05)
    DJSButton.BackgroundColor3 = Color3.fromRGB(60, 20, 20)

    -- 1. Executa Bomb (Instantaneo)
    local root = char:FindFirstChild("HumanoidRootPart")
    if root and bomb:FindFirstChild("Remote") then
        local args = { root.CFrame * CFrame.new(0, -3, 0), 50 }
        bomb.Remote:FireServer(unpack(args))
    end
    
    -- 2. Pulo em 0.2s
    task.delay(0.2, function()
        if char and char:FindFirstChild("Humanoid") then
            char.Humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end
    end)
    
    -- 3. Equipar Arma em 0.4s
    task.delay(0.4, function()
        if LocalPlayer.Backpack then
            local gun = LocalPlayer.Backpack:FindFirstChild("Gun")
            if gun and char and char:FindFirstChild("Humanoid") then
                char.Humanoid:EquipTool(gun)
            end
        end
    end)

    -- 4. CORREÇÃO: Atirar no Murder em 0.7s (tempo aumentado para garantir que a arma está equipada)
    task.delay(0.7, function()
        local gun = char and char:FindFirstChild("Gun")
        if gun then
            local murderer = GetMurderer()
            
            if murderer and murderer.Character and murderer.Character:FindFirstChild("HumanoidRootPart") then
                local targetCFrame = GetActivePrediction(murderer)
                
                if targetCFrame then
                    local shoot = gun:FindFirstChild("Shoot")
                    if shoot and char:FindFirstChild("HumanoidRootPart") then
                        pcall(function()
                            local args = {
                                char.HumanoidRootPart.CFrame,
                                targetCFrame
                            }
                            shoot:FireServer(unpack(args))
                        end)
                        Library:Notification({Title = "Shot Fired!", Content = "Target: Murderer"})
                    end
                end
            else
                Library:Notification({Title = "Warning", Content = "No murderer found!"})
            end
        else
            Library:Notification({Title = "Warning", Content = "Gun not equipped in time!"})
        end
    end)
end)

end

end)


-- ============================================
-- TAB MOVEMENT
-- ============================================
local MovementTab = Window:Tab("Movement")

-- Variáveis Speed Glitch (TpWalk no ar)
local SpeedGlitchEnabled = false
local SpeedGlitchValue = 1
local SpeedGlitchConnection = nil
local SpeedGlitchJumpConnection = nil
local SpeedGlitchLandConnection = nil

MovementTab:Textbox("Speed Glitch Amount", "1", function(text)
    local num = tonumber(text)
    if num and num > 0 then
        SpeedGlitchValue = num
    end
end)

-- Tipo do Speed Glitch: "Speed" (AssemblyLinearVelocity) ou "TpWalk" (CFrame offset)
local SpeedGlitchType = "TpWalk"

MovementTab:Dropdown("Speed Glitch Type", {"Speed", "TpWalk"}, function(selected)
    SpeedGlitchType = selected
end)

MovementTab:Toggle("Speed Glitch", false, function(enabled)
    SpeedGlitchEnabled = enabled

    if SpeedGlitchConnection then SpeedGlitchConnection:Disconnect() SpeedGlitchConnection = nil end
    if SpeedGlitchJumpConnection then SpeedGlitchJumpConnection:Disconnect() SpeedGlitchJumpConnection = nil end
    if SpeedGlitchLandConnection then SpeedGlitchLandConnection:Disconnect() SpeedGlitchLandConnection = nil end

    if not enabled then
        local char = LocalPlayer.Character
        if char then
            local root = char:FindFirstChild("HumanoidRootPart")
            if root then root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0) end
        end
        return
    end

    local function ApplySpeedGlitch()
        local char = LocalPlayer.Character
        if not char then return end
        local hum = char:FindFirstChild("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if not hum or not root then return end
        local moveDir = hum.MoveDirection
        if moveDir.Magnitude == 0 then return end

        if SpeedGlitchType == "TpWalk" then
            -- Desloca o CFrame diretamente (TpWalk clássico)
            root.CFrame = root.CFrame + moveDir * SpeedGlitchValue
        else
            -- Speed: aplica velocidade diretamente na assembly
            root.AssemblyLinearVelocity = moveDir * (SpeedGlitchValue * 16)
        end
    end

    local function SetupCharacterGlitch(char)
        if not char then return end
        local hum = char:WaitForChild("Humanoid", 5)
        if not hum then return end

        SpeedGlitchJumpConnection = hum.StateChanged:Connect(function(_, newState)
            if newState == Enum.HumanoidStateType.Jumping or newState == Enum.HumanoidStateType.Freefall then
                if SpeedGlitchEnabled then
                    if SpeedGlitchConnection then SpeedGlitchConnection:Disconnect() end
                    SpeedGlitchConnection = RunService.Heartbeat:Connect(ApplySpeedGlitch)
                end
            elseif newState == Enum.HumanoidStateType.Landed or newState == Enum.HumanoidStateType.Running or newState == Enum.HumanoidStateType.RunningNoPhysics then
                if SpeedGlitchConnection then SpeedGlitchConnection:Disconnect() SpeedGlitchConnection = nil end
            end
        end)
    end

    SetupCharacterGlitch(LocalPlayer.Character)
    SpeedGlitchLandConnection = LocalPlayer.CharacterAdded:Connect(SetupCharacterGlitch)
end)

-- ============================================
-- SPEED GLITCH TOGGLE FLUTUANTE ARRASTÁVEL
-- ============================================
local SpeedGlitchFloatGui = nil
local SpeedGlitchFloatEnabled = false

MovementTab:Toggle("Speed Glitch Float Button", false, function(masterEnabled)
    -- Remove GUI anterior
    if SpeedGlitchFloatGui then SpeedGlitchFloatGui:Destroy() SpeedGlitchFloatGui = nil end
    if not masterEnabled then return end

    local CoreGui = game:GetService("CoreGui")
    SpeedGlitchFloatGui = Instance.new("ScreenGui")
    SpeedGlitchFloatGui.Name = "NeonSpeedGlitchFloat"
    SpeedGlitchFloatGui.Parent = CoreGui
    SpeedGlitchFloatGui.ResetOnSpawn = false
    SpeedGlitchFloatGui.DisplayOrder = 100

    -- Container principal (QUADRADO)
    local Container = Instance.new("Frame")
    Container.Name = "SGContainer"
    Container.Size = UDim2.new(0, 70, 0, 70) -- QUADRADO
    Container.Position = UDim2.new(0.85, 0, 0.5, 0)
    Container.BackgroundColor3 = Color3.fromRGB(20, 40, 20)
    Container.BorderSizePixel = 0
    Container.Active = true
    Container.Parent = SpeedGlitchFloatGui

    local Corner = Instance.new("UICorner")
    Corner.CornerRadius = UDim.new(0, 12)
    Corner.Parent = Container

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(50, 200, 50)
    Stroke.Thickness = 2.5
    Stroke.Transparency = 0.3
    Stroke.Parent = Container

    -- Indicador (bolinha) de estado ON/OFF
    local Indicator = Instance.new("Frame")
    Indicator.Size = UDim2.new(0, 14, 0, 14)
    Indicator.Position = UDim2.new(0.5, -7, 0.25, 0)
    Indicator.BackgroundColor3 = Color3.fromRGB(255, 50, 50) -- Vermelho = OFF
    Indicator.BorderSizePixel = 0
    Indicator.Parent = Container

    local IndicatorCorner = Instance.new("UICorner")
    IndicatorCorner.CornerRadius = UDim.new(1, 0)
    IndicatorCorner.Parent = Indicator

    -- Label
    local Label = Instance.new("TextLabel")
    Label.Size = UDim2.new(1, 0, 0, 22)
    Label.Position = UDim2.new(0, 0, 0.58, 0)
    Label.BackgroundTransparency = 1
    Label.Text = "SPD\nOFF"
    Label.TextColor3 = Color3.fromRGB(180, 180, 180)
    Label.Font = Enum.Font.GothamBold
    Label.TextSize = 11
    Label.Parent = Container

    -- Estado local do toggle flutuante
    local floatActive = false

    local function SetFloatState(state)
        floatActive = state
        SpeedGlitchEnabled = state

        -- Limpa conexões
        if SpeedGlitchConnection then SpeedGlitchConnection:Disconnect() SpeedGlitchConnection = nil end
        if SpeedGlitchJumpConnection then SpeedGlitchJumpConnection:Disconnect() SpeedGlitchJumpConnection = nil end
        if SpeedGlitchLandConnection then SpeedGlitchLandConnection:Disconnect() SpeedGlitchLandConnection = nil end

        if state then
            -- Cor verde = ON
            TweenService:Create(Indicator, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(50, 255, 50)}):Play()
            TweenService:Create(Container, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(15, 50, 15)}):Play()
            TweenService:Create(Stroke, TweenInfo.new(0.15), {Color = Color3.fromRGB(50, 255, 50)}):Play()
            Label.Text = "SPD\nON"
            Label.TextColor3 = Color3.fromRGB(50, 255, 50)

            local function ApplySpeedGlitch()
                local char = LocalPlayer.Character
                if not char then return end
                local hum = char:FindFirstChild("Humanoid")
                local root = char:FindFirstChild("HumanoidRootPart")
                if not hum or not root then return end
                local moveDir = hum.MoveDirection
                if moveDir.Magnitude > 0 then
                    root.CFrame = root.CFrame + moveDir * SpeedGlitchValue
                end
            end

            local function SetupFloat(char)
                if not char then return end
                local hum = char:WaitForChild("Humanoid", 5)
                if not hum then return end
                SpeedGlitchJumpConnection = hum.StateChanged:Connect(function(_, newState)
                    if newState == Enum.HumanoidStateType.Jumping or newState == Enum.HumanoidStateType.Freefall then
                        if floatActive then
                            if SpeedGlitchConnection then SpeedGlitchConnection:Disconnect() end
                            SpeedGlitchConnection = RunService.Heartbeat:Connect(ApplySpeedGlitch)
                        end
                    elseif newState == Enum.HumanoidStateType.Landed or newState == Enum.HumanoidStateType.Running or newState == Enum.HumanoidStateType.RunningNoPhysics then
                        if SpeedGlitchConnection then SpeedGlitchConnection:Disconnect() SpeedGlitchConnection = nil end
                    end
                end)
            end

            SetupFloat(LocalPlayer.Character)
            SpeedGlitchLandConnection = LocalPlayer.CharacterAdded:Connect(SetupFloat)
        else
            -- Cor vermelha = OFF
            TweenService:Create(Indicator, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(255, 50, 50)}):Play()
            TweenService:Create(Container, TweenInfo.new(0.15), {BackgroundColor3 = Color3.fromRGB(40, 20, 20)}):Play()
            TweenService:Create(Stroke, TweenInfo.new(0.15), {Color = Color3.fromRGB(200, 50, 50)}):Play()
            Label.Text = "SPD\nOFF"
            Label.TextColor3 = Color3.fromRGB(180, 180, 180)
            local char = LocalPlayer.Character
            if char then
                local root = char:FindFirstChild("HumanoidRootPart")
                if root then root.AssemblyLinearVelocity = Vector3.new(0, root.AssemblyLinearVelocity.Y, 0) end
            end
        end
    end

    -- >>> LÓGICA DE ARRASTAR <<<
    local isContainerDragging = MakeDraggable(Container)

    -- Tap (sem drag) = toggle o estado do Speed Glitch
    Container.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1
        and input.UserInputType ~= Enum.UserInputType.Touch then return end
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                if not isContainerDragging() then
                    SetFloatState(not floatActive)
                end
            end
        end)
    end)
    -- >>> FIM ARRASTAR <<<
end)

-- ============================================
-- TAB PLAYER
-- ============================================
local PlayerTab = Window:Tab("Player")

-- Variáveis TpWalk Speed (independente do Speed Glitch)
local TpWalkSpeedEnabled = false
local TpWalkSpeedValue = 0.35
local TpWalkSpeedConnection = nil

-- Textbox para digitar o valor da velocidade do TpWalk
PlayerTab:Textbox("TpWalk Speed Value", "0.35", function(text)
    local num = tonumber(text)
    if num and num > 0 then
        TpWalkSpeedValue = num
    end
end)

PlayerTab:Toggle("TpWalk Speed", false, function(enabled)
    TpWalkSpeedEnabled = enabled

    if TpWalkSpeedConnection then
        TpWalkSpeedConnection:Disconnect()
        TpWalkSpeedConnection = nil
    end

    if not enabled then return end

    -- Usa o valor do textbox (padrão 0.35 se não alterado)
    TpWalkSpeedConnection = RunService.Heartbeat:Connect(function()
        local char = LocalPlayer.Character
        if not char then return end
        local hum = char:FindFirstChild("Humanoid")
        local root = char:FindFirstChild("HumanoidRootPart")
        if not hum or not root then return end

        -- Aplica tpwalk no chão E no ar (Running, Jumping, Freefall)
        local state = hum:GetState()
        local isMoving = (state == Enum.HumanoidStateType.Running or
                          state == Enum.HumanoidStateType.RunningNoPhysics or
                          state == Enum.HumanoidStateType.Jumping or
                          state == Enum.HumanoidStateType.Freefall)

        if isMoving and hum.MoveDirection.Magnitude > 0 then
            local moveDir = hum.MoveDirection
            root.CFrame = root.CFrame + moveDir * TpWalkSpeedValue
        end
    end)
end)

-- ============================================
-- TAB OPTIMIZATION
-- ============================================
local OptimizationTab = Window:Tab("Optimization")

-- 1. HIDE COINS (remove Coin_Server do workspace a cada 0.1s)
local HideCoinsEnabled = false
local HideCoinsConnection = nil

OptimizationTab:Toggle("Hide Coins", false, function(enabled)
    HideCoinsEnabled = enabled

    if HideCoinsConnection then
        HideCoinsConnection:Disconnect()
        HideCoinsConnection = nil
    end

    if enabled then
        local _lastHide = 0
        HideCoinsConnection = RunService.Heartbeat:Connect(function()
            local now = tick()
            if now - _lastHide < 0.1 then return end
            _lastHide = now

            for _, obj in pairs(Workspace:GetDescendants()) do
                if obj.Name == "Coin_Server" and obj:IsA("BasePart") then
                    obj.LocalTransparencyModifier = 1
                end
            end
        end)
    else
        -- Restaura transparência das moedas
        for _, obj in pairs(Workspace:GetDescendants()) do
            if obj.Name == "Coin_Server" and obj:IsA("BasePart") then
                obj.LocalTransparencyModifier = 0
            end
        end
    end
end)

-- 2. REMOVE PLAYER TEXTURES (limpa Decal/Texture dos personagens)
local RemoveTexturesEnabled = false
local _savedTextures = {} -- {[objeto] = {Parent, Name, ...props}}

local function SaveAndRemoveTextures(character)
    for _, desc in pairs(character:GetDescendants()) do
        if (desc:IsA("Decal") or desc:IsA("SpecialMesh") or desc:IsA("Texture")) and not _savedTextures[desc] then
            _savedTextures[desc] = {
                parent = desc.Parent,
                transparency = desc:IsA("Decal") and desc.Transparency or nil,
            }
            if desc:IsA("Decal") then
                desc.Transparency = 1
            elseif desc:IsA("SpecialMesh") then
                desc.MeshId = ""
                desc.TextureId = ""
            elseif desc:IsA("Texture") then
                desc.Transparency = 1
            end
        end
    end
    -- Pinta todas as BaseParts com cor sólida (remove textura de skin)
    for _, part in pairs(character:GetDescendants()) do
        if part:IsA("BasePart") and not _savedTextures["color_"..part:GetDebugId()] then
            _savedTextures["color_"..part:GetDebugId()] = {
                part = part,
                color = part.Color,
                material = part.Material,
            }
            part.Material = Enum.Material.SmoothPlastic
        end
    end
end

local function RestoreTextures(character)
    for _, desc in pairs(character:GetDescendants()) do
        local saved = _savedTextures[desc]
        if saved then
            if desc:IsA("Decal") and saved.transparency then
                desc.Transparency = saved.transparency
            elseif desc:IsA("Texture") and saved.transparency then
                desc.Transparency = saved.transparency
            end
            _savedTextures[desc] = nil
        end
    end
    -- Restaura cor e material
    for _, part in pairs(character:GetDescendants()) do
        local key = "color_"..part:GetDebugId()
        local saved = _savedTextures[key]
        if saved then
            part.Color = saved.color
            part.Material = saved.material
            _savedTextures[key] = nil
        end
    end
end

OptimizationTab:Toggle("Remove Player Textures", false, function(enabled)
    RemoveTexturesEnabled = enabled

    if enabled then
        -- Aplica em todos os players atuais
        for _, player in pairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                SaveAndRemoveTextures(player.Character)
            end
        end
        -- Aplica em novos personagens que aparecerem
        Players.PlayerAdded:Connect(function(player)
            if not RemoveTexturesEnabled then return end
            player.CharacterAdded:Connect(function(char)
                task.wait(0.5)
                if RemoveTexturesEnabled then
                    SaveAndRemoveTextures(char)
                end
            end)
        end)
        for _, player in pairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                player.CharacterAdded:Connect(function(char)
                    task.wait(0.5)
                    if RemoveTexturesEnabled then
                        SaveAndRemoveTextures(char)
                    end
                end)
            end
        end
    else
        -- Restaura texturas de todos os players
        for _, player in pairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                RestoreTextures(player.Character)
            end
        end
        _savedTextures = {}
    end
end)

-- ============================================

Window:AddConfig()

Library:Notification({
    Title = "MM2 Neon",
    Content = "All features loaded successfully!",
    Duration = 5
})
