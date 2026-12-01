-- CYBER REDEEMER - UI ONLY
-- Interface visual independente. Nenhum sistema de captura, redeem ou automacao.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local old = playerGui:FindFirstChild("CyberUI")
if old then old:Destroy() end

local C = {
    Window = Color3.fromRGB(8, 12, 20),
    Row = Color3.fromRGB(14, 20, 30),
    Control = Color3.fromRGB(20, 28, 40),
    Cyan = Color3.fromRGB(0, 255, 255),
    Accent = Color3.fromRGB(0, 255, 200),
    Text = Color3.fromRGB(180, 220, 255),
    Dim = Color3.fromRGB(100, 160, 200),
    White = Color3.fromRGB(200, 240, 255),
}

local function corner(obj, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = obj
end

local function stroke(obj, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or C.Cyan
    s.Thickness = thickness or 1.5
    s.Transparency = transparency or 0.35
    s.Parent = obj
end

local function label(parent, text, size, pos, textSize, color)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Size = size
    l.Position = pos
    l.Font = Enum.Font.GothamBold
    l.Text = text
    l.TextSize = textSize or 13
    l.TextColor3 = color or C.Text
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextYAlignment = Enum.TextYAlignment.Center
    l.Parent = parent
    return l
end

local gui = Instance.new("ScreenGui")
gui.Name = "CyberUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999
gui.Parent = playerGui

local window = Instance.new("Frame")
window.Name = "Window"
window.Size = UDim2.fromOffset(450, 730)
window.Position = UDim2.new(1, -8, 0, 8)
window.AnchorPoint = Vector2.new(1, 0)
window.BackgroundColor3 = C.Window
window.BorderSizePixel = 0
window.ClipsDescendants = true
window.Parent = gui
corner(window, 14)
stroke(window, C.Cyan, 2, 0.2)

local scale = Instance.new("UIScale")
scale.Parent = window

local function fit()
    local cam = workspace.CurrentCamera
    if not cam then return end
    local v = cam.ViewportSize
    scale.Scale = UserInputService.TouchEnabled
        and math.clamp(math.min((v.X - 16) / 450, (v.Y - 16) / 730), 0.48, 0.8)
        or 0.94
end
fit()
if workspace.CurrentCamera then
    workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
end

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 54)
header.BackgroundTransparency = 1
header.Active = true
header.Parent = window

local logo = Instance.new("Frame")
logo.Size = UDim2.fromOffset(30, 30)
logo.Position = UDim2.fromOffset(14, 12)
logo.BackgroundColor3 = C.Cyan
logo.BorderSizePixel = 0
logo.Parent = header
corner(logo, 9)
label(logo, "C", UDim2.fromScale(1, 1), UDim2.fromOffset(0, 0), 16, C.Window).TextXAlignment = Enum.TextXAlignment.Center
label(header, "Cyber", UDim2.fromOffset(110, 24), UDim2.fromOffset(52, 15), 16, C.Cyan)

local function navButton(text, x)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(64, 28)
    b.Position = UDim2.new(1, x, 0, 13)
    b.BackgroundColor3 = C.Control
    b.BorderSizePixel = 0
    b.Text = text
    b.TextSize = 12
    b.TextColor3 = C.Text
    b.Font = Enum.Font.GothamBold
    b.AutoButtonColor = false
    b.Parent = header
    corner(b, 8)
    stroke(b)
    return b
end

local menuBtn = navButton("Menu", -200)
local settingsBtn = navButton("Settings", -128)

local accentLine = Instance.new("Frame")
accentLine.Size = UDim2.new(1, -28, 0, 1)
accentLine.Position = UDim2.fromOffset(14, 50)
accentLine.BackgroundColor3 = C.Cyan
accentLine.BackgroundTransparency = 0.3
accentLine.BorderSizePixel = 0
accentLine.Parent = header

local autoPill = Instance.new("Frame")
autoPill.Size = UDim2.fromOffset(50, 28)
autoPill.Position = UDim2.new(1, -60, 0, 13)
autoPill.BackgroundColor3 = C.Control
autoPill.BorderSizePixel = 0
autoPill.Parent = header
corner(autoPill, 14)
stroke(autoPill)

local knob = Instance.new("Frame")
knob.Size = UDim2.fromOffset(22, 22)
knob.Position = UDim2.fromOffset(3, 3)
knob.BackgroundColor3 = C.White
knob.BorderSizePixel = 0
knob.Parent = autoPill
corner(knob, 11)

local menuPanel = Instance.new("ScrollingFrame")
menuPanel.Name = "MenuPanel"
menuPanel.Size = UDim2.new(1, 0, 1, -62)
menuPanel.Position = UDim2.fromOffset(0, 56)
menuPanel.BackgroundTransparency = 1
menuPanel.BorderSizePixel = 0
menuPanel.ScrollBarThickness = 3
menuPanel.ScrollBarImageColor3 = C.Cyan
menuPanel.CanvasSize = UDim2.new(0, 0, 0, 850)
menuPanel.Parent = window

local settingsPanel = Instance.new("ScrollingFrame")
settingsPanel.Name = "SettingsPanel"
settingsPanel.Size = menuPanel.Size
settingsPanel.Position = menuPanel.Position
settingsPanel.BackgroundTransparency = 1
settingsPanel.BorderSizePixel = 0
settingsPanel.ScrollBarThickness = 3
settingsPanel.ScrollBarImageColor3 = C.Cyan
settingsPanel.CanvasSize = UDim2.new(0, 0, 0, 520)
settingsPanel.Visible = false
settingsPanel.Parent = window

local function card(parent, name, y, h)
    local f = Instance.new("Frame")
    f.Name = name
    f.Position = UDim2.fromOffset(14, y)
    f.Size = UDim2.new(1, -28, 0, h)
    f.BackgroundColor3 = C.Row
    f.BorderSizePixel = 0
    f.Parent = parent
    corner(f, 10)
    stroke(f, C.Cyan, 1.5, 0.35)
    return f
end

local function button(parent, text, x, width, accent)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(width, 28)
    b.Position = UDim2.new(1, -width - x, 0.5, -14)
    b.BackgroundColor3 = accent and C.Cyan or C.Control
    b.BorderSizePixel = 0
    b.AutoButtonColor = false
    b.Text = text
    b.TextSize = 11
    b.TextColor3 = accent and C.Window or C.Text
    b.Font = Enum.Font.GothamBold
    b.Parent = parent
    corner(b, 8)
    stroke(b, C.Cyan, 1.3, 0.4)
    return b
end

local function row(parent, name, y, title, value)
    local f = card(parent, name, y, 38)
    label(f, title, UDim2.new(1, -125, 1, 0), UDim2.fromOffset(12, 0), 13)
    button(f, value or "OFF", 12, 76, false)
    return f
end

local status = card(menuPanel, "Status", 6, 36)
local dot = Instance.new("Frame")
dot.Size = UDim2.fromOffset(9, 9)
dot.Position = UDim2.fromOffset(13, 14)
dot.BackgroundColor3 = C.Cyan
dot.BorderSizePixel = 0
dot.Parent = status
corner(dot, 5)
label(status, "ready", UDim2.new(1, -32, 1, 0), UDim2.fromOffset(30, 0), 13)

local codeCard = card(menuPanel, "Code", 50, 70)
label(codeCard, "CODE", UDim2.fromOffset(60, 18), UDim2.fromOffset(12, 5), 12, C.Cyan)
local inputShell = Instance.new("Frame")
inputShell.Size = UDim2.new(1, -24, 0, 32)
inputShell.Position = UDim2.fromOffset(12, 28)
inputShell.BackgroundColor3 = C.Control
inputShell.BorderSizePixel = 0
inputShell.Parent = codeCard
corner(inputShell, 9)
stroke(inputShell)
local codeInput = Instance.new("TextBox")
codeInput.Size = UDim2.new(1, -14, 1, 0)
codeInput.Position = UDim2.fromOffset(7, 0)
codeInput.BackgroundTransparency = 1
codeInput.Text = ""
codeInput.PlaceholderText = "type a code..."
codeInput.PlaceholderColor3 = C.Dim
codeInput.TextColor3 = C.Cyan
codeInput.TextSize = 13
codeInput.Font = Enum.Font.GothamBold
codeInput.TextXAlignment = Enum.TextXAlignment.Left
codeInput.ClearTextOnFocus = false
codeInput.Parent = inputShell

local actions = card(menuPanel, "Actions", 128, 44)
local function action(text, x, w, accent)
    local b = Instance.new("TextButton")
    b.Size = UDim2.fromOffset(w, 30)
    b.Position = UDim2.fromOffset(x, 7)
    b.BackgroundColor3 = accent and C.Cyan or C.Control
    b.BorderSizePixel = 0
    b.Text = text
    b.TextSize = 12
    b.TextColor3 = accent and C.Window or C.Text
    b.Font = Enum.Font.GothamBold
    b.AutoButtonColor = false
    b.Parent = actions
    corner(b, 9)
    if not accent then stroke(b) end
end
action("COPY", 12, 80, false)
action("CLEAR", 100, 80, false)
action("REDEEM", 188, 100, true)

row(menuPanel, "Listen", 180, "LISTEN", "ON")
row(menuPanel, "ListenKey", 226, "LISTEN KEY", "F")
row(menuPanel, "RedeemKey", 272, "REDEEM KEY", "G")
row(menuPanel, "AutoSubmit", 318, "AUTO SUBMIT", "ON")
row(menuPanel, "SpamRedeem", 364, "SPAM REDEEM", "OFF")

local function segmented(y, title, options, selected)
    local f = card(menuPanel, title:gsub("%s+", "") .. "Row", y, 38)
    label(f, title, UDim2.fromOffset(90, 38), UDim2.fromOffset(12, 0), 13)
    local holder = Instance.new("Frame")
    holder.Size = UDim2.new(1, -110, 1, -8)
    holder.Position = UDim2.fromOffset(100, 4)
    holder.BackgroundTransparency = 1
    holder.Parent = f
    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Padding = UDim.new(0, 5)
    layout.Parent = holder
    for _, option in ipairs(options) do
        local b = Instance.new("TextButton")
        b.Size = UDim2.fromOffset(math.max(40, #option * 8 + 16), 28)
        b.BackgroundColor3 = option == selected and C.Cyan or C.Control
        b.BorderSizePixel = 0
        b.Text = option
        b.TextSize = 11
        b.TextColor3 = option == selected and C.Window or C.Text
        b.Font = Enum.Font.GothamBold
        b.AutoButtonColor = false
        b.Parent = holder
        corner(b, 8)
        stroke(b)
    end
end

segmented(410, "CASE", {"UPPER", "lower", "EXACT"}, "EXACT")
segmented(456, "WORDS", {"1", "2", "3", "4"}, "1")
row(menuPanel, "SplitBuffer", 502, "SPLIT BUFFER", "OFF")
row(menuPanel, "RiddleSolver", 548, "RIDDLE SOLVER", "OFF")
row(menuPanel, "RetypeInvalid", 594, "RETYPE INVALID", "OFF")
row(menuPanel, "Optimizer", 640, "OPTIMIZER", "OFF")
row(menuPanel, "SpeedMode", 686, "SPEED MODE", "FAST")
row(menuPanel, "WindowSize", 732, "WINDOW SIZE", "DEFAULT")
row(menuPanel, "Reset", 778, "RESET SETTINGS", "RESET")

local settingsTitle = card(settingsPanel, "SettingsTitle", 6, 36)
label(settingsTitle, "SETTINGS", UDim2.new(1, -20, 1, 0), UDim2.fromOffset(12, 0), 14, C.Cyan)
row(settingsPanel, "WindowWidth", 50, "WINDOW WIDTH", "450")
row(settingsPanel, "WindowHeight", 96, "WINDOW HEIGHT", "730")
row(settingsPanel, "InterfaceScale", 142, "UI SCALE", "100%")
row(settingsPanel, "Theme", 188, "THEME", "CYBER")
row(settingsPanel, "Animations", 234, "ANIMATIONS", "ON")
row(settingsPanel, "CloseUI", 280, "INTERFACE", "OPEN")

menuBtn.Activated:Connect(function()
    menuPanel.Visible = true
    settingsPanel.Visible = false
    menuBtn.BackgroundColor3 = C.Cyan
    menuBtn.TextColor3 = C.Window
    settingsBtn.BackgroundColor3 = C.Control
    settingsBtn.TextColor3 = C.Text
end)
settingsBtn.Activated:Connect(function()
    menuPanel.Visible = false
    settingsPanel.Visible = true
    settingsBtn.BackgroundColor3 = C.Cyan
    settingsBtn.TextColor3 = C.Window
    menuBtn.BackgroundColor3 = C.Control
    menuBtn.TextColor3 = C.Text
end)

-- Arrastar a janela pela barra superior.
local dragging, dragStart, startPos
header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = window.Position
    end
end)
header.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        window.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)
UserInputService.InputEnded:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = false
    end
end)

print("[Cyber UI] Interface visual carregada.")
