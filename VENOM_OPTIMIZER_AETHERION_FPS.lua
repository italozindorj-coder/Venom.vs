-- VENOM OPTIMIZER
-- Original VENOM features + Message 18 base/brainrot options
-- Message 2 lighting, FPS counter, and automatic Index brainrot hiding
-- Index hiding is automatically enabled with FPS MAX and restored when FPS MAX is OFF.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local enabled = false
local wideEnabled = false
local generation = 0
local worker
local baseWorker

local records = {}
local touched = {}
local connections = {}
local watchedProperties = {}
local watchedAnimators = {}
local stoppedTracks = {}
local cameraFovs = {}

local previousQuality
local renderingSettings
local previousMaterialOverride

local fpsButton
local wideButton
local basesButton
local namesButton
local statusLabel

-- AETHERION FPS BOOST integrado ao VENOM:
-- Level01, SmoothPlastic, MaterialVariant vazio, sem PBR/texturas/roupas,
-- sombras/reflexos/efeitos reduzidos, céu removido e animações pausadas.
-- As cores Color3 originais e as propriedades físicas dos objetos são preservadas.

-- CONFIGURAÇÃO DO MESSAGE 18 (nomes de pastas/campos podem variar conforme o mapa)
local BASE_CONFIG = {
    BASES_PATH = nil,
    BASE_ROOT_NAMES = {"Plots", "Bases", "Tycoons"},
    OWNER_FIELDS = {
        "Owner", "OwnerId", "OwnerUserId", "OwnerName",
        "Player", "PlayerName", "UserId"
    },
    MISSING_FIELD_MEANS_EMPTY = true,
    INCOME_MARKER = "/s",
    PASS_INTERVAL = 3
}

local hideEmptyBases = true
local brainrotsNamesOnly = true
local hiddenBases = {}
local hiddenBrainrots = {}
local baseTextCache = setmetatable({}, {__mode = "k"})
local basePassBusy = false

-- CONFIGURAÇÃO DO MESSAGE 2: ocultar apenas os visuais da Index durante FPS MAX
local INDEX_NAMES = {
    index = true,
    baseindex = true,
    brainrotindex = true,
    animalindex = true,
    indexdisplay = true,
    indexanimals = true,
    indexbrainrots = true
}
local hiddenIndexVisuals = setmetatable({}, {__mode = "k"})
local fpsGui
local fpsRenderConnection
local fpsConnections = {}

-- REGISTRAR E ALTERAR PROPRIEDADES PARA RESTAURAÇÃO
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

-- MANTER PROPRIEDADES DESATIVADAS ENQUANTO FPS MAX ESTIVER LIGADO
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

-- INDEX: normalização e identificação da árvore da Index (Message 2)
local function normalName(name)
    return string.lower(name):gsub("[%s_%-]", "")
end

local function underIndex(object)
    local node = object
    while node and node ~= game do
        if INDEX_NAMES[normalName(node.Name)] then
            return true
        end
        node = node.Parent
    end
    return false
end

local function hideIndexVisual(object)
    if not enabled then return end
    if not (object:IsA("BasePart") or object:IsA("ViewportFrame")
        or object:IsA("BillboardGui") or object:IsA("SurfaceGui")) then
        return
    end
    if not underIndex(object) then return end

    local property
    local value

    if object:IsA("BasePart") then
        property = "LocalTransparencyModifier"
        value = 1
    elseif object:IsA("ViewportFrame") then
        property = "Visible"
        value = false
    elseif object:IsA("BillboardGui") or object:IsA("SurfaceGui") then
        property = "Enabled"
        value = false
    end

    if not property then
        return
    end

    local saved = hiddenIndexVisuals[object]
    if not saved then
        saved = {}
        hiddenIndexVisuals[object] = saved
    end

    if saved[property] == nil then
        local ok, old = pcall(function() return object[property] end)
        if not ok then return end
        local record = {old = old, applied = value, writing = false}
        saved[property] = record
        local signalOk, connection = pcall(function()
            return object:GetPropertyChangedSignal(property):Connect(function()
                if not enabled or record.writing then return end
                record.writing = true
                pcall(function()
                    if object[property] ~= record.applied then
                        object[property] = record.applied
                    end
                end)
                record.writing = false
            end)
        end)
        if signalOk then record.connection = connection end
    end

    pcall(function() object[property] = value end)
end

