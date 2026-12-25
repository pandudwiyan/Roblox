-- Floating Tools UI (PC + Mobile) - Ghost Sphere Rev 29
-- Fix: Object Mark Persistence + Add Line Feature + FREEZE FEATURE
-- Update: e: commands fully Local-Side + i:scan Mesh/FBX Scanner
-- Update: Title "SKIZOO" as Open/Close toggle + Hold to Drag

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-------------------------------------------------
-- GUI MAIN PANEL
-------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "ToolsUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "MainPanel"
panel.Size = UDim2.new(0, 280, 0, 95)
panel.Position = UDim2.new(0.05, 0, 0.7, 0)
panel.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
panel.BackgroundTransparency = 0.3
panel.Active = true
panel.Parent = gui
Instance.new("UICorner", panel).CornerRadius = UDim.new(0, 8)

-- Title (juga berfungsi sebagai tombol Open/Close + Drag)
local title = Instance.new("TextButton")
title.Name = "SkizooToggle"
title.Size = UDim2.new(0, 105, 0, 30)
title.Position = UDim2.new(0, 8, 0, 0)
title.BackgroundTransparency = 1
title.Text = "SKIZOO"
title.TextColor3 = Color3.new(1, 1, 1)
title.Font = Enum.Font.GothamBold
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextSize = 14
title.AutoButtonColor = false
title.Parent = panel

-- Tombol Pin
local pinBtn = Instance.new("TextButton")
pinBtn.Name = "PinBtn"
pinBtn.Size = UDim2.new(0, 30, 0, 20)
pinBtn.Position = UDim2.new(1, -35, 0, 5)
pinBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
pinBtn.TextColor3 = Color3.new(1, 1, 1)
pinBtn.Font = Enum.Font.GothamBold
pinBtn.TextSize = 12
pinBtn.Text = "PIN"
pinBtn.Parent = panel
Instance.new("UICorner", pinBtn).CornerRadius = UDim.new(0, 4)

-- Tombol Evil
local evilBtn = Instance.new("TextButton")
evilBtn.Name = "EvilBtn"
evilBtn.Size = UDim2.new(0, 40, 0, 20)
evilBtn.Position = UDim2.new(1, -80, 0, 5)
evilBtn.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
evilBtn.TextColor3 = Color3.new(1, 1, 1)
evilBtn.Font = Enum.Font.GothamBold
evilBtn.TextSize = 12
evilBtn.Text = "EVIL"
evilBtn.Parent = panel
Instance.new("UICorner", evilBtn).CornerRadius = UDim.new(0, 4)

-- Tombol Freeze
local freezeBtn = Instance.new("TextButton")
freezeBtn.Name = "FreezeBtn"
freezeBtn.Size = UDim2.new(0, 75, 0, 20)
freezeBtn.Position = UDim2.new(1, -160, 0, 5)
freezeBtn.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
freezeBtn.TextColor3 = Color3.new(1, 1, 1)
freezeBtn.Font = Enum.Font.GothamBold
freezeBtn.TextSize = 12
freezeBtn.Text = "FREEZE"
freezeBtn.Parent = panel
Instance.new("UICorner", freezeBtn).CornerRadius = UDim.new(0, 4)

-------------------------------------------------
-- VARIABLES
-------------------------------------------------

local isPinned = false
local autoMarkingActive = false

local selectedObject
local selectedOriginalColor
local broughtObjects = {}
local lastClick = 0
local lastObject
local originalTransparency = {}
local originalColors = {}
local objectLabels = {}

local ghostSphere = nil
local ghostConnections = {}
local mobileControls = nil

local markedCFrame = nil
local markedObjectInstance = nil
local tempMarkCFrame = nil
local isUndoMode = false
local undoThread = nil

local spectatingPlayer = nil
local spectatingConnection = nil
local playerRows = {}

local spectatingTarget = nil
local activeLines = {}
local lineOriginAttachment = nil

local isEvilMode = false
local isPanelOpen = true
local originalSize = panel.Size

local currentSearchResults = {}
local currentSearchTerm = ""
local searchLoopConnection = nil

local savedLabels = {}

-- Freeze Variables
local isFreezeActive = false
local freezeStates = {}

-------------------------------------------------
-- FUNCTIONS
-------------------------------------------------

local function showRainbowNotification(text)
	local character = player.Character
	if not character then return end

	local hrp = character:FindFirstChild("HumanoidRootPart")
	local head = character:FindFirstChild("Head")
	if not hrp then return end

	local oldGui = character:FindFirstChild("RainbowNotify")
	if oldGui then oldGui:Destroy() end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "RainbowNotify"
	billboard.Adornee = head or hrp
	billboard.Size = UDim2.new(0, 200, 0, 50)
	billboard.StudsOffset = Vector3.new(0, 3, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = character

	local textLabel = Instance.new("TextLabel")
	textLabel.Size = UDim2.new(1, 0, 1, 0)
	textLabel.BackgroundTransparency = 1
	textLabel.Text = text
	textLabel.TextColor3 = Color3.new(1, 1, 1)
	textLabel.TextStrokeTransparency = 0.8
	textLabel.Font = Enum.Font.GothamBold
	textLabel.TextSize = 20
	textLabel.Parent = billboard

	local rainbowConn
	rainbowConn = RunService.RenderStepped:Connect(function()
		if not billboard or not billboard.Parent then
			rainbowConn:Disconnect()
			return
		end
		local hue = tick() % 5 / 5
		textLabel.TextColor3 = Color3.fromHSV(hue, 1, 1)
	end)

	task.delay(3, function()
		if rainbowConn then rainbowConn:Disconnect() end
		if billboard then billboard:Destroy() end
	end)
end

local function makeDraggable(frame)
	local dragging
	local dragStart
	local startPos

	frame.InputBegan:Connect(function(input)
		if isPinned then return end

		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = frame.Position
			frame.ZIndex = 10
		end
	end)

	frame.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
			frame.ZIndex = 1
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging then
			if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
				local delta = input.Position - dragStart
				frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
			end
		end
	end)
end

-- Title: Klik = Open/Close, Tahan 0.35s = Drag
local function makePanelTitleDraggable(button, frame, onClick)
	local activeInput
	local pressPosition
	local startPosition
	local holdToken = 0
	local isDragging = false
	local suppressClick = false

	button.InputBegan:Connect(function(input)
		if isPinned then return end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end

		activeInput = input
		pressPosition = input.Position
		startPosition = frame.Position
		isDragging = false
		suppressClick = false
		holdToken += 1
		local thisHold = holdToken

		task.delay(0.35, function()
			if activeInput == input and holdToken == thisHold and not isPinned then
				isDragging = true
				suppressClick = true
				frame.ZIndex = 10
				button.TextColor3 = Color3.fromRGB(190, 190, 190)
			end
		end)
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not activeInput or not isDragging then return end

		local isMouseMove = activeInput.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		local isTouchMove = activeInput.UserInputType == Enum.UserInputType.Touch
			and input == activeInput
		if not isMouseMove and not isTouchMove then return end

		local delta = input.Position - pressPosition
		frame.Position = UDim2.new(
			startPosition.X.Scale,
			startPosition.X.Offset + delta.X,
			startPosition.Y.Scale,
			startPosition.Y.Offset + delta.Y
		)
	end)

	UserInputService.InputEnded:Connect(function(input)
		if not activeInput then return end
		local isMouseRelease = activeInput.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseButton1
		local isTouchRelease = activeInput.UserInputType == Enum.UserInputType.Touch
			and input == activeInput
		if not isMouseRelease and not isTouchRelease then return end

		holdToken += 1
		activeInput = nil
		isDragging = false
		frame.ZIndex = 1
		button.TextColor3 = Color3.new(1, 1, 1)
	end)

	button.Activated:Connect(function()
		if suppressClick then
			suppressClick = false
			return
		end
		onClick()
	end)
end

-------------------------------------------------
-- BUTTON CREATOR
-------------------------------------------------

local BTN_WIDTH = 88
local BTN_HEIGHT = 28
local BTN_GAP = 5
local START_X = 3

local function createButton(text, x, y, color)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0, BTN_WIDTH, 0, BTN_HEIGHT)
	btn.Position = UDim2.new(0, x, 0, y)
	btn.Text = text
	btn.BackgroundColor3 = color or Color3.fromRGB(70, 70, 70)
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.Gotham
	btn.TextSize = 13
	btn.Parent = panel
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 6)
	return btn
end

-------------------------------------------------
-- FEATURE BUTTONS
-------------------------------------------------

local visionBtn = createButton("Vision", START_X, 30, Color3.fromRGB(70, 70, 70))
local jumpBtn = createButton("Jump", START_X + (BTN_WIDTH + BTN_GAP), 30, Color3.fromRGB(70, 70, 70))
local ghostBtn = createButton("Ghost", START_X + (BTN_WIDTH + BTN_GAP) * 2, 30, Color3.fromRGB(70, 70, 70))
local playerListBtn = createButton("Player", START_X, 62, Color3.fromRGB(150, 50, 50))
local markingBtn = createButton("Marking", START_X + (BTN_WIDTH + BTN_GAP), 62, Color3.fromRGB(0, 100, 150))
local tpMarkBtn = createButton("Teleport", START_X + (BTN_WIDTH + BTN_GAP) * 2, 62, Color3.fromRGB(100, 0, 150))

local featureButtons = {visionBtn, jumpBtn, ghostBtn, playerListBtn, markingBtn, tpMarkBtn}

-------------------------------------------------
-- EVIL MODE UI
-------------------------------------------------

local cmdBox = Instance.new("TextBox")
cmdBox.Name = "CommandBox"
cmdBox.Size = UDim2.new(1, -10, 0, 25)
cmdBox.Position = UDim2.new(0, 5, 0, 30)
cmdBox.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
cmdBox.TextColor3 = Color3.new(1, 1, 1)
cmdBox.PlaceholderText = "command here (e.g w:cp / i:scan)"
cmdBox.PlaceholderColor3 = Color3.fromRGB(150, 150, 150)
cmdBox.Font = Enum.Font.Gotham
cmdBox.TextSize = 14
cmdBox.Text = ""
cmdBox.Visible = false
cmdBox.ClearTextOnFocus = false
cmdBox.Parent = panel
Instance.new("UICorner", cmdBox).CornerRadius = UDim.new(0, 4)

local enterBtn = Instance.new("TextButton")
enterBtn.Name = "EnterBtn"
enterBtn.Size = UDim2.new(1, -62, 0, 28)
enterBtn.Position = UDim2.new(0, 5, 0, 60)
enterBtn.BackgroundColor3 = Color3.fromRGB(100, 0, 0)
enterBtn.TextColor3 = Color3.new(1, 1, 1)
enterBtn.Font = Enum.Font.GothamBold
enterBtn.TextSize = 14
enterBtn.Text = "Enter"
enterBtn.Visible = false
enterBtn.Parent = panel
Instance.new("UICorner", enterBtn).CornerRadius = UDim.new(0, 6)

