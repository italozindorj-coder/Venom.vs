-- VENOM OPTIMIZER
-- AETHERION FPS STYLE
-- PURPLE NIGHT + GRAY WORLD + NAME REMOVER
-- FPS MINIMUM + EFFECT REMOVER + WIDE SCREEN + HIDE EMPTY BASES

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer

local enabled = false
local wideEnabled = false
local basesEnabled = false
local generation = 0
local basesGeneration = 0
local worker

local records = {}
local touched = {}
local connections = {}
local watchedProperties = {}
local watchedAnimators = {}
local stoppedTracks = {}
local cameraFovs = {}
local hiddenBases = {}
local textCache = setmetatable({}, {__mode = "k"})

local previousQuality
local renderingSettings
local previousMaterialOverride

local fpsButton
local wideButton
local basesButton
local statusLabel

-- CONFIGURACOES VISUAIS
local GRAY_COLOR = Color3.fromRGB(128, 128, 128)
local PURPLE = Color3.fromRGB(75, 25, 120)
local DARK_PURPLE = Color3.fromRGB(25, 5, 45)
local VIOLET = Color3.fromRGB(115, 55, 170)

-- CONFIGURACOES DE DETECCAO DE BASES
-- Estes nomes sao hipoteses; podem variar conforme a versao do jogo.
local BASE_ROOT_NAMES = {"Plots", "Bases", "Tycoons"}
local OWNER_FIELDS = {
    "Owner", "OwnerId", "OwnerUserId",
    "OwnerName", "Player", "PlayerName", "UserId"
}

-- REGISTRAR E ALTERAR PROPRIEDADES
local function change(object, property, value)
    local ok, old = pcall(function()
        return object[property]
    end)

    if not ok or old == value then
        return false
    end

    local keys = touched[object]
    if not keys then
        keys = {}
        touched[object] = keys
    end

    local record = keys[property]
    if not record then
        record = {
            object = object,
            property = property,
            old = old,
            applied = value
        }
        keys[property] = record
        table.insert(records, record)
    end

    local success = pcall(function()
        object[property] = value
    end)

    if success then
        record.applied = value
        return true
    end

    if keys[property] == record then
        keys[property] = nil
        for i = #records, 1, -1 do
            if records[i] == record then
                table.remove(records, i)
                break
            end
        end
    end
    return false
end

-- MANTER PROPRIEDADES DESATIVADAS
local function enforce(object, property, value)
    local properties = watchedProperties[object]
    if not properties then
        properties = {}
        watchedProperties[object] = properties
    end

    if not properties[property] then
        local version = generation
        local writing = false

        local ok, connection = pcall(function()
            return object:GetPropertyChangedSignal(property):Connect(function()
                if not enabled or generation ~= version or writing then
                    return
                end
                writing = true
                pcall(function()
                    object[property] = value
                end)
                writing = false
            end)
        end)

        if ok then
            properties[property] = connection
            table.insert(connections, connection)
        end
    end
    change(object, property, value)
end

local function disconnectAll()
    for _, connection in ipairs(connections) do
        pcall(function() connection:Disconnect() end)
    end
    table.clear(connections)
end

-- PARAR ANIMACOES
local function stopTrack(track, animator)
    if not enabled then return end

    local ok, snapshot = pcall(function()
        if not track.IsPlaying then return nil end
        return {
            track = track,
            animator = animator,
            position = track.TimePosition,
            speed = track.Speed,
            weight = track.WeightTarget
        }
    end)

    if ok and snapshot and pcall(track.Stop, track, 0) then
        stoppedTracks[track] = snapshot
    end
end