local function restoreIndexVisuals()
    for object, properties in pairs(hiddenIndexVisuals) do
        for property, record in pairs(properties) do
            if record.connection then
                pcall(function() record.connection:Disconnect() end)
            end
            pcall(function()
                if object[property] == record.applied then
                    object[property] = record.old
                end
            end)
        end
    end
    table.clear(hiddenIndexVisuals)
end

local function isTrackedBrainrotObject(object)
    local node = object
    while node and node ~= Workspace do
        if node:IsA("Model") and hiddenBrainrots[node] then
            return true
        end
        node = node.Parent
    end
    return false
end

-- PARAR ANIMAÇÕES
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

-- MESSAGE 18: identificar o dono da base
local function resolveBasePath(path)
    local current = Workspace
    for part in string.gmatch(path, "[^%.]+") do
        current = current and current:FindFirstChild(part)
    end
    return current
end

local function getBaseRoot()
    if BASE_CONFIG.BASES_PATH then
        return resolveBasePath(BASE_CONFIG.BASES_PATH)
    end
    for _, name in ipairs(BASE_CONFIG.BASE_ROOT_NAMES) do
        local root = Workspace:FindFirstChild(name)
        if root then return root end
    end
    return nil
end

local function matchPlayer(value)
    local kind = typeof(value)
    if kind == "Instance" then
        if value:IsA("Player") then return value end
        return nil
    elseif kind == "number" then
        return Players:GetPlayerByUserId(value)
    elseif kind == "string" then
        for _, target in ipairs(Players:GetPlayers()) do
            if target.Name == value
                or target.DisplayName == value
                or tostring(target.UserId) == value then
                return target
            end
        end
    end
    return nil
end

local function isEmptyValue(value)
    return value == nil or value == "" or value == 0 or value == false
end