local helpBtn = Instance.new("TextButton")
helpBtn.Name = "HelpBtn"
helpBtn.Size = UDim2.new(0, 50, 0, 28)
helpBtn.Position = UDim2.new(1, -55, 0, 60)
helpBtn.BackgroundColor3 = Color3.fromRGB(35, 100, 150)
helpBtn.TextColor3 = Color3.new(1, 1, 1)
helpBtn.Font = Enum.Font.GothamBold
helpBtn.TextSize = 13
helpBtn.Text = "Help"
helpBtn.Visible = false
helpBtn.Parent = panel
Instance.new("UICorner", helpBtn).CornerRadius = UDim.new(0, 6)

local helpPanel = Instance.new("Frame")
helpPanel.Name = "HelpPanel"
helpPanel.Size = UDim2.new(0, 430, 0, 320)
helpPanel.Position = UDim2.new(0.5, -215, 0.5, -160)
helpPanel.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
helpPanel.BackgroundTransparency = 0.05
helpPanel.Visible = false
helpPanel.Active = true
helpPanel.Parent = gui
Instance.new("UICorner", helpPanel).CornerRadius = UDim.new(0, 8)

local helpTitle = Instance.new("TextLabel")
helpTitle.Size = UDim2.new(1, -50, 0, 32)
helpTitle.Position = UDim2.new(0, 12, 0, 4)
helpTitle.BackgroundTransparency = 1
helpTitle.Text = "EVIL MENU — COMMAND HELP"
helpTitle.TextColor3 = Color3.new(1, 1, 1)
helpTitle.Font = Enum.Font.GothamBold
helpTitle.TextSize = 15
helpTitle.TextXAlignment = Enum.TextXAlignment.Left
helpTitle.Parent = helpPanel

local helpCloseBtn = Instance.new("TextButton")
helpCloseBtn.Size = UDim2.new(0, 26, 0, 24)
helpCloseBtn.Position = UDim2.new(1, -34, 0, 7)
helpCloseBtn.BackgroundColor3 = Color3.fromRGB(180, 50, 50)
helpCloseBtn.TextColor3 = Color3.new(1, 1, 1)
helpCloseBtn.Font = Enum.Font.GothamBold
helpCloseBtn.TextSize = 14
helpCloseBtn.Text = "X"
helpCloseBtn.Parent = helpPanel
Instance.new("UICorner", helpCloseBtn).CornerRadius = UDim.new(0, 5)

local helpScroll = Instance.new("ScrollingFrame")
helpScroll.Name = "HelpScroll"
helpScroll.Size = UDim2.new(1, -16, 1, -45)
helpScroll.Position = UDim2.new(0, 8, 0, 38)
helpScroll.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
helpScroll.BackgroundTransparency = 0.2
helpScroll.BorderSizePixel = 0
helpScroll.ScrollBarThickness = 6
helpScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
helpScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
helpScroll.Parent = helpPanel
Instance.new("UICorner", helpScroll).CornerRadius = UDim.new(0, 5)

local helpText = Instance.new("TextLabel")
helpText.Name = "HelpText"
helpText.Size = UDim2.new(1, -16, 0, 0)
helpText.Position = UDim2.new(0, 8, 0, 8)
helpText.AutomaticSize = Enum.AutomaticSize.Y
helpText.BackgroundTransparency = 1
helpText.Text = ""
helpText.TextColor3 = Color3.fromRGB(235, 235, 235)
helpText.Font = Enum.Font.Gotham
helpText.TextSize = 14
helpText.TextWrapped = true
helpText.TextXAlignment = Enum.TextXAlignment.Left
helpText.TextYAlignment = Enum.TextYAlignment.Top
helpText.Parent = helpScroll

-------------------------------------------------
-- WORKSPACE SEARCH RESULT UI
-------------------------------------------------

local searchResultPanel = Instance.new("Frame")
searchResultPanel.Name = "SearchResultPanel"
searchResultPanel.Size = UDim2.new(0, 600, 0, 300)
searchResultPanel.Position = UDim2.new(0.5, -300, 0.5, -150)
searchResultPanel.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
searchResultPanel.BackgroundTransparency = 0.1
searchResultPanel.Active = true
searchResultPanel.Visible = false
searchResultPanel.Parent = gui
Instance.new("UICorner", searchResultPanel).CornerRadius = UDim.new(0, 8)

local srTitle = Instance.new("TextLabel")
srTitle.Size = UDim2.new(1, -60, 0, 25)
srTitle.Position = UDim2.new(0, 10, 0, 5)
srTitle.BackgroundTransparency = 1
srTitle.Text = "Search Result"
srTitle.TextColor3 = Color3.new(1, 1, 1)
srTitle.Font = Enum.Font.GothamBold
srTitle.TextXAlignment = Enum.TextXAlignment.Left
srTitle.TextSize = 14
srTitle.Parent = searchResultPanel

local srMinBtn = Instance.new("TextButton")
srMinBtn.Size = UDim2.new(0, 20, 0, 20)
srMinBtn.Position = UDim2.new(1, -50, 0, 5)
srMinBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
srMinBtn.TextColor3 = Color3.new(1, 1, 1)
srMinBtn.Font = Enum.Font.GothamBold
srMinBtn.TextSize = 14
srMinBtn.Text = "-"
srMinBtn.Parent = searchResultPanel
Instance.new("UICorner", srMinBtn).CornerRadius = UDim.new(0, 4)

local srCloseBtn = Instance.new("TextButton")
srCloseBtn.Size = UDim2.new(0, 20, 0, 20)
srCloseBtn.Position = UDim2.new(1, -25, 0, 5)
srCloseBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
srCloseBtn.TextColor3 = Color3.new(1, 1, 1)
srCloseBtn.Font = Enum.Font.GothamBold
srCloseBtn.TextSize = 14
srCloseBtn.Text = "X"
srCloseBtn.Parent = searchResultPanel
Instance.new("UICorner", srCloseBtn).CornerRadius = UDim.new(0, 4)

local srContainer = Instance.new("Frame")
srContainer.Size = UDim2.new(1, -10, 1, -35)
srContainer.Position = UDim2.new(0, 5, 0, 30)
srContainer.BackgroundTransparency = 1
srContainer.Parent = searchResultPanel

local srHeader = Instance.new("Frame")
srHeader.Size = UDim2.new(1, 0, 0, 25)
srHeader.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
srHeader.Parent = srContainer
Instance.new("UICorner", srHeader).CornerRadius = UDim.new(0, 4)

local srColWidths = {35, 200, 60, 280}
local srHeaders = {"No", "Name", "Dist", "Action"}
local srXPos = 5
for i, h in ipairs(srHeaders) do
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0, srColWidths[i], 1, 0)
	lbl.Position = UDim2.new(0, srXPos, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = h
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.Parent = srHeader
	srXPos = srXPos + srColWidths[i]
end

local srScroll = Instance.new("ScrollingFrame")
srScroll.Size = UDim2.new(1, 0, 1, -28)
srScroll.Position = UDim2.new(0, 0, 0, 28)
srScroll.BackgroundTransparency = 1
srScroll.ScrollBarThickness = 4
srScroll.Parent = srContainer

local srLayout = Instance.new("UIListLayout")
srLayout.SortOrder = Enum.SortOrder.LayoutOrder
srLayout.Parent = srScroll

local isSearchMinimized = false
srMinBtn.MouseButton1Click:Connect(function()
	isSearchMinimized = not isSearchMinimized
	if isSearchMinimized then
		searchResultPanel.Size = UDim2.new(0, 600, 0, 30)
		srMinBtn.Text = "+"
		srContainer.Visible = false
	else
		searchResultPanel.Size = UDim2.new(0, 600, 0, 300)
		srMinBtn.Text = "-"
		srContainer.Visible = true
	end
end)

srCloseBtn.MouseButton1Click:Connect(function()
	searchResultPanel.Visible = false
end)

-------------------------------------------------
-- MESH SCAN RESULT UI
-------------------------------------------------

local meshScanPanel = Instance.new("Frame")
meshScanPanel.Name = "MeshScanPanel"
meshScanPanel.Size = UDim2.new(0, 620, 0, 340)
meshScanPanel.Position = UDim2.new(0.5, -310, 0.5, -170)
meshScanPanel.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
meshScanPanel.BackgroundTransparency = 0.08
meshScanPanel.Active = true
meshScanPanel.Visible = false
meshScanPanel.Parent = gui
Instance.new("UICorner", meshScanPanel).CornerRadius = UDim.new(0, 8)

local msTitle = Instance.new("TextLabel")
msTitle.Size = UDim2.new(1, -60, 0, 28)
msTitle.Position = UDim2.new(0, 12, 0, 6)
msTitle.BackgroundTransparency = 1
msTitle.Text = "Mesh / FBX Scanner"
msTitle.TextColor3 = Color3.new(1, 1, 1)
msTitle.Font = Enum.Font.GothamBold
msTitle.TextXAlignment = Enum.TextXAlignment.Left
msTitle.TextSize = 15
msTitle.Parent = meshScanPanel

local msCloseBtn = Instance.new("TextButton")
msCloseBtn.Size = UDim2.new(0, 24, 0, 24)
msCloseBtn.Position = UDim2.new(1, -32, 0, 8)
msCloseBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
msCloseBtn.TextColor3 = Color3.new(1, 1, 1)
msCloseBtn.Font = Enum.Font.GothamBold
msCloseBtn.TextSize = 14
msCloseBtn.Text = "X"
msCloseBtn.Parent = meshScanPanel
Instance.new("UICorner", msCloseBtn).CornerRadius = UDim.new(0, 5)

msCloseBtn.MouseButton1Click:Connect(function()
	meshScanPanel.Visible = false
end)

local msScroll = Instance.new("ScrollingFrame")
msScroll.Size = UDim2.new(1, -16, 1, -45)
msScroll.Position = UDim2.new(0, 8, 0, 38)
msScroll.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
msScroll.BackgroundTransparency = 0.3
msScroll.BorderSizePixel = 0
msScroll.ScrollBarThickness = 6
msScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
msScroll.Parent = meshScanPanel
Instance.new("UICorner", msScroll).CornerRadius = UDim.new(0, 6)

local msLayout = Instance.new("UIListLayout")
msLayout.SortOrder = Enum.SortOrder.LayoutOrder
msLayout.Padding = UDim.new(0, 4)
msLayout.Parent = msScroll

msLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	msScroll.CanvasSize = UDim2.new(0, 0, 0, msLayout.AbsoluteContentSize.Y + 10)
end)

-------------------------------------------------
-- PLAYER LIST GUI
-------------------------------------------------

local playerListPanel = Instance.new("Frame")
playerListPanel.Name = "PlayerListPanel"
playerListPanel.Size = UDim2.new(0, 520, 0, 300)
playerListPanel.Position = UDim2.new(0.3, 0, 0.3, 0)
playerListPanel.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
playerListPanel.BackgroundTransparency = 0.1
playerListPanel.Active = true
playerListPanel.Visible = false
playerListPanel.Parent = gui
Instance.new("UICorner", playerListPanel).CornerRadius = UDim.new(0, 8)