-- APLICAR OTIMIZACAO
local function apply(object)
    if not enabled then return end

    if object:IsA("BillboardGui") or object:IsA("SurfaceGui") then
        enforce(object, "Enabled", false)

    elseif object:IsA("TextLabel")
        or object:IsA("TextButton")
        or object:IsA("TextBox") then
        enforce(object, "Visible", false)

    elseif object:IsA("Humanoid") then
        pcall(function()
            change(object, "DisplayDistanceType",
                Enum.HumanoidDisplayDistanceType.None)
            change(object, "NameDisplayDistance", 0)
            change(object, "HealthDisplayDistance", 0)
        end)

    elseif object:IsA("BasePart") then
        change(object, "Color", GRAY_COLOR)
        change(object, "Material", Enum.Material.SmoothPlastic)
        enforce(object, "MaterialVariant", "")
        change(object, "Reflectance", 0)
        change(object, "CastShadow", false)

        if object:IsA("MeshPart") then
            enforce(object, "TextureID", "")
        end
        if object:IsA("UnionOperation") then
            change(object, "UsePartColor", true)
        end

    elseif object:IsA("SpecialMesh") then
        enforce(object, "TextureId", "")

    elseif object:IsA("SurfaceAppearance") then
        change(object, "Parent", nil)

    elseif object:IsA("Decal") or object:IsA("Texture") then
        change(object, "Parent", nil)

    elseif object:IsA("Shirt") then
        enforce(object, "ShirtTemplate", "")

    elseif object:IsA("Pants") then
        enforce(object, "PantsTemplate", "")

    elseif object:IsA("ShirtGraphic") then
        enforce(object, "Graphic", "")

    elseif object:IsA("ParticleEmitter")
        or object:IsA("Trail")
        or object:IsA("Beam")
        or object:IsA("Smoke")
        or object:IsA("Fire")
        or object:IsA("Sparkles")
        or object:IsA("Light")
        or object:IsA("PostEffect")
        or object:IsA("Highlight") then

        enforce(object, "Enabled", false)
        if object:IsA("ParticleEmitter") then
            pcall(object.Clear, object)
        end

    elseif object:IsA("Explosion") then
        enforce(object, "Visible", false)

    elseif object:IsA("Clouds") then
        enforce(object, "Enabled", false)

    elseif object:IsA("Animator") and not watchedAnimators[object] then
        watchedAnimators[object] = true
        local version = generation

        table.insert(connections,
            object.AnimationPlayed:Connect(function(track)
                if generation == version then
                    stopTrack(track, object)
                end
            end)
        )

        local ok, tracks = pcall(
            object.GetPlayingAnimationTracks, object
        )
        if ok then
            for _, track in ipairs(tracks) do
                stopTrack(track, object)
            end
        end
    end
end

-- RESTAURAR CONFIGURACOES
local function restore()
    disconnectAll()

    for i = #records, 1, -1 do
        local record = records[i]
        pcall(function()
            if record.object[record.property] == record.applied then
                record.object[record.property] = record.old
            end
        end)
    end

    for _, snapshot in pairs(stoppedTracks) do
        pcall(function()
            if not snapshot.animator:IsDescendantOf(Workspace)
                or snapshot.track.IsPlaying then
                return
            end
            snapshot.track:Play(0, snapshot.weight, snapshot.speed)
            snapshot.track.TimePosition = snapshot.position
        end)
    end

    table.clear(records)
    table.clear(touched)
    table.clear(watchedProperties)
    table.clear(watchedAnimators)
    table.clear(stoppedTracks)

    if renderingSettings and previousQuality then
        pcall(function()
            if renderingSettings.QualityLevel == Enum.QualityLevel.Level01 then
                renderingSettings.QualityLevel = previousQuality
            end
        end)
    end
    renderingSettings = nil
    previousQuality = nil

    if previousMaterialOverride ~= nil then
        pcall(function()
            if MaterialService:GetBaseMaterialOverride(
                Enum.Material.SmoothPlastic
            ) == "" then
                MaterialService:SetBaseMaterialOverride(
                    Enum.Material.SmoothPlastic,
                    previousMaterialOverride
                )
            end
        end)
    end
    previousMaterialOverride = nil
end

