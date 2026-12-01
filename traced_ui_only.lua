-- TRACED | UI ONLY
-- Interface visual apenas: nenhum redeem, listener, spam, remote ou automacao.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local guiParent = (gethui and gethui()) or player:WaitForChild("PlayerGui")

local old = guiParent:FindFirstChild("Traced")
if old then old:Destroy() end

local C = {
    bg = Color3.fromRGB(6, 6, 10),
    panel = Color3.fromRGB(16, 15, 21),
    panel2 = Color3.fromRGB(32, 28, 42),
    line = Color3.fromRGB(42, 35, 52),
    accent = Color3.fromRGB(235, 90, 175),
    accent2 = Color3.fromRGB(160, 50, 110),
    text = Color3.fromRGB(240, 240, 255),
    sub = Color3.fromRGB(160, 175, 195),
    input = Color3.fromRGB(11, 10, 15),
}
local function make(class, props, parent)
    local obj = Instance.new(class)
    for k,v in pairs(props or {}) do obj[k] = v end
    obj.Parent = parent
    return obj
end
local function corner(obj, radius)
    make("UICorner", {CornerRadius = UDim.new(0, radius or 8)}, obj)
end
local function stroke(obj, color, transparency)
    make("UIStroke", {Color = color or C.line, Transparency = transparency or 0.2, Thickness = 1}, obj)
end
local function label(parent, text, size, color, position, dimensions, font)
    return make("TextLabel", {
        BackgroundTransparency = 1, Text = text, Font = font or Enum.Font.GothamBold,
        TextSize = size or 11, TextColor3 = color or C.text,
        TextXAlignment = Enum.TextXAlignment.Left, Position = position,
        Size = dimensions, TextTruncate = Enum.TextTruncate.AtEnd
    }, parent)
end
local function button(parent, text, size, position, primary)
    local b = make("TextButton", {
        Text = text, Size = size, Position = position,
        BackgroundColor3 = primary and C.accent or C.panel2,
        TextColor3 = primary and Color3.fromRGB(0,0,0) or C.text,
        Font = Enum.Font.GothamBold, TextSize = 11,
        BorderSizePixel = 0, AutoButtonColor = false
    }, parent)
    corner(b, 7)
    stroke(b, primary and C.accent or C.line, 0.25)
    b.MouseEnter:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.12), {BackgroundColor3 = primary and Color3.fromRGB(255,130,210) or C.panel}):Play()
    end)
    b.MouseLeave:Connect(function()
        TweenService:Create(b, TweenInfo.new(0.12), {BackgroundColor3 = primary and C.accent or C.panel2}):Play()
    end)
    return b
end
local function card(parent, order, height)
    local f = make("Frame", {
        Size = UDim2.new(1,0,0,height or 32), BackgroundColor3 = C.panel,
        BorderSizePixel = 0, LayoutOrder = order
    }, parent)
    corner(f, 8); stroke(f, C.line, 0.3)
    return f
end
local function toggleRow(parent, order, title, default)
    local f = card(parent, order, 31)
    label(f, title, 11, C.sub, UDim2.fromOffset(12,0), UDim2.new(1,-65,1,0))
    local track = make("Frame", {
        Size = UDim2.fromOffset(36,18), Position = UDim2.new(1,-44,0.5,-9),
        BackgroundColor3 = default and C.accent or C.line, BorderSizePixel = 0
    }, f)
    corner(track, 9)
    local knob = make("Frame", {
        Size = UDim2.fromOffset(14,14),
        Position = UDim2.new(0, default and 20 or 2, 0.5,-7),
        BackgroundColor3 = C.text, BorderSizePixel = 0
    }, track)
    corner(knob, 7)
    -- controle propositalmente visual, sem executar qualquer funcao.
    return f
end

local gui = make("ScreenGui", {
    Name = "Traced", ResetOnSpawn = false,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 250
}, guiParent)

local main = make("Frame", {
    Name = "Main", Size = UDim2.fromOffset(316,548),
    Position = UDim2.new(1,-340,0.5,-274),
    BackgroundColor3 = C.bg, BorderSizePixel = 0,
    Active = true, ClipsDescendants = true
}, gui)
corner(main,14); stroke(main,C.accent,0.45)