local plTitle = Instance.new("TextLabel")
plTitle.Size = UDim2.new(1, -60, 0, 25)
plTitle.Position = UDim2.new(0, 10, 0, 5)
plTitle.BackgroundTransparency = 1
plTitle.Text = "Player (0 Player)"
plTitle.TextColor3 = Color3.new(1, 1, 1)
plTitle.Font = Enum.Font.GothamBold
plTitle.TextXAlignment = Enum.TextXAlignment.Left
plTitle.TextSize = 14
plTitle.Parent = playerListPanel

local plMinBtn = Instance.new("TextButton")
plMinBtn.Size = UDim2.new(0, 20, 0, 20)
plMinBtn.Position = UDim2.new(1, -50, 0, 5)
plMinBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
plMinBtn.TextColor3 = Color3.new(1, 1, 1)
plMinBtn.Font = Enum.Font.GothamBold
plMinBtn.TextSize = 14
plMinBtn.Text = "-"
plMinBtn.Parent = playerListPanel
Instance.new("UICorner", plMinBtn).CornerRadius = UDim.new(0, 4)

local plCloseBtn = Instance.new("TextButton")
plCloseBtn.Size = UDim2.new(0, 20, 0, 20)
plCloseBtn.Position = UDim2.new(1, -25, 0, 5)
plCloseBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
plCloseBtn.TextColor3 = Color3.new(1, 1, 1)
plCloseBtn.Font = Enum.Font.GothamBold
plCloseBtn.TextSize = 14
plCloseBtn.Text = "X"
plCloseBtn.Parent = playerListPanel
Instance.new("UICorner", plCloseBtn).CornerRadius = UDim.new(0, 4)

local searchBox = Instance.new("TextBox")
searchBox.Name = "SearchBox"
searchBox.Size = UDim2.new(1, -10, 0, 25)
searchBox.Position = UDim2.new(0, 5, 0, 32)
searchBox.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
searchBox.BorderSizePixel = 0
searchBox.TextColor3 = Color3.new(1, 1, 1)
searchBox.PlaceholderText = "Search Name / NickName..."
searchBox.PlaceholderColor3 = Color3.fromRGB(150, 150, 150)
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 14
searchBox.Text = ""
searchBox.ClearTextOnFocus = false
searchBox.Parent = playerListPanel
Instance.new("UICorner", searchBox).CornerRadius = UDim.new(0, 4)

local listContainer = Instance.new("Frame")
listContainer.Size = UDim2.new(1, -10, 1, -70)
listContainer.Position = UDim2.new(0, 5, 0, 62)
listContainer.BackgroundTransparency = 1
listContainer.Parent = playerListPanel

local headerFrame = Instance.new("Frame")
headerFrame.Size = UDim2.new(1, 0, 0, 25)
headerFrame.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
headerFrame.BorderSizePixel = 0
headerFrame.Parent = listContainer
Instance.new("UICorner", headerFrame).CornerRadius = UDim.new(0, 4)

local colWidths = {30, 115, 115, 60, 60, 60, 60}
local headers = {"No", "Name", "NickName", "Dist", "TP", "Cam", "Line"}

local xPos = 5
for i, h in ipairs(headers) do
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0, colWidths[i], 1, 0)
	lbl.Position = UDim2.new(0, xPos, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = h
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.Parent = headerFrame
	xPos = xPos + colWidths[i]
end

local scrollingFrame = Instance.new("ScrollingFrame")
scrollingFrame.Size = UDim2.new(1, 0, 1, -28)
scrollingFrame.Position = UDim2.new(0, 0, 0, 28)
scrollingFrame.BackgroundTransparency = 1
scrollingFrame.BorderSizePixel = 0
scrollingFrame.ScrollBarThickness = 4
scrollingFrame.Parent = listContainer

local listLayout = Instance.new("UIListLayout")
listLayout.SortOrder = Enum.SortOrder.LayoutOrder
listLayout.Parent = scrollingFrame

-------------------------------------------------
-- SELECTION MENU
-------------------------------------------------

local menu = Instance.new("Frame")
menu.Size = UDim2.new(0, 150, 0, 140)
menu.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
menu.Visible = false
menu.Parent = gui
Instance.new("UICorner", menu).CornerRadius = UDim.new(0, 8)

local function createMenuButton(text, y, color)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(0, 130, 0, 25)
	b.Position = UDim2.new(0, 10, 0, y)
	b.Text = text
	b.BackgroundColor3 = color
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.Gotham
	b.TextSize = 13
	b.Parent = menu
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 6)
	return b
end

local bringBtn = createMenuButton("Bring", 10, Color3.fromRGB(0, 120, 215))
local teleportBtn = createMenuButton("Teleport", 40, Color3.fromRGB(0, 170, 0))
local markBtn = createMenuButton("Mark", 70, Color3.fromRGB(100, 0, 150))
local deleteBtn = createMenuButton("Delete", 100, Color3.fromRGB(255, 0, 0))

-------------------------------------------------
-- PANEL OPEN/CLOSE
-------------------------------------------------

local function setPanelOpen(open)
	isPanelOpen = open
	panel.Size = open and originalSize or UDim2.new(0, 90, 0, 30)

	if open then
		title.Size = UDim2.new(0, 105, 0, 30)
		title.Position = UDim2.new(0, 8, 0, 0)
		title.TextXAlignment = Enum.TextXAlignment.Left
	else
		title.Size = UDim2.new(1, 0, 0, 30)
		title.Position = UDim2.new(0, 0, 0, 0)
		title.TextXAlignment = Enum.TextXAlignment.Center
	end

	pinBtn.Visible = open
	evilBtn.Visible = open
	freezeBtn.Visible = open

	if open and isEvilMode then
		for _, btn in pairs(featureButtons) do btn.Visible = false end
		cmdBox.Visible = true
		enterBtn.Visible = true
		helpBtn.Visible = true
	else
		for _, btn in pairs(featureButtons) do btn.Visible = open end
		cmdBox.Visible = false
		enterBtn.Visible = false
		helpBtn.Visible = false
	end
end

-------------------------------------------------
-- TOGGLE PIN & EVIL MODE & FREEZE MODE
-------------------------------------------------

pinBtn.MouseButton1Click:Connect(function()
	isPinned = not isPinned
	if isPinned then
		pinBtn.BackgroundColor3 = Color3.fromRGB(0, 200, 0)
	else
		pinBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
	end
end)

evilBtn.MouseButton1Click:Connect(function()
	isEvilMode = not isEvilMode
	if isEvilMode then
		evilBtn.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
		for _, btn in pairs(featureButtons) do btn.Visible = false end
		cmdBox.Visible = true
		enterBtn.Visible = true
		helpBtn.Visible = true
	else
		evilBtn.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
		for _, btn in pairs(featureButtons) do btn.Visible = isPanelOpen end
		cmdBox.Visible = false
		enterBtn.Visible = false
		helpBtn.Visible = false
		helpPanel.Visible = false
	end
end)

-- FREEZE BUTTON LOGIC
freezeBtn.MouseButton1Click:Connect(function()
	if isFreezeActive then
		for obj, state in pairs(freezeStates) do
			if obj and obj.Parent then
				obj.Anchored = state.Anchored
				obj.CustomPhysicalProperties = state.CustomPhysicalProperties
				obj.TopSurface = state.Surfaces.Top
				obj.BottomSurface = state.Surfaces.Bottom
				obj.LeftSurface = state.Surfaces.Left
				obj.RightSurface = state.Surfaces.Right
				obj.FrontSurface = state.Surfaces.Front
				obj.BackSurface = state.Surfaces.Back

				for _, inst in ipairs(state.DisabledInstances) do
					if inst and inst.Parent then
						if inst:IsA("Constraint") then
							inst.Enabled = true
						end
					end
				end
			end
		end
		freezeStates = {}
		isFreezeActive = false
		freezeBtn.BackgroundColor3 = Color3.fromRGB(70, 70, 70)
		freezeBtn.Text = "FREEZE"
		showRainbowNotification("Unfrozen")
	else
		freezeStates = {}

		for _, obj in ipairs(workspace:GetDescendants()) do
			if obj:IsA("BasePart") then
				local model = obj:FindFirstAncestorOfClass("Model")
				if not (model and model:FindFirstChildOfClass("Humanoid")) then
					freezeStates[obj] = {
						Anchored = obj.Anchored,
						CustomPhysicalProperties = obj.CustomPhysicalProperties,
						Surfaces = {
							Top = obj.TopSurface,
							Bottom = obj.BottomSurface,
							Left = obj.LeftSurface,
							Right = obj.RightSurface,
							Front = obj.FrontSurface,
							Back = obj.BackSurface,
						},
						DisabledInstances = {}
					}

					obj.Anchored = true
					obj.AssemblyLinearVelocity = Vector3.zero
					obj.AssemblyAngularVelocity = Vector3.zero
					obj.CustomPhysicalProperties = PhysicalProperties.new(0, 1, 0, 100, 100)

					obj.TopSurface = Enum.SurfaceType.Studs
					obj.BottomSurface = Enum.SurfaceType.Studs
					obj.LeftSurface = Enum.SurfaceType.Studs
					obj.RightSurface = Enum.SurfaceType.Studs
					obj.FrontSurface = Enum.SurfaceType.Studs
					obj.BackSurface = Enum.SurfaceType.Studs

					for _, child in ipairs(obj:GetChildren()) do
						if child:IsA("BodyMover") or child:IsA("Constraint") then
							if child:IsA("Constraint") and child.Enabled then
								table.insert(freezeStates[obj].DisabledInstances, child)
								child.Enabled = false
							elseif child:IsA("BodyMover") then
								table.insert(freezeStates[obj].DisabledInstances, child)
								child.Archivable = false
								child:Destroy()
							end
						end
					end
				end
			end
		end

		isFreezeActive = true
		freezeBtn.BackgroundColor3 = Color3.fromRGB(0, 150, 255)
		freezeBtn.Text = "UNFREEZE"
		showRainbowNotification("Frozen")
	end
end)

-------------------------------------------------
-- HELPER FUNCTIONS
-------------------------------------------------

local function getObjectPosition(obj)
	if obj:IsA("BasePart") then
		return obj.Position
	elseif obj:IsA("Model") then
		if obj.PrimaryPart then return obj.PrimaryPart.Position end
		local hrp = obj:FindFirstChild("HumanoidRootPart")
		if hrp then return hrp.Position end
		local root = obj:FindFirstChild("RootPart")
		if root then return root.Position end
	end
	return nil
end

local function getTargetPart(obj)
	if obj:IsA("BasePart") then return obj end
	if obj:IsA("Model") then
		if obj.PrimaryPart then return obj.PrimaryPart end
		local hrp = obj:FindFirstChild("HumanoidRootPart")
		if hrp then return hrp end
		local head = obj:FindFirstChild("Head")
		if head then return head end
		local handle = obj:FindFirstChild("Handle")
		if handle then return handle end
		return obj:FindFirstChildWhichIsA("BasePart")
	end
	return nil
end