-- FPS MAX + NOITE ROXA
local function setFPS(value)
    value = value == true
    if value == enabled then return end

    generation += 1
    local version = generation
    enabled = value

    if worker then
        pcall(task.cancel, worker)
        worker = nil
    end
    disconnectAll()

    if not enabled then
        restore()
        fpsButton.Text = "FPS MAX: OFF"
        statusLabel.Text = "OPTIMIZER DESATIVADO"
        return
    end

    table.clear(records)
    table.clear(touched)
    table.clear(watchedProperties)
    table.clear(watchedAnimators)
    table.clear(stoppedTracks)

    change(Lighting, "ClockTime", 0)
    change(Lighting, "Brightness", 1.5)
    change(Lighting, "Ambient", DARK_PURPLE)
    change(Lighting, "OutdoorAmbient", PURPLE)
    change(Lighting, "ColorShift_Top", VIOLET)
    change(Lighting, "ColorShift_Bottom", DARK_PURPLE)
    change(Lighting, "FogColor", PURPLE)
    change(Lighting, "FogEnd", 100000)
    change(Lighting, "GlobalShadows", false)
    change(Lighting, "EnvironmentDiffuseScale", 0)
    change(Lighting, "EnvironmentSpecularScale", 0)

    local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
    if not atmosphere then
        atmosphere = Instance.new("Atmosphere")
        change(atmosphere, "Parent", Lighting)
    end
    change(atmosphere, "Color", Color3.fromRGB(115, 65, 170))
    change(atmosphere, "Decay", Color3.fromRGB(35, 10, 65))
    change(atmosphere, "Density", 0.25)
    change(atmosphere, "Haze", 1)
    change(atmosphere, "Glare", 0)

    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        change(terrain, "WaterWaveSize", 0)
        change(terrain, "WaterWaveSpeed", 0)
        change(terrain, "WaterReflectance", 0)
        change(terrain, "Decoration", false)
    end

    local qualityOk, rendering = pcall(function()
        return settings().Rendering
    end)
    if qualityOk then
        local ok = pcall(function()
            previousQuality = rendering.QualityLevel
            rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
        if ok then renderingSettings = rendering end
    end

    local overrideOk, override = pcall(
        MaterialService.GetBaseMaterialOverride,
        MaterialService,
        Enum.Material.SmoothPlastic
    )
    if overrideOk then
        previousMaterialOverride = override
        pcall(
            MaterialService.SetBaseMaterialOverride,
            MaterialService,
            Enum.Material.SmoothPlastic,
            ""
        )
    end

    table.insert(connections,
        Workspace.DescendantAdded:Connect(function(obj)
            if enabled then task.defer(apply, obj) end
        end)
    )
    table.insert(connections,
        Lighting.DescendantAdded:Connect(function(obj)
            if enabled then task.defer(apply, obj) end
        end)
    )

    fpsButton.Text = "FPS MAX: ON"
    statusLabel.Text = "OTIMIZANDO..."

    worker = task.spawn(function()
        local objects = Workspace:GetDescendants()
        for _, obj in ipairs(Lighting:GetDescendants()) do
            table.insert(objects, obj)
        end

        for i, obj in ipairs(objects) do
            if not enabled or generation ~= version then return end
            pcall(apply, obj)
            if i % 180 == 0 then task.wait() end
        end

        if enabled and generation == version then
            worker = nil
            statusLabel.Text = "OTIMIZACAO CONCLUIDA"
        end
    end)
end

-- TELA LARGA
local function setWide(value)
    wideEnabled = value
    if value then
        local camera = Workspace.CurrentCamera
        if camera then
            if cameraFovs[camera] == nil then
                cameraFovs[camera] = camera.FieldOfView
            end
            camera.FieldOfView = 120
        end
        wideButton.Text = "TELA LARGA: ON"
    else
        for camera, oldFov in pairs(cameraFovs) do
            pcall(function() camera.FieldOfView = oldFov end)
        end
        table.clear(cameraFovs)
        wideButton.Text = "TELA LARGA: OFF"
    end
end

-- BASES VAZIAS: DETECCAO E RESTAURACAO LOCAL
local function resolveBaseRoot()
    for _, name in ipairs(BASE_ROOT_NAMES) do
        local root = Workspace:FindFirstChild(name)
        if root then return root end
    end
    return nil
end

local function matchBaseOwner(value)
    local valueType = typeof(value)
    if valueType == "Instance" then
        if value:IsA("Player") then return value end
    elseif valueType == "number" then
        return Players:GetPlayerByUserId(value)
    elseif valueType == "string" then
        for _, p in ipairs(Players:GetPlayers()) do
            if value == p.Name or value == p.DisplayName
                or value == tostring(p.UserId) then
                return p
            end
        end
    end
    return nil
end

local function getBaseState(base)
    local found = false
    local values = {}

    for _, name in ipairs(OWNER_FIELDS) do
        local value = base:GetAttribute(name)
        local hasValue = value ~= nil

        if not hasValue then
            local child = base:FindFirstChild(name)
            if child and child:IsA("ValueBase") then
                value = child.Value
                hasValue = true
            end
        end

        if hasValue then
            found = true
            table.insert(values, value)
        end
    end

    if found then
        local allEmpty = true
        for _, value in ipairs(values) do
            local owner = matchBaseOwner(value)
            if owner then return "owned", owner end
            if value ~= nil and value ~= "" and value ~= 0
                and value ~= false then
                allEmpty = false
            end
        end
        return allEmpty and "empty" or "unmatched"
    end

    local cached = textCache[base]
    if cached and os.clock() - cached.time < 10 then
        return cached.owner and "owned" or "nofield", cached.owner
    end

    local foundOwner
    local count = 0
    for _, item in ipairs(base:GetDescendants()) do
        if item:IsA("TextLabel") and item.Text ~= "" then
            for _, p in ipairs(Players:GetPlayers()) do
                if (#p.Name >= 3 and string.find(item.Text, p.Name, 1, true))
                    or (#p.DisplayName >= 3
                    and string.find(item.Text, p.DisplayName, 1, true)) then
                    foundOwner = p
                    break
                end
            end
        end
        if foundOwner then break end
        count += 1
        if count > 300 then break end
    end

    textCache[base] = {time = os.clock(), owner = foundOwner}
    return foundOwner and "owned" or "nofield", foundOwner
end

local function hideBase(base)
    if hiddenBases[base] or not base.Parent then return end
    hiddenBases[base] = base.Parent
    pcall(function() base.Parent = nil end)
end

local function showBase(base)
    local originalParent = hiddenBases[base]
    if not originalParent then return end
    hiddenBases[base] = nil
    pcall(function() base.Parent = originalParent end)
end

local function restoreAllBases()
    local list = {}
    for base in pairs(hiddenBases) do
        table.insert(list, base)
    end
    for _, base in ipairs(list) do
        showBase(base)
    end
end

local function updateBases()
    local root = resolveBaseRoot()
    if not root then return end

    local bases = {}
    for _, base in ipairs(root:GetChildren()) do
        if base:IsA("Model") or base:IsA("Folder") then
            table.insert(bases, base)
        end
    end
    for base in pairs(hiddenBases) do
        table.insert(bases, base)
    end

    local states = {}
    local validated = false
    local myBase

    for _, base in ipairs(bases) do
        local state, owner = getBaseState(base)
        states[base] = state
        if state == "owned" then
            validated = true
            if owner == player then myBase = base end
        end
    end

    -- Se nao reconhecer uma base de jogador, nao esconde nada por seguranca.
    if not validated then return end

    for _, base in ipairs(bases) do
        local state = states[base]
        local empty = state == "empty"
            or (state == "nofield" and myBase ~= nil)

        if empty and base ~= myBase then
            hideBase(base)
        elseif hiddenBases[base] then
            showBase(base)
        end
    end
end

local function setHideEmptyBases(value)
    basesEnabled = value == true
    basesGeneration += 1
    local version = basesGeneration

    if not basesEnabled then
        restoreAllBases()
        basesButton.Text = "BASES VAZIAS: OFF"
        return
    end

    basesButton.Text = "BASES VAZIAS: ON"
    task.spawn(function()
        while basesEnabled and basesGeneration == version do
            pcall(updateBases)
            task.wait(3)
        end
    end)
end

local cameraConnection =
    Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
        if wideEnabled then
            task.defer(function()
                local camera = Workspace.CurrentCamera
                if camera then
                    if cameraFovs[camera] == nil then
                        cameraFovs[camera] = camera.FieldOfView
                    end
                    camera.FieldOfView = 120
                end
            end)
        end
    end)

-- INTERFACE VENOM
local parent
pcall(function() parent = gethui() end)
if not parent then
    parent = player:WaitForChild("PlayerGui")
end

local oldGui = parent:FindFirstChild("VENOM_OPTIMIZER")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "VENOM_OPTIMIZER"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = parent

local frame = Instance.new("Frame")
frame.Name = "Main"
frame.Size = UDim2.fromOffset(235, 205)
frame.Position = UDim2.new(0, 15, 0.43, 0)
frame.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
frame.BorderSizePixel = 0
frame.Active = true
frame.Parent = gui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 12)

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(0, 255, 110)
stroke.Thickness = 1.5
stroke.Parent = frame

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 36)
header.BackgroundTransparency = 1
header.Active = true
header.Parent = frame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -48, 1, 0)
title.Position = UDim2.fromOffset(10, 0)
title.BackgroundTransparency = 1
title.Text = "VENOM"
title.TextColor3 = Color3.fromRGB(0, 255, 110)
title.Font = Enum.Font.GothamBold
title.TextSize = 19
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = header

