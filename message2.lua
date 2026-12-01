-- MZX Optimizer: max FPS, low CPU/GPU/memory for Steal a Brainrot. Looks are sacrificed on purpose.
-- No hooks, no metatable tricks, movable FPS UI: it turns things off, keeps them off as they stream in, and puts them back
-- off when the game or the Roblox menu turns them on again. Running it again cleans up the previous copy first.

if getgenv().MZXOptimizer then pcall(getgenv().MZXOptimizer) end

-- from auto-execute this runs before the game has loaded: the engine settings and the stripping start right away, so
-- the loading screen itself is lighter and the map is stripped as it streams in instead of in one go after it loads;
-- only the parts that need the loaded game (your PlayerGui, the game's controllers) wait for it further down
local Players = game:GetService("Players")
while not Players.LocalPlayer do Players:GetPropertyChangedSignal("LocalPlayer"):Wait() end

local CONFIG = {
	FpsCap = 999, -- your monitor's Hz instead = less heat and CPU, same smoothness on screen
	StopAnimations = true, -- freeze other players' and brainrots' animations (big CPU win with full bases)
	StripTextures = true, -- decals, clothing, mesh textures
	-- event decorations (workspace.Events, Haunted Base: ~1,500 parts, more than all the bases together) are hidden on
	-- your screen only (LocalTransparencyModifier; they still exist and collide for the server): +5-7% FPS over 3
	-- interleaved runs. Event items you'd have to spot are hidden too, so set false during an event hunt.
	HideEvents = true,
	HideIndexBrainrots = true,
	ShowFPS = true,
	BillboardDistance = 60, -- name/price tags above brainrots only draw this close
	SettleEvery = 10, -- seconds between passes that freeze resting event decorations (physics)
	FrameBudget = 0.6, -- milliseconds of stripping per frame: while the map streams in on join the work is spread over
	-- frames instead of a fixed 600 objects a frame, which made single frames long (changing a part's Material is heavy)
}

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local LP = Players.LocalPlayer
local Terrain = workspace:FindFirstChildOfClass("Terrain")
local Render = settings().Rendering

local conns, alive = {}, true
local function On(sig, f) local c = sig:Connect(f) conns[#conns + 1] = c return c end
-- set a property and put it back whenever anything else changes it
local function Pin(obj, prop, value)
	obj[prop] = value
	On(obj:GetPropertyChangedSignal(prop), function()
		if obj[prop] ~= value then obj[prop] = value end
	end)
end

-- engine ------------------------------------------------------------------------------------------
-- the real render quality: the Roblox menu resets it to your saved graphics slider, and settings() fires no
-- change signals, so it's re-checked every second. Your saved slider is never touched (other games keep it).
if setfpscap then pcall(setfpscap, CONFIG.FpsCap) end
-- FFlags that measured faster in A/B tests on this game (Roblox can refresh flags mid-session, so they're re-checked):
--   DFIntDebugFRMQualityLevelOverride 1: ~+7% FPS (358 -> 384 avg, interleaved runs)
--   DFIntRakNetLoopMs 1: the network thread slept 10ms per loop; ~3ms lower ping (115.6 -> 112.8 avg)
--   DFFlagDebugPauseVoxelizer true: lighting stops recomputing as things move; +2.4% FPS (362 -> 371, higher in 3/3)
--   FFlagDebugSkyGray true: a flat grey sky instead of the skybox; +1.6% FPS (406 -> 412, higher in 3/3)
--   DFIntDataSenderRate 120 (was 60): your actions (buys, codes, collects) leave twice as often, so the wait before
--     one goes out drops from up to 16.7ms to 8.3ms. Ping itself is unchanged; connection stayed stable.
--   DFIntS2PhysicsSenderRate 30 (was 15): the server gets your character's position twice as often (up to 67ms ->
--     33ms behind). Upload stays tiny (under 6 KB/s).
local FLAGS = {
	DFIntDebugFRMQualityLevelOverride = "1", DFIntRakNetLoopMs = "1",
	DFFlagDebugPauseVoxelizer = "true", FFlagDebugSkyGray = "true",
	DFIntDataSenderRate = "120", DFIntS2PhysicsSenderRate = "30",
}
task.spawn(function()
	while alive do
		if Render.QualityLevel ~= Enum.QualityLevel.Level01 then Render.QualityLevel = Enum.QualityLevel.Level01 end
		if Render.MeshPartDetailLevel ~= Enum.MeshPartDetailLevel.Level04 then Render.MeshPartDetailLevel = Enum.MeshPartDetailLevel.Level04 end
		if setfflag then
			for name, value in FLAGS do
				pcall(function()
                    if not getfflag or tostring(getfflag(name)) ~= value then setfflag(name, value) end
                end)
			end
		end
		task.wait(1)
	end
end)
pcall(sethiddenproperty, Lighting, "Technology", Enum.Technology.Compatibility)
pcall(sethiddenproperty, workspace, "InterpolationThrottling", Enum.InterpolationThrottlingMode.Enabled)

-- lighting: no shadows, no fog, no environment reflections
for prop, value in {
	GlobalShadows = false, FogStart = 1e9, FogEnd = 1e9, ShadowSoftness = 0,
	EnvironmentDiffuseScale = 0, EnvironmentSpecularScale = 0,
} do
	Pin(Lighting, prop, value)
end

if Terrain then
	Terrain.WaterWaveSize, Terrain.WaterWaveSpeed, Terrain.WaterReflectance, Terrain.WaterTransparency = 0, 0, 0, 0
	pcall(sethiddenproperty, Terrain, "Decoration", false)
end

-- per-instance stripping ----------------------------------------------------------------------------
local EFFECTS = { ParticleEmitter = true, Trail = true, Beam = true, Smoke = true, Fire = true, Sparkles = true, Highlight = true, PointLight = true, SpotLight = true, SurfaceLight = true }
local NO_LIFE = NumberRange.new(0)
local DESTROY = { Atmosphere = true, Clouds = true, Sky = true }
-- SurfaceAppearance is left alone: the game moves destroyed ones back into a folder and every attempt printed a
-- "Parent property is locked" error to the console (which the anticheat reads); the GPU isn't the bottleneck anyway
local DESTROY_TEXTURE = { Decal = true, Texture = true, Shirt = true, Pants = true, ShirtGraphic = true }

-- Exact container names: extend these if the game changes its hierarchy.
local EVENT_NAMES = { events = true, event = true, eventdecorations = true, hauntedbase = true }
local INDEX_NAMES = { index = true, baseindex = true, brainrotindex = true, animalindex = true, indexdisplay = true, indexanimals = true, indexbrainrots = true }
local function NormalName(name)
    return string.lower(name):gsub("[%s_%-]", "")
end
local function UnderNamed(o, names)
    local node = o
    while node and node ~= game do
        if names[NormalName(node.Name)] then return true end
        node = node.Parent
    end
    return false
end
local function InEvents(o)
    return o:IsDescendantOf(workspace) and UnderNamed(o, EVENT_NAMES)
end
local hiddenVisuals = setmetatable({}, { __mode = "k" })
local function HideProperty(o, prop, value)
    local saved = hiddenVisuals[o]
    if not saved then saved = {}; hiddenVisuals[o] = saved end
    if saved[prop] == nil then saved[prop] = o[prop] end
    if o[prop] ~= value then o[prop] = value end
end
local function HideRequested(o)
    local event = CONFIG.HideEvents and UnderNamed(o, EVENT_NAMES)
    local index = CONFIG.HideIndexBrainrots and UnderNamed(o, INDEX_NAMES)
    if not event and not index then return end
    if o:IsA("BasePart") then
        HideProperty(o, "LocalTransparencyModifier", 1)
    elseif o:IsA("ViewportFrame") then
        -- Keep index buttons, names and completion progress usable.
        HideProperty(o, "Visible", false)
    elseif o:IsA("BillboardGui") or o:IsA("SurfaceGui") then
        HideProperty(o, "Enabled", false)
    elseif event and o:IsA("LayerCollector") then
        HideProperty(o, "Enabled", false)
    elseif event and o:IsA("GuiObject") then
        HideProperty(o, "Visible", false)
    end
end

-- loose (unanchored) event parts, noted when they first appear; Settle only ever looks at these
local loose = {}

local function IsMine(o)
	local char = LP.Character
	return char ~= nil and o:IsDescendantOf(char)
end

local function Freeze(animator)
	for _, track in animator:GetPlayingAnimationTracks() do track:Stop(0) end
	-- Disconnect when this optimizer is replaced or unloaded.
	On(animator.AnimationPlayed, function(track) if alive then track:Stop(0) end end)
end

local function Strip(o)
	HideRequested(o)
	local class = o.ClassName
	if o:IsA("BasePart") then
		-- only real changes are written: every write costs, even an unchanged one
		if o.CastShadow then o.CastShadow = false end
		if o.Reflectance ~= 0 then o.Reflectance = 0 end
		if o.Material ~= Enum.Material.SmoothPlastic then o.Material = Enum.Material.SmoothPlastic end
		-- see-through parts can't be batched and cost a draw call each: fully hidden ones aren't drawn at all
		if o.Transparency > 0 and o.Transparency < 1 and not IsMine(o) then o.Transparency = 1 end
		local inEvents = InEvents(o)
		if CONFIG.HideEvents and inEvents then HideProperty(o, "LocalTransparencyModifier", 1) end
		if inEvents and not o.Anchored then loose[o] = true end
		if CONFIG.StripTextures and class == "MeshPart" and o.TextureID ~= "" then pcall(function() o.TextureID = "" end) end
	elseif class == "ParticleEmitter" then
		-- the game fires its VFX (the fire on brainrots) with :Emit(), which ignores Enabled: particles that live 0s
		-- are never drawn
		o.Enabled = false
		o.Rate = 0
		o.Lifetime = NO_LIFE
	elseif EFFECTS[class] then
		o.Enabled = false
	elseif o:IsA("PostEffect") then
		o.Enabled = false
	elseif class == "Explosion" then
		o.Visible = false
	elseif DESTROY[class] then
		o:Destroy()
	elseif CONFIG.StripTextures and DESTROY_TEXTURE[class] and not IsMine(o) then
		o:Destroy()
	elseif CONFIG.StripTextures and class == "SpecialMesh" and o.TextureId ~= "" then
		o.TextureId = ""
	elseif class == "BillboardGui" then
		if o.MaxDistance == 0 or o.MaxDistance > CONFIG.BillboardDistance then o.MaxDistance = CONFIG.BillboardDistance end
	elseif CONFIG.StopAnimations and class == "Animator" and not IsMine(o) then
		Freeze(o)
	end
end

-- queue: everything that exists now plus everything that streams in later, drained a slice per frame
local queue, head, tail = {}, 1, 0
local hideQueue, hideHead, hideTail = {}, 1, 0
local function Push(o)
	-- effects are switched off the moment they appear (before the game can play them); the rest waits its turn
	if EFFECTS[o.ClassName] then
		pcall(Strip, o)
		return
	end
	tail += 1
	queue[tail] = o
end
for _, root in { workspace, Lighting } do
	for _, o in root:GetDescendants() do Push(o) end
	On(root.DescendantAdded, Push)
end

On(RunService.Heartbeat, function()
	local stop = os.clock() + CONFIG.FrameBudget / 1000
	while head <= tail and os.clock() < stop do
		local o = queue[head]
		queue[head] = nil
		head += 1
		if o.Parent then pcall(Strip, o) end
	end
	if head > tail then head, tail = 1, 0 end
    while hideHead <= hideTail and os.clock() < stop do
        local o = hideQueue[hideHead]
        hideQueue[hideHead] = nil
        hideHead += 1
        if o.Parent then pcall(HideRequested, o) end
    end
    if hideHead > hideTail then hideHead, hideTail = 1, 0 end
end)

if not game:IsLoaded() then game.Loaded:Wait() end
local PlayerGui = LP:WaitForChild("PlayerGui")

-- Include index previews and event overlays that appear after joining.
On(PlayerGui.DescendantAdded, function(o) pcall(HideRequested, o) end)
for _, o in PlayerGui:GetDescendants() do pcall(HideRequested, o) end
-- Revisit streamed/reparented objects through the existing per-frame budget.
task.spawn(function()
    while alive do
        task.wait(3)
        if not alive then break end
        if hideHead <= hideTail then continue end
        for _, root in { workspace, PlayerGui } do
            for _, o in root:GetDescendants() do
                if o:IsA("BasePart") or o:IsA("GuiObject") or o:IsA("LayerCollector") then
                    hideTail += 1
                    hideQueue[hideTail] = o
                end
            end
        end
    end
end)

local fpsGui
if CONFIG.ShowFPS then
    local UIS = game:GetService("UserInputService")
    fpsGui = Instance.new("ScreenGui")
    fpsGui.Name = "MZX_FPS"
    fpsGui.ResetOnSpawn = false
    fpsGui.DisplayOrder = 10000
    fpsGui.Parent = PlayerGui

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
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = label

    local drag, origin, initial
    local function Place(x, y)
        label.Position = UDim2.fromOffset(
            math.clamp(x, 0, math.max(0, area.AbsoluteSize.X - label.AbsoluteSize.X)),
            math.clamp(y, 0, math.max(0, area.AbsoluteSize.Y - label.AbsoluteSize.Y)))
    end
    On(label.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            drag = input
            origin = input.Position
            initial = label.AbsolutePosition - area.AbsolutePosition
        end
    end)
    On(UIS.InputChanged, function(input)
        if drag and (input == drag or (drag.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
            local delta = input.Position - origin
            Place(initial.X + delta.X, initial.Y + delta.Y)
        end
    end)
    On(UIS.InputEnded, function(input)
        if input == drag then drag = nil end
    end)
    On(area:GetPropertyChangedSignal("AbsoluteSize"), function()
        local pos = label.AbsolutePosition - area.AbsolutePosition
        Place(pos.X, pos.Y)
    end)
    local frames, elapsed = 0, 0
    On(RunService.RenderStepped, function(dt)
        frames += 1
        elapsed += dt
        if elapsed >= 0.5 then
            label.Text = string.format("FPS: %d", math.floor(frames / elapsed + 0.5))
            frames, elapsed = 0, 0
        end
    end)
end

-- the game's own per-frame visual loops: switched off (what they animate just stops moving), re-checked every 10s
-- since events start their own, switched back on when the optimizer is unloaded. Measured on Volt:
--   Packages.Gradients (rainbow/gold UI text and frames, PreRender, up to 1ms a frame): +7% FPS (329 -> 353)
--   the rest of the list (rainbow mutations, Eclipse/Phantom/Hacker/event visuals, spin wheels, portal, scrolling
--   textures, boost beams, UI animations, hover tooltip, camera shake): +17% FPS (317 -> 371 avg over 3 interleaved
--   runs; Heartbeat script time 1.16 -> 1.12ms, the rest is render work they trigger)
--   Datas.Items (item highlight hue cycling), BaseIndexController (index display sway), SharedEventUtils (moves the
--   event parts, which HideEvents hides anyway): about +2%, read from their code to be purely visual
-- Left running on purpose, also read from their code: Packages.Timer (46 one-second timers: pad cash counters, lock
-- timers, shops, merchants; switching them off broke those), Shared.Snapshot (smooths server-moved things like the
-- runway brainrots), Spr and Moonlite (all UI and animation movement; menus would freeze half-open), the drops
-- (claiming), Satchel (backpack), Analytics (talks to the server) and the anticheat.
local VISUAL_LOOPS = {
	["Packages.Gradients"] = true,
	["Controllers.RainbowController"] = true, ["Controllers.RainbowController.SyncAnimators"] = true,
	["Shared.EclipseOrbitAnimation"] = true, ["Packages.EmitModule.effects.camera_shake"] = true,
	["Client.PhantomSequence"] = true, ["Controllers.EclipseEventController.EclipseSpinWheel"] = true,
	["Controllers.HackerEventController.HackerSpinWheel"] = true, ["Controllers.HoverInfoController"] = true,
	["Controllers.ItemController.SummerSoakerController"] = true, ["UI.UIAnimations"] = true,
	["Workspace.TradePlazaPortal.Portal.PortalScript"] = true, ["Client.Observers.ScrollingTextureObserver"] = true,
	["Client.Observers.WaveriderBoostBeamsObserver"] = true, ["Controllers.EventController.Events.Money Money Puggy"] = true,
	["Controllers.EventController.Events.Eggrot Hunt.CoinVisuals"] = true,
	["Datas.Items"] = true, ["Controllers.BaseIndexController"] = true,
}
if CONFIG.HideEvents then VISUAL_LOOPS["Shared.SharedEventUtils"] = true end
local LOOP_SIGNALS = { RunService.Heartbeat, RunService.RenderStepped, RunService.PreRender, RunService.PostSimulation }
local function VisualLoops(enable)
	for _, sig in LOOP_SIGNALS do
		for _, c in getconnections(sig) do
			local f = c.Function
			local src = f and string.gsub(tostring(debug.info(f, "s")), "^ReplicatedStorage%.", "")
			if src and VISUAL_LOOPS[src] and c.Enabled ~= enable then
				if enable then c:Enable() else c:Disable() end
			end
		end
	end
end
task.spawn(function()
	while alive do
		pcall(VisualLoops, false)
		task.wait(10)
	end
end)

-- leaderboards (StealsBoard, GenerationBoard, LiveBoard...) live in PlayerGui as SurfaceGuis with ~900 elements
-- each; display-only ones are switched off. Anything with a button stays usable.
local function Board(gui)
	if gui:IsA("SurfaceGui") and not gui:FindFirstChildWhichIsA("GuiButton", true) then Pin(gui, "Enabled", false) end
end
for _, gui in PlayerGui:GetChildren() do Board(gui) end
On(PlayerGui.ChildAdded, Board)

-- event decorations (workspace.Events) are unanchored and keep the physics busy. Anything resting gets anchored;
-- moving event objects are left alone so they still play out. Only the loose parts noted by Strip are checked: going
-- through all ~1,500 event parts every pass took 8.4ms in one frame, a small drop every 10 seconds.
local function Settle()
	for p in loose do
		if not p.Parent or p.Anchored then
			loose[p] = nil
		elseif p.AssemblyLinearVelocity.Magnitude < 0.1 and p.AssemblyAngularVelocity.Magnitude < 0.1 then
			p.Anchored = true
			loose[p] = nil
		end
	end
end
task.spawn(function()
	while alive do
		pcall(Settle)
		task.wait(CONFIG.SettleEvery)
	end
end)

getgenv().MZXOptimizer = function()
	alive = false
	pcall(VisualLoops, true)
    for obj, props in hiddenVisuals do
        for prop, value in props do
            pcall(function() obj[prop] = value end)
        end
    end
    if fpsGui then fpsGui:Destroy() end
	for _, c in conns do c:Disconnect() end
	getgenv().MZXOptimizer = nil
end