local function ensureLineOrigin()
	local char = player.Character
	if not char then return nil end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return nil end
	if not lineOriginAttachment or not lineOriginAttachment.Parent then
		lineOriginAttachment = Instance.new("Attachment")
		lineOriginAttachment.Name = "LineOrigin"
		lineOriginAttachment.Parent = hrp
	end
	return lineOriginAttachment
end

local function stopSpectate()
	if spectatingTarget then
		if type(spectatingTarget) == "table" and spectatingTarget.Marker then
			spectatingTarget.Marker:Destroy()
		end
		spectatingTarget = nil
		if player.Character and player.Character:FindFirstChild("Humanoid") then
			Workspace.CurrentCamera.CameraSubject = player.Character.Humanoid
		end
	end
	if spectatingPlayer then
		spectatingPlayer = nil
		if player.Character and player.Character:FindFirstChild("Humanoid") then
			Workspace.CurrentCamera.CameraSubject = player.Character.Humanoid
		end
	end
end

local function toggleLine(objOrLabel, btn)
	local isLabel = type(objOrLabel) == "table"
	local position = isLabel and objOrLabel.Position or getObjectPosition(objOrLabel)

	if activeLines[objOrLabel] then
		if activeLines[objOrLabel].Beam then activeLines[objOrLabel].Beam:Destroy() end
		if activeLines[objOrLabel].Attach then activeLines[objOrLabel].Attach:Destroy() end
		if activeLines[objOrLabel].Part then activeLines[objOrLabel].Part:Destroy() end
		activeLines[objOrLabel] = nil
		if btn then
			btn.Text = "Line"
			btn.BackgroundColor3 = Color3.fromRGB(100, 100, 100)
		end
	else
		local origin = ensureLineOrigin()
		if origin and position then
			local targetPart

			if isLabel then
				local p = Instance.new("Part")
				p.Name = "LabelLineMarker"
				p.Size = Vector3.new(1,1,1)
				p.Transparency = 1
				p.Anchored = true
				p.CanCollide = false
				p.Position = position
				p.Parent = Workspace
				targetPart = p
			else
				targetPart = getTargetPart(objOrLabel)
			end

			if targetPart then
				local attach = Instance.new("Attachment")
				attach.Parent = targetPart

				local beam = Instance.new("Beam")
				beam.Color = ColorSequence.new(isLabel and Color3.fromRGB(255, 0, 255) or Color3.fromRGB(255, 0, 0))
				beam.Transparency = NumberSequence.new(0)
				beam.LightEmission = 1
				beam.Width0 = 2
				beam.Width1 = 2
				beam.FaceCamera = true
				beam.Attachment0 = origin
				beam.Attachment1 = attach
				beam.Parent = targetPart

				activeLines[objOrLabel] = {Beam = beam, Attach = attach, Part = isLabel and targetPart or nil}
				if btn then
					btn.Text = "Hide"
					btn.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
				end
			else
				showRainbowNotification("Cannot attach line")
			end
		end
	end
end

local function spectateObject(objOrLabel, btn)
	local isLabel = type(objOrLabel) == "table"
	local position = isLabel and objOrLabel.Position or nil

	if spectatingTarget == objOrLabel then
		stopSpectate()
		if btn then
			btn.Text = "Spec"
			btn.BackgroundColor3 = Color3.fromRGB(60, 60, 60)
		end
	else
		stopSpectate()
		spectatingTarget = objOrLabel

		if isLabel then
			local p = Instance.new("Part")
			p.Name = "LabelSpecMarker"
			p.Size = Vector3.new(1,1,1)
			p.Transparency = 1
			p.Anchored = true
			p.CanCollide = false
			p.Position = position
			p.Parent = Workspace

			objOrLabel.Marker = p
			Workspace.CurrentCamera.CameraSubject = p
		else
			local targetPart = getTargetPart(objOrLabel)
			if targetPart then
				Workspace.CurrentCamera.CameraSubject = targetPart
			elseif objOrLabel:IsA("Model") and objOrLabel:FindFirstChild("Humanoid") then
				Workspace.CurrentCamera.CameraSubject = objOrLabel.Humanoid
			end
		end

		if btn then
			btn.Text = "Stop"
			btn.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
		end
	end
end

local function toggleBring(obj, btn)
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	if broughtObjects[obj] then
		if obj:IsA("Model") then
			obj:PivotTo(broughtObjects[obj])
		elseif obj:IsA("BasePart") then
			obj.CFrame = broughtObjects[obj]
		end
		broughtObjects[obj] = nil
		if btn then
			btn.Text = "Bring"
			btn.BackgroundColor3 = Color3.fromRGB(255, 180, 0)
		end
	else
		broughtObjects[obj] = obj:IsA("Model") and obj:GetPivot() or obj.CFrame
		local cf = hrp.CFrame * CFrame.new(0, 0, -5)

		if obj:IsA("Model") then
			obj:PivotTo(cf)
		elseif obj:IsA("BasePart") then
			obj.CFrame = cf
		end
		if btn then
			btn.Text = "Unbring"
			btn.BackgroundColor3 = Color3.fromRGB(0, 200, 255)
		end
	end
end

local function deleteObject(obj)
	if activeLines[obj] then
		if activeLines[obj].Beam then activeLines[obj].Beam:Destroy() end
		if activeLines[obj].Attach then activeLines[obj].Attach:Destroy() end
		activeLines[obj] = nil
	end
	if spectatingTarget == obj then
		stopSpectate()
	end
	obj:Destroy()
end

-------------------------------------------------
-- LOCAL TOOLS (e: commands)
-------------------------------------------------

local function createSpeedCoilTool()
	local tool = Instance.new("Tool")
	tool.Name = "SpeedCoil"
	tool.RequiresHandle = true
	tool.CanBeDropped = false

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1, 1, 2)
	handle.BrickColor = BrickColor.new("Bright blue")
	handle.Parent = tool

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = "rbxassetid://16606212"
	mesh.TextureId = "rbxassetid://16606214"
	mesh.Scale = Vector3.new(0.5, 0.5, 0.5)
	mesh.Parent = handle

	local baseSpeed = 16
	local currentMultiplier = 1.5
	local equipped = false

	tool.Equipped:Connect(function()
		equipped = true
		local char = player.Character
		if char then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.WalkSpeed = baseSpeed * currentMultiplier
			end
		end
		showRainbowNotification("Speed Coil: x" .. string.format("%.1f", currentMultiplier))
	end)

	tool.Unequipped:Connect(function()
		equipped = false
		currentMultiplier = 1.5
		local char = player.Character
		if char then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.WalkSpeed = baseSpeed
			end
		end
	end)

	tool.Activated:Connect(function()
		if not equipped then return end
		currentMultiplier = currentMultiplier + 0.5
		local char = player.Character
		if char then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.WalkSpeed = baseSpeed * currentMultiplier
			end
		end
		showRainbowNotification("Speed Coil: x" .. string.format("%.1f", currentMultiplier))
	end)

	return tool
end

local function createBunshinTool()
	local tool = Instance.new("Tool")
	tool.Name = "Bunshin"
	tool.RequiresHandle = false
	tool.CanBeDropped = false

	local activeClone = nil

	tool.Equipped:Connect(function()
		local char = player.Character
		if not char then return end

		if activeClone then
			activeClone:Destroy()
			activeClone = nil
		end

		char.Archivable = true
		local clone = char:Clone()
		char.Archivable = false

		for _, v in ipairs(clone:GetDescendants()) do
			if v:IsA("LocalScript") or v:IsA("Script") or v:IsA("ModuleScript") then
				v:Destroy()
			end
		end

		local hum = clone:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			hum.Health = hum.MaxHealth
			hum.WalkSpeed = 0
			hum.JumpPower = 0
			hum.PlatformStand = true
		end

		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp and clone.PrimaryPart then
			clone:PivotTo(hrp.CFrame)
		elseif hrp then
			local root = clone:FindFirstChild("HumanoidRootPart") or clone:FindFirstChildWhichIsA("BasePart")
			if root then
				root.CFrame = hrp.CFrame
			end
		end

		clone.Parent = workspace
		activeClone = clone

		showRainbowNotification("Bunshin aktif (5 menit)")

		task.delay(300, function()
			if activeClone and activeClone.Parent then
				activeClone:Destroy()
				activeClone = nil
				showRainbowNotification("Bunshin expired")
			end
		end)
	end)

	return tool
end

local function giveLocalTool(toolName)
	local backpack = player:FindFirstChild("Backpack")
	if not backpack then return end

	if backpack:FindFirstChild(toolName) or (player.Character and player.Character:FindFirstChild(toolName)) then
		showRainbowNotification(toolName .. " sudah ada di hotbar")
		return
	end

	local tool
	if toolName == "SpeedCoil" then
		tool = createSpeedCoilTool()
	elseif toolName == "Bunshin" then
		tool = createBunshinTool()
	else
		return
	end

	tool.Parent = backpack
	showRainbowNotification(toolName .. " ditambahkan ke hotbar")
end

-------------------------------------------------
-- MESH / FBX SCANNER (i:scan)
-------------------------------------------------