local minimize = Instance.new("TextButton")
minimize.Size = UDim2.fromOffset(30, 27)
minimize.Position = UDim2.new(1, -36, 0, 4)
minimize.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
minimize.Text = "-"
minimize.TextColor3 = Color3.new(1, 1, 1)
minimize.TextSize = 22
minimize.Font = Enum.Font.GothamBold
minimize.Parent = header
Instance.new("UICorner", minimize).CornerRadius = UDim.new(0, 7)

local content = Instance.new("Frame")
content.Name = "Content"
content.Size = UDim2.new(1, 0, 1, -40)
content.Position = UDim2.fromOffset(0, 40)
content.BackgroundTransparency = 1
content.Parent = frame

local function makeButton(text, y)
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(1, -20, 0, 38)
    button.Position = UDim2.fromOffset(10, y)
    button.BackgroundColor3 = Color3.fromRGB(38, 38, 38)
    button.TextColor3 = Color3.new(1, 1, 1)
    button.Text = text
    button.TextSize = 13
    button.Font = Enum.Font.GothamBold
    button.BorderSizePixel = 0
    button.Parent = content
    Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)
    return button
end

fpsButton = makeButton("FPS MAX: OFF", 0)
wideButton = makeButton("TELA LARGA: OFF", 44)
basesButton = makeButton("BASES VAZIAS: OFF", 88)

statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, -12, 0, 20)
statusLabel.Position = UDim2.fromOffset(6, 132)
statusLabel.BackgroundTransparency = 1
statusLabel.Text = "OPTIMIZER PRONTO"
statusLabel.TextColor3 = Color3.fromRGB(0, 255, 110)
statusLabel.TextSize = 10
statusLabel.Font = Enum.Font.GothamBold
statusLabel.Parent = content

-- MINIMIZAR
local minimized = false
minimize.Activated:Connect(function()
    minimized = not minimized
    content.Visible = not minimized
    frame.Size = minimized
        and UDim2.fromOffset(150, 36)
        or UDim2.fromOffset(235, 205)
    minimize.Text = minimized and "+" or "-"
end)

-- ARRASTAR NO CELULAR E PC
local dragging = false
local dragStart
local startPosition
local dragInput

header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPosition = frame.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

header.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)

local dragConnection = UserInputService.InputChanged:Connect(function(input)
    if dragging and (input == dragInput
        or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local delta = input.Position - dragStart
        frame.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

-- BOTOES
fpsButton.Activated:Connect(function()
    setFPS(not enabled)
end)

wideButton.Activated:Connect(function()
    setWide(not wideEnabled)
end)

basesButton.Activated:Connect(function()
    setHideEmptyBases(not basesEnabled)
end)

-- ENCERRAMENTO
gui.Destroying:Connect(function()
    enabled = false
    generation += 1

    if worker then
        pcall(task.cancel, worker)
        worker = nil
    end

    basesEnabled = false
    basesGeneration += 1
    restoreAllBases()

    pcall(function()
        cameraConnection:Disconnect()
        dragConnection:Disconnect()
    end)

    restore()

    for camera, oldFov in pairs(cameraFovs) do
        pcall(function() camera.FieldOfView = oldFov end)
    end
    table.clear(cameraFovs)
end)