local top = make("Frame", {
    Size = UDim2.new(1,0,0,44), BackgroundColor3 = C.panel,
    BorderSizePixel = 0
}, main)
corner(top,14)
make("Frame",{Size=UDim2.new(1,0,0,14),Position=UDim2.new(0,0,1,-14),BackgroundColor3=C.panel,BorderSizePixel=0},top)
label(top,"TRACED",14,C.text,UDim2.fromOffset(14,0),UDim2.new(1,-110,1,0),Enum.Font.GothamBlack)
local settingsButton = button(top,"SETTINGS",UDim2.fromOffset(62,24),UDim2.new(1,-72,0.5,-12),false)

local content = make("ScrollingFrame", {
    Name = "Content", Size = UDim2.new(1,-20,1,-56), Position = UDim2.fromOffset(10,49),
    BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = 3, CanvasSize = UDim2.new(0,0,0,0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y
}, main)
make("UIListLayout",{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder},content)

local status = card(content,1,32)
local statusDot = make("Frame",{Size=UDim2.fromOffset(8,8),Position=UDim2.new(0,12,0.5,-4),BackgroundColor3=C.sub,BorderSizePixel=0},status)
corner(statusDot,4)
label(status,"UI ONLY - VISUAL MODE",11,C.text,UDim2.fromOffset(28,0),UDim2.new(1,-36,1,0))

local codeCard = card(content,2,50)
label(codeCard,"CODE",9,C.accent,UDim2.fromOffset(11,4),UDim2.new(1,-20,0,12),Enum.Font.GothamBlack)
local codeBox = make("TextBox",{
    Size=UDim2.new(1,-18,0,26),Position=UDim2.fromOffset(9,18),
    BackgroundColor3=C.input,Text="",PlaceholderText="type or snipe a code...",
    PlaceholderColor3=C.sub,Font=Enum.Font.GothamBlack,TextSize=14,
    TextColor3=C.text,ClearTextOnFocus=false,BorderSizePixel=0,
    TextXAlignment=Enum.TextXAlignment.Left
},codeCard)
corner(codeBox,7)
make("UIPadding",{PaddingLeft=UDim.new(0,9),PaddingRight=UDim.new(0,9)},codeBox)

local actions = make("Frame",{Size=UDim2.new(1,0,0,33),BackgroundTransparency=1,LayoutOrder=3},content)
make("UIListLayout",{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,6)},actions)
button(actions,"COPY",UDim2.new(1/3,-4,1,0),UDim2.new(),false)
button(actions,"CLEAR",UDim2.new(1/3,-4,1,0),UDim2.new(),false)
button(actions,"REDEEM",UDim2.new(1/3,-4,1,0),UDim2.new(),true)

local listen = card(content,4,31)
label(listen,"LISTEN",11,C.sub,UDim2.fromOffset(12,0),UDim2.new(1,-56,1,0))
local listenTrack = make("Frame",{Size=UDim2.fromOffset(36,18),Position=UDim2.new(1,-44,0.5,-9),BackgroundColor3=C.line,BorderSizePixel=0},listen)
corner(listenTrack,9)
local listenKnob = make("Frame",{Size=UDim2.fromOffset(14,14),Position=UDim2.new(0,2,0.5,-7),BackgroundColor3=C.text,BorderSizePixel=0},listenTrack)
corner(listenKnob,7)

local key1 = card(content,5,31)
label(key1,"LISTEN KEY",11,C.sub,UDim2.fromOffset(12,0),UDim2.new(1,-100,1,0))
button(key1,"F",UDim2.fromOffset(46,24),UDim2.new(1,-84,0.5,-12),false)
button(key1,"X",UDim2.fromOffset(24,24),UDim2.new(1,-32,0.5,-12),false)
local key2 = card(content,6,31)
label(key2,"REDEEM KEY",11,C.sub,UDim2.fromOffset(12,0),UDim2.new(1,-100,1,0))
button(key2,"G",UDim2.fromOffset(46,24),UDim2.new(1,-84,0.5,-12),false)
button(key2,"X",UDim2.fromOffset(24,24),UDim2.new(1,-32,0.5,-12),false)