local function clearMeshScanRows()
	for _, child in pairs(msScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

local function performMeshScan()
	clearMeshScanRows()

	local found = {}
	local seen = {}

	local function cleanAssetId(id)
		if not id or id == "" then return nil end
		local clean = tostring(id)
			:gsub("rbxassetid://", "")
			:gsub("http://www.roblox.com/asset/%?id=", "")
			:gsub("https://www.roblox.com/asset/%?id=", "")
			:gsub("rbxhttp://", "")
		if clean == "0" or clean == "" then return nil end
		return clean
	end

	local function addMesh(obj, meshId, textureId)
		local cleanMesh = cleanAssetId(meshId)
		if not cleanMesh then return end
		if seen[cleanMesh] then return end
		seen[cleanMesh] = true

		local cleanTex = cleanAssetId(textureId)

		table.insert(found, {
			Object = obj,
			Name = obj.Name,
			MeshId = "rbxassetid://" .. cleanMesh,
			TextureId = cleanTex and ("rbxassetid://" .. cleanTex) or nil,
			Class = obj.ClassName
		})
	end

	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("MeshPart") then
			addMesh(obj, obj.MeshId, obj.TextureID)
		elseif obj:IsA("SpecialMesh") or obj:IsA("FileMesh") then
			addMesh(obj, obj.MeshId, obj.TextureId)
		end
	end

	table.sort(found, function(a, b)
		return a.Name:lower() < b.Name:lower()
	end)

	msTitle.Text = "Mesh / FBX Scanner  —  " .. #found .. " found"
	meshScanPanel.Visible = true

	if #found == 0 then
		showRainbowNotification("Tidak ada mesh ditemukan")
		return
	end

	for i, data in ipairs(found) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, -8, 0, 52)
		row.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
		row.BackgroundTransparency = 0.3
		row.LayoutOrder = i
		row.Parent = msScroll
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 6)

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.new(0.55, 0, 0, 20)
		nameLabel.Position = UDim2.new(0, 10, 0, 4)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Text = data.Name .. "  [" .. data.Class .. "]"
		nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
		nameLabel.Font = Enum.Font.GothamBold
		nameLabel.TextSize = 13
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		nameLabel.Parent = row

		local meshLabel = Instance.new("TextLabel")
		meshLabel.Size = UDim2.new(0.7, 0, 0, 18)
		meshLabel.Position = UDim2.new(0, 10, 0, 26)
		meshLabel.BackgroundTransparency = 1
		meshLabel.Text = data.MeshId
		meshLabel.TextColor3 = Color3.fromRGB(120, 200, 255)
		meshLabel.Font = Enum.Font.Gotham
		meshLabel.TextSize = 12
		meshLabel.TextXAlignment = Enum.TextXAlignment.Left
		meshLabel.TextTruncate = Enum.TextTruncate.AtEnd
		meshLabel.Parent = row

		local copyBtn = Instance.new("TextButton")
		copyBtn.Size = UDim2.new(0, 70, 0, 24)
		copyBtn.Position = UDim2.new(1, -160, 0.5, -12)
		copyBtn.BackgroundColor3 = Color3.fromRGB(0, 140, 220)
		copyBtn.Text = "Copy Mesh"
		copyBtn.TextColor3 = Color3.new(1, 1, 1)
		copyBtn.Font = Enum.Font.GothamBold
		copyBtn.TextSize = 11
		copyBtn.Parent = row
		Instance.new("UICorner", copyBtn).CornerRadius = UDim.new(0, 5)

		copyBtn.MouseButton1Click:Connect(function()
			if setclipboard then
				setclipboard(data.MeshId)
				showRainbowNotification("MeshId dicopy!")
			else
				showRainbowNotification(data.MeshId)
			end
		end)

		if data.TextureId then
			local copyTexBtn = Instance.new("TextButton")
			copyTexBtn.Size = UDim2.new(0, 70, 0, 24)
			copyTexBtn.Position = UDim2.new(1, -85, 0.5, -12)
			copyTexBtn.BackgroundColor3 = Color3.fromRGB(180, 100, 0)
			copyTexBtn.Text = "Copy Tex"
			copyTexBtn.TextColor3 = Color3.new(1, 1, 1)
			copyTexBtn.Font = Enum.Font.GothamBold
			copyTexBtn.TextSize = 11
			copyTexBtn.Parent = row
			Instance.new("UICorner", copyTexBtn).CornerRadius = UDim.new(0, 5)

			copyTexBtn.MouseButton1Click:Connect(function()
				if setclipboard then
					setclipboard(data.TextureId)
					showRainbowNotification("TextureId dicopy!")
				else
					showRainbowNotification(data.TextureId)
				end
			end)
		end
	end
end

-------------------------------------------------
-- COMMAND LOGIC
-------------------------------------------------

local function clearSearchRows()
	for _, child in pairs(srScroll:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end
	currentSearchResults = {}
end

local function handleAutoMarking()
	if autoMarkingActive then
		local char = player.Character
		if char then
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hrp then
				markedCFrame = hrp.CFrame
			end
		end
	end
end

local function showLabelList()
	clearSearchRows()
	currentSearchTerm = "Label List"

	searchResultPanel.Visible = true
	srTitle.Text = "Saved Labels (" .. #savedLabels .. ")"

	local actionBtnWidth = 45
	local actionBtnGap = 3

	local sortedLabels = {}
	local myChar = player.Character
	local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")

	for i, data in pairs(savedLabels) do
		local dist = 0
		if myHrp then
			dist = (data.Position - myHrp.Position).Magnitude
		end
		table.insert(sortedLabels, {Name = data.Name, Position = data.Position, Distance = dist, Index = i})
	end

	table.sort(sortedLabels, function(a, b) return a.Distance < b.Distance end)

	for i, data in pairs(sortedLabels) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 25)
		row.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
		row.BackgroundTransparency = 0.5
		row.LayoutOrder = math.floor(data.Distance)
		row.Parent = srScroll
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)

		local xPos = 5

		local noL = Instance.new("TextLabel")
		noL.Size = UDim2.new(0, srColWidths[1], 1, 0)
		noL.Position = UDim2.new(0, xPos, 0, 0)
		noL.BackgroundTransparency = 1
		noL.Text = tostring(i)
		noL.TextColor3 = Color3.new(1, 1, 1)
		noL.Font = Enum.Font.Gotham
		noL.TextSize = 12
		noL.Parent = row
		xPos = xPos + srColWidths[1]

		local nameL = Instance.new("TextLabel")
		nameL.Size = UDim2.new(0, srColWidths[2], 1, 0)
		nameL.Position = UDim2.new(0, xPos, 0, 0)
		nameL.BackgroundTransparency = 1
		nameL.Text = data.Name
		nameL.TextColor3 = Color3.new(1, 1, 1)
		nameL.Font = Enum.Font.Gotham
		nameL.TextSize = 12
		nameL.TextXAlignment = Enum.TextXAlignment.Left
		nameL.TextTruncate = Enum.TextTruncate.AtEnd
		nameL.Parent = row
		xPos = xPos + srColWidths[2]

		local distL = Instance.new("TextLabel")
		distL.Size = UDim2.new(0, srColWidths[3], 1, 0)
		distL.Position = UDim2.new(0, xPos, 0, 0)
		distL.BackgroundTransparency = 1
		distL.Text = string.format("%.0f", data.Distance)
		distL.TextColor3 = Color3.new(1, 1, 1)
		distL.Font = Enum.Font.Gotham
		distL.TextSize = 12
		distL.Parent = row
		xPos = xPos + srColWidths[3]

		local actionX = xPos + 5

		local function createSrBtn(text, color, callback)
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0, actionBtnWidth, 1, -4)
			b.Position = UDim2.new(0, actionX, 0, 2)
			b.BackgroundColor3 = color
			b.Text = text
			b.TextColor3 = Color3.new(1, 1, 1)
			b.Font = Enum.Font.GothamBold
			b.TextSize = 11
			b.Parent = row
			Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
			actionX = actionX + actionBtnWidth + actionBtnGap
			b.MouseButton1Click:Connect(callback)
			return b
		end

		createSrBtn("TP", Color3.fromRGB(0, 100, 200), function()
			local char = player.Character
			if char then
				local hrp = char:FindFirstChild("HumanoidRootPart")
				if hrp then
					handleAutoMarking()
					if ghostBtn:GetAttribute("Active") and ghostSphere then
						hrp.CFrame = ghostSphere.CFrame + Vector3.new(0, 3, 0)
					else
						hrp.CFrame = CFrame.new(data.Position + Vector3.new(0, 3, 0))
					end
				end
			end
		end)

		createSrBtn("Spec", Color3.fromRGB(60, 60, 60), function()
			spectateObject(data, nil)
		end)

		createSrBtn("Line", Color3.fromRGB(100, 100, 100), function()
			toggleLine(data, nil)
		end)

		createSrBtn("Del", Color3.fromRGB(200, 50, 50), function()
			for idx, v in pairs(savedLabels) do
				if v.Name == data.Name and v.Position == data.Position then
					table.remove(savedLabels, idx)
					break
				end
			end
			showLabelList()
		end)

		table.insert(currentSearchResults, {IsLabel = true, Position = data.Position, Row = row, DistLabel = distL})
	end

	srScroll.CanvasSize = UDim2.new(0, 0, 0, srLayout.AbsoluteContentSize.Y)

	if not searchLoopConnection then
		searchLoopConnection = RunService.RenderStepped:Connect(function()
			if not searchResultPanel.Visible then return end
			local myChar = player.Character
			local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")

			for i, data in pairs(currentSearchResults) do
				local isValid = false
				if data.IsLabel then
					isValid = true
				elseif data.Object and data.Object.Parent then
					isValid = true
				end

				if isValid and data.DistLabel and data.Row then
					local pos = data.Position or getObjectPosition(data.Object)
					if pos and myHrp then
						local dist = (pos - myHrp.Position).Magnitude
						data.DistLabel.Text = string.format("%.0f", dist)
						data.Row.LayoutOrder = math.floor(dist)
					else
						data.DistLabel.Text = "N/A"
						data.Row.LayoutOrder = 99999
					end
				else
					if data.Row then data.Row.Visible = false end
				end
			end
		end)
	end
end

local function performSearch(searchName)
	if #searchName < 1 then return end

	clearSearchRows()
	currentSearchTerm = searchName

	local foundObjects = {}
	local myChar = player.Character
	local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")

	for _, obj in pairs(Workspace:GetDescendants()) do
		if string.find(string.lower(obj.Name), string.lower(searchName)) then
			if obj:IsA("BasePart") or obj:IsA("Model") then
				local dist = 0
				if myHrp then
					local pos = getObjectPosition(obj)
					if pos then dist = (pos - myHrp.Position).Magnitude end
				end
				table.insert(foundObjects, {Object = obj, Distance = dist})
			end
		end
	end

	table.sort(foundObjects, function(a, b) return a.Distance < b.Distance end)

	searchResultPanel.Visible = true
	srTitle.Text = "Search: " .. searchName .. " (" .. #foundObjects .. " found)"

	local actionBtnWidth = 45
	local actionBtnGap = 3

	for i, data in pairs(foundObjects) do
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, 25)
		row.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
		row.BackgroundTransparency = 0.5
		row.LayoutOrder = math.floor(data.Distance)
		row.Parent = srScroll
		Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)

		local xPos = 5

		local noL = Instance.new("TextLabel")
		noL.Size = UDim2.new(0, srColWidths[1], 1, 0)
		noL.Position = UDim2.new(0, xPos, 0, 0)
		noL.BackgroundTransparency = 1
		noL.Text = tostring(i)
		noL.TextColor3 = Color3.new(1, 1, 1)
		noL.Font = Enum.Font.Gotham
		noL.TextSize = 12
		noL.Parent = row
		xPos = xPos + srColWidths[1]

		local nameL = Instance.new("TextLabel")
		nameL.Size = UDim2.new(0, srColWidths[2], 1, 0)
		nameL.Position = UDim2.new(0, xPos, 0, 0)
		nameL.BackgroundTransparency = 1
		nameL.Text = data.Object.Name
		nameL.TextColor3 = Color3.new(1, 1, 1)
		nameL.Font = Enum.Font.Gotham
		nameL.TextSize = 12
		nameL.TextXAlignment = Enum.TextXAlignment.Left
		nameL.TextTruncate = Enum.TextTruncate.AtEnd
		nameL.Parent = row
		xPos = xPos + srColWidths[2]

		local distL = Instance.new("TextLabel")
		distL.Size = UDim2.new(0, srColWidths[3], 1, 0)
		distL.Position = UDim2.new(0, xPos, 0, 0)
		distL.BackgroundTransparency = 1
		distL.Text = string.format("%.0f", data.Distance)
		distL.TextColor3 = Color3.new(1, 1, 1)
		distL.Font = Enum.Font.Gotham
		distL.TextSize = 12
		distL.Parent = row
		xPos = xPos + srColWidths[3]

		local actionX = xPos + 5

		local function createSrBtn(text, color, callback)
			local b = Instance.new("TextButton")
			b.Size = UDim2.new(0, actionBtnWidth, 1, -4)
			b.Position = UDim2.new(0, actionX, 0, 2)
			b.BackgroundColor3 = color
			b.Text = text
			b.TextColor3 = Color3.new(1, 1, 1)
			b.Font = Enum.Font.GothamBold
			b.TextSize = 11
			b.Parent = row
			Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
			actionX = actionX + actionBtnWidth + actionBtnGap
			b.MouseButton1Click:Connect(callback)
			return b
		end

		createSrBtn("TP", Color3.fromRGB(0, 100, 200), function()
			local char = player.Character
			if char and data.Object then
				local hrp = char:FindFirstChild("HumanoidRootPart")
				local pos = getObjectPosition(data.Object)
				if hrp and pos then
					handleAutoMarking()
					if ghostBtn:GetAttribute("Active") and ghostSphere then
						hrp.CFrame = ghostSphere.CFrame + Vector3.new(0, 3, 0)
					else
						hrp.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0))
					end
					task.wait(0.5)
					performSearch(currentSearchTerm)
				end
			end
		end)

		createSrBtn("Spec", Color3.fromRGB(60, 60, 60), function()
			spectateObject(data.Object, nil)
		end)

		local isBrought = broughtObjects[data.Object] ~= nil
		createSrBtn(isBrought and "Unbring" or "Bring", isBrought and Color3.fromRGB(0, 200, 255) or Color3.fromRGB(255, 180, 0), function()
			toggleBring(data.Object, nil)
		end)

		createSrBtn("Line", Color3.fromRGB(100, 100, 100), function()
			toggleLine(data.Object, nil)
		end)

		createSrBtn("Del", Color3.fromRGB(200, 50, 50), function()
			deleteObject(data.Object)
			task.wait(0.1)
			performSearch(currentSearchTerm)
		end)

		table.insert(currentSearchResults, {Object = data.Object, Row = row, DistLabel = distL})
	end

	srScroll.CanvasSize = UDim2.new(0, 0, 0, srLayout.AbsoluteContentSize.Y)

	if not searchLoopConnection then
		searchLoopConnection = RunService.RenderStepped:Connect(function()
			if not searchResultPanel.Visible then return end
			local myChar = player.Character
			local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")

			for i, data in pairs(currentSearchResults) do
				local isValid = false
				if data.IsLabel then
					isValid = true
				elseif data.Object and data.Object.Parent then
					isValid = true
				end

				if isValid and data.DistLabel and data.Row then
					local pos = data.Position or getObjectPosition(data.Object)
					if pos and myHrp then
						local dist = (pos - myHrp.Position).Magnitude
						data.DistLabel.Text = string.format("%.0f", dist)
						data.Row.LayoutOrder = math.floor(dist)
					else
						data.DistLabel.Text = "N/A"
						data.Row.LayoutOrder = 99999
					end
				else
					if data.Row then data.Row.Visible = false end
				end
			end
		end)
	end