local function readOwnerFields(base)
    local found = false
    local values = {}
    for _, name in ipairs(BASE_CONFIG.OWNER_FIELDS) do
        local value = base:GetAttribute(name)
        local has = value ~= nil
        if not has then
            local child = base:FindFirstChild(name)
            if child and child:IsA("ValueBase") then
                value = child.Value
                has = true
            end
        end
        if has then
            found = true
            values[#values + 1] = value
        end
    end
    return found, values
end

local function textOwner(base)
    local cached = baseTextCache[base]
    if cached and os.clock() - cached.time < 10 then
        return cached.owner
    end

    local foundOwner
    local count = 0
    local playerList = Players:GetPlayers()
    for _, item in ipairs(base:GetDescendants()) do
        if item:IsA("TextLabel") then
            local value = item.Text or ""
            if value ~= "" then
                for _, target in ipairs(playerList) do
                    if (#target.Name >= 3 and string.find(value, target.Name, 1, true))
                        or (#target.DisplayName >= 3
                        and string.find(value, target.DisplayName, 1, true)) then
                        foundOwner = target
                        break
                    end
                end
            end
            if foundOwner then break end
            count += 1
            if count > 300 then break end
        end
    end

    baseTextCache[base] = {time = os.clock(), owner = foundOwner}
    return foundOwner
end

local function rawBaseState(base)
    local found, values = readOwnerFields(base)
    if found then
        local allEmpty = true
        for _, value in ipairs(values) do
            local owner = matchPlayer(value)
            if owner then return "owned", owner end
            if not isEmptyValue(value) then allEmpty = false end
        end
        if allEmpty then return "empty" end
        return "unmatched"
    end

    local owner = textOwner(base)
    if owner then return "owned", owner end
    return "nofield"
end

local function hideBase(base)
    if hiddenBases[base] or not base.Parent then return end
    hiddenBases[base] = base.Parent
    pcall(function() base.Parent = nil end)
end

local function showBase(base)
    local oldParent = hiddenBases[base]
    if not oldParent then return end
    hiddenBases[base] = nil
    pcall(function() base.Parent = oldParent end)
end

local function restoreAllBases()
    local list = {}
    for base in pairs(hiddenBases) do
        list[#list + 1] = base
    end
    for _, base in ipairs(list) do showBase(base) end
end

-- MESSAGE 18: ocultar o modelo do Brainrot sem ocultar as placas com o nome
local function hideBrainrotPart(record, item)
    if item:IsA("BasePart") then
        if not record.parts[item] then
            record.parts[item] = {transparency = item.Transparency, castShadow = item.CastShadow}
            pcall(function()
                item.Transparency = 1
                item.CastShadow = false
            end)
        end
    elseif item:IsA("Decal") or item:IsA("Texture") then
        if not record.decals[item] then
            record.decals[item] = item.Transparency
            pcall(function() item.Transparency = 1 end)
        end
    end
end

local function hideBrainrotModel(model)
    if hiddenBrainrots[model] then return end
    local record = {parts = {}, decals = {}}
    hiddenBrainrots[model] = record

    record.connection = model.DescendantAdded:Connect(function(item)
        if enabled and brainrotsNamesOnly and hiddenBrainrots[model] == record then
            hideBrainrotPart(record, item)
        end
    end)

    for _, item in ipairs(model:GetDescendants()) do
        hideBrainrotPart(record, item)
    end
end

local function restoreBrainrotModel(model)
    local record = hiddenBrainrots[model]
    if not record then return end
    hiddenBrainrots[model] = nil
    if record.connection then record.connection:Disconnect() end

    for part, old in pairs(record.parts) do
        pcall(function()
            part.Transparency = old.transparency
            part.CastShadow = old.castShadow
        end)
    end
    for decal, oldTransparency in pairs(record.decals) do
        pcall(function() decal.Transparency = oldTransparency end)
    end
end

local function restoreAllBrainrots()
    local list = {}
    for model in pairs(hiddenBrainrots) do list[#list + 1] = model end
    for _, model in ipairs(list) do restoreBrainrotModel(model) end
end

local function nearestModel(item, stopAt)
    local node = item.Parent
    while node and node ~= stopAt and node ~= Workspace do
        if node:IsA("Model") then return node end
        node = node.Parent
    end
    return nil
end

local function isBrainrotCandidateObject(object)
    local model = nearestModel(object, nil)
    if not model then return false end
    if Players:GetPlayerFromCharacter(model) or Players:FindFirstChild(model.Name) then
        return false
    end
    if model:FindFirstChildWhichIsA("Humanoid", true) ~= nil
        or model:FindFirstChildWhichIsA("Animator", true) ~= nil
        or model:FindFirstChildWhichIsA("AnimationController", true) ~= nil then
        return true
    end

    -- Também reconhece o marcador de renda do Message 18 ($/s) quando não há rig.
    local label
    if object:IsA("TextLabel") then
        label = object
    elseif object:IsA("BillboardGui") then
        label = object:FindFirstChildWhichIsA("TextLabel", true)
    end
    return label ~= nil
        and label:FindFirstAncestorWhichIsA("BillboardGui") ~= nil
        and string.find(label.Text or "", BASE_CONFIG.INCOME_MARKER, 1, true) ~= nil
end

local function insidePlayerCharacter(item)
    local node = item
    while node and node ~= Workspace do
        if node:IsA("Model") and (Players:GetPlayerFromCharacter(node) or Players:FindFirstChild(node.Name)) then
            return true
        end
        node = node.Parent
    end
    return false
end

local function claimBrainrotMarker(marker)
    if not (enabled and brainrotsNamesOnly) then return end
    local model = nearestModel(marker, nil)
    if not model or hiddenBrainrots[model] then return end
    if not model:IsDescendantOf(Workspace) or insidePlayerCharacter(model) then return end
    hideBrainrotModel(model)
end

local function processBaseBrainrots(base, myGeneration)
    local candidates = {}
    local count = 0

    for _, item in ipairs(base:GetDescendants()) do
        if generation ~= myGeneration then return end
        local marker = false

        if item:IsA("Animator") or item:IsA("Humanoid") or item:IsA("AnimationController") then
            marker = true
        elseif item:IsA("TextLabel")
            and BASE_CONFIG.INCOME_MARKER
            and string.find(item.Text or "", BASE_CONFIG.INCOME_MARKER, 1, true)
            and item:FindFirstAncestorWhichIsA("BillboardGui") then
            marker = true
        end

        if marker then
            local model = nearestModel(item, base)
            if model and not insidePlayerCharacter(model) then
                candidates[model] = true
            end
        end

        count += 1
        if count % 400 == 0 then task.wait() end
    end

    local nested = {}
    for model in pairs(candidates) do
        local ancestor = model.Parent
        while ancestor and ancestor ~= base do
            if candidates[ancestor] then nested[ancestor] = true end
            ancestor = ancestor.Parent
        end
    end

    for model in pairs(candidates) do
        if generation ~= myGeneration then return end
        if not nested[model] and model:IsDescendantOf(base) then
            hideBrainrotModel(model)
        end
    end
end

local function runBaseFeatures(myGeneration)
    if basePassBusy then return end
    basePassBusy = true

    local ok, err = pcall(function()
        local bases = {}
        local root = getBaseRoot()
        if root then
            for _, child in ipairs(root:GetChildren()) do
                if child:IsA("Model") or child:IsA("Folder") then
                    bases[#bases + 1] = child
                end
            end
        end

        for base in pairs(hiddenBases) do
            bases[#bases + 1] = base
        end

        local states = {}
        local validated = false
        local myBase
        for _, base in ipairs(bases) do
            local state, owner = rawBaseState(base)
            states[base] = state
            if state == "owned" then
                validated = true
                if owner == player then myBase = base end
            end
        end

        for _, base in ipairs(bases) do
            if generation ~= myGeneration then return end
            local empty = states[base] == "empty"
                or (states[base] == "nofield" and myBase ~= nil and BASE_CONFIG.MISSING_FIELD_MEANS_EMPTY)

            if hideEmptyBases and validated and empty and base ~= myBase then
                hideBase(base)
            elseif hiddenBases[base] then
                showBase(base)
            end
        end

        if brainrotsNamesOnly then
            for _, base in ipairs(bases) do
                if generation ~= myGeneration then return end
                if not hiddenBases[base] and base.Parent then
                    processBaseBrainrots(base, myGeneration)
                end
            end
        else
            restoreAllBrainrots()
        end

        local stale = {}
        for model in pairs(hiddenBrainrots) do
            if not model:IsDescendantOf(Workspace) then
                stale[#stale + 1] = model
            end
        end
        for _, model in ipairs(stale) do restoreBrainrotModel(model) end
    end)

    basePassBusy = false
    if not ok then
        warn("[VENOM] Erro nas funções de bases/brainrots: " .. tostring(err))
    end
end

local function setBaseFeature(which, value)
    if which == "hideEmpty" then
        hideEmptyBases = value
        if not value then restoreAllBases() end
    elseif which == "namesOnly" then
        brainrotsNamesOnly = value
        if not value then restoreAllBrainrots() end
    end
    if enabled then task.spawn(runBaseFeatures, generation) end
end

-- APLICAR OTIMIZAÇÃO
local function apply(object)
    if not enabled then return end

    -- Index do Message 2: executa automaticamente enquanto FPS MAX estiver ligado.
    hideIndexVisual(object)

    -- REMOVER NOMES/PLACAS, mas preservar as placas dos Brainrots em Names Only
    -- e preservar os textos/botões da própria Index.
    local isNameObject = object:IsA("BillboardGui") or object:IsA("SurfaceGui")
        or object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox")
        or object:IsA("Decal") or object:IsA("Texture") or object:IsA("SurfaceAppearance")
    local preserveBrainrotName = isNameObject and brainrotsNamesOnly
        and (isTrackedBrainrotObject(object) or isBrainrotCandidateObject(object))
    local preserveIndexText = isNameObject and underIndex(object)

    if object:IsA("BillboardGui") or object:IsA("SurfaceGui") then
        if not preserveIndexText and not preserveBrainrotName then
            enforce(object, "Enabled", false)
        end
    elseif object:IsA("TextLabel") or object:IsA("TextButton") or object:IsA("TextBox") then
        if not preserveIndexText and not preserveBrainrotName then
            enforce(object, "Visible", false)
        end
    elseif object:IsA("Humanoid") then
        if not (brainrotsNamesOnly and isBrainrotCandidateObject(object)) then
            pcall(function()
                change(object, "DisplayDistanceType", Enum.HumanoidDisplayDistanceType.None)
                change(object, "NameDisplayDistance", 0)
                change(object, "HealthDisplayDistance", 0)
            end)
        end
        claimBrainrotMarker(object)

    -- VISUAL DO MESSAGE 2:
    -- preserva Color original; usa SmoothPlastic e reduz sombras/reflexos.
    elseif object:IsA("BasePart") and not object:IsA("Terrain") then
        -- Aetherion FPS: preserva propriedades físicas antes de mudar o material visual.
        if object.Material ~= Enum.Material.SmoothPlastic then
            change(object, "CustomPhysicalProperties", object.CurrentPhysicalProperties)
            change(object, "Material", Enum.Material.SmoothPlastic)
        end
        enforce(object, "MaterialVariant", "")
        change(object, "Reflectance", 0)
        change(object, "CastShadow", false)

        -- Aetherion FPS: remove a textura dos MeshParts.
        if object:IsA("MeshPart") then
            enforce(object, "TextureID", "")
        end

    elseif object:IsA("SpecialMesh") then
        enforce(object, "TextureId", "")
    elseif object:IsA("FileMesh") then
        enforce(object, "TextureId", "")
    elseif object:IsA("SurfaceAppearance") then
        -- Aetherion FPS: remove mapas PBR que podem sobrepor a textura do MeshPart.
        change(object, "Parent", nil)
    elseif object:IsA("Decal") or object:IsA("Texture") then
        if not isTrackedBrainrotObject(object) then
            change(object, "Parent", nil)
        end
    elseif object:IsA("Shirt") then
        enforce(object, "ShirtTemplate", "")
    elseif object:IsA("Pants") then
        enforce(object, "PantsTemplate", "")
    elseif object:IsA("ShirtGraphic") then
        enforce(object, "Graphic", "")

    -- REMOVER EFEITOS
    elseif object:IsA("ParticleEmitter") or object:IsA("Trail") or object:IsA("Beam")
        or object:IsA("Smoke") or object:IsA("Fire") or object:IsA("Sparkles")
        or object:IsA("Light") or object:IsA("PostEffect") or object:IsA("Highlight") then
        enforce(object, "Enabled", false)
        if object:IsA("ParticleEmitter") then
            pcall(object.Clear, object)
        end
    elseif object:IsA("Explosion") then
        enforce(object, "Visible", false)
    elseif object:IsA("Clouds") or object:IsA("Atmosphere") or object:IsA("Sky") then
        -- Aetherion FPS: remove céu/atmosfera/nuvens; restaura ao desligar.
        change(object, "Parent", nil)

    -- REMOVER ANIMAÇÕES
    elseif object:IsA("Animator") then
        claimBrainrotMarker(object)
        if not watchedAnimators[object] then
            watchedAnimators[object] = true
            local version = generation
            table.insert(connections, object.AnimationPlayed:Connect(function(track)
                if generation == version then stopTrack(track, object) end
            end))
            local ok, tracks = pcall(object.GetPlayingAnimationTracks, object)
            if ok then
                for _, track in ipairs(tracks) do stopTrack(track, object) end
            end
        end
    elseif object:IsA("AnimationController") then
        claimBrainrotMarker(object)
    end
end

-- RESTAURAR CONFIGURAÇÕES
local function restore()
    disconnectAll()
    restoreAllBases()
    restoreAllBrainrots()
    restoreIndexVisuals()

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
            if not snapshot.animator:IsDescendantOf(Workspace) or snapshot.track.IsPlaying then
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
            if MaterialService:GetBaseMaterialOverride(Enum.Material.SmoothPlastic) == "" then
                MaterialService:SetBaseMaterialOverride(
                    Enum.Material.SmoothPlastic,
                    previousMaterialOverride
                )
            end
        end)
    end
    previousMaterialOverride = nil
end

-- FPS MAX + ILUMINAÇÃO EXATA DO MESSAGE 2 (SEM NOITE ROXA)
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
    if baseWorker then
        pcall(task.cancel, baseWorker)
        baseWorker = nil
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

    -- Estas são as mesmas propriedades de iluminação do Message 2.
    -- ClockTime, Brightness, Ambient e OutdoorAmbient ficam intactos: sem noite roxa.
    enforce(Lighting, "GlobalShadows", false)
    enforce(Lighting, "FogStart", 1000000000)
    enforce(Lighting, "FogEnd", 1000000000)
    enforce(Lighting, "ShadowSoftness", 0)
    enforce(Lighting, "EnvironmentDiffuseScale", 0)
    enforce(Lighting, "EnvironmentSpecularScale", 0)

    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        change(terrain, "WaterWaveSize", 0)
        change(terrain, "WaterWaveSpeed", 0)
        change(terrain, "WaterReflectance", 0)
        change(terrain, "WaterTransparency", 0)
        change(terrain, "Decoration", false)
    end

    -- QUALIDADE GRÁFICA MÍNIMA
    local qualityOk, rendering = pcall(function() return settings().Rendering end)
    if qualityOk then
        local ok = pcall(function()
            previousQuality = rendering.QualityLevel
            rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
        if ok then renderingSettings = rendering end
    end

    -- Aetherion FPS: remove o override de material base durante o boost.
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

    -- OBJETOS NOVOS: mundo, iluminação e Index da interface
    table.insert(connections, Workspace.DescendantAdded:Connect(function(object)
        if enabled then
            task.defer(function()
                if not enabled then return end
                hideIndexVisual(object)
                apply(object)
            end)
        end
    end))

    table.insert(connections, Lighting.DescendantAdded:Connect(function(object)
        if enabled then task.defer(apply, object) end
    end))

    table.insert(connections, playerGui.DescendantAdded:Connect(function(object)
        if enabled then task.defer(hideIndexVisual, object) end
    end))

    -- A Index que já existe também é ocultada ao ligar FPS MAX.
    for _, object in ipairs(Workspace:GetDescendants()) do
        hideIndexVisual(object)
    end
    for _, object in ipairs(playerGui:GetDescendants()) do
        hideIndexVisual(object)
    end

    fpsButton.Text = "FPS MAX: ON"
    statusLabel.Text = "OTIMIZANDO..."

    -- PROCESSAR OBJETOS EM LOTES
    worker = task.spawn(function()
        local objects = Workspace:GetDescendants()
        for _, object in ipairs(Lighting:GetDescendants()) do
            table.insert(objects, object)
        end
        for index, object in ipairs(objects) do
            if not enabled or generation ~= version then return end
            pcall(apply, object)
            if index % 180 == 0 then task.wait() end
        end
        if enabled and generation == version then
            worker = nil
            statusLabel.Text = "OTIMIZACAO CONCLUIDA"
        end
    end)

    -- MESSAGE 18: Hide Empty Bases + Brainrots Names Only também executam no FPS MAX.
    baseWorker = task.spawn(function()
        while enabled and generation == version do
            runBaseFeatures(version)
            task.wait(BASE_CONFIG.PASS_INTERVAL)
        end
    end)
end

-- TELA LARGA
local function setWide(value)
    wideEnabled = value
    if value then
        local camera = Workspace.CurrentCamera
        if camera then
            if cameraFovs[camera] == nil then cameraFovs[camera] = camera.FieldOfView end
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

local cameraConnection = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
    if wideEnabled then
        task.defer(function()
            local camera = Workspace.CurrentCamera
            if camera then
                if cameraFovs[camera] == nil then cameraFovs[camera] = camera.FieldOfView end
                camera.FieldOfView = 120
            end
        end)
    end
end)

-- FPS COUNTER DO MESSAGE 2 (visível mesmo com FPS MAX desligado)
local function connectFPS(signal, callback)
    local connection = signal:Connect(callback)
    table.insert(fpsConnections, connection)
    return connection
end

do
    local oldCounter = playerGui:FindFirstChild("VENOM_FPS_COUNTER")
    if oldCounter then oldCounter:Destroy() end

    fpsGui = Instance.new("ScreenGui")
    fpsGui.Name = "VENOM_FPS_COUNTER"
    fpsGui.ResetOnSpawn = false
    fpsGui.DisplayOrder = 10000
    fpsGui.Parent = playerGui

    local area = Instance.new("Frame")
    area.Size = UDim2.fromScale(1, 1)
    area.BackgroundTransparency = 1
    area.Parent = fpsGui

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromOffset(126, 36)
    label.Position = UDim2.new(1, -138, 0, 12)
    label.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
    label.BackgroundTransparency = 0.15
    label.TextColor3 = Color3.fromRGB(120, 255, 160)
    label.Font = Enum.Font.GothamBold
    label.TextSize = 18
    label.Text = "FPS: ..."
    label.Active = true
    label.Parent = area
    Instance.new("UICorner", label).CornerRadius = UDim.new(0, 8)

    local dragging, dragOrigin, initialPosition
    local function placeLabel(x, y)
        label.Position = UDim2.fromOffset(
            math.clamp(x, 0, math.max(0, area.AbsoluteSize.X - label.AbsoluteSize.X)),
            math.clamp(y, 0, math.max(0, area.AbsoluteSize.Y - label.AbsoluteSize.Y))
        )
    end

    connectFPS(label.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            dragging = input
            dragOrigin = input.Position
            initialPosition = label.AbsolutePosition - area.AbsolutePosition
        end
    end)

    connectFPS(UserInputService.InputChanged, function(input)
        if dragging and (
            input == dragging
            or (dragging.UserInputType == Enum.UserInputType.MouseButton1
                and input.UserInputType == Enum.UserInputType.MouseMovement)
        ) then
            local delta = input.Position - dragOrigin
            placeLabel(initialPosition.X + delta.X, initialPosition.Y + delta.Y)
        end
    end)

    connectFPS(UserInputService.InputEnded, function(input)
        if input == dragging then dragging = nil end
    end)

    local frames = 0
    local elapsed = 0
    fpsRenderConnection = connectFPS(RunService.RenderStepped, function(deltaTime)
        frames += 1
        elapsed += deltaTime
        if elapsed >= 0.5 then
            label.Text = string.format("FPS: %d", math.floor(frames / elapsed + 0.5))
            frames = 0
            elapsed = 0
        end
    end)
end

-- INTERFACE VENOM
local parent
pcall(function() parent = gethui() end)
if not parent then parent = playerGui end

local oldGui = parent:FindFirstChild("VENOM_OPTIMIZER")
if oldGui then oldGui:Destroy() end

local gui = Instance.new("ScreenGui")
gui.Name = "VENOM_OPTIMIZER"
gui.ResetOnSpawn = false
gui.DisplayOrder = 999
gui.Parent = parent

local frame = Instance.new("Frame")
frame.Name = "Main"
frame.Size = UDim2.fromOffset(235, 220)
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

-- CABEÇALHO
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
    button.Size = UDim2.new(1, -20, 0, 34)
    button.Position = UDim2.fromOffset(10, y)
    button.BackgroundColor3 = Color3.fromRGB(38, 38, 38)
    button.TextColor3 = Color3.new(1, 1, 1)
    button.Text = text
    button.TextSize = 12
    button.Font = Enum.Font.GothamBold
    button.BorderSizePixel = 0
    button.Parent = content
    Instance.new("UICorner", button).CornerRadius = UDim.new(0, 8)
    return button
end

fpsButton = makeButton("FPS MAX: OFF", 0)
wideButton = makeButton("TELA LARGA: OFF", 39)
basesButton = makeButton("HIDE EMPTY BASES: ON", 78)
namesButton = makeButton("BRAINROTS: NAMES ONLY: ON", 117)

statusLabel = Instance.new("TextLabel")
statusLabel.Size = UDim2.new(1, -12, 0, 20)
statusLabel.Position = UDim2.fromOffset(6, 158)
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
    frame.Size = minimized and UDim2.fromOffset(150, 36) or UDim2.fromOffset(235, 220)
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
    if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
        local delta = input.Position - dragStart
        frame.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end)

-- BOTÕES
fpsButton.Activated:Connect(function()
    setFPS(not enabled)
end)

wideButton.Activated:Connect(function()
    setWide(not wideEnabled)
end)

basesButton.Activated:Connect(function()
    hideEmptyBases = not hideEmptyBases
    basesButton.Text = "HIDE EMPTY BASES: " .. (hideEmptyBases and "ON" or "OFF")
    setBaseFeature("hideEmpty", hideEmptyBases)
end)

namesButton.Activated:Connect(function()
    brainrotsNamesOnly = not brainrotsNamesOnly
    namesButton.Text = "BRAINROTS: NAMES ONLY: " .. (brainrotsNamesOnly and "ON" or "OFF")
    setBaseFeature("namesOnly", brainrotsNamesOnly)
end)

-- ENCERRAMENTO
local cleaning = false
gui.Destroying:Connect(function()
    if cleaning then return end
    cleaning = true
    enabled = false
    generation += 1

    if worker then
        pcall(task.cancel, worker)
        worker = nil
    end
    if baseWorker then
        pcall(task.cancel, baseWorker)
        baseWorker = nil
    end

    pcall(function()
        cameraConnection:Disconnect()
        dragConnection:Disconnect()
        for _, connection in ipairs(fpsConnections) do
            pcall(function() connection:Disconnect() end)
        end
        table.clear(fpsConnections)
        fpsRenderConnection = nil
    end)

    restore()

    for camera, oldFov in pairs(cameraFovs) do
        pcall(function() camera.FieldOfView = oldFov end)
    end
    table.clear(cameraFovs)

    if fpsGui and fpsGui.Parent then
        fpsGui:Destroy()
    end
end)