toggleRow(content,7,"AUTO REDEEM",true)
toggleRow(content,8,"AUTO TYPE",true)
toggleRow(content,9,"MANUAL",false)

local words = card(content,11,31)
label(words,"WORDS",11,C.sub,UDim2.fromOffset(12,0),UDim2.new(0,70,1,0))
for i=1,4 do button(words,tostring(i),UDim2.fromOffset(35,22),UDim2.new(1,-(148-(i-1)*37),0.5,-11),false) end
local spam = card(content,12,31)
label(spam,"SPAM",11,C.sub,UDim2.fromOffset(12,0),UDim2.new(1,-94,1,0))
button(spam,"START",UDim2.fromOffset(70,24),UDim2.new(1,-78,0.5,-12),false)
local speed = card(content,13,31)
label(speed,"SPEED",11,C.sub,UDim2.fromOffset(12,0),UDim2.new(0,70,1,0))
button(speed,"MAX",UDim2.fromOffset(64,22),UDim2.new(1,-70,0.5,-11),false)
local events = card(content,14,31)
label(events,"EVENTS",11,C.sub,UDim2.fromOffset(11,0),UDim2.new(1,-104,1,0))
button(events,"BLOCK ALL",UDim2.fromOffset(88,24),UDim2.new(1,-97,0.5,-12),false)

-- Janela de configuracoes: somente elementos visuais.
local settings = make("Frame",{
    Name="Settings",Size=UDim2.fromOffset(300,280),
    Position=UDim2.new(0.5,-150,0.5,-140),
    BackgroundColor3=C.bg,BorderSizePixel=0,Visible=false,
    Active=true,ClipsDescendants=true
},gui)
corner(settings,14); stroke(settings,C.accent,0.45)
local settingsTop = make("Frame",{Size=UDim2.new(1,0,0,44),BackgroundColor3=C.panel,BorderSizePixel=0},settings)
corner(settingsTop,14)
make("Frame",{Size=UDim2.new(1,0,0,14),Position=UDim2.new(0,0,1,-14),BackgroundColor3=C.panel,BorderSizePixel=0},settingsTop)
label(settingsTop,"SETTINGS",14,C.text,UDim2.fromOffset(14,0),UDim2.new(1,-50,1,0),Enum.Font.GothamBlack)
local close = button(settingsTop,"X",UDim2.fromOffset(24,24),UDim2.new(1,-32,0.5,-12),false)

local settingsContent = make("Frame",{Size=UDim2.new(1,-20,1,-56),Position=UDim2.fromOffset(10,50),BackgroundTransparency=1},settings)
make("UIListLayout",{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder},settingsContent)
toggleRow(settingsContent,1,"AUTO LISTEN",true)
toggleRow(settingsContent,2,"SPAM ON LISTEN",true)
toggleRow(settingsContent,3,"SHOW KEYBINDS",true)
toggleRow(settingsContent,4,"IGNORE SYSTEM PHRASES",true)
toggleRow(settingsContent,5,"DUO MODE (WITH RIDDLER)",false)
local uiSize = card(settingsContent,6,31)
label(uiSize,"UI SIZE",11,C.sub,UDim2.fromOffset(11,0),UDim2.fromOffset(70,31))
button(uiSize,"MEDIUM",UDim2.fromOffset(80,22),UDim2.new(1,-88,0.5,-11),false)
local autoBuy = card(settingsContent,7,31)
label(autoBuy,"AUTO BUY",11,C.sub,UDim2.fromOffset(12,0),UDim2.new(1,-70,1,0))
button(autoBuy,"OPEN",UDim2.fromOffset(52,22),UDim2.new(1,-60,0.5,-11),false)

settingsButton.MouseButton1Click:Connect(function() settings.Visible = not settings.Visible end)
close.MouseButton1Click:Connect(function() settings.Visible = false end)

-- arrastar a janela principal
local dragging, dragStart, startPos
top.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true; dragStart = input.Position; startPos = main.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        main.Position = UDim2.new(startPos.X.Scale,startPos.X.Offset+delta.X,startPos.Y.Scale,startPos.Y.Offset+delta.Y)
    end
end)