end

local function openHelp()
	helpText.RichText = true
	helpText.Text = table.concat({
		"<b><font color='#63C7FF'>PANDUAN PERINTAH</font></b>",
		"",
		"<b>UMUM</b>",
		"<b>:help</b>  — menampilkan panduan ini.",
		"",
		"<b>PENCARIAN OBJEK</b>",
		"<b>w:[kata]</b>  — mencari objek di Workspace berdasarkan nama.",
		"",
		"<b>LABEL POSISI</b>",
		"<b>label:[nama]</b>  — menyimpan posisi karakter saat ini.",
		"<b>label:ls</b>  — menampilkan daftar label yang tersimpan.",
		"",
		"<b>EQUIP ITEM (LOCAL)</b>",
		"<b>e:bunshin</b> / <b>e:bunsin</b>  — Tool Bunshin (local). Equip = clone 5 menit.",
		"<b>e:coil</b>  — Speed Coil (local). Equip = 1.5×, tiap klik +0.5×.",
		"",
		"<b>MESH / FBX SCANNER</b>",
		"<b>i:scan</b>  — scan seluruh room, tampilkan MeshId yang bisa dicopy.",
		"",
		"<font color='#AEB8C4'>Semua perintah e: dan i: berjalan sepenuhnya Local Side.</font>"
	}, "\n")
	helpPanel.Visible = true
end

helpBtn.MouseButton1Click:Connect(openHelp)
helpCloseBtn.MouseButton1Click:Connect(function()
	helpPanel.Visible = false
end)

local function runCommand(rawText)
	local text = string.gsub(rawText or "", "^%s*(.-)%s*$", "%1")
	local lowerText = string.lower(text):gsub("^([%a]+):%s*", "%1:")

	if lowerText == ":help" or lowerText == "help" then
		openHelp()
		cmdBox.Text = ""
		return
	end

	local searchName = string.match(text, "^[Ww]:%s*(.+)$")
	if searchName then
		performSearch(searchName)
		cmdBox.Text = ""
		return
	end

	if string.sub(lowerText, 1, 6) == "label:" then
		local args = string.gsub(string.sub(text, 7), "^%s*(.-)%s*$", "%1")
		if string.lower(args) == "ls" then
			showLabelList()
		elseif #args > 0 then
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp then
				table.insert(savedLabels, {Name = args, Position = hrp.Position})
				showRainbowNotification("Label Saved: " .. args)
			end
		end
		cmdBox.Text = ""
		return
	end

	if lowerText == "e:bunshin" or lowerText == "e:bunsin" then
		giveLocalTool("Bunshin")
		cmdBox.Text = ""
		return
	elseif lowerText == "e:coil" then
		giveLocalTool("SpeedCoil")
		cmdBox.Text = ""
		return
	end

	if lowerText == "i:scan" then
		performMeshScan()
		cmdBox.Text = ""
		return
	end

	if text ~= "" then
		showRainbowNotification("Command tidak dikenal. Ketik :help")
		cmdBox.Text = ""
	end
end

enterBtn.MouseButton1Click:Connect(function()
	runCommand(cmdBox.Text)
end)

cmdBox.FocusLost:Connect(function(enterPressed)
	if enterPressed then
		runCommand(cmdBox.Text)
	end
end)

-------------------------------------------------
-- DRAG UI
-------------------------------------------------

makePanelTitleDraggable(title, panel, function()
	setPanelOpen(not isPanelOpen)
end)
makeDraggable(playerListPanel)
makeDraggable(searchResultPanel)
makeDraggable(meshScanPanel)
makeDraggable(helpPanel)

-------------------------------------------------
-- BUTTON TOGGLE
-------------------------------------------------

local function toggle(btn)
	local on = not btn:GetAttribute("Active")
	btn:SetAttribute("Active", on)
	btn.BackgroundColor3 = on and Color3.fromRGB(0, 200, 0) or Color3.fromRGB(70, 70, 70)
	return on
end

-------------------------------------------------
-- INFINITE JUMP
-------------------------------------------------

local function setupJump(char)
	local hum = char:WaitForChild("Humanoid")
	UserInputService.JumpRequest:Connect(function()
		if jumpBtn:GetAttribute("Active") then
			hum:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end)
end

-------------------------------------------------
-- GHOST SPHERE FEATURE
-------------------------------------------------

local function createMobileControls()
	local frame = Instance.new("Frame")
	frame.Name = "MobileGhostControls"
	frame.Size = UDim2.new(1, 0, 1, 0)
	frame.BackgroundTransparency = 1
	frame.Parent = gui

	local function mBtn(text, size, pos)
		local b = Instance.new("TextButton")
		b.Text = text
		b.Size = size
		b.Position = pos
		b.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
		b.BackgroundTransparency = 0.4
		b.TextColor3 = Color3.new(1, 1, 1)
		b.TextSize = 24
		b.Font = Enum.Font.GothamBold
		b.BorderSizePixel = 0
		b.Parent = frame
		Instance.new("UICorner", b).CornerRadius = UDim.new(0, 10)
		return b
	end

	local btnSize = UDim2.new(0, 45, 0, 45)
	local fwd = mBtn("▲", btnSize, UDim2.new(0, 60, 1, -140))
	local lft = mBtn("◄", btnSize, UDim2.new(0, 20, 1, -100))
	local rgt = mBtn("►", btnSize, UDim2.new(0, 100, 1, -100))
	local bck = mBtn("▼", btnSize, UDim2.new(0, 60, 1, -60))
	local upB = mBtn("UP", btnSize, UDim2.new(1, -145, 1, -105))
	local dnB = mBtn("DN", btnSize, UDim2.new(1, -145, 1, -60))

	return {Frame = frame, Fwd = fwd, Bck = bck, Lft = lft, Rgt = rgt, Up = upB, Dn = dnB}
end

local function toggleGhost()
	local on = toggle(ghostBtn)
	local char = player.Character
	if not char then return end
	local hum = char:FindFirstChild("Humanoid")

	if on then
		ghostSphere = Instance.new("Part")
		ghostSphere.Name = player.Name .. "_eye"
		ghostSphere.Shape = Enum.PartType.Ball
		ghostSphere.Size = Vector3.new(2, 2, 2)
		ghostSphere.Transparency = 0.7
		ghostSphere.Anchored = true
		ghostSphere.CanCollide = false
		ghostSphere.Material = Enum.Material.Neon
		ghostSphere.Color = Color3.fromRGB(255, 255, 255)

		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp then ghostSphere.CFrame = hrp.CFrame * CFrame.new(0, 2, -5) end
		ghostSphere.Parent = Workspace

		Workspace.CurrentCamera.CameraSubject = ghostSphere

		for _, part in pairs(char:GetDescendants()) do
			if part:IsA("BasePart") then part.Anchored = true end
		end
		if hum then hum.PlatformStand = true end

		local keysPressed = {}
		local moveDir = {forward = 0, strafe = 0, vertical = 0}
		local SPEED = 2

		local inputCon = UserInputService.InputBegan:Connect(function(input, gp)
			if gp then return end
			keysPressed[input.KeyCode] = true
		end)
		table.insert(ghostConnections, inputCon)

		local inputEndCon = UserInputService.InputEnded:Connect(function(input)
			keysPressed[input.KeyCode] = nil
		end)
		table.insert(ghostConnections, inputEndCon)

		if UserInputService.TouchEnabled then
			mobileControls = createMobileControls()
			local function setupMobileBtn(btn, axis, value)
				local btnCon1 = btn.InputBegan:Connect(function() moveDir[axis] = value end)
				local btnCon2 = btn.InputEnded:Connect(function() moveDir[axis] = 0 end)
				table.insert(ghostConnections, btnCon1)
				table.insert(ghostConnections, btnCon2)
			end
			setupMobileBtn(mobileControls.Fwd, "forward", 1)
			setupMobileBtn(mobileControls.Bck, "forward", -1)
			setupMobileBtn(mobileControls.Lft, "strafe", -1)
			setupMobileBtn(mobileControls.Rgt, "strafe", 1)
			setupMobileBtn(mobileControls.Up, "vertical", 1)
			setupMobileBtn(mobileControls.Dn, "vertical", -1)
		end

		local renderCon = RunService.RenderStepped:Connect(function()
			if not ghostSphere or not ghostSphere.Parent then return end
			local cam = Workspace.CurrentCamera
			local finalMove = Vector3.new(0, 0, 0)
			local camCF = cam.CFrame
			local camLook = camCF.LookVector
			local camRight = camCF.RightVector

			if keysPressed[Enum.KeyCode.W] then finalMove = finalMove + camLook end
			if keysPressed[Enum.KeyCode.S] then finalMove = finalMove - camLook end
			if keysPressed[Enum.KeyCode.D] then finalMove = finalMove + camRight end
			if keysPressed[Enum.KeyCode.A] then finalMove = finalMove - camRight end
			if keysPressed[Enum.KeyCode.Space] then finalMove = finalMove + Vector3.new(0, 1, 0) end
			if keysPressed[Enum.KeyCode.Q] then finalMove = finalMove - Vector3.new(0, 1, 0) end

			finalMove = finalMove + (camLook * moveDir.forward)
			finalMove = finalMove + (camRight * moveDir.strafe)
			finalMove = finalMove + (Vector3.new(0, 1, 0) * moveDir.vertical)

			if finalMove.Magnitude > 0 then
				ghostSphere.CFrame = ghostSphere.CFrame + (finalMove * SPEED)
			end
		end)
		table.insert(ghostConnections, renderCon)

	else
		if ghostSphere then ghostSphere:Destroy(); ghostSphere = nil end
		if mobileControls then mobileControls.Frame:Destroy(); mobileControls = nil end
		for _, conn in pairs(ghostConnections) do if conn then conn:Disconnect() end end
		ghostConnections = {}

		if char then
			for _, part in pairs(char:GetDescendants()) do
				if part:IsA("BasePart") then part.Anchored = false end
			end
		end
		if hum then hum.PlatformStand = false; Workspace.CurrentCamera.CameraSubject = hum end
	end
end

ghostBtn.MouseButton1Click:Connect(toggleGhost)

-------------------------------------------------
-- VISION (Rainbow Player ESP)
-------------------------------------------------

local rainbowConnection = nil

local function toggleVision()
	local on = toggle(visionBtn)

	if on then
		local processedPlayers = {}
		if rainbowConnection then rainbowConnection:Disconnect() end

		rainbowConnection = RunService.RenderStepped:Connect(function()
			for obj, label in pairs(objectLabels) do
				if label and label.Parent then
					local isPlayer = false
					if obj:IsA("BasePart") then
						local char = obj:FindFirstAncestorWhichIsA("Model")
						if char and Players:GetPlayerFromCharacter(char) then isPlayer = true end
					end
					if isPlayer then
						local hue = tick() % 5 / 5
						local txt = label:FindFirstChild("TextLabel")
						if txt then txt.TextColor3 = Color3.fromHSV(hue, 1, 1) end
					end
				end
			end
		end)

		for _, obj in pairs(Workspace:GetDescendants()) do
			if obj:IsA("BasePart") then
				originalTransparency[obj] = obj.Transparency
				originalColors[obj] = obj.Color
				obj.Transparency = 0

				if obj:GetAttribute("Marked") then
					obj.Color = Color3.fromRGB(0, 255, 255)
				else
					if obj.CanCollide then obj.Color = Color3.fromRGB(0, 255, 0) end
				end

				local characterModel = obj:FindFirstAncestorWhichIsA("Model")
				local playerFromCharacter = characterModel and Players:GetPlayerFromCharacter(characterModel)

				if playerFromCharacter then
					if not processedPlayers[playerFromCharacter] then
						local head = characterModel:FindFirstChild("Head")
						if head then
							local labelText = string.format("%s | %s", playerFromCharacter.Name, playerFromCharacter.DisplayName)
							local label = Instance.new("BillboardGui")
							label.Name = "NameLabel"
							label.Size = UDim2.new(0, 100, 0, 20)
							label.StudsOffset = Vector3.new(0, 2.5, 0)
							label.AlwaysOnTop = true
							label.Parent = head
							local textLabel = Instance.new("TextLabel")
							textLabel.Size = UDim2.new(1, 0, 1, 0)
							textLabel.BackgroundTransparency = 1
							textLabel.Text = labelText
							textLabel.TextColor3 = Color3.fromRGB(255, 0, 0)
							textLabel.TextStrokeTransparency = 0
							textLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
							textLabel.Font = Enum.Font.GothamBold
							textLabel.TextSize = 14
							textLabel.Parent = label
							objectLabels[head] = label
							processedPlayers[playerFromCharacter] = true
						end
					end
				else
					if obj.Name ~= "" then
						local label = Instance.new("BillboardGui")
						label.Name = "NameLabel"
						label.Size = UDim2.new(0, 100, 0, 20)
						label.StudsOffset = Vector3.new(0, 2, 0)
						label.AlwaysOnTop = true
						label.Parent = obj
						local textLabel = Instance.new("TextLabel")
						textLabel.Size = UDim2.new(1, 0, 1, 0)
						textLabel.BackgroundTransparency = 1
						textLabel.Text = obj.Name
						textLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
						textLabel.TextStrokeTransparency = 0
						textLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
						textLabel.Font = Enum.Font.Gotham
						textLabel.TextSize = 14
						textLabel.Parent = label
						objectLabels[obj] = label
					end
				end
			end
		end
	else
		if rainbowConnection then rainbowConnection:Disconnect(); rainbowConnection = nil end
		for obj, val in pairs(originalTransparency) do if obj and obj.Parent then obj.Transparency = val end end
		for obj, val in pairs(originalColors) do if obj and obj.Parent then obj.Color = val end end
		for _, label in pairs(objectLabels) do if label and label.Parent then label:Destroy() end end
		objectLabels = {}
		menu.Visible = false
	end
end

-------------------------------------------------
-- OBJECT SELECT
-------------------------------------------------

local function selectObject(obj)
	if not visionBtn:GetAttribute("Active") then return end
	if not obj or not obj:IsA("BasePart") then return end

	local time = tick()

	if obj == lastObject and time - lastClick < 0.5 then
		if selectedObject and selectedObject.Parent then
			selectedObject.Color = Color3.fromRGB(0, 255, 0)
		end
		selectedObject = obj
		selectedOriginalColor = obj.Color
		obj.Color = Color3.fromRGB(255, 0, 0)

		menu.Visible = true
		menu.Position = UDim2.new(0, panel.AbsolutePosition.X + panel.AbsoluteSize.X + 10, 0, panel.AbsolutePosition.Y)
		bringBtn.Text = broughtObjects[selectedObject] and "Unbring" or "Bring"
		markBtn.Text = "Mark"
	else
		lastObject = obj
		lastClick = time
	end
end

-------------------------------------------------
-- INPUTS
-------------------------------------------------

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		local mouse = player:GetMouse()
		if mouse.Target then selectObject(mouse.Target) end
	end
end)

UserInputService.TouchTapInWorld:Connect(function(pos, processed)
	if processed then return end
	local cam = Workspace.CurrentCamera
	local ray = cam:ViewportPointToRay(pos.X, pos.Y)
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 500)
	if result then selectObject(result.Instance) end
end)

-------------------------------------------------
-- ACTIONS (MENU)
-------------------------------------------------

bringBtn.MouseButton1Click:Connect(function()
	if not selectedObject then return end
	toggleBring(selectedObject, bringBtn)
end)

teleportBtn.MouseButton1Click:Connect(function()
	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	handleAutoMarking()

	if ghostBtn:GetAttribute("Active") and ghostSphere then
		hrp.CFrame = ghostSphere.CFrame + Vector3.new(0, 3, 0)
		return
	end

	if not selectedObject then return end
	local originalLookVector = hrp.CFrame.LookVector
	local targetPosition = selectedObject.CFrame.Position + Vector3.new(0, 5, 0)
	hrp.CFrame = CFrame.new(targetPosition, targetPosition + originalLookVector)
end)

markBtn.MouseButton1Click:Connect(function()
	if not selectedObject then return end

	if markedObjectInstance and markedObjectInstance ~= selectedObject then
		if markedObjectInstance.Parent then
			markedObjectInstance:SetAttribute("Marked", nil)
		end
	end

	markedObjectInstance = selectedObject
	markedCFrame = nil

	selectedObject:SetAttribute("Marked", true)

	if visionBtn:GetAttribute("Active") then
		selectedObject.Color = Color3.fromRGB(0, 255, 255)
	end

	markBtn.Text = "Marked!"
	showRainbowNotification("Marked Object: " .. selectedObject.Name)

	task.wait(0.5)
	markBtn.Text = "Mark"
end)

deleteBtn.MouseButton1Click:Connect(function()
	if not selectedObject then return end
	selectedObject:Destroy()
	selectedObject = nil
	menu.Visible = false
end)

-------------------------------------------------
-- MARKING & TELEPORT MAIN BUTTONS
-------------------------------------------------

markingBtn.MouseButton1Click:Connect(function()
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	markedObjectInstance = nil
	markedCFrame = hrp.CFrame
	markingBtn.Text = "Marked!"
	markingBtn.BackgroundColor3 = Color3.fromRGB(0, 200, 0)
	task.wait(0.3)
	markingBtn.Text = "Marking"
	markingBtn.BackgroundColor3 = Color3.fromRGB(0, 100, 150)
end)

tpMarkBtn.MouseButton1Click:Connect(function()
	local char = player.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	if ghostBtn:GetAttribute("Active") and ghostSphere then
		handleAutoMarking()
		hrp.CFrame = ghostSphere.CFrame + Vector3.new(0, 3, 0)
		return
	end

	if isUndoMode then
		if tempMarkCFrame then
			local currentLook = hrp.CFrame.LookVector
			hrp.CFrame = CFrame.new(tempMarkCFrame.Position, tempMarkCFrame.Position + currentLook)
		end
		isUndoMode = false
		tempMarkCFrame = nil
		if undoThread then task.cancel(undoThread) end
		tpMarkBtn.Text = "Teleport"
		tpMarkBtn.BackgroundColor3 = Color3.fromRGB(100, 0, 150)
		return
	end

	if markedObjectInstance and markedObjectInstance.Parent then
		handleAutoMarking()

		local pos = getObjectPosition(markedObjectInstance)
		if pos then
			tempMarkCFrame = hrp.CFrame
			hrp.CFrame = CFrame.new(pos + Vector3.new(0, 5, 0))

			isUndoMode = true
			tpMarkBtn.BackgroundColor3 = Color3.fromRGB(255, 100, 0)
			if undoThread then task.cancel(undoThread) end
			undoThread = task.spawn(function()
				for i = 10, 0, -1 do
					if not isUndoMode then break end
					tpMarkBtn.Text = "Undo (" .. tostring(i) .. ")"
					task.wait(1)
				end
				if isUndoMode then
					isUndoMode = false
					tempMarkCFrame = nil
					tpMarkBtn.Text = "Teleport"
					tpMarkBtn.BackgroundColor3 = Color3.fromRGB(100, 0, 150)
				end
			end)
		else
			showRainbowNotification("Object position invalid")
		end
		return
	end

	if not markedCFrame then
		if autoMarkingActive then
			markedCFrame = hrp.CFrame
			tpMarkBtn.Text = "Mark Set"
			task.wait(0.5)
			tpMarkBtn.Text = "Teleport"
		else
			tpMarkBtn.Text = "No Mark!"
			task.wait(0.5)
			tpMarkBtn.Text = "Teleport"
		end
		return
	end

	if autoMarkingActive then
		local targetCFrame = markedCFrame
		markedCFrame = hrp.CFrame
		hrp.CFrame = CFrame.new(targetCFrame.Position, targetCFrame.Position + hrp.CFrame.LookVector)

		tpMarkBtn.Text = "Jump!"
		task.wait(0.5)
		tpMarkBtn.Text = "Teleport"
	else
		tempMarkCFrame = hrp.CFrame
		hrp.CFrame = CFrame.new(markedCFrame.Position, markedCFrame.Position + hrp.CFrame.LookVector)

		isUndoMode = true
		tpMarkBtn.BackgroundColor3 = Color3.fromRGB(255, 100, 0)
		undoThread = task.spawn(function()
			for i = 10, 0, -1 do
				if not isUndoMode then break end
				tpMarkBtn.Text = "Undo (" .. tostring(i) .. ")"
				task.wait(1)
			end
			if isUndoMode then
				isUndoMode = false
				tempMarkCFrame = nil
				tpMarkBtn.Text = "Teleport"
				tpMarkBtn.BackgroundColor3 = Color3.fromRGB(100, 0, 150)
			end
		end)
	end
end)

-------------------------------------------------
-- PLAYER LIST SYSTEM
-------------------------------------------------

local isPlayerListMinimized = false

playerListBtn.MouseButton1Click:Connect(function()
	playerListPanel.Visible = not playerListPanel.Visible
end)

plMinBtn.MouseButton1Click:Connect(function()
	isPlayerListMinimized = not isPlayerListMinimized
	if isPlayerListMinimized then
		playerListPanel.Size = UDim2.new(0, 520, 0, 30)
		plMinBtn.Text = "+"
		listContainer.Visible = false
		searchBox.Visible = false
	else
		playerListPanel.Size = UDim2.new(0, 520, 0, 300)
		plMinBtn.Text = "-"
		listContainer.Visible = true
		searchBox.Visible = true
	end
end)

plCloseBtn.MouseButton1Click:Connect(function()
	playerListPanel.Visible = false
end)

local function createPlayerRow(plr, index)
	if plr == player then return end

	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 25)
	row.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
	row.BackgroundTransparency = 0.5
	row.Parent = scrollingFrame
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)

	local xPos = 5

	local noL = Instance.new("TextLabel")
	noL.Size = UDim2.new(0, colWidths[1], 1, 0)
	noL.Position = UDim2.new(0, xPos, 0, 0)
	noL.BackgroundTransparency = 1
	noL.Text = tostring(index)
	noL.TextColor3 = Color3.new(1, 1, 1)
	noL.Font = Enum.Font.Gotham
	noL.TextSize = 12
	noL.Parent = row
	xPos = xPos + colWidths[1]

	local nameL = Instance.new("TextLabel")
	nameL.Size = UDim2.new(0, colWidths[2], 1, 0)
	nameL.Position = UDim2.new(0, xPos, 0, 0)
	nameL.BackgroundTransparency = 1
	nameL.Text = plr.Name
	nameL.TextColor3 = Color3.new(1, 1, 1)
	nameL.Font = Enum.Font.Gotham
	nameL.TextSize = 12
	nameL.TextXAlignment = Enum.TextXAlignment.Left
	nameL.Parent = row
	xPos = xPos + colWidths[2]

	local nickL = Instance.new("TextLabel")
	nickL.Size = UDim2.new(0, colWidths[3], 1, 0)
	nickL.Position = UDim2.new(0, xPos, 0, 0)
	nickL.BackgroundTransparency = 1
	nickL.Text = plr.DisplayName
	nickL.TextColor3 = Color3.new(1, 1, 1)
	nickL.Font = Enum.Font.Gotham
	nickL.TextSize = 12
	nickL.TextXAlignment = Enum.TextXAlignment.Left
	nickL.Parent = row
	xPos = xPos + colWidths[3]

	local distL = Instance.new("TextLabel")
	distL.Size = UDim2.new(0, colWidths[4], 1, 0)
	distL.Position = UDim2.new(0, xPos, 0, 0)
	distL.BackgroundTransparency = 1
	distL.Text = "0"
	distL.TextColor3 = Color3.new(1, 1, 1)
	distL.Font = Enum.Font.Gotham
	distL.TextSize = 12
	distL.Parent = row
	xPos = xPos + colWidths[4]

	local tpB = Instance.new("TextButton")
	tpB.Size = UDim2.new(0, colWidths[5] - 8, 1, -4)
	tpB.Position = UDim2.new(0, xPos + 4, 0, 2)
	tpB.BackgroundColor3 = Color3.fromRGB(0, 100, 200)
	tpB.Text = "TP"
	tpB.TextColor3 = Color3.new(1, 1, 1)
	tpB.Font = Enum.Font.GothamBold
	tpB.TextSize = 11
	tpB.Parent = row
	Instance.new("UICorner", tpB).CornerRadius = UDim.new(0, 4)

	tpB.MouseButton1Click:Connect(function()
		local myChar = player.Character
		if myChar then
			local myhrp = myChar:FindFirstChild("HumanoidRootPart")
			if myhrp then
				handleAutoMarking()
				if ghostBtn:GetAttribute("Active") and ghostSphere then
					myhrp.CFrame = ghostSphere.CFrame + Vector3.new(0, 3, 0)
				else
					local char = plr.Character
					if char then
						local thrp = char:FindFirstChild("HumanoidRootPart")
						if thrp then
							local behindPos = thrp.CFrame.Position - (thrp.CFrame.LookVector * 10)
							myhrp.CFrame = CFrame.new(behindPos)
						end
					end
				end
			end
		end
	end)
	xPos = xPos + colWidths[5]

	local camB = Instance.new("TextButton")
	camB.Size = UDim2.new(0, colWidths[6] - 8, 1, -4)
	camB.Position = UDim2.new(0, xPos + 4, 0, 2)
	camB.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
	camB.Text = "Cam"
	camB.TextColor3 = Color3.new(1, 1, 1)
	camB.Font = Enum.Font.GothamBold
	camB.TextSize = 11
	camB.Parent = row
	Instance.new("UICorner", camB).CornerRadius = UDim.new(0, 4)

	camB.MouseButton1Click:Connect(function()
		if spectatingPlayer == plr then
			stopSpectate()
			camB.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
			camB.Text = "Cam"
		else
			stopSpectate()
			spectatingPlayer = plr
			if plr.Character and plr.Character:FindFirstChild("Humanoid") then
				Workspace.CurrentCamera.CameraSubject = plr.Character.Humanoid
			end
			for p, rowObj in pairs(playerRows) do
				if rowObj and rowObj.CamBtn then
					if p == spectatingPlayer then
						rowObj.CamBtn.BackgroundColor3 = Color3.fromRGB(255, 0, 0)
						rowObj.CamBtn.Text = "Stop"
					else
						rowObj.CamBtn.BackgroundColor3 = Color3.fromRGB(80, 80, 80)
						rowObj.CamBtn.Text = "Cam"
					end
				end
			end
		end
	end)
	xPos = xPos + colWidths[6]

	local lineB = Instance.new("TextButton")
	lineB.Size = UDim2.new(0, colWidths[7] - 8, 1, -4)
	lineB.Position = UDim2.new(0, xPos + 4, 0, 2)
	lineB.BackgroundColor3 = Color3.fromRGB(100, 100, 100)
	lineB.Text = "Line"
	lineB.TextColor3 = Color3.new(1, 1, 1)
	lineB.Font = Enum.Font.GothamBold
	lineB.TextSize = 11
	lineB.Parent = row
	Instance.new("UICorner", lineB).CornerRadius = UDim.new(0, 4)

	lineB.MouseButton1Click:Connect(function()
		if plr.Character then
			toggleLine(plr.Character, lineB)
		else
			showRainbowNotification("Player character not found")
		end
	end)

	playerRows[plr] = {
		Row = row,
		DistLabel = distL,
		CamBtn = camB,
		NameLabel = nameL,
		NickLabel = nickL,
		LineBtn = lineB
	}
end

RunService.RenderStepped:Connect(function()
	local myChar = player.Character
	if not myChar then return end
	local myHrp = myChar:FindFirstChild("HumanoidRootPart")
	if not myHrp then return end

	for plr, data in pairs(playerRows) do
		if plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") then
			local dist = (plr.Character.HumanoidRootPart.Position - myHrp.Position).Magnitude
			data.DistLabel.Text = string.format("%.0f", dist)
			data.Row.LayoutOrder = math.floor(dist)
		else
			data.DistLabel.Text = "N/A"
			data.Row.LayoutOrder = 99999
		end
	end
end)

searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	local text = string.lower(searchBox.Text)
	for plr, data in pairs(playerRows) do
		local name = string.lower(plr.Name)
		local nick = string.lower(plr.DisplayName)
		if text == "" or string.find(name, text) or string.find(nick, text) then
			data.Row.Visible = true
		else
			data.Row.Visible = false
		end
	end
	scrollingFrame.CanvasPosition = Vector2.new(0, 0)
end)

local function initPlayerList()
	for _, data in pairs(playerRows) do
		if data.Row then
			data.Row:Destroy()
		end
	end
	playerRows = {}
	local i = 1
	for _, plr in pairs(Players:GetPlayers()) do
		if plr ~= player then
			createPlayerRow(plr, i)
			i = i + 1
		end
	end
	plTitle.Text = "Player ("..(i-1).." Player)"
	scrollingFrame.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y)
end

listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	scrollingFrame.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y)
end)

Players.PlayerAdded:Connect(function(plr)
	task.wait(1)
	initPlayerList()
end)

Players.PlayerRemoving:Connect(function(plr)
	if plr.Character and activeLines[plr.Character] then
		toggleLine(plr.Character, playerRows[plr] and playerRows[plr].LineBtn)
	end

	if playerRows[plr] then
		if playerRows[plr].Row then
			playerRows[plr].Row:Destroy()
		end
		playerRows[plr] = nil
	end

	if spectatingPlayer == plr then
		stopSpectate()
	end

	initPlayerList()
end)

initPlayerList()

-------------------------------------------------
-- EVENTS
-------------------------------------------------

visionBtn.MouseButton1Click:Connect(toggleVision)

jumpBtn.MouseButton1Click:Connect(function()
	local on = toggle(jumpBtn)
	if on and player.Character then setupJump(player.Character) end
end)

player.CharacterAdded:Connect(function(c)
	task.wait(0.5)
	setupJump(c)
	if ghostBtn:GetAttribute("Active") then toggleGhost() end
end)

-- Pastikan panel mulai terbuka
setPanelOpen(true)

print("[SKIZOO] Tools UI Rev 29 loaded successfully!")
