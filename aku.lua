

local Players = game:GetService("Players")
local player = Players.LocalPlayer

player.CameraMaxZoomDistance = 10000
player.CameraMinZoomDistance = 0.5

local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TeleportService = game:GetService("TeleportService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local MarketplaceService = game:GetService("MarketplaceService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")

local playerGui = player:WaitForChild("PlayerGui")

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)
local GREEN = Color3.fromRGB(0, 140, 60)
local themeTextColor, themePanelColor = WHITE, BLACK
local themeOnColor, themeOffColor = GREEN, BLACK
local themeHeaderColor = Color3.fromRGB(18, 18, 18)
local themeOpenColor = BLACK
local panelTransparency, buttonTransparency = 0.3, 0.5

local function paintState(btn, on)
	btn.BackgroundColor3 = on and themeOnColor or themeOffColor
	btn.TextColor3 = themeTextColor
	btn.BackgroundTransparency = buttonTransparency
end

local BOLD_ITALIC = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic)
local BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)

local isTouch = UIS.TouchEnabled and not UIS.KeyboardEnabled

local MAX_TP_DISTANCE = 1000
local TP_TAP_TIME = 0.3
local TP_HOLD_DELAY = 0.35
local TP_REPEAT = 0.2
local FTP_MODE = "smooth"
local FTP_SMOOTH_TIME = 0.6
local FACE_FORWARD = false
local TRIP_DURATION = 4
local tripActive = false
local tripToken = 0
local TAG_NEAR_DISTANCE = 80
local TAG_H = 30
local CIRCLE_SIZE = 28
local joinTime = os.time()
local currentFps = 0

local loadedExternal = {}
local EXT_IY  = "https://raw.githubusercontent.com/axenor11/infiniteYeild/refs/heads/main/iy.lua"
local EXT_DEX = "https://raw.githubusercontent.com/axenor11/dex/refs/heads/main/mdex.lua"
-- Third-party Emotes GUI source (loaded from its original URL; not copied into this file).
local EXT_EMOTES = "https://raw.githubusercontent.com/7yd7/Hub/refs/heads/Branch/GUIS/Emotes.lua"

local function loadExternal(key, url, label)
	if loadedExternal[key] then return end
	loadedExternal[key] = true
	task.spawn(function()
		local ok, err = pcall(function() loadstring(game:HttpGet(url))() end)
		if not ok then
			loadedExternal[key] = nil
			pcall(function() player:Chat("[aku] " .. label .. " fail: " .. tostring(err)) end)
		end
	end)
end

-- THIRD-PARTY EMOTES GUI INTEGRATION
-- The original 7yd7 script is fetched from its author's URL.
local function getEmotesWheel()
	local core = game:GetService("CoreGui")
	local robloxGui = core:FindFirstChild("RobloxGui")
	local menu = robloxGui and robloxGui:FindFirstChild("EmotesMenu")
	local children = menu and menu:FindFirstChild("Children")
	local mainFrame = children and children:FindFirstChild("Main")
	return mainFrame and mainFrame:FindFirstChild("EmotesWheel")
end

local function setEmotesMenuVisible(visible)
	pcall(function()
		game:GetService("GuiService"):SetEmotesMenuOpen(visible)
	end)
	local wheel = getEmotesWheel()
	if wheel then
		pcall(function() wheel.Visible = visible end)
	end
end

local function ensureEmotesLoaded(searchTerm, openOnly)
	loadExternal("emotes", EXT_EMOTES, "Emotes")
	task.spawn(function()
		local deadline = os.clock() + 15
		repeat
			if type(searchEmotes) == "function" then break end
			task.wait(0.2)
		until os.clock() >= deadline

		if type(searchEmotes) ~= "function" then
			pcall(function() player:Chat("[aku] Emotes script did not initialize.") end)
			return
		end

		if not openOnly and searchTerm and searchTerm ~= "" then
			pcall(function() searchEmotes(searchTerm) end)
		end
		setEmotesMenuVisible(true)
	end)
end

local function toggleEmotesMenu()
	local wheel = getEmotesWheel()
	local currentlyVisible = wheel and wheel.Visible == true
	if currentlyVisible then
		setEmotesMenuVisible(false)
	else
		ensureEmotesLoaded(nil, true)
	end
end

local function trim(s) return (tostring(s):gsub("^%s+", ""):gsub("%s+$", "")) end

-- CLEANUP / UNLOAD
local allConnections, allGuis, unloadCallbacks = {}, {}, {}
local function trackConn(c) table.insert(allConnections, c); return c end
local function registerUnload(fn) table.insert(unloadCallbacks, fn) end
local function doUnload()
	for _, fn in ipairs(unloadCallbacks) do pcall(fn) end
	for _, c in ipairs(allConnections) do pcall(function() c:Disconnect() end) end
	for _, g in ipairs(allGuis) do pcall(function() g:Destroy() end) end
	allConnections, allGuis, unloadCallbacks = {}, {}, {}
end

-- WINDOW DRAG + RESIZE (title-bar drag only; dragging never restores a minimized panel)
local topZ = 10
local activeDrag = nil
local activeResize = nil

local function makeDraggable(frame, dragArea, titleLabel)
	local connMove, connEnd
	local function beginDrag(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then return end
		if activeDrag then return end
		activeDrag = frame
		local startPos = frame.Position
		local startMouse = input.Position
		topZ += 1
		frame.ZIndex = topZ
		if connMove then connMove:Disconnect() end
		if connEnd then connEnd:Disconnect() end
		connMove = UIS.InputChanged:Connect(function(inp)
			if activeDrag ~= frame then return end
			if inp.UserInputType == Enum.UserInputType.MouseMovement
				or inp.UserInputType == Enum.UserInputType.Touch then
				local camera = workspace.CurrentCamera
				local viewport = camera and camera.ViewportSize
				if not viewport or viewport.X <= 0 or viewport.Y <= 0 then return end
				local d = inp.Position - startMouse
				frame.Position = UDim2.fromScale(
					startPos.X.Scale + d.X / viewport.X,
					startPos.Y.Scale + d.Y / viewport.Y)
			end
		end)
		connEnd = UIS.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1
				or inp.UserInputType == Enum.UserInputType.Touch then
				activeDrag = nil
				if connMove then connMove:Disconnect() connMove = nil end
				if connEnd then connEnd:Disconnect() connEnd = nil end
			end
		end)
	end
	(dragArea or frame).InputBegan:Connect(beginDrag)
	if titleLabel and titleLabel ~= dragArea then
		titleLabel.InputBegan:Connect(beginDrag)
	end
end

local function makeResizable(frame, handle, minWidth, maxWidth, minHeight, maxHeight, isMinimized, onResize)
	local resizing = false
	local resizeStart, startWidth, startHeight
	handle.InputBegan:Connect(function(input)
		if isMinimized and isMinimized() then return end
		if activeResize then return end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then return end
		activeResize = frame
		resizing = true
		resizeStart = input.Position
		startWidth = frame.Size.X.Scale
		startHeight = frame.Size.Y.Scale
		topZ += 1
		frame.ZIndex = topZ
	end)
	trackConn(UIS.InputChanged:Connect(function(input)
		if not resizing or activeResize ~= frame then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch then return end
		local camera = workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize
		if not viewport or viewport.X <= 0 or viewport.Y <= 0 then return end
		local delta = input.Position - resizeStart
		local width = math.clamp(startWidth + delta.X / viewport.X, minWidth, maxWidth)
		local height = math.clamp(startHeight + delta.Y / viewport.Y, minHeight, maxHeight)
		frame.Size = UDim2.fromScale(width, height)
		if onResize then onResize(width, height) end
	end))
	trackConn(UIS.InputEnded:Connect(function(input)
		if not resizing then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			resizing = false
			activeResize = nil
		end
	end))
end

local function addResizeHandle(frame, isMinimized, onResize)
	local handle = Instance.new("TextButton")
	handle.Name = "ResizeHandle"
	handle.AnchorPoint = Vector2.new(1, 1)
	handle.Position = UDim2.fromScale(1, 1)
	handle.Size = UDim2.fromOffset(18, 18)
	handle.BackgroundTransparency = 1
	handle.BorderSizePixel = 0
	handle.AutoButtonColor = false
	handle.Text = "◢"
	handle.TextColor3 = Color3.fromRGB(165, 165, 165)
	handle.TextSize = 14
	handle.FontFace = BOLD
	handle.Parent = frame
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 4)
	corner.Parent = handle
	makeResizable(frame, handle, 0.12, 0.40, 0.12, 0.45, isMinimized, onResize)
	return handle
end

local function findPlayer(query)
	query = trim(query):lower()
	if query == "" then return nil end
	local prefixMatch, subMatch
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			local n, d = p.Name:lower(), p.DisplayName:lower()
			if n == query or d == query then return p end
			if not prefixMatch and (n:sub(1, #query) == query or d:sub(1, #query) == query) then prefixMatch = p end
			if not subMatch and (n:find(query, 1, true) or d:find(query, 1, true)) then subMatch = p end
		end
	end
	return prefixMatch or subMatch
end
local function isMe(query)
	query = trim(query):lower()
	if query == "" then return false end
	return player.Name:lower():find(query, 1, true) ~= nil
		or player.DisplayName:lower():find(query, 1, true) ~= nil
end
local function getRoot()
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart"), char
end
local function getHumanoid()
	local char = player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end
local function playerPosition(p)
	local ch = p.Character
	if not ch then return nil end
	local r = ch:FindFirstChild("HumanoidRootPart")
	if r then return r.Position end
	if ch:FindFirstChildWhichIsA("BasePart") then
		local ok, cf = pcall(function() return ch:GetPivot() end)
		if ok then return cf.Position end
	end
	return nil
end
local function waitPlayerPosition(p, t)
	local t0 = os.clock()
	repeat
		local pos = playerPosition(p)
		if pos then return pos end
		task.wait(0.1)
	until os.clock() - t0 > t
	return nil
end

local moveToken, currentTween, noclipSaved = 0, nil, {}

local function faceDirection()
	-- Use the camera's horizontal forward direction so FTP faces where
	-- the player is looking, rather than preserving a possibly stale root rotation.
	local camera = workspace.CurrentCamera
	if camera then
		local look = camera.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 then return flat.Unit end
	end
	local root = getRoot()
	if root then
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.01 then return flat.Unit end
	end
	return Vector3.new(0, 0, -1)
end

local function findSafeSpot(pos, char)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	params.RespectCanCollide = true
	for i = 0, 12 do
		local p = pos + Vector3.new(0, i * 2, 0)
		if #workspace:GetPartBoundsInBox(CFrame.new(p), Vector3.new(2.5, 4.5, 2), params) == 0 then
			return p
		end
	end
	return pos
end

local function teleportTo(position, duration, instant, faceForwardForThisTeleport)
	local root, char = getRoot()
	if not root then return end
	moveToken += 1
	local my = moveToken
	if currentTween then currentTween:Cancel() end
	if not instant then position = findSafeSpot(position, char) end
	-- Face-forward is opt-in for FTP only; other teleports preserve current facing.
	local target
	if faceForwardForThisTeleport == true then
		target = CFrame.lookAt(position, position + faceDirection())
	else
		target = CFrame.new(position) * (root.CFrame - root.Position)
	end
	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and d.CanCollide then
			noclipSaved[d] = true
			d.CanCollide = false
		end
	end
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	if instant then
		root.CFrame = target
		for d in pairs(noclipSaved) do
			if d.Parent then d.CanCollide = true end
			noclipSaved[d] = nil
		end
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.zero
		return
	end
	duration = duration or FTP_SMOOTH_TIME
	local tw = TweenService:Create(root, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = target })
	currentTween = tw
	tw.Completed:Connect(function()
		if my ~= moveToken then return end
		currentTween = nil
		for d in pairs(noclipSaved) do
			if d.Parent then d.CanCollide = true end
			noclipSaved[d] = nil
		end
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.zero
	end)
	tw:Play()
end

local function respawn()
	local root, char = getRoot()
	if not root or not char then return end

	-- Remember the exact position and facing direction where !re was used.
	local returnCFrame = root.CFrame
	local oldCharacter = char

	task.spawn(function()
		local newCharacter
		local connection
		connection = player.CharacterAdded:Connect(function(character)
			if character ~= oldCharacter then
				newCharacter = character
				if connection then connection:Disconnect() end
			end
		end)

		pcall(function()
			local hum = oldCharacter:FindFirstChildOfClass("Humanoid")
			if hum then hum.Health = 0 end
			oldCharacter:BreakJoints()
		end)

		local deadline = os.clock() + 10
		while not newCharacter and os.clock() < deadline do
			task.wait()
		end
		if connection then connection:Disconnect() end
		if not newCharacter then return end

		local newRoot = newCharacter:WaitForChild("HumanoidRootPart", 10)
		if not newRoot or not newRoot.Parent then return end
		task.wait()
		pcall(function()
			newCharacter:PivotTo(returnCFrame)
			newRoot.AssemblyLinearVelocity = Vector3.zero
			newRoot.AssemblyAngularVelocity = Vector3.zero
		end)
	end)
end
local function rejoin()
	if #Players:GetPlayers() > 1 then
		TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
	else
		TeleportService:Teleport(game.PlaceId, player)
	end
end
local function toColor(v, default)
	if typeof(v) == "Color3" then return v end
	if type(v) == "table" and v[1] and v[2] and v[3] then
		return Color3.fromRGB(math.clamp(v[1], 0, 255), math.clamp(v[2], 0, 255), math.clamp(v[3], 0, 255))
	end
	if type(v) == "string" then
		local r, g, b = v:match("(%d+)%D+(%d+)%D+(%d+)")
		if r then return Color3.fromRGB(math.clamp(tonumber(r), 0, 255), math.clamp(tonumber(g), 0, 255), math.clamp(tonumber(b), 0, 255)) end
		local hex = v:match("^#(%x%x%x%x%x%x)$")
		if hex then return Color3.fromHex(hex) end
	end
	return default
end
local function parseCoords(text)
	local nums = {}
	for n in tostring(text):gmatch("-?%d*%.?%d+") do table.insert(nums, tonumber(n)) end
	if #nums >= 3 then return Vector3.new(nums[1], nums[2], nums[3]) end
	return nil
end

local function doTrip()
	local char = player.Character
	if not char then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	if hum and root then hum:ChangeState(0); root.Velocity = root.CFrame.LookVector * 30 end
end
local function startTrip()
	if tripActive then return end
	tripActive = true
	doTrip()
	tripToken += 1
	local my = tripToken
	task.delay(TRIP_DURATION, function() if tripToken == my then tripActive = false end end)
end
local function stopTrip()
	if not tripActive then return end
	tripActive = false
	tripToken += 1
end

local playerbanned, GiveTag, RemoveTag, TagTitle, TagBgColor, TagTextColor, TagEffectColor
local TagParticle, TagShape, TagFont, TagEffect

-- BAN
do
	local BAN_TITLE = "YOU ARE BANNED"
	local BAN_MESSAGE = "You have been banned from this game.\nIf you think this is a mistake, you can appeal by messaging aku.lua on Instagram or Discord."
	local BAN_KICK_MESSAGE = "You are banned from this game. To appeal, message aku.lua on Instagram or Discord."
	local banActive = false
	local function showBanScreen()
		if banActive then return end
		banActive = true
		local function build()
			local old = playerGui:FindFirstChild("AkuBanScreen")
			if old then old:Destroy() end
			local sg = Instance.new("ScreenGui")
			sg.Name = "AkuBanScreen"
			sg.IgnoreGuiInset = true
			sg.ResetOnSpawn = false
			sg.DisplayOrder = 999999
			sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
			local bg = Instance.new("TextButton")
			bg.Size = UDim2.fromScale(1, 1)
			bg.BackgroundColor3 = BLACK
			bg.BorderSizePixel = 0
			bg.AutoButtonColor = false
			bg.Text = ""
			bg.Modal = true
			bg.Parent = sg
			local t = Instance.new("TextLabel")
			t.AnchorPoint = Vector2.new(0.5, 0.5)
			t.Position = UDim2.fromScale(0.5, 0.33)
			t.Size = UDim2.new(0.9, 0, 0, 0.15)
			t.BackgroundTransparency = 1
			t.Text = BAN_TITLE
			t.TextColor3 = WHITE
			t.TextScaled = true
			t.FontFace = BOLD
			t.Parent = bg
			local c = Instance.new("UITextSizeConstraint")
			c.MaxTextSize = 64; c.Parent = t
			local m = Instance.new("TextLabel")
			m.AnchorPoint = Vector2.new(0.5, 0.5)
			m.Position = UDim2.fromScale(0.5, 0.52)
			m.Size = UDim2.new(0.8, 0, 0, 0.2)
			m.BackgroundTransparency = 1
			m.Text = BAN_MESSAGE
			m.TextColor3 = Color3.fromRGB(210, 210, 210)
			m.TextWrapped = true
			m.TextScaled = true
			m.FontFace = BOLD
			m.Parent = bg
			local msc = Instance.new("UITextSizeConstraint")
			msc.MaxTextSize = 22; msc.Parent = m
			local leave = Instance.new("TextButton")
			leave.AnchorPoint = Vector2.new(0.5, 0.5)
			leave.Position = UDim2.fromScale(0.5, 0.72)
			leave.Size = UDim2.new(0.2, 0, 0, 0.08)
			leave.BackgroundColor3 = WHITE
			leave.BorderSizePixel = 0
			leave.AutoButtonColor = false
			leave.Text = "Leave"
			leave.TextColor3 = BLACK
			leave.TextScaled = true
			leave.FontFace = BOLD
			leave.Parent = bg
			local leaveCorner = Instance.new("UICorner")
			leaveCorner.CornerRadius = UDim.new(0, 6)
			leaveCorner.Parent = leave
			leave.MouseButton1Click:Connect(function() player:Kick(BAN_KICK_MESSAGE) end)
			sg.Parent = playerGui
		end
		task.spawn(function()
			while true do
				if not playerGui:FindFirstChild("AkuBanScreen") then build() end
				local mainGui = playerGui:FindFirstChild("AkuGui")
				if mainGui then mainGui.Enabled = false end
				pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
				local hum = getHumanoid()
				if hum then hum.WalkSpeed = 0 hum.JumpPower = 0 hum.JumpHeight = 0 end
				task.wait(0.3)
			end
		end)
	end
	playerbanned = function(name)
		name = trim(name):lower()
		if name == "" then return end
		if player.Name:lower() == name or player.DisplayName:lower() == name then showBanScreen() end
	end
end

-- MAIN GUI
local function roundControl(control)
	if not (control:IsA("TextButton") or control:IsA("TextBox")) then return end
	local corner = control:FindFirstChildOfClass("UICorner")
	if not corner then
		corner = Instance.new("UICorner")
		corner.Parent = control
	end
	corner.CornerRadius = UDim.new(0, 6)
	for _, child in ipairs(control:GetChildren()) do
		if child:IsA("UIStroke") then child:Destroy() end
	end
end

local gui = Instance.new("ScreenGui")
gui.Name = "AkuGui"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui
table.insert(allGuis, gui)

gui.DescendantAdded:Connect(function(obj)
	if obj:IsA("TextButton") or obj:IsA("TextBox") then
		task.defer(function()
			if obj.Parent then roundControl(obj) end
		end)
	end
end)

local comButton = Instance.new("TextButton")
comButton.Name = "ComButton"
comButton.AnchorPoint = Vector2.new(1, 0)
comButton.Position = UDim2.new(1, -12, 0, 12)
comButton.Size = isTouch and UDim2.fromOffset(70, 30) or UDim2.fromOffset(90, 36)
comButton.BackgroundColor3 = BLACK
comButton.BorderSizePixel = 0
comButton.AutoButtonColor = false
comButton.Text = "Com."
comButton.TextColor3 = WHITE
comButton.TextSize = isTouch and 16 or 20
comButton.FontFace = BOLD
comButton.Parent = gui
roundControl(comButton)

local fpsLabel = Instance.new("TextLabel")
fpsLabel.Name = "FpsLabel"
fpsLabel.AnchorPoint = Vector2.new(1, 0)
fpsLabel.Position = isTouch and UDim2.new(1, -92, 0, 12) or UDim2.new(1, -110, 0, 12)
fpsLabel.Size = isTouch and UDim2.fromOffset(70, 30) or UDim2.fromOffset(84, 36)
fpsLabel.BackgroundColor3 = BLACK
fpsLabel.BackgroundTransparency = 0.3
fpsLabel.BorderSizePixel = 0
fpsLabel.Text = "FPS 0"
fpsLabel.TextColor3 = WHITE
fpsLabel.TextSize = isTouch and 15 or 18
fpsLabel.FontFace = BOLD
fpsLabel.Visible = true
fpsLabel.Parent = gui
local fpsCorner = Instance.new("UICorner")
fpsCorner.CornerRadius = UDim.new(0, 6)
fpsCorner.Parent = fpsLabel

local coordLabel = Instance.new("TextLabel")
coordLabel.Name = "CoordLabel"
coordLabel.AnchorPoint = Vector2.new(0.5, 0)
coordLabel.Position = UDim2.new(0.5, 0, 0, 0.08)
coordLabel.Size = UDim2.new(0.3, 0, 0.05, 0)
coordLabel.BackgroundColor3 = BLACK
coordLabel.BackgroundTransparency = 0.3
coordLabel.BorderSizePixel = 0
coordLabel.Text = ""
coordLabel.TextColor3 = WHITE
coordLabel.TextScaled = true
coordLabel.FontFace = BOLD
coordLabel.Visible = false
coordLabel.Parent = gui
local csc0 = Instance.new("UITextSizeConstraint")
csc0.MaxTextSize = 20; csc0.MinTextSize = 8; csc0.Parent = coordLabel
local coordCorner = Instance.new("UICorner")
coordCorner.CornerRadius = UDim.new(0, 6)
coordCorner.Parent = coordLabel

local function styleButton(btn)
	btn.BackgroundColor3 = themeOffColor
	btn.BackgroundTransparency = buttonTransparency
	btn.BorderSizePixel = 0
	btn.TextColor3 = themeTextColor
	btn.FontFace = BOLD
	roundControl(btn)
end

local uiTextScale = 1
local scaledTextObjects = {}
local function refreshScaledText()
	local roots = {}
	for _, name in ipairs({ "AkuGui", "AkuFlyGui", "AkuAnimGui" }) do
		local g = playerGui:FindFirstChild(name)
		if g then
			-- only panels, not the Com button / FPS / coords
			for _, child in ipairs(g:GetChildren()) do
				if child:IsA("Frame") then table.insert(roots, child) end
			end
		end
	end
	for _, root in ipairs(roots) do
		for _, obj in ipairs(root:GetDescendants()) do
			local parent = obj.Parent
			if obj:IsA("GuiObject") and parent and parent:IsA("ScrollingFrame") then
				local h = obj:GetAttribute("BaseH")
				if not h then
					h = obj.Size.Y.Offset > 0 and obj.Size.Y.Offset or 24
					obj:SetAttribute("BaseH", h)
				end
				obj.Size = UDim2.new(obj.Size.X.Scale, obj.Size.X.Offset, 0, math.floor(h * uiTextScale + 0.5))
				if obj:IsA("TextButton") or obj:IsA("TextLabel") or obj:IsA("TextBox") then
					obj.AutomaticSize = Enum.AutomaticSize.Y
					obj.TextWrapped = true
				end
			end
			if obj:IsA("TextButton") or obj:IsA("TextLabel") or obj:IsA("TextBox") then
				local info = scaledTextObjects[obj]
				if not info then
					info = { max = math.max(8, obj.TextSize) }
					scaledTextObjects[obj] = info
				end
				local c = obj:FindFirstChildOfClass("UITextSizeConstraint")
				if c then c:Destroy() end
				obj.TextScaled = false
				obj.TextSize = math.floor(info.max * uiTextScale + 0.5)
			end
		end
	end
end
local function makeScaledText(obj, maxSize, minSize)
	obj.TextScaled = true
	if obj:IsA("TextButton") or obj:IsA("TextBox") then
		obj.TextWrapped = false
	end
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = maxSize or 20
	c.MinTextSize = minSize or 8
	c.Parent = obj
	scaledTextObjects[obj] = { max = maxSize or 20 }
end

local function addBox(parent, placeholder, default, hFrac)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, 0, 0, 26)
	box.Text = default or ""
	box.PlaceholderText = placeholder
	box.ClearTextOnFocus = false
	box.Parent = parent
	styleButton(box)
	makeScaledText(box, 15, 8)
	box.PlaceholderColor3 = Color3.fromRGB(150, 150, 150)
	return box
end

local function addButton(parent, text, callback, hFrac)
	local btn = Instance.new("TextButton")
	btn.Name = text
	btn.Size = UDim2.new(1, 0, 0, 28)
	btn.AutoButtonColor = false
	btn.Text = text
	btn.Parent = parent
	styleButton(btn)
	makeScaledText(btn, 15, 6)
	btn.TextWrapped = false
	btn.MouseEnter:Connect(function() btn.BackgroundTransparency = math.max(0, buttonTransparency - 0.2) end)
	btn.MouseLeave:Connect(function() btn.BackgroundTransparency = buttonTransparency end)
	if callback then btn.MouseButton1Click:Connect(callback) end
	return btn
end

local function addToggle(parent, name, default, onChange)
	local state = default
	local btn
	local function refresh()
		btn.Text = name .. "  [" .. (state and "ON" or "OFF") .. "]"
		btn:SetAttribute("AkuToggleOn", state)
		btn:SetAttribute("AkuToggleOff", not state)
		paintState(btn, state)
	end
	btn = addButton(parent, name, function()
		state = not state
		refresh()
		onChange(state)
	end)
	btn.Name = name
	refresh()
	onChange(state)
	local function set(v)
		if v == state then return end
		state = v
		refresh()
		onChange(v)
	end
	return btn, set
end

local function addSection(parent, text)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = Color3.fromRGB(170, 170, 170)
	l.FontFace = BOLD
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Parent = parent
	makeScaledText(l, 13, 8)
	return l
end

local function addRow(parent)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0.15, 0)
	l.BackgroundTransparency = 1
	l.Text = ""
	l.TextColor3 = WHITE
	l.FontFace = BOLD
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	makeScaledText(l, 15, 8)
	return l
end

local function createPanel(titleText, wFrac, hFrac, opts)
	opts = opts or {}
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Size = UDim2.fromScale(wFrac, hFrac)
	frame.Position = UDim2.fromScale((1 - wFrac) / 2, (1 - hFrac) / 2)
	frame.Name = "AkuPanelFrame"
	frame.BackgroundColor3 = themePanelColor
	frame.BackgroundTransparency = panelTransparency
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Active = true
	frame.ClipsDescendants = true
	frame.ZIndex = 10
	frame.Parent = gui

	local titleBar = Instance.new("Frame")
	titleBar.Size = UDim2.new(1, 0, 0, 28)
	titleBar.Name = "AkuTitleBar"
	titleBar.BackgroundColor3 = themeHeaderColor
	titleBar.BackgroundTransparency = 0.05
	titleBar.BorderSizePixel = 0
	titleBar.Active = true
	titleBar.Parent = frame

	local dragArea = Instance.new("Frame")
	dragArea.Name = "DragArea"
	dragArea.Size = UDim2.new(1, -58, 1, 0)
	dragArea.BackgroundTransparency = 1
	dragArea.Active = true
	dragArea.ZIndex = 1
	dragArea.Parent = titleBar

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -62, 1, 0)
	titleLbl.Position = UDim2.fromOffset(8, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = titleText
	titleLbl.TextColor3 = WHITE
	titleLbl.FontFace = BOLD_ITALIC
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.Active = true
	titleLbl.ZIndex = 2
	titleLbl.Parent = titleBar
	makeScaledText(titleLbl, 15, 7)
	titleLbl.TextWrapped = false

	local divider = Instance.new("Frame")
	divider.Size = UDim2.new(1, 0, 0, 1)
	divider.Position = UDim2.new(0, 0, 1, -1)
	divider.BackgroundColor3 = Color3.fromRGB(90, 90, 90)
	divider.BackgroundTransparency = 0.25
	divider.BorderSizePixel = 0
	divider.Parent = titleBar

	local function smallBtn(text, rightOffset)
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.new(1, -rightOffset, 0, 0)
		b.Size = UDim2.fromOffset(28, 28)
		b.AutoButtonColor = false
		b.Text = text
		b.TextWrapped = false
		b.Parent = titleBar
		b.ZIndex = 5
		styleButton(b)
		b.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
		makeScaledText(b, 14, 8)
		return b
	end

	local body = Instance.new("Frame")
	body.Position = UDim2.fromOffset(0, 28)
	body.Size = UDim2.new(1, 0, 1, -28)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ClipsDescendants = true
	body.Parent = frame

	local searchBox
	local scroll
	local rightScroll

	local function makeScroll(position, size)
		local target = Instance.new("ScrollingFrame")
		target.Position = position
		target.Size = size
		target.BackgroundTransparency = 1
		target.BorderSizePixel = 0
		target.ScrollBarThickness = 4
		target.ScrollBarImageColor3 = WHITE
		target.CanvasSize = UDim2.new()
		target.AutomaticCanvasSize = Enum.AutomaticSize.Y
		target.ClipsDescendants = true
		target.Parent = body

		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 4)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = target
		layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			task.defer(function()
				if target.Parent then
					target.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 16)
				end
			end)
		end)

		local pad = Instance.new("UIPadding")
		pad.PaddingTop = UDim.new(0, 5)
		pad.PaddingBottom = UDim.new(0, 6)
		pad.PaddingLeft = UDim.new(0, 6)
		pad.PaddingRight = UDim.new(0, 6)
		pad.Parent = target
		return target
	end

	if opts.split then
		searchBox = addBox(body, "Search / command", "", 0.1)
		searchBox.Position = UDim2.new(0.025, 0, 0.01, 0)
		searchBox.Size = UDim2.new(0.45, 0, 0.1, 0)

		local columnDivider = Instance.new("Frame")
		columnDivider.Name = "ColumnDivider"
		columnDivider.Position = UDim2.new(0.5, -0.5, 0, 0)
		columnDivider.Size = UDim2.new(0, 1, 1, 0)
		columnDivider.BackgroundColor3 = Color3.fromRGB(95, 95, 95)
		columnDivider.BackgroundTransparency = 0.2
		columnDivider.BorderSizePixel = 0
		columnDivider.ZIndex = 3
		columnDivider.Parent = body

		scroll = makeScroll(UDim2.new(0, 0, 0.12, 0), UDim2.new(0.49, 0, 0.88, 0))
		rightScroll = makeScroll(UDim2.new(0.51, 0, 0.01, 0), UDim2.new(0.49, 0, 0.99, 0))
	else
		local scrollTop = 0
		if opts.search then
			searchBox = addBox(body, "Search / command", "", 0.1)
			searchBox.Position = UDim2.new(0.03, 0, 0.01, 0)
			searchBox.Size = UDim2.new(0.94, 0, 0.1, 0)
			scrollTop = 0.12
		end
		scroll = makeScroll(UDim2.new(0, 0, scrollTop, 0), UDim2.new(1, 0, 1 - scrollTop, 0))
	end

	local obj = {
		frame = frame,
		scroll = scroll,
		rightScroll = rightScroll,
		body = body,
		searchBox = searchBox,
		titleBar = titleBar,
		titleLabel = titleLbl
	}

	local currentWidth, currentHeight = wFrac, hFrac
	function obj.center()
		frame.Position = UDim2.fromScale((1 - currentWidth) / 2, (1 - currentHeight) / 2)
	end

	local minimized = false
	local minBtn
	local resizeHandle
	function obj.setMinimized(m)
		minimized = m
		body.Visible = not m
		frame.Size = m and UDim2.new(currentWidth, 0, 0, 28) or UDim2.fromScale(currentWidth, currentHeight)
		titleBar.Size = UDim2.new(1, 0, 0, 28)
		if resizeHandle then resizeHandle.Visible = not m end
		if minBtn then minBtn.Text = m and "+" or "—" end
	end

	minBtn = smallBtn("—", 28)
	minBtn.MouseButton1Click:Connect(function() obj.setMinimized(not minimized) end)

	local closeBtn = smallBtn("×", 0)
	closeBtn.MouseButton1Click:Connect(function() frame.Visible = false end)

	resizeHandle = addResizeHandle(frame, function() return minimized end, function(width, height)
		currentWidth, currentHeight = width, height
	end)
	obj.resizeHandle = resizeHandle
	obj.minimizeButton = minBtn

	makeDraggable(frame, dragArea, titleLbl)

	function obj.open(force)
		if frame.Visible and not force then
			if minimized then obj.setMinimized(false) end
			return
		end
		obj.center()
		obj.setMinimized(false)
		frame.Visible = true
		topZ += 1
		frame.ZIndex = topZ
	end
	function obj.close() frame.Visible = false end
	function obj.toggle()
		if frame.Visible then
			if minimized then obj.setMinimized(false) else obj.close() end
		else
			obj.open()
		end
	end

	return obj
end

-- छोटे default panels
local main = createPanel("Commands", 0.23, 0.42, { search = true, split = true })
local tpPanel = createPanel("Teleport", 0.23, 0.44)
local envPanel = createPanel("Environment", 0.24, 0.45)
local statusPanel = createPanel("Server Status", 0.24, 0.38)
local cmdPanel = createPanel("Chat Commands", 0.30, 0.45)
local tripPanel = createPanel("Trip", 0.22, 0.20)
local settingsPanel = createPanel("Settings", 0.25, 0.42)
local hidePanel = createPanel("Hide Players", 0.36, 0.52, { search = true, split = true })


--==================================================
-- AKU EMOTE LOADER
-- Uses Aku's existing panel/theme; no separate legacy GUI.
-- Local persistence is enabled when the executor provides file APIs.
--==================================================
do
    local emotePanel = createPanel("Emote Loader", 0.25, 0.38)
    local emoteStatus
    local speedValue = 1.00
    local savedEmotes = {}
    local rowById = {}
    local currentTrack
    local currentAnimation
    local activePlaybackToken = 0
    local waitingForBind = nil
    local draggingSpeed = false
    local SAVE_FILE = "Aku_EmoteLoader.json"

    local function setStatus(message, isError)
        if not emoteStatus or not emoteStatus.Parent then return end
        emoteStatus.Text = tostring(message or "")
        emoteStatus.TextColor3 = isError and Color3.fromRGB(255, 125, 125)
            or Color3.fromRGB(175, 175, 175)
    end

    local function saveEmotes()
        if type(writefile) ~= "function" then
            setStatus("Local save unavailable in this executor", true)
            return false
        end
        local ok, encoded = pcall(function()
            local persistent = {}
            for _, entry in ipairs(savedEmotes) do
                table.insert(persistent, { id = entry.id, name = entry.name })
            end
            return HttpService:JSONEncode(persistent)
        end)
        if not ok then
            setStatus("Could not encode saved emotes", true)
            return false
        end
        local wrote = pcall(function() writefile(SAVE_FILE, encoded) end)
        if not wrote then
            setStatus("Could not save emotes locally", true)
            return false
        end
        return true
    end

    local function parseAnimationId(input)
        input = trim(input)
        local id = input:match("rbxassetid://(%d+)")
            or input:match("roblox%.com/catalog/(%d+)")
            or input:match("roblox%.com/library/(%d+)")
            or input:match("roblox%.com/asset/%?id=(%d+)")
            or input:match("^%s*(%d+)%s*$")
        id = tonumber(id)
        if id and id > 0 and id % 1 == 0 then return id end
        return nil
    end

    local function getAnimator()
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        if not humanoid then return nil, nil end
        local animator = humanoid:FindFirstChildOfClass("Animator")
        if not animator then
            animator = Instance.new("Animator")
            animator.Parent = humanoid
        end
        return animator, humanoid
    end

    local function stopCurrentTrack(fadeTime)
        activePlaybackToken += 1
        if currentTrack then
            pcall(function() currentTrack:Stop(fadeTime or 0.1) end)
            pcall(function() currentTrack:Destroy() end)
            currentTrack = nil
        end
        if currentAnimation then
            pcall(function() currentAnimation:Destroy() end)
            currentAnimation = nil
        end
    end

    local function playEmote(entry)
        if type(entry) ~= "table" or not tonumber(entry.id) then return end
        local animator, humanoid = getAnimator()
        if not animator or not humanoid then
            setStatus("Character is not ready", true)
            return
        end

        -- Clicking an already-playing item restarts it from the beginning.
        stopCurrentTrack(0)
        local token = activePlaybackToken
        -- Match the original Emote Player's asset resolution:
        -- GetObjects may return an Animation instance with the playable AnimationId.
        local animationId = "rbxassetid://" .. tostring(entry.id)
        local objectsOk, objects = pcall(function()
            return game:GetObjects(animationId)
        end)
        if objectsOk and type(objects) == "table" and objects[1] then
            local sourceObject = objects[1]
            if sourceObject:IsA("Animation") and sourceObject.AnimationId ~= "" then
                animationId = sourceObject.AnimationId
            end
        end

        local animation = Instance.new("Animation")
        animation.AnimationId = animationId

        local ok, track = pcall(function()
            return humanoid:LoadAnimation(animation)
        end)
        if not ok or not track then
            animation:Destroy()
            setStatus("Could not load this emote", true)
            return
        end

        currentAnimation = animation
        currentTrack = track
        track.Priority = Enum.AnimationPriority.Action4
        track.Looped = false

        -- If playback begins while idle, stop only when movement starts.
        -- If it begins while already moving, let it finish even if the player stops.
        local beganMoving = humanoid.MoveDirection.Magnitude > 0.05
        track:Play(0.10, 1, speedValue)
        setStatus("Playing: " .. tostring(entry.name or entry.id))

        local movementConnection
        movementConnection = RunService.RenderStepped:Connect(function()
            if token ~= activePlaybackToken or currentTrack ~= track then
                if movementConnection then movementConnection:Disconnect() end
                return
            end
            if not beganMoving and humanoid.Parent and humanoid.MoveDirection.Magnitude > 0.05 then
                if movementConnection then movementConnection:Disconnect() end
                stopCurrentTrack(0.10)
                setStatus("Stopped: movement started")
            end
        end)
        trackConn(movementConnection)

        local stoppedConnection
        stoppedConnection = track.Stopped:Connect(function()
            if token ~= activePlaybackToken or currentTrack ~= track then return end
            if movementConnection then movementConnection:Disconnect() end
            if stoppedConnection then stoppedConnection:Disconnect() end
            currentTrack = nil
            if currentAnimation then
                pcall(function() currentAnimation:Destroy() end)
                currentAnimation = nil
            end
            setStatus("Finished: " .. tostring(entry.name or entry.id))
            -- Roblox's normal Animate script resumes the default idle/movement animation.
        end)
        trackConn(stoppedConnection)
    end

    local function makeEmoteRow(entry, order)
        local row = Instance.new("Frame")
        row.Name = "Emote_" .. tostring(entry.id)
        row.Size = UDim2.new(1, 0, 0, 42)
        row.BackgroundColor3 = themeOffColor
        row.BackgroundTransparency = buttonTransparency
        row.BorderSizePixel = 0
        row.LayoutOrder = order or 1
        row.Parent = emotePanel.scroll
        roundControl(row)

        local playButton = Instance.new("TextButton")
        playButton.Name = "PlayEmote"
        playButton.Position = UDim2.fromOffset(5, 3)
        playButton.Size = UDim2.new(1, -91, 1, -6)
        playButton.BackgroundTransparency = 1
        playButton.BorderSizePixel = 0
        playButton.AutoButtonColor = false
        playButton.Text = tostring(entry.name or "Emote") .. "  ·  " .. tostring(entry.id)
        playButton.TextColor3 = themeTextColor
        playButton.FontFace = BOLD
        playButton.TextSize = 12
        playButton.TextXAlignment = Enum.TextXAlignment.Left
        playButton.TextTruncate = Enum.TextTruncate.AtEnd
        playButton.Parent = row
        playButton.MouseButton1Click:Connect(function() playEmote(entry) end)

        local bindButton = Instance.new("TextButton")
        bindButton.Name = "Keybind"
        bindButton.AnchorPoint = Vector2.new(1, 0.5)
        bindButton.Position = UDim2.new(1, -5, 0.5, 0)
        bindButton.Size = UDim2.fromOffset(78, 28)
        bindButton.AutoButtonColor = false
        bindButton.Text = entry.keybind and ("Key: " .. entry.keybind) or "Keybind"
        bindButton.Parent = row
        styleButton(bindButton)
        makeScaledText(bindButton, 11, 8)
        bindButton.MouseButton1Click:Connect(function()
            waitingForBind = entry
            setStatus("Press a keyboard key for " .. tostring(entry.name) .. " (Esc cancels)")
            bindButton.Text = "Press key..."
        end)
        rowById[tostring(entry.id)] = row
        return row
    end

    local function refreshEmoteRows()
        for _, child in ipairs(emotePanel.scroll:GetChildren()) do
            if child:GetAttribute("AkuEmoteRow") then child:Destroy() end
        end
        rowById = {}
        for i, entry in ipairs(savedEmotes) do
            local row = makeEmoteRow(entry, 100 + i)
            row:SetAttribute("AkuEmoteRow", true)
        end
    end

    local function loadSavedEmotes()
        if type(readfile) ~= "function" then
            setStatus("Local save unavailable; this executor has no file read API", true)
            return
        end
        local ok, raw = pcall(function() return readfile(SAVE_FILE) end)
        if not ok or type(raw) ~= "string" or raw == "" then return end
        local decodedOk, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
        if not decodedOk or type(decoded) ~= "table" then
            setStatus("Saved emote file could not be read", true)
            return
        end
        for _, entry in ipairs(decoded) do
            local id = tonumber(entry.id)
            if id and id > 0 and type(entry.name) == "string" then
                table.insert(savedEmotes, {
                    id = id,
                    name = entry.name,
                    keybind = nil
                })
            end
        end
    end

    local idBox = addBox(emotePanel.scroll, "Enter Emote ID or URL...", "")
    idBox.Size = UDim2.new(1, 0, 0, 30)
    idBox.LayoutOrder = 1

    local addEmoteButton = addButton(emotePanel.scroll, "Add Emote", nil)
    addEmoteButton.LayoutOrder = 2

    local speedFrame = Instance.new("Frame")
    speedFrame.Name = "SpeedSlider"
    speedFrame.Size = UDim2.new(1, 0, 0, 62)
    speedFrame.BackgroundTransparency = 1
    speedFrame.LayoutOrder = 3
    speedFrame.Parent = emotePanel.scroll

    local speedLabel = Instance.new("TextLabel")
    speedLabel.Size = UDim2.new(1, 0, 0, 20)
    speedLabel.BackgroundTransparency = 1
    speedLabel.Text = "Speed: 1.00x"
    speedLabel.TextColor3 = WHITE
    speedLabel.FontFace = BOLD
    speedLabel.TextSize = 13
    speedLabel.TextXAlignment = Enum.TextXAlignment.Left
    speedLabel.Parent = speedFrame

    local speedBar = Instance.new("TextButton")
    speedBar.Name = "SliderBar"
    speedBar.Position = UDim2.fromOffset(5, 34)
    speedBar.Size = UDim2.new(1, -10, 0, 10)
    speedBar.BackgroundColor3 = Color3.fromRGB(75, 75, 75)
    speedBar.BorderSizePixel = 0
    speedBar.Text = ""
    speedBar.AutoButtonColor = false
    speedBar.Parent = speedFrame
    roundControl(speedBar)

    local speedFill = Instance.new("Frame")
    speedFill.Size = UDim2.new(0.5, 0, 1, 0)
    speedFill.BackgroundColor3 = themeOnColor
    speedFill.BorderSizePixel = 0
    speedFill.Parent = speedBar
    roundControl(speedFill)

    local speedThumb = Instance.new("Frame")
    speedThumb.AnchorPoint = Vector2.new(0.5, 0.5)
    speedThumb.Position = UDim2.new(0.5, 0, 0.5, 0)
    speedThumb.Size = UDim2.fromOffset(16, 16)
    speedThumb.BackgroundColor3 = WHITE
    speedThumb.BorderSizePixel = 0
    speedThumb.Parent = speedBar
    roundControl(speedThumb)

    local speedInput = Instance.new("TextBox")
    speedInput.AnchorPoint = Vector2.new(1, 0)
    speedInput.Position = UDim2.new(1, 0, 0, 0)
    speedInput.Size = UDim2.fromOffset(58, 22)
    speedInput.BackgroundColor3 = themeOffColor
    speedInput.BackgroundTransparency = buttonTransparency
    speedInput.BorderSizePixel = 0
    speedInput.Text = "1.00"
    speedInput.TextColor3 = WHITE
    speedInput.FontFace = BOLD
    speedInput.TextSize = 12
    speedInput.ClearTextOnFocus = false
    speedInput.Parent = speedFrame
    roundControl(speedInput)

    local function setSpeed(value)
        speedValue = math.clamp(math.floor((value * 100) + 0.5) / 100, 0, 5)
        local ratio = speedValue / 5
        speedLabel.Text = string.format("Speed: %.2fx", speedValue)
        speedInput.Text = string.format("%.2f", speedValue)
        speedFill.Size = UDim2.new(ratio, 0, 1, 0)
        speedThumb.Position = UDim2.new(ratio, 0, 0.5, 0)
        if currentTrack and currentTrack.IsPlaying then
            pcall(function() currentTrack:AdjustSpeed(speedValue) end)
        end
    end

    local function updateSpeedFromX(x)
        local width = speedBar.AbsoluteSize.X
        if width <= 0 then return end
        local ratio = math.clamp((x - speedBar.AbsolutePosition.X) / width, 0, 1)
        setSpeed(ratio * 5)
    end

    speedBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            draggingSpeed = true
            updateSpeedFromX(input.Position.X)
        end
    end)
    speedThumb.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            draggingSpeed = true
            updateSpeedFromX(input.Position.X)
        end
    end)
    trackConn(UIS.InputChanged:Connect(function(input)
        if draggingSpeed and (input.UserInputType == Enum.UserInputType.MouseMovement
            or input.UserInputType == Enum.UserInputType.Touch) then
            updateSpeedFromX(input.Position.X)
        end
    end))
    trackConn(UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
            or input.UserInputType == Enum.UserInputType.Touch then
            draggingSpeed = false
        end
    end))
    speedInput.FocusLost:Connect(function()
        local value = tonumber(speedInput.Text)
        if value then setSpeed(value) else setSpeed(speedValue) end
    end)
    setSpeed(speedValue)

    emoteStatus = Instance.new("TextLabel")
    emoteStatus.Name = "Status"
    emoteStatus.Size = UDim2.new(1, 0, 0, 24)
    emoteStatus.BackgroundTransparency = 1
    emoteStatus.Text = "Enter an animation ID to add an emote"
    emoteStatus.TextColor3 = Color3.fromRGB(175, 175, 175)
    emoteStatus.FontFace = BOLD
    emoteStatus.TextSize = 11
    emoteStatus.TextWrapped = true
    emoteStatus.TextXAlignment = Enum.TextXAlignment.Left
    emoteStatus.LayoutOrder = 4
    emoteStatus.Parent = emotePanel.scroll

    local savedHeader = addSection(emotePanel.scroll, "SAVED EMOTES  ·  Click a name to play")
    savedHeader.LayoutOrder = 5

    local function addEmoteFromInput()
        local id = parseAnimationId(idBox.Text)
        if not id then
            setStatus("Not Found — enter a valid animation ID or URL", true)
            return
        end
        for _, entry in ipairs(savedEmotes) do
            if tonumber(entry.id) == id then
                setStatus("Already saved: " .. tostring(entry.name))
                return
            end
        end
        setStatus("Checking emote...")
        task.spawn(function()
            local ok, info = pcall(function()
                return MarketplaceService:GetProductInfo(id, Enum.InfoType.Asset)
            end)
            -- Accept catalog emotes as well as standalone Animation assets.
            -- The previous check only accepted AssetTypeId 24 and rejected emote assets.
            if not ok or type(info) ~= "table"
                or type(info.Name) ~= "string" or info.Name == "" then
                setStatus("Not Found", true)
                return
            end
            local entry = { id = id, name = info.Name, keybind = nil }
            table.insert(savedEmotes, entry)
            makeEmoteRow(entry, 100 + #savedEmotes):SetAttribute("AkuEmoteRow", true)
            if saveEmotes() then
                setStatus("Added: " .. info.Name)
            else
                setStatus("Added: " .. info.Name .. " (local saving unavailable)", true)
            end
            idBox.Text = ""
        end)
    end
    addEmoteButton.MouseButton1Click:Connect(addEmoteFromInput)
    idBox.FocusLost:Connect(function(enterPressed)
        if enterPressed then addEmoteFromInput() end
    end)

    loadSavedEmotes()
    refreshEmoteRows()
    if #savedEmotes > 0 then setStatus("Loaded " .. #savedEmotes .. " saved emote(s)") end

    trackConn(UIS.InputBegan:Connect(function(input, gameProcessed)
        if waitingForBind then
            local inputName = input.UserInputType.Name
            local isMouseButton = inputName:match("^MouseButton%d+$") ~= nil
            local isWASD = input.UserInputType == Enum.UserInputType.Keyboard
                and (input.KeyCode == Enum.KeyCode.W or input.KeyCode == Enum.KeyCode.A
                or input.KeyCode == Enum.KeyCode.S or input.KeyCode == Enum.KeyCode.D)
            if isMouseButton or isWASD then
                waitingForBind.keybind = nil
                waitingForBind = nil
                refreshEmoteRows()
                setStatus("Keybind removed — WASD and mouse buttons are not allowed")
                return
            end
            if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
            if input.KeyCode == Enum.KeyCode.Escape then
                waitingForBind = nil
                refreshEmoteRows()
                setStatus("Keybind cancelled")
                return
            end
            local keyName = input.KeyCode.Name
            if keyName == "Unknown" then return end
            local target = waitingForBind
            for _, entry in ipairs(savedEmotes) do
                if entry ~= target and entry.keybind == keyName then entry.keybind = nil end
            end
            target.keybind = keyName
            waitingForBind = nil
            refreshEmoteRows()
            setStatus("Keybind set for this session: " .. keyName)
            return
        end
        if gameProcessed then return end
        if UIS:GetFocusedTextBox() then return end
        if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
        for _, entry in ipairs(savedEmotes) do
            if entry.keybind and entry.keybind == input.KeyCode.Name then
                playEmote(entry)
                break
            end
        end
    end))

    trackConn(player.CharacterAdded:Connect(function()
        stopCurrentTrack(0)
        setStatus("Character respawned")
    end))
    registerUnload(function()
        stopCurrentTrack(0)
        waitingForBind = nil
    end)

    -- Expose the panel for the command dispatcher below.
    _G.AKU_EMOTE_LOADER = {
        open = function() emotePanel.open(true) end,
        toggle = function() emotePanel.toggle() end
    }
end
local quickChatPanel = createPanel("Quick Chat", 0.30, 0.30)

local settingsButton = Instance.new("TextButton")
settingsButton.Name = "SettingsButton"
settingsButton.Position = UDim2.fromOffset(0, 0)
settingsButton.Size = UDim2.fromOffset(28, 28)
settingsButton.AutoButtonColor = false
settingsButton.Text = "⚙"
settingsButton.Parent = main.titleBar
settingsButton.ZIndex = 5
styleButton(settingsButton)
settingsButton.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
makeScaledText(settingsButton, 16, 8)
main.titleLabel.Position = UDim2.fromOffset(34, 0)
main.titleLabel.Size = UDim2.new(1, -90, 1, 0)
settingsButton.MouseButton1Click:Connect(function() settingsPanel.toggle() end)

local mainButtons = {}
local function regMain(btn) table.insert(mainButtons, btn); return btn end
local refreshHidePanel

-- Send a message through the active Roblox TextChatService channel.
local function sendAkuChatMessage(message)
	message = tostring(message or ""):gsub("[%c]", " ")
	message = message:sub(1, 200)
	if message == "" then return false, "Type a message first" end
	if TextChatService.ChatVersion ~= Enum.ChatVersion.TextChatService then
		return false, "This chat system is not supported by Quick Chat"
	end
	local channels = TextChatService:FindFirstChild("TextChannels")
	if not channels then return false, "Chat channel not found" end
	local channel = channels:FindFirstChild("RBXGeneral")
	if not channel then
		for _, candidate in ipairs(channels:GetChildren()) do
			if candidate:IsA("TextChannel") then channel = candidate; break end
		end
	end
	if not channel or not channel:IsA("TextChannel") then return false, "No available text channel" end
	local ok, err = pcall(function() channel:SendAsync(message) end)
	return ok, ok and "Sent" or tostring(err)
end

regMain(addButton(main.scroll, "Quick Chat", function() quickChatPanel.toggle() end, 0.16))
regMain(addButton(main.scroll, "Emote Loader", function()
    if _G.AKU_EMOTE_LOADER then _G.AKU_EMOTE_LOADER.toggle() end
end, 0.16))
regMain(addButton(main.scroll, "Hide", function()
	if refreshHidePanel then refreshHidePanel() end
	hidePanel.toggle()
end, 0.16))

comButton.MouseButton1Click:Connect(function()
	if main.frame.Visible then main.close() else main.open(true) end
end)

-- KEYBIND
local binds = {}
local listening = nil
local function isForbiddenKey(input)
	local inputName = input.UserInputType.Name
	if inputName:match("^MouseButton%d+$") then return true end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return false end
	local k = input.KeyCode
	return k == Enum.KeyCode.W or k == Enum.KeyCode.A
		or k == Enum.KeyCode.S or k == Enum.KeyCode.D
end
local function addKeybind(parent, name, defaultKey, onDown, onUp)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 26)
	row.BackgroundTransparency = 1
	row.Parent = parent

	local entry = { key = defaultKey, down = onDown, up = onUp }

	local mainBtn = Instance.new("TextButton")
	mainBtn.Size = UDim2.new(0.68, 0, 1, 0)
	mainBtn.AutoButtonColor = false
	mainBtn.Text = name
	mainBtn.Parent = row
	styleButton(mainBtn)
	makeScaledText(mainBtn, 14, 6)
	mainBtn.TextWrapped = false
	mainBtn.MouseButton1Click:Connect(function() if entry.click then entry.click() elseif entry.down then entry.down() end end)

	local keyBtn = Instance.new("TextButton")
	keyBtn.Size = UDim2.new(0.3, 0, 1, 0)
	keyBtn.Position = UDim2.new(0.7, 0, 0, 0)
	keyBtn.AutoButtonColor = false
	keyBtn.Text = defaultKey and ("[" .. defaultKey.Name .. "]") or "[None]"
	keyBtn.Parent = row
	styleButton(keyBtn)
	makeScaledText(keyBtn, 13, 6)
	keyBtn.TextWrapped = false

	local function refresh()
		keyBtn.Text = entry.key and ("[" .. entry.key.Name .. "]") or "[None]"
	end
	keyBtn.MouseButton1Click:Connect(function()
		if listening and listening ~= entry then listening.refresh() end
		listening = entry
		keyBtn.Text = "[...]"
	end)
	keyBtn.MouseButton2Click:Connect(function()
		entry.key = nil
		refresh()
	end)
	entry.refresh = refresh
	table.insert(binds, entry)
	return entry
end

trackConn(UIS.InputBegan:Connect(function(input, gameProcessed)
	if listening then
		-- WASD and mouse buttons explicitly clear this bind.
		if isForbiddenKey(input) then
			listening.key = nil
			listening.refresh()
			listening = nil
			return
		end
		-- Touch is ignored; it does not become a keyboard keybind.
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		if input.KeyCode == Enum.KeyCode.Escape then
			listening.refresh()
			listening = nil
			return
		end
		listening.key = input.KeyCode
		listening.refresh()
		listening = nil
		return
	end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if input.KeyCode == Enum.KeyCode.F5 then
		main.open()
		task.defer(function() main.searchBox:CaptureFocus() end)
		return
	end
	if gameProcessed then return end
	for _, b in ipairs(binds) do
		if b.key and input.KeyCode == b.key and b.down then b.down() end
	end
end))

trackConn(UIS.InputEnded:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	for _, b in ipairs(binds) do
		if b.key and input.KeyCode == b.key and b.up then b.up() end
	end
end))

-- TELEPORT
do
	local function getMousePoint()
		local root, char = getRoot()
		if not root then return nil end
		local cam = workspace.CurrentCamera
		local mp = UIS:GetMouseLocation()
		local ray = cam:ViewportPointToRay(mp.X, mp.Y)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
		local result = workspace:Raycast(ray.Origin, ray.Direction * 5000, params)
		if not result then return nil end
		return result.Position, root
	end
	local function mouseTP()
		local point, root = getMousePoint()
		if not point then return end
		if (point - root.Position).Magnitude > MAX_TP_DISTANCE then return end
		if FTP_MODE == "instant" then
			teleportTo(point + Vector3.new(0, 3, 0), nil, true, FACE_FORWARD)
		else
			teleportTo(point, TP_TAP_TIME, false, FACE_FORWARD)
		end
	end
	local tpHeld, tpHoldStart, tpLast = false, 0, 0
	if not isTouch then
	local ftp = addKeybind(tpPanel.scroll, "FTP", nil,
		function() tpHeld = true; tpHoldStart = os.clock(); tpLast = os.clock(); mouseTP() end,
		function() tpHeld = false end
	)
	ftp.click = function() mouseTP() end
	task.spawn(function()
		task.wait(4)
		if ftp.key then return end -- already bound, nothing to offer
		local hintGui = Instance.new("ScreenGui")
		hintGui.Name = "AkuFtpHint"
		hintGui.ResetOnSpawn = false
		hintGui.DisplayOrder = 50
		hintGui.Parent = playerGui
		local lbl = Instance.new("TextLabel")
		lbl.AnchorPoint = Vector2.new(0.5, 1)
		lbl.Position = UDim2.new(0.5, 0, 1, -90)
		lbl.Size = UDim2.new(0, 320, 0, 40)
		lbl.BackgroundColor3 = Color3.new(0, 0, 0)
		lbl.BackgroundTransparency = 1
		lbl.TextTransparency = 1
		lbl.Text = "Press F to enable FTP"
		lbl.TextColor3 = WHITE
		lbl.Font = Enum.Font.GothamBold
		lbl.TextScaled = true
		Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 8)
		lbl.Parent = hintGui
		TweenService:Create(lbl, TweenInfo.new(0.4), { BackgroundTransparency = 0.25, TextTransparency = 0 }):Play()
		local done = false
		local conn
		conn = UIS.InputBegan:Connect(function(input, gpe)
			if done or gpe then return end
			if input.KeyCode == Enum.KeyCode.F then
				done = true
				ftp.key = Enum.KeyCode.F
				if ftp.refresh then ftp.refresh() end
				lbl.Text = "FTP enabled on F"
				TweenService:Create(lbl, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
				task.wait(0.4)
				if conn then conn:Disconnect() end
				hintGui:Destroy()
			end
		end)
		task.wait(6)
		if not done then
			done = true
			if conn then conn:Disconnect() end
			TweenService:Create(lbl, TweenInfo.new(0.6), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
			task.wait(0.6)
			hintGui:Destroy()
		end
	end)
	end
	trackConn(RunService.Heartbeat:Connect(function()
		if not tpHeld then return end
		local now = os.clock()
		if now - tpHoldStart >= TP_HOLD_DELAY and now - tpLast >= TP_REPEAT then
			tpLast = now; mouseTP()
		end
	end))
	local saved = {}
	addKeybind(tpPanel.scroll, "SP1", nil, function() local root = getRoot(); if root then saved[1] = root.Position end end)
	addKeybind(tpPanel.scroll, "TP1", nil, function() if saved[1] then teleportTo(saved[1], nil, true) end end)
	addKeybind(tpPanel.scroll, "SP2", nil, function() local root = getRoot(); if root then saved[2] = root.Position end end)
	addKeybind(tpPanel.scroll, "TP2", nil, function() if saved[2] then teleportTo(saved[2], nil, true) end end)

	if not isTouch then
	addSection(tpPanel.scroll, "FTP MODE")
	local modeBtn
	modeBtn = addButton(tpPanel.scroll, "Mode: " .. FTP_MODE, function()
		FTP_MODE = FTP_MODE == "smooth" and "instant" or "smooth"
		modeBtn.Text = "Mode: " .. FTP_MODE
	end, 0.16)

	addSection(tpPanel.scroll, "TP FACE FORWARD")
	local faceBtn
	faceBtn = addButton(tpPanel.scroll, "Face Forward: " .. (FACE_FORWARD and "ON" or "OFF"), function()
		FACE_FORWARD = not FACE_FORWARD
		faceBtn.Text = "Face Forward: " .. (FACE_FORWARD and "ON" or "OFF")
		paintState(faceBtn, FACE_FORWARD)
	end, 0.16)
	end

	addSection(tpPanel.scroll, "GO TO  (X Y Z)")
	local goBox = addBox(tpPanel.scroll, "Go to: 0 0 0", "", 0.14)
	local function goTo()
		local v = parseCoords(goBox.Text)
		if v then teleportTo(v, nil, true) end
	end
	goBox.FocusLost:Connect(function(enter) if enter then goTo() end end)
	addButton(tpPanel.scroll, "Go", goTo, 0.16)

	regMain(addButton(main.scroll, "Teleport", function() tpPanel.toggle() end, 0.16))
end

-- TRIP
do
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0.52, 0)
	row.BackgroundTransparency = 1
	row.Parent = tripPanel.scroll

	local tripBtn = Instance.new("TextButton")
	tripBtn.Size = UDim2.new(0.68, 0, 1, 0)
	tripBtn.AutoButtonColor = false
	tripBtn.Text = "Trip"
	tripBtn.Parent = row
	styleButton(tripBtn)
	makeScaledText(tripBtn, 16, 8)
	tripBtn.MouseButton1Click:Connect(startTrip)

	local keyBtn = Instance.new("TextButton")
	keyBtn.Size = UDim2.new(0.3, 0, 1, 0)
	keyBtn.Position = UDim2.new(0.7, 0, 0, 0)
	keyBtn.AutoButtonColor = false
	keyBtn.Text = "[None]"
	keyBtn.Parent = row
	styleButton(keyBtn)
	makeScaledText(keyBtn, 15, 8)

	local tripEntry = { key = nil, down = startTrip, up = stopTrip }
	local function refresh()
		keyBtn.Text = tripEntry.key and ("[" .. tripEntry.key.Name .. "]") or "[None]"
	end
	tripEntry.refresh = refresh
	keyBtn.MouseButton1Click:Connect(function()
		if listening and listening ~= tripEntry then
			if listening.refresh then listening.refresh() end
		end
		listening = tripEntry
		keyBtn.Text = "[...]"
	end)
	keyBtn.MouseButton2Click:Connect(function()
		tripEntry.key = nil
		refresh()
	end)
	table.insert(binds, tripEntry)

	regMain(addButton(main.scroll, "Trip", function() tripPanel.toggle() end, 0.16))
end

-- Interface preferences are placed in Settings.
local fpsEnabled = true
do
	local frames, lastTick = 0, os.clock()
	trackConn(RunService.RenderStepped:Connect(function()
		frames += 1
		local now = os.clock()
		if now - lastTick >= 0.5 then
			currentFps = math.floor(frames / (now - lastTick) + 0.5)
			frames = 0
			lastTick = now
			if fpsEnabled then
				fpsLabel.Text = "FPS " .. currentFps
				if currentFps >= 50 then fpsLabel.TextColor3 = Color3.fromRGB(0, 255, 90)
				elseif currentFps >= 20 then fpsLabel.TextColor3 = Color3.fromRGB(255, 220, 0)
				else fpsLabel.TextColor3 = Color3.fromRGB(255, 50, 50) end
			end
		end
	end))
end
-- SETTINGS
do
	addSection(settingsPanel.scroll, "INTERFACE")
	addToggle(settingsPanel.scroll, "Show FPS", true, function(on)
		fpsEnabled = on
		fpsLabel.Visible = on
	end)

	-- Text-size control (original behavior retained).
	local sizeLabel = addRow(settingsPanel.scroll)
	local function updateSizeLabel()
		sizeLabel.Text = "Text Size: " .. tostring(math.floor(uiTextScale * 100 + 0.5)) .. "%"
	end
	local sizeRow = Instance.new("Frame")
	sizeRow.Size = UDim2.new(1, 0, 0, 28)
	sizeRow.BackgroundTransparency = 1
	sizeRow.Parent = settingsPanel.scroll
	local smaller = Instance.new("TextButton")
	smaller.Size = UDim2.new(0.18, 0, 1, 0)
	smaller.Text = "−"; smaller.Parent = sizeRow
	styleButton(smaller); makeScaledText(smaller, 16, 8)
	local sizeBar = Instance.new("Frame")
	sizeBar.Position = UDim2.new(0.22, 0, 0.38, 0)
	sizeBar.Size = UDim2.new(0.56, 0, 0.24, 0)
	sizeBar.BackgroundColor3 = Color3.fromRGB(90, 90, 90)
	sizeBar.BorderSizePixel = 0; sizeBar.Parent = sizeRow
	local sizeFill = Instance.new("Frame")
	sizeFill.Size = UDim2.fromScale((uiTextScale - 0.7) / 0.7, 1)
	sizeFill.BackgroundColor3 = WHITE; sizeFill.BorderSizePixel = 0; sizeFill.Parent = sizeBar
	local larger = Instance.new("TextButton")
	larger.Position = UDim2.new(0.82, 0, 0, 0)
	larger.Size = UDim2.new(0.18, 0, 1, 0)
	larger.Text = "+"; larger.Parent = sizeRow
	styleButton(larger); makeScaledText(larger, 16, 8)
	local function setTextScale(value)
		uiTextScale = math.clamp(value, 0.7, 1.4)
		refreshScaledText()
		sizeFill.Size = UDim2.fromScale((uiTextScale - 0.7) / 0.7, 1)
		updateSizeLabel()
	end
	smaller.MouseButton1Click:Connect(function() setTextScale(uiTextScale - 0.1) end)
	larger.MouseButton1Click:Connect(function() setTextScale(uiTextScale + 0.1) end)
	local draggingSize = false
	local function setSizeFromX(x)
		local width = math.max(sizeBar.AbsoluteSize.X, 1)
		setTextScale(0.7 + math.clamp((x - sizeBar.AbsolutePosition.X) / width, 0, 1) * 0.7)
	end
	sizeBar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			draggingSize = true; setSizeFromX(input.Position.X)
		end
	end)
	trackConn(UIS.InputChanged:Connect(function(input)
		if draggingSize and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then setSizeFromX(input.Position.X) end
	end))
	trackConn(UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then draggingSize = false end
	end))
	updateSizeLabel()


	local antiSitEnabled = false
	local function applyAntiSit()
		local hum = getHumanoid()
		if not hum then return end
		pcall(function()
			hum:SetStateEnabled(Enum.HumanoidStateType.Seated, not antiSitEnabled)
			if antiSitEnabled and hum:GetState() == Enum.HumanoidStateType.Seated then hum:ChangeState(Enum.HumanoidStateType.GettingUp) end
		end)
	end
	addToggle(settingsPanel.scroll, "AntiSit", false, function(on)
		antiSitEnabled = on; applyAntiSit()
	end)
	trackConn(player.CharacterAdded:Connect(function()
		task.wait(0.5); applyAntiSit()
	end))
end

-- ENVIRONMENT
do
	local envOrig = {
		ClockTime = Lighting.ClockTime,
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		Brightness = Lighting.Brightness,
		FogStart = Lighting.FogStart,
		FogEnd = Lighting.FogEnd,
		FogColor = Lighting.FogColor,
	}
	local lowOn = false
	local lowOrig = setmetatable({}, { __mode = "k" })
	local lowConn, origQuality, origShadows
	local function isCharacterPart(inst)
		local m = inst:FindFirstAncestorOfClass("Model")
		while m do
			if Players:GetPlayerFromCharacter(m) then return true end
			m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
		end
		return false
	end
	local function setLow(inst, prop, value)
		local store = lowOrig[inst]
		if not store then store = {}; lowOrig[inst] = store end
		if store[prop] == nil then
			local ok, cur = pcall(function() return inst[prop] end)
			if not ok then return end
			store[prop] = cur
		end
		pcall(function() inst[prop] = value end)
	end
	local function lowify(inst)
		if inst:IsA("BasePart") then
			if isCharacterPart(inst) then return end
			setLow(inst, "Material", Enum.Material.Plastic)
			setLow(inst, "Reflectance", 0)
			setLow(inst, "CastShadow", false)
		elseif inst:IsA("Decal") or inst:IsA("Texture") then
			if isCharacterPart(inst) then return end
			setLow(inst, "Transparency", 1)
		elseif inst:IsA("ParticleEmitter") or inst:IsA("Trail") or inst:IsA("Beam")
			or inst:IsA("Fire") or inst:IsA("Smoke") or inst:IsA("Sparkles") then
			setLow(inst, "Enabled", false)
		elseif inst:IsA("PostEffect") or inst:IsA("Atmosphere") then
			setLow(inst, "Enabled", false)
		end
	end
	local function enableLow()
		pcall(function()
			origQuality = settings().Rendering.QualityLevel
			settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
		end)
		origShadows = Lighting.GlobalShadows
		pcall(function() Lighting.GlobalShadows = false end)
		local terrain = workspace:FindFirstChildOfClass("Terrain")
		if terrain then
			setLow(terrain, "WaterWaveSize", 0)
			setLow(terrain, "WaterWaveSpeed", 0)
			setLow(terrain, "WaterReflectance", 0)
			setLow(terrain, "Decoration", false)
		end
		task.spawn(function()
			local n = 0
			for _, inst in ipairs(Lighting:GetChildren()) do lowify(inst) end
			local queue = { workspace }
			local head = 1
			while head <= #queue and lowOn do
				local parent = queue[head]
				head += 1
				for _, child in ipairs(parent:GetChildren()) do
					lowify(child)
					n += 1
					if #child:GetChildren() > 0 then table.insert(queue, child) end
					if n % 200 == 0 then task.wait(); if not lowOn then return end end
				end
			end
		end)
		lowConn = workspace.DescendantAdded:Connect(function(inst) task.defer(lowify, inst) end)
	end
	local function disableLow()
		if lowConn then lowConn:Disconnect() lowConn = nil end
		task.spawn(function()
			local n = 0
			for inst, props in pairs(lowOrig) do
				for prop, value in pairs(props) do pcall(function() inst[prop] = value end) end
				lowOrig[inst] = nil
				n += 1
				if n % 200 == 0 then task.wait() end
			end
		end)
		if origShadows ~= nil then pcall(function() Lighting.GlobalShadows = origShadows end) end
		if origQuality then pcall(function() settings().Rendering.QualityLevel = origQuality end) end
	end
	local highOn = false
	local hiQuality, hiShadows
	local function enableHigh()
		pcall(function()
			hiQuality = settings().Rendering.QualityLevel
			settings().Rendering.QualityLevel = Enum.QualityLevel.Level21
		end)
		hiShadows = Lighting.GlobalShadows
		pcall(function() Lighting.GlobalShadows = true end)
	end
	local function disableHigh()
		if hiShadows ~= nil then pcall(function() Lighting.GlobalShadows = hiShadows end) end
		if hiQuality then pcall(function() settings().Rendering.QualityLevel = hiQuality end) end
	end
	local lowBtn, highBtn, lowSet, highSet

	addSection(envPanel.scroll, "GRAPHICS")
	lowBtn, lowSet = addToggle(envPanel.scroll, "Extreme Low Graphics", false, function(on)
		if on == lowOn then return end
		lowOn = on
		if on then highSet(false); enableLow() else disableLow() end
	end)
	highBtn, highSet = addToggle(envPanel.scroll, "High Graphics", false, function(on)
		if on == highOn then return end
		highOn = on
		if on then lowSet(false); enableHigh() else disableHigh() end
	end)

	local hiddenSkies, akuSky = {}, nil
	local function restoreSky()
		if akuSky then akuSky:Destroy(); akuSky = nil end
		for _, s in ipairs(hiddenSkies) do s.Parent = Lighting end
		hiddenSkies = {}
	end
	local function newSky()
		for _, s in ipairs(Lighting:GetChildren()) do
			if s:IsA("Sky") and s ~= akuSky then
				table.insert(hiddenSkies, s); s.Parent = nil
			end
		end
		if akuSky then akuSky:Destroy() end
		akuSky = Instance.new("Sky")
		akuSky.Name = "AkuSky"
		akuSky.CelestialBodiesShown = true
		akuSky.StarCount = 3000
		akuSky.Parent = Lighting
		return akuSky
	end
	local faces = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }
	local function resetLighting()
		Lighting.ClockTime = envOrig.ClockTime
		Lighting.Ambient = envOrig.Ambient
		Lighting.OutdoorAmbient = envOrig.OutdoorAmbient
		Lighting.Brightness = envOrig.Brightness
	end
	local function skyPreset(kind)
		if kind == "Default" then restoreSky(); resetLighting()
		elseif kind == "Day" then newSky(); resetLighting(); Lighting.ClockTime = 14
		elseif kind == "Sunset" then newSky(); resetLighting(); Lighting.ClockTime = 17.9; Lighting.OutdoorAmbient = Color3.fromRGB(190, 120, 100)
		elseif kind == "Night" then newSky(); resetLighting(); Lighting.ClockTime = 0
		elseif kind == "Space" then
			local s = newSky()
			for _, f in ipairs(faces) do s[f] = "" end
			s.StarCount = 5000; s.CelestialBodiesShown = false
			resetLighting(); Lighting.ClockTime = 0
		end
	end

	addSection(envPanel.scroll, "SKYBOX")
	for _, kind in ipairs({ "Default", "Day", "Sunset", "Night", "Space" }) do
		addButton(envPanel.scroll, "Sky: " .. kind, function() skyPreset(kind) end, 0.15)
	end
	local skyBox = addBox(envPanel.scroll, "Custom skybox IDs (6, comma se)", "", 0.14)
	skyBox.FocusLost:Connect(function(enter)
		if not enter then return end
		local ids = {}
		for n in skyBox.Text:gmatch("%d+") do table.insert(ids, n) end
		if #ids == 0 then return end
		local s = newSky()
		if #ids == 1 then s.SkyboxFt = "rbxassetid://" .. ids[1]
		else
			for i, f in ipairs(faces) do
				if ids[i] then s[f] = "rbxassetid://" .. ids[i] end
			end
		end
	end)

	addSection(envPanel.scroll, "TIME OF DAY (0 - 24)")
	local timeBox = addBox(envPanel.scroll, "e.g. 14  (Enter dabao)", "", 0.14)
	timeBox.FocusLost:Connect(function(enter)
		if not enter then return end
		local n = tonumber(timeBox.Text)
		if n then Lighting.ClockTime = math.clamp(n, 0, 24) end
	end)

	local fogOn, fogDist, fogColor = false, 300, Color3.fromRGB(180, 180, 180)
	local function applyFog()
		if fogOn then
			Lighting.FogStart = 0
			Lighting.FogEnd = fogDist
			Lighting.FogColor = fogColor
		else
			Lighting.FogStart = envOrig.FogStart
			Lighting.FogEnd = envOrig.FogEnd
			Lighting.FogColor = envOrig.FogColor
		end
	end
	addSection(envPanel.scroll, "FOG")
	local fogBtn, fogSet = addToggle(envPanel.scroll, "Fog", false, function(on) fogOn = on; applyFog() end)
	local fogDistBox = addBox(envPanel.scroll, "Fog distance (studs)", "300", 0.14)
	fogDistBox.FocusLost:Connect(function()
		local n = tonumber(fogDistBox.Text)
		if n then fogDist = math.clamp(n, 10, 100000) end
		applyFog()
	end)
	local fogColBox = addBox(envPanel.scroll, "Fog color  R,G,B", "180,180,180", 0.14)
	fogColBox.FocusLost:Connect(function()
		fogColor = toColor(fogColBox.Text, fogColor); applyFog()
	end)

	addButton(envPanel.scroll, "Reset Environment", function()
		restoreSky(); resetLighting(); fogSet(false); lowSet(false); highSet(false)
	end, 0.16)

	regMain(addButton(main.scroll, "Environment", function() envPanel.toggle() end, 0.16))
end

-- TAG SYSTEM (same as before)
do
	local tagEnabled = true
	local tagCfg, built = {}, {}
	local function tagKey(name) return trim(name):lower() end
	local function defaultTagCfg(name)
		local isOwnerTag = tostring(name):lower() == "aku_http"
		return { title = nil, bg = BLACK, text = WHITE, font = Enum.Font.GothamBold,
			shape = "round", particle = "cube", pcolor = WHITE, effect = "stars",
			bgTransparency = isOwnerTag and 0 or 0.4 }
	end
	local function spawnParticle(holder, w, h, kind, col)
		if #holder:GetChildren() > 26 then return end
		local s = math.random(2, 4)
		local isText = (kind == "heart" or kind == "triangle")
		local f, size
		if isText then
			size = s * 4
			f = Instance.new("TextLabel")
			f.BackgroundTransparency = 1
			f.Text = kind == "heart" and "♥" or "▲"
			f.TextColor3 = col
			f.TextSize = size
			f.Font = Enum.Font.GothamBold
			f.TextTransparency = 1
		else
			size = s
			f = Instance.new("Frame")
			f.BackgroundColor3 = col
			f.BorderSizePixel = 0
			f.BackgroundTransparency = 1
			if kind == "circle" then Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0) end
		end
		local prop = isText and "TextTransparency" or "BackgroundTransparency"
		f.Size = UDim2.fromOffset(size, size)
		f.Rotation = (kind == "cube") and math.random(0, 45) or 0
		f.ZIndex = 1
		local x = math.random(0, math.max(w - size, 1))
		local startY = (math.random() < 0.8) and (h - size - math.random(0, 3)) or math.random(0, math.max(h - size, 1))
		f.Position = UDim2.fromOffset(x, startY)
		f.Parent = holder
		local life = 1.2 + math.random() * 1.6
		TweenService:Create(f, TweenInfo.new(life, Enum.EasingStyle.Linear), {
			Position = UDim2.fromOffset(x + math.random(-4, 4), -math.random(2, 5)),
		}):Play()
		task.spawn(function()
			local t = 0
			while f.Parent do
				local step = 0.1 + math.random() * 0.15
				local last = (t + step) >= life
				TweenService:Create(f, TweenInfo.new(step), { [prop] = last and 1 or (0.05 + math.random() * 0.6) }):Play()
				task.wait(step)
				t += step
				if last then break end
			end
			f:Destroy()
		end)
	end
	local function removeTagGui(p)
		if built[p] then built[p].gui:Destroy(); built[p] = nil end
	end
	local function buildTag(p)
		removeTagGui(p)
		local cfg = tagCfg[p.Name:lower()]
		local head = p.Character and p.Character:FindFirstChild("Head")
		if not cfg or not head then return end
		local titleText = cfg.title or p.DisplayName
		local W = 130 -- fixed size, text fits inside
		local bb = Instance.new("BillboardGui")
		bb.Name = "AkuTag"
		bb.Adornee = head
		bb.AlwaysOnTop = true
		bb.Active = true
		bb.ResetOnSpawn = false
		bb.LightInfluence = 0
		bb.MaxDistance = math.huge
		bb.StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0)
		bb.Size = UDim2.fromOffset(W, TAG_H)
		bb.Enabled = tagEnabled
		bb.Parent = playerGui
		local rect = Instance.new("Frame")
		rect.Size = UDim2.fromScale(1, 1)
		rect.BackgroundColor3 = cfg.bg
		rect.BackgroundTransparency = cfg.bgTransparency or 0
		rect.BorderSizePixel = 0
		rect.Parent = bb
		if cfg.shape == "round" then Instance.new("UICorner", rect).CornerRadius = UDim.new(0, 8)
		elseif cfg.shape == "pill" then Instance.new("UICorner", rect).CornerRadius = UDim.new(1, 0) end
		local rh = Instance.new("Frame")
		rh.Size = UDim2.fromScale(1, 1)
		rh.BackgroundTransparency = 1
		rh.ZIndex = 1
		rh.Parent = rect
		local rt = Instance.new("TextLabel")
		rt.Size = UDim2.fromScale(1, 1)
		rt.BackgroundTransparency = 1
		rt.Text = titleText
		rt.TextColor3 = cfg.text
		rt.Font = cfg.font
		rt.ZIndex = 3
		rt.Parent = rect
		rt.Size = UDim2.new(1, -12, 1, -6)
		rt.Position = UDim2.fromOffset(6, 3)
		rt.TextTruncate = Enum.TextTruncate.AtEnd
		makeScaledText(rt, 18, 6)
		local circle = Instance.new("Frame")
		circle.AnchorPoint = Vector2.new(0.5, 0.5)
		circle.Position = UDim2.fromScale(0.5, 0.5)
		circle.Size = UDim2.fromOffset(CIRCLE_SIZE, CIRCLE_SIZE)
		circle.BackgroundColor3 = cfg.bg
		circle.BackgroundTransparency = cfg.bgTransparency or 0
		circle.BorderSizePixel = 0
		circle.Visible = false
		circle.Parent = bb
		Instance.new("UICorner", circle).CornerRadius = UDim.new(1, 0)
		local ch = Instance.new("Frame")
		ch.Size = UDim2.fromScale(1, 1)
		ch.BackgroundTransparency = 1
		ch.ZIndex = 1
		ch.Parent = circle
		local cb = Instance.new("TextButton")
		cb.Size = UDim2.fromScale(1, 1)
		cb.BackgroundTransparency = 1
		cb.AutoButtonColor = false
		cb.Text = titleText:sub(1, 1):upper()
		cb.TextColor3 = cfg.text
		cb.Font = cfg.font
		cb.ZIndex = 3
		cb.Parent = circle
		makeScaledText(cb, 16, 8)
		cb.MouseButton1Click:Connect(function()
			if p == player then return end
			local pos = playerPosition(p)
			if pos then teleportTo(pos + Vector3.new(3, 2, 0), nil, true) end
		end)
		built[p] = { gui = bb, head = head, rect = rect, circle = circle, rh = rh, ch = ch, near = true, W = W, cfg = cfg }
	end
	local function refreshTag(p)
		if tagCfg[p.Name:lower()] and p.Character and p.Character:FindFirstChild("Head") then buildTag(p) else removeTagGui(p) end
	end
	local function refreshTagsFor(key)
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Name:lower() == key then refreshTag(p) end
		end
	end
	local function watchTag(p)
		p.CharacterAdded:Connect(function(char) char:WaitForChild("Head", 10); refreshTag(p) end)
		if p.Character then task.spawn(refreshTag, p) end
	end
	for _, p in ipairs(Players:GetPlayers()) do watchTag(p) end
	Players.PlayerAdded:Connect(watchTag)
	Players.PlayerRemoving:Connect(removeTagGui)

	trackConn(RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam then return end
		for _, d in pairs(built) do
			if d.head and d.head.Parent then
				local near = (cam.CFrame.Position - d.head.Position).Magnitude <= TAG_NEAR_DISTANCE
				if near ~= d.near then
					d.near = near
					d.rect.Visible = near
					d.circle.Visible = not near
					d.gui.Size = near and UDim2.fromOffset(d.W, TAG_H) or UDim2.fromOffset(CIRCLE_SIZE, CIRCLE_SIZE)
				end
				if d.cfg.effect == "pulse" then
					local a = (0.5 + 0.5 * math.sin(os.clock() * 4)) * 0.35
					d.rect.BackgroundTransparency = a
					d.circle.BackgroundTransparency = a
				end
			end
		end
	end))

	task.spawn(function()
		while true do
			task.wait(0.07)
			if tagEnabled then
				for _, d in pairs(built) do
					if d.cfg.effect == "stars" and d.gui.Parent and d.gui.Enabled then
						if d.near then spawnParticle(d.rh, d.W, TAG_H, d.cfg.particle, d.cfg.pcolor)
						else spawnParticle(d.ch, CIRCLE_SIZE, CIRCLE_SIZE, d.cfg.particle, d.cfg.pcolor) end
					end
				end
			end
		end
	end)

	addToggle(settingsPanel.scroll, "Tag", true, function(on)
		tagEnabled = on
		for _, d in pairs(built) do d.gui.Enabled = on end
	end)

	local function setField(name, field, value)
		local key = tagKey(name)
		if key == "" then return end
		tagCfg[key] = tagCfg[key] or defaultTagCfg(trim(name))
		tagCfg[key][field] = value
		refreshTagsFor(key)
	end
	local function pick(v, allowed, default)
		v = tostring(v):lower()
		return table.find(allowed, v) and v or default
	end
	GiveTag = function(name)
		local key = tagKey(name)
		if key == "" then return end
		tagCfg[key] = tagCfg[key] or defaultTagCfg(trim(name))
		refreshTagsFor(key)
	end
	RemoveTag = function(name)
		local key = tagKey(name)
		tagCfg[key] = nil
		refreshTagsFor(key)
	end
	local function tagColor(value, g, b, fallback)
		if type(value) == "number" and type(g) == "number" and type(b) == "number" then
			return Color3.fromRGB(math.clamp(value, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255))
		end
		return toColor(value, fallback)
	end
	-- SCRIPT USER TAGS
	-- Har script user ek lagbhag invisible animation chalata hai. Uski speed se
	-- doosre Aku script users use pehchante hain.
	do
		local BEACON_R15 = "10714389396"
		local BEACON_R6 = "33796059"
		local BEACON_SPEED = 0.531927
		local track, anim, trackChar
		local lastSeen = {}
		local alive = true

		local function stopBeacon()
			if track then pcall(function() track:Stop(0); track:Destroy() end); track = nil end
			if anim then anim:Destroy(); anim = nil end
		end

		local function keepBeacon()
			local char = player.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local animator = hum and hum:FindFirstChildOfClass("Animator")
			if not animator or hum.Health <= 0 then return end
			if track and track.IsPlaying and trackChar == char then return end
			stopBeacon()
			anim = Instance.new("Animation")
			anim.AnimationId = "rbxassetid://" .. (hum.RigType == Enum.HumanoidRigType.R15 and BEACON_R15 or BEACON_R6)
			local ok, loaded = pcall(function() return animator:LoadAnimation(anim) end)
			if not ok then return end
			track, trackChar = loaded, char
			track.Priority = Enum.AnimationPriority.Core
			track.Looped = true
			track:Play(0.1, 0.0001, BEACON_SPEED)
		end

		local function hasBeacon(p)
			local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			local animator = hum and hum:FindFirstChildOfClass("Animator")
			if not animator then return false end
			for _, t in ipairs(animator:GetPlayingAnimationTracks()) do
				local id = t.Animation and t.Animation.AnimationId or ""
				if (id:find(BEACON_R15, 1, true) or id:find(BEACON_R6, 1, true))
					and math.abs(t.Speed - BEACON_SPEED) < 0.0003 then
					return true
				end
			end
			return false
		end

		local function ensureTag(p)
			local key = p.Name:lower()
			if not tagCfg[key] then
				tagCfg[key] = defaultTagCfg(p.Name)
				tagCfg[key].auto = true
			end
			local current = built[p]
			local head = p.Character and p.Character:FindFirstChild("Head")
			if head and (not current or current.head ~= head) then buildTag(p) end
		end

		task.spawn(function()
			while alive do
				pcall(keepBeacon)
				pcall(ensureTag, player)
				for _, p in ipairs(Players:GetPlayers()) do
					if p ~= player then
						local ok, found = pcall(hasBeacon, p)
						if ok and found then
							lastSeen[p] = os.clock()
							pcall(ensureTag, p)
						else
							local key = p.Name:lower()
							if tagCfg[key] and tagCfg[key].auto and os.clock() - (lastSeen[p] or 0) > 3 then
								tagCfg[key] = nil
								removeTagGui(p)
							end
						end
					end
				end
				task.wait(0.5)
			end
		end)

		registerUnload(function()
			alive = false
			stopBeacon()
			for p in pairs(built) do removeTagGui(p) end
		end)
	end

	-- OWNER COMMANDS (enabled by default)
	-- Aku_http commands are enabled by default. Commands still target only this player.
	do
		local OWNER_NAME = "Aku_http"
		local allowOwnerCmds = true
		local frozen = false
		local savedWalkSpeed, savedJumpPower, savedJumpHeight

		local function matchesMe(nameArg)
			nameArg = trim(nameArg or ""):lower()
			if nameArg == "" or nameArg == "all" or nameArg == "everyone" then return true end
			return player.Name:lower():find(nameArg, 1, true) ~= nil
				or player.DisplayName:lower():find(nameArg, 1, true) ~= nil
		end

		local function doFreeze(on)
			local hum = getHumanoid()
			if not hum then return end
			if on then
				if not frozen then
					savedWalkSpeed, savedJumpPower, savedJumpHeight = hum.WalkSpeed, hum.JumpPower, hum.JumpHeight
				end
				frozen = true
				hum.WalkSpeed, hum.JumpPower, hum.JumpHeight = 0, 0, 0
			else
				frozen = false
				hum.WalkSpeed = savedWalkSpeed or 16
				hum.JumpPower = savedJumpPower or 50
				hum.JumpHeight = savedJumpHeight or 7.2
			end
		end

		local ownerCommands = {
			bring = function(sender)
				local root = sender.Character and sender.Character:FindFirstChild("HumanoidRootPart")
				local myRoot = getHumanoid() and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root and myRoot then
					myRoot.CFrame = root.CFrame * CFrame.new(0, 0, -4)
				end
			end,
			freeze = function() doFreeze(true) end,
			unfreeze = function() doFreeze(false) end,
			kick = function() pcall(function() player:Kick("Disconnected by Aku_http.") end) end,
			re = function()
				local hum = getHumanoid()
				if hum then hum.Health = 0 end
			end,
			rj = function() pcall(rejoin) end,
		}

		local function handleOwnerChat(sender, rawText)
			if not sender then return end
			-- Never execute an owner's command on the same player who sent it.
			if sender == player or sender.UserId == player.UserId then return end
			if sender.Name ~= OWNER_NAME then return end
			local cmd, arg = rawText:match("^~([%a]+)%s*(.-)%s*$")
			if not cmd then return end
			cmd = cmd:lower()
			if cmd == "msg" then
				pcall(function()
					StarterGui:SetCore("SendNotification", {
						Title = "Aku_http",
						Text = arg ~= "" and arg or "...",
						Duration = 6,
					})
				end)
				return
			end
			if not allowOwnerCmds then return end
			local action = ownerCommands[cmd]
			if action and matchesMe(arg) then
				pcall(action, sender)
			end
		end

		pcall(function()
			if TextChatService and TextChatService.MessageReceived then
				TextChatService.MessageReceived:Connect(function(msg)
					pcall(function()
						local ts = msg.TextSource
						local sender = ts and Players:GetPlayerByUserId(ts.UserId)
						if sender then handleOwnerChat(sender, msg.Text or "") end
					end)
				end)
			end
		end)
		local function hookLegacyChat(p)
			pcall(function()
				p.Chatted:Connect(function(text) handleOwnerChat(p, text) end)
			end)
		end
		for _, p in ipairs(Players:GetPlayers()) do hookLegacyChat(p) end
		Players.PlayerAdded:Connect(hookLegacyChat)


		registerUnload(function()
			if frozen then pcall(doFreeze, false) end
		end)
	end


	TagTitle = function(name, text) setField(name, "title", tostring(text)) end
	TagBgColor = function(name, value, g, b) setField(name, "bg", tagColor(value, g, b, BLACK)) end
	TagTextColor = function(name, value, g, b) setField(name, "text", tagColor(value, g, b, WHITE)) end
	TagEffectColor = function(name, value, g, b) setField(name, "pcolor", tagColor(value, g, b, WHITE)) end
	TagParticle = function(name, kind) setField(name, "particle", pick(kind, { "cube", "heart", "circle", "triangle" }, "cube")) end
	TagShape = function(name, shape) setField(name, "shape", pick(shape, { "rect", "round", "pill" }, "rect")) end
	TagEffect = function(name, effect) setField(name, "effect", pick(effect, { "stars", "pulse", "none" }, "stars")) end
	TagFont = function(name, font)
		local f = font
		if typeof(font) ~= "EnumItem" then
			local ok, res = pcall(function() return Enum.Font[tostring(font)] end)
			f = ok and res or Enum.Font.GothamBold
		end
		setField(name, "font", f)
	end
end

-- SERVER STATUS
do
	local function fmt(sec)
		sec = math.max(0, math.floor(sec))
		return string.format("%02d:%02d:%02d", sec // 3600, (sec % 3600) // 60, sec % 60)
	end
	local keys = { "uptime", "you", "players", "ping", "fps", "memory", "type", "place", "job", "time" }
	local rows = {}
	for _, k in ipairs(keys) do rows[k] = addRow(statusPanel.scroll) end
	local function serverType()
		if game.PrivateServerId ~= "" then return game.PrivateServerOwnerId ~= 0 and "Private" or "Reserved" end
		return "Public"
	end
	local function update()
		rows.uptime.Text = "Server uptime:  " .. fmt(workspace.DistributedGameTime)
		rows.you.Text = "You in server:  " .. fmt(os.time() - joinTime)
		rows.players.Text = "Players:  " .. #Players:GetPlayers() .. "/" .. Players.MaxPlayers
		local okP, ping = pcall(function() return player:GetNetworkPing() end)
		rows.ping.Text = "Ping:  " .. (okP and (math.floor(ping * 1000) .. " ms") or "?")
		rows.fps.Text = "FPS:  " .. currentFps
		local okM, mem = pcall(function() return Stats:GetTotalMemoryUsageMb() end)
		rows.memory.Text = "Memory:  " .. (okM and (math.floor(mem) .. " MB") or "?")
		rows.type.Text = "Server type:  " .. serverType()
		rows.place.Text = "Place ID:  " .. game.PlaceId
		rows.job.Text = "Job ID:  " .. (game.JobId ~= "" and game.JobId:sub(1, 8) or "Studio")
		rows.time.Text = "Local time:  " .. os.date("%H:%M:%S")
	end
	task.spawn(function()
		while true do
			if statusPanel.frame.Visible then update() end
			task.wait(1)
		end
	end)
	regMain(addButton(main.scroll, "Server Status", function()
		update()
		statusPanel.toggle()
	end, 0.16))
end

-- Mute player voice/audio and hide their incoming text chat locally.
local mutedUsers = {}
local muteConnections = {}
local function muteAudioDevice(d, state)
	if d:IsA("AudioDeviceInput") then
		pcall(function() d.Muted = state end)
	end
end
local function setMuted(target, state)
	if not target then return end
	mutedUsers[target.UserId] = state and true or nil
	if state then
		for _, d in ipairs(target:GetDescendants()) do muteAudioDevice(d, true) end
		if not muteConnections[target.UserId] then
			muteConnections[target.UserId] = target.DescendantAdded:Connect(function(d)
				muteAudioDevice(d, true)
			end)
		end
	else
		local conn = muteConnections[target.UserId]
		if conn then conn:Disconnect(); muteConnections[target.UserId] = nil end
		for _, d in ipairs(target:GetDescendants()) do muteAudioDevice(d, false) end
	end
end
if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
	TextChatService.OnIncomingMessage = function(message)
		local src = message.TextSource
		if not src or mutedUsers[src.UserId] == nil then return nil end
		local props = Instance.new("TextChatMessageProperties")
		props.Text = ""
		props.PrefixText = ""
		return props
	end

	-- Also suppress their overhead bubble text when bubble chat is enabled.
	TextChatService.OnBubbleAdded = function(message)
		local src = message.TextSource
		if not src or mutedUsers[src.UserId] == nil then return nil end
		local props = Instance.new("BubbleChatMessageProperties")
		props.BackgroundTransparency = 1
		props.TextTransparency = 1
		props.TextStrokeTransparency = 1
		props.TailVisible = false
		return props
	end
end

-- View / Unview
local viewing = nil
local function applyView()
	local cam = workspace.CurrentCamera
	if viewing and viewing.Character then
		local hum = viewing.Character:FindFirstChildOfClass("Humanoid")
		if hum then cam.CameraSubject = hum return end
	end
	local myHum = getHumanoid()
	if myHum then cam.CameraSubject = myHum end
end
local function viewPlayer(t) viewing = t; applyView() end
local function unview() viewing = nil; applyView() end
do
	local function watchCharacter(p)
		p.CharacterAdded:Connect(function()
			if viewing == p or (p == player and viewing) then task.wait(0.5); applyView() end
		end)
	end
	for _, p in ipairs(Players:GetPlayers()) do watchCharacter(p) end
	Players.PlayerAdded:Connect(watchCharacter)
	Players.PlayerRemoving:Connect(function(p) if viewing == p then unview() end end)
end

-- Hide / Unhide (hide also mutes voice and suppresses the player's chat locally)
local hiddenPlayers = {}
local hidePlayer, unhidePlayer
do
	local hideOrig = setmetatable({}, { __mode = "k" })
	local function hideOne(d)
		if d:IsA("BasePart") then
			if hideOrig[d] == nil then hideOrig[d] = d.LocalTransparencyModifier end
			d.LocalTransparencyModifier = 1
		elseif d:IsA("Decal") or d:IsA("Texture") then
			if hideOrig[d] == nil then hideOrig[d] = d.Transparency end
			d.Transparency = 1
		elseif d:IsA("Humanoid") then
			if hideOrig[d] == nil then hideOrig[d] = d.DisplayDistanceType end
			d.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		elseif d:IsA("BillboardGui") then
			if hideOrig[d] == nil then hideOrig[d] = d.Enabled end
			d.Enabled = false
		end
	end
	local function showOne(d)
		if d:IsA("BasePart") then
			if hideOrig[d] ~= nil then d.LocalTransparencyModifier = hideOrig[d]; hideOrig[d] = nil end
		elseif d:IsA("Decal") or d:IsA("Texture") then
			if hideOrig[d] ~= nil then d.Transparency = hideOrig[d]; hideOrig[d] = nil end
		elseif d:IsA("Humanoid") then
			if hideOrig[d] ~= nil then d.DisplayDistanceType = hideOrig[d]; hideOrig[d] = nil end
		elseif d:IsA("BillboardGui") then
			if hideOrig[d] ~= nil then d.Enabled = hideOrig[d]; hideOrig[d] = nil end
		end
	end
	hidePlayer = function(p)
		if not p or p == player or hiddenPlayers[p] then return end
		local entry = { conns = {}, char = nil, wasMuted = mutedUsers[p.UserId] ~= nil }
		setMuted(p, true)
		hiddenPlayers[p] = entry
		local function hookChar(char)
			entry.char = char
			for _, d in ipairs(char:GetDescendants()) do hideOne(d) end
			table.insert(entry.conns, char.DescendantAdded:Connect(function(d) task.defer(hideOne, d) end))
		end
		if p.Character then hookChar(p.Character) end
		table.insert(entry.conns, p.CharacterAdded:Connect(hookChar))
		if refreshHidePanel then task.defer(refreshHidePanel) end
	end
	unhidePlayer = function(p)
		local entry = hiddenPlayers[p]
		if not entry then return end
		setMuted(p, entry.wasMuted)
		for _, c in ipairs(entry.conns) do c:Disconnect() end
		hiddenPlayers[p] = nil
		if entry.char then for _, d in ipairs(entry.char:GetDescendants()) do showOne(d) end end
		if p.Character then for _, d in ipairs(p.Character:GetDescendants()) do showOne(d) end end
		if refreshHidePanel then task.defer(refreshHidePanel) end
	end
	task.spawn(function()
		while true do
			task.wait(0.4)
			for _, entry in pairs(hiddenPlayers) do
				if entry.char and entry.char.Parent then
					for _, d in ipairs(entry.char:GetDescendants()) do
						if d:IsA("BasePart") then d.LocalTransparencyModifier = 1 end
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(p) if hiddenPlayers[p] then unhidePlayer(p) end end)
end

-- HIDE PLAYERS PANEL: searchable player list, selected-player Hide button,
-- adjustable nearby-hide radius (3 to 10 studs), and an Unhide list.
do
	local selectedPlayer = nil
	local nearbyHideDistance = 5
	hidePanel.searchBox.PlaceholderText = "Search player name..."

	local function clearGuiItems(parent)
		for _, child in ipairs(parent:GetChildren()) do
			if child:IsA("GuiObject") then child:Destroy() end
		end
	end

	local selectedLabel = addRow(hidePanel.rightScroll)
	selectedLabel.Text = "Selected: none"
	local hideSelectedButton = addButton(hidePanel.rightScroll, "Hide Selected", function()
		if selectedPlayer and selectedPlayer.Parent == Players then hidePlayer(selectedPlayer) end
	end)

	addSection(hidePanel.rightScroll, "NEARBY HIDE")
	local distanceRow = Instance.new("Frame")
	distanceRow.Size = UDim2.new(1, 0, 0, 28)
	distanceRow.BackgroundTransparency = 1
	distanceRow.Parent = hidePanel.rightScroll
	local distanceMinus = Instance.new("TextButton")
	distanceMinus.Size = UDim2.new(0.24, 0, 1, 0)
	distanceMinus.Text = "−"
	distanceMinus.Parent = distanceRow
	styleButton(distanceMinus); makeScaledText(distanceMinus, 16, 8)
	local distanceLabel = Instance.new("TextLabel")
	distanceLabel.Position = UDim2.new(0.27, 0, 0, 0)
	distanceLabel.Size = UDim2.new(0.46, 0, 1, 0)
	distanceLabel.BackgroundTransparency = 1
	distanceLabel.TextColor3 = WHITE
	distanceLabel.FontFace = BOLD
	distanceLabel.Text = "3 studs"
	distanceLabel.Parent = distanceRow
	makeScaledText(distanceLabel, 14, 8)
	local distancePlus = Instance.new("TextButton")
	distancePlus.Position = UDim2.new(0.76, 0, 0, 0)
	distancePlus.Size = UDim2.new(0.24, 0, 1, 0)
	distancePlus.Text = "+"
	distancePlus.Parent = distanceRow
	styleButton(distancePlus); makeScaledText(distancePlus, 16, 8)
	local function updateDistance()
		distanceLabel.Text = tostring(nearbyHideDistance) .. " studs"
		paintState(distanceMinus, nearbyHideDistance > 1)
		paintState(distancePlus, nearbyHideDistance < 15)
	end
	distanceMinus.MouseButton1Click:Connect(function()
		nearbyHideDistance = math.max(1, nearbyHideDistance - 1)
		updateDistance()
	end)
	distancePlus.MouseButton1Click:Connect(function()
		nearbyHideDistance = math.min(15, nearbyHideDistance + 1)
		updateDistance()
	end)
	updateDistance()

	addButton(hidePanel.rightScroll, "Hide Players In Range", function()
		local myRoot = getRoot()
		if not myRoot then return end
		local hiddenCount = 0
		for _, target in ipairs(Players:GetPlayers()) do
			if target ~= player and not hiddenPlayers[target] then
				local pos = playerPosition(target)
				if pos and (pos - myRoot.Position).Magnitude <= nearbyHideDistance then
					hidePlayer(target)
					hiddenCount += 1
				end
			end
		end
		local sent, reason = sendAkuChatMessage("Players within " .. nearbyHideDistance .. " studs have been hidden (" .. hiddenCount .. ")")
		if not sent then warn("[Aku Range Hide] " .. tostring(reason)) end
	end)

	addSection(hidePanel.rightScroll, "HIDDEN PLAYERS")
	local hiddenList = Instance.new("Frame")
	hiddenList.Name = "HiddenPlayersList"
	hiddenList.Size = UDim2.new(1, 0, 0, 0)
	hiddenList.AutomaticSize = Enum.AutomaticSize.Y
	hiddenList.BackgroundTransparency = 1
	hiddenList.Parent = hidePanel.rightScroll
	local hiddenLayout = Instance.new("UIListLayout")
	hiddenLayout.Padding = UDim.new(0, 4)
	hiddenLayout.SortOrder = Enum.SortOrder.LayoutOrder
	hiddenLayout.Parent = hiddenList

	local function rebuildHiddenList()
		for _, child in ipairs(hiddenList:GetChildren()) do
			if child:IsA("GuiObject") then child:Destroy() end
		end
		local hidden = {}
		for target in pairs(hiddenPlayers) do
			if target.Parent == Players then table.insert(hidden, target) end
		end
		table.sort(hidden, function(a, b) return a.Name:lower() < b.Name:lower() end)
		if #hidden == 0 then
			local empty = addRow(hiddenList)
			empty.Text = "No hidden players"
		else
			for _, target in ipairs(hidden) do
				addButton(hiddenList, "Unhide  " .. target.Name, function() unhidePlayer(target) end)
			end
		end
	end

	refreshHidePanel = function()
		if selectedPlayer and selectedPlayer.Parent ~= Players then selectedPlayer = nil end
		selectedLabel.Text = "Selected: " .. (selectedPlayer and selectedPlayer.Name or "none")
		hideSelectedButton.Text = selectedPlayer and (hiddenPlayers[selectedPlayer] and "Already Hidden" or "Hide Selected") or "Select a Player"
		paintState(hideSelectedButton, selectedPlayer ~= nil and not hiddenPlayers[selectedPlayer])
		clearGuiItems(hidePanel.scroll)
		local q = trim(hidePanel.searchBox.Text):lower()
		local list = {}
		for _, target in ipairs(Players:GetPlayers()) do
			if target ~= player and (q == "" or target.Name:lower():find(q, 1, true) or target.DisplayName:lower():find(q, 1, true)) then
				table.insert(list, target)
			end
		end
		table.sort(list, function(a, b) return a.Name:lower() < b.Name:lower() end)
		for _, target in ipairs(list) do
			local btn = addButton(hidePanel.scroll, (selectedPlayer == target and "> " or "") .. target.DisplayName .. "  (@" .. target.Name .. ")", function()
				selectedPlayer = target
				refreshHidePanel()
			end)
			paintState(btn, selectedPlayer == target)
		end
		rebuildHiddenList()
	end

	hidePanel.searchBox:GetPropertyChangedSignal("Text"):Connect(refreshHidePanel)
	Players.PlayerAdded:Connect(function() task.defer(refreshHidePanel) end)
	Players.PlayerRemoving:Connect(function(target)
		if selectedPlayer == target then selectedPlayer = nil end
		task.defer(refreshHidePanel)
	end)
	refreshHidePanel()
end

-- QUICK CHAT PANEL: manual message entry with a strict 2-second send cooldown.
do
    addSection(quickChatPanel.scroll, "MESSAGE")
    local messageBox = addBox(quickChatPanel.scroll, "Write a chat message...", "")
    messageBox.Size = UDim2.new(1, 0, 0, 42)
    messageBox.TextWrapped = true
    messageBox.TextXAlignment = Enum.TextXAlignment.Left
    local sendStatus = addRow(quickChatPanel.scroll)
    sendStatus.Text = "Ready — 2 second gap between sends"

    local sending = false
    local clearOnNextFocus = false
    messageBox.Focused:Connect(function()
        if clearOnNextFocus then
            messageBox.Text = ""
            clearOnNextFocus = false
        end
    end)

    local sendRow = Instance.new("Frame")
    sendRow.Name = "SendMessageKeybindRow"
    sendRow.Size = UDim2.new(1, 0, 0, 28)
    sendRow.BackgroundTransparency = 1
    sendRow.Parent = quickChatPanel.scroll

    local sendButton = Instance.new("TextButton")
    sendButton.Name = "SendMessage"
    sendButton.Size = UDim2.new(0.68, -3, 1, 0)
    sendButton.AutoButtonColor = false
    sendButton.Text = "Send Message"
    sendButton.Parent = sendRow
    styleButton(sendButton)
    makeScaledText(sendButton, 15, 6)

    local sendKeyButton = Instance.new("TextButton")
    sendKeyButton.Name = "SendMessageKeybind"
    sendKeyButton.Position = UDim2.new(0.70, 0, 0, 0)
    sendKeyButton.Size = UDim2.new(0.30, 0, 1, 0)
    sendKeyButton.AutoButtonColor = false
    sendKeyButton.Text = "[None]"
    sendKeyButton.Parent = sendRow
    styleButton(sendKeyButton)
    makeScaledText(sendKeyButton, 13, 6)

    local function sendMessage()
        if sending then return end
        local message = trim(messageBox.Text)
        if message == "" then
            sendStatus.Text = "Write something first"
            return
        end
        sending = true
        sendButton.Text = "Wait 2s..."
        local ok, result = sendAkuChatMessage(message)
        sendStatus.Text = ok and "Message sent" or ("Not sent: " .. tostring(result))
        if ok then clearOnNextFocus = true end
        task.delay(2, function()
            sending = false
            if sendButton and sendButton.Parent then sendButton.Text = "Send Message" end
            if sendStatus and sendStatus.Parent and ok then sendStatus.Text = "Ready" end
        end)
    end
    sendButton.MouseButton1Click:Connect(sendMessage)

    local sendBind = { key = nil, down = sendMessage }
    function sendBind.refresh()
        sendKeyButton.Text = sendBind.key and ("[" .. sendBind.key.Name .. "]") or "[None]"
    end
    sendKeyButton.MouseButton1Click:Connect(function()
        if listening then listening.refresh() end
        listening = sendBind
        sendKeyButton.Text = "[...]"
    end)
    sendKeyButton.MouseButton2Click:Connect(function()
        sendBind.key = nil
        sendBind.refresh()
    end)
    table.insert(binds, sendBind)
end

-- HP / WS / JP
local persist = { hp = nil, ws = nil, jp = nil }
local function parseValue(q, allowInf)
	q = trim(q):lower()
	if q == "reset" or q == "default" or q == "off" then return "reset" end
	if allowInf and (q == "inf" or q == "infinite" or q == "max") then return math.huge end
	local m = q:match("^-?%d*%.?%d+")
	return m and tonumber(m) or nil
end
local function applyStats()
	local h = getHumanoid()
	if not h then return end
	if persist.ws then h.WalkSpeed = persist.ws end
	if persist.jp then h.UseJumpPower = true; h.JumpPower = persist.jp end
	if persist.hp then h.MaxHealth = persist.hp; h.Health = persist.hp end
end
do
	local function hookCharacter(char)
		local h = char:WaitForChild("Humanoid", 10)
		if not h then return end
		applyStats()
		h:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
			if persist.ws and h.WalkSpeed ~= persist.ws then h.WalkSpeed = persist.ws end
		end)
		h:GetPropertyChangedSignal("JumpPower"):Connect(function()
			if persist.jp and h.JumpPower ~= persist.jp then h.JumpPower = persist.jp end
		end)
		h.HealthChanged:Connect(function()
			if persist.hp and h.Health > 0 and h.Health < h.MaxHealth then h.Health = h.MaxHealth end
		end)
	end
	player.CharacterAdded:Connect(hookCharacter)
	if player.Character then task.spawn(hookCharacter, player.Character) end
end
local function setHp(q)
	local v = parseValue(q, true)
	local h = getHumanoid()
	if v == "reset" then persist.hp = nil; if h then h.MaxHealth = 100; h.Health = 100 end; return end
	if not v then return end
	if v <= 0 then persist.hp = nil; respawn(); return end
	if v ~= math.huge then v = math.clamp(v, 1, 1e9) end
	persist.hp = v
	if h then h.MaxHealth = v; h.Health = v end
end
local function setWs(q)
	local v = parseValue(q, false)
	local h = getHumanoid()
	if v == "reset" then persist.ws = nil; if h then h.WalkSpeed = 16 end; return end
	if not v then return end
	persist.ws = math.clamp(v, 0, 1000)
	if h then h.WalkSpeed = persist.ws end
end
local function setJp(q)
	local v = parseValue(q, false)
	local h = getHumanoid()
	if v == "reset" then persist.jp = nil; if h then h.UseJumpPower = true; h.JumpPower = 50 end; return end
	if not v then return end
	persist.jp = math.clamp(v, 0, 1000)
	if h then h.UseJumpPower = true; h.JumpPower = persist.jp end
end
local coordToken = 0
local function showCoords()
	local root = getRoot()
	if not root then return end
	local p = root.Position
	coordLabel.Text = string.format("X: %.1f   Y: %.1f   Z: %.1f", p.X, p.Y, p.Z)
	coordLabel.Visible = true
	coordToken += 1
	local mine = coordToken
	task.delay(4, function() if coordToken == mine then coordLabel.Visible = false end end)
end

-- FLY SYSTEM
do
	local FLY_SPEED = 200
	local FLY_KEY = nil
	local flyActive = false
	local flyListening = false
	local flyConn, flyVel, flyGyro, flyNoclipConn = nil, nil, nil, nil
	local flyNoclipEnabled = false
	local flySavedCollide = {}
	local flyGui, flyKeyBtn, flyToggleBtn, flySpeedBox, flyNoclipBtn, flyMiniToggleBtn = nil, nil, nil, nil, nil, nil
	local flyAnimTrack, flyAnimObj, flyPose = nil, nil, nil
	local controls
	task.spawn(function()
		local ok, result = pcall(function()
			return require(player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 10)):GetControls()
		end)
		if ok then controls = result end
	end)
	local function flyNoclip(char)
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then
				if flySavedCollide[p] == nil then flySavedCollide[p] = p.CanCollide end
				p.CanCollide = false
			end
		end
	end
	local function flyRestoreNoclip()
		for p, orig in pairs(flySavedCollide) do if p.Parent then p.CanCollide = orig end end
		flySavedCollide = {}
		if flyNoclipConn then flyNoclipConn:Disconnect(); flyNoclipConn = nil end
	end
	local function setFlyNoclip(on)
		flyNoclipEnabled = on
		if not on then
			flyRestoreNoclip()
		elseif flyActive and player.Character then
			flyNoclip(player.Character)
			if not flyNoclipConn then
				flyNoclipConn = RunService.PreSimulation:Connect(function()
					if flyActive and flyNoclipEnabled and player.Character then flyNoclip(player.Character) end
				end)
			end
		end
		if flyNoclipBtn then flyNoclipBtn.Text = "NOCLIP: " .. (on and "ON" or "OFF"); paintState(flyNoclipBtn, on) end
	end
	local function setPose(forward)
		if flyPose == forward then return end
		flyPose = forward
		if flyAnimTrack then flyAnimTrack:Stop(0.1); flyAnimTrack:Destroy(); flyAnimTrack = nil end
		if flyAnimObj then flyAnimObj:Destroy(); flyAnimObj = nil end
		local hum = getHumanoid()
		if not hum then return end
		flyAnimObj = Instance.new("Animation")
		flyAnimObj.AnimationId = forward and "rbxassetid://10714177846" or "rbxassetid://10714347256"
		local ok, track = pcall(function() return hum:LoadAnimation(flyAnimObj) end)
		if ok and track then
			flyAnimTrack = track
			track:Play(0.1, 1, 0)
			track.TimePosition = forward and 4.65 or 4
		end
	end
	local function stopFly()
		if not flyActive then return end
		flyActive = false
		if flyConn then flyConn:Disconnect(); flyConn = nil end
		if flyVel then flyVel:Destroy(); flyVel = nil end
		if flyGyro then flyGyro:Destroy(); flyGyro = nil end
		flyRestoreNoclip()
		if flyAnimTrack then flyAnimTrack:Stop(0.1); flyAnimTrack:Destroy(); flyAnimTrack = nil end
		if flyAnimObj then flyAnimObj:Destroy(); flyAnimObj = nil end
		flyPose = nil
		local hum = getHumanoid()
		if hum then
			hum.PlatformStand = false
			hum.AutoRotate = true
			local anim = hum.Parent and hum.Parent:FindFirstChild("Animate")
			if anim then anim.Disabled = false end
		end
		if flyToggleBtn then
			flyToggleBtn.Text = "FLY: OFF"
			flyToggleBtn.BackgroundColor3 = BLACK
			flyToggleBtn.TextColor3 = WHITE
		end
        if flyMiniToggleBtn then
            flyMiniToggleBtn.Text = "OFF"
            flyMiniToggleBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
            flyMiniToggleBtn.TextColor3 = WHITE
        end
	end
	local function startFly()
		local char = player.Character
		if not char or flyActive then return end
		local hum = char:FindFirstChildOfClass("Humanoid")
		local root = char:FindFirstChild("HumanoidRootPart")
		if not hum or not root or hum.Health <= 0 then return end
		flyActive = true
		hum.PlatformStand = true
		hum.AutoRotate = false
		local anim = char:FindFirstChild("Animate")
		if anim then anim.Disabled = true end
		for _, t in ipairs(hum:GetPlayingAnimationTracks()) do pcall(function() t:Stop(0) end) end
		setPose(false)
		if flyNoclipEnabled then setFlyNoclip(true) end
		flyGyro = Instance.new("BodyGyro")
		flyGyro.P = 90000
		flyGyro.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
		flyGyro.CFrame = root.CFrame
		flyGyro.Parent = root
		flyVel = Instance.new("BodyVelocity")
		flyVel.MaxForce = Vector3.new(9e9, 9e9, 9e9)
		flyVel.Velocity = Vector3.zero
		flyVel.Parent = root
		local curVel = Vector3.zero
		local curCF = root.CFrame
		flyConn = RunService.RenderStepped:Connect(function(dt)
			if not flyActive then return end
			if not root.Parent or hum.Health <= 0 then stopFly(); return end
			local cam = workspace.CurrentCamera
			if not cam then return end
			local function down(key) return not UIS:GetFocusedTextBox() and UIS:IsKeyDown(key) and 1 or 0 end
			local fwd = down(Enum.KeyCode.W) - down(Enum.KeyCode.S)
			local side = down(Enum.KeyCode.D) - down(Enum.KeyCode.A)
			-- mobile thumbstick
			if fwd == 0 and side == 0 and controls then
				local mv = controls:GetMoveVector()
				fwd, side = -mv.Z, mv.X
			end
			local inputVec = cam.CFrame.LookVector * fwd + cam.CFrame.RightVector * side
			inputVec += Vector3.new(0, 0.2 * fwd, 0)
			local desired = Vector3.zero
			if inputVec.Magnitude > 0 then desired = inputVec.Unit * FLY_SPEED end
			local alpha = 1 - 0.9 ^ (dt * 60)
			curVel = curVel:Lerp(desired, alpha)
			flyVel.Velocity = curVel
			local pitch = fwd > 0 and -90 or -45 * fwd
			local desiredCF = cam.CFrame * CFrame.Angles(math.rad(pitch), 0, 0)
			curCF = curCF:Lerp(desiredCF, alpha)
			flyGyro.CFrame = curCF
			setPose(fwd > 0)
		end)
		if flyToggleBtn then
			flyToggleBtn.Text = "FLY: ON"
			paintState(flyToggleBtn, true)
		end
        if flyMiniToggleBtn then
            flyMiniToggleBtn.Text = "ON"
            paintState(flyMiniToggleBtn, true)
        end
	end
	local function toggleFly() if flyActive then stopFly() else startFly() end end
	local function buildFlyGui()
		if flyGui and flyGui.Parent then return flyGui end
		flyGui = Instance.new("ScreenGui")
		flyGui.Name = "AkuFlyGui"
		flyGui.IgnoreGuiInset = true
		flyGui.ResetOnSpawn = false
		flyGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		flyGui.Parent = playerGui
		table.insert(allGuis, flyGui)

		local frame = Instance.new("Frame")
		frame.Name = "FlyFrame"
		frame.AnchorPoint = Vector2.new(0, 0)
		frame.Position = UDim2.fromScale(0.38, 0.32)
		frame.Size = UDim2.fromScale(0.24, 0.36)
		frame.BackgroundColor3 = BLACK
		frame.BackgroundTransparency = 0.25
		frame.BorderSizePixel = 0
		frame.Active = true
		frame.ClipsDescendants = true
		frame.Parent = flyGui

		local titleBar = Instance.new("Frame")
		titleBar.Size = UDim2.new(1, 0, 0, 28)
		titleBar.BackgroundColor3 = Color3.fromRGB(28, 28, 28)
		titleBar.BackgroundTransparency = 0
		titleBar.Active = true
		titleBar.Parent = frame

		local dragArea = Instance.new("Frame")
		dragArea.Name = "DragArea"
		dragArea.Size = UDim2.new(1, -58, 1, 0)
		dragArea.BackgroundTransparency = 1
		dragArea.Active = true
		dragArea.ZIndex = 1
		dragArea.Parent = titleBar

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -112, 1, 0)
		title.Position = UDim2.fromOffset(8, 0)
		title.BackgroundTransparency = 1
		title.Text = "FLY"
		title.TextColor3 = WHITE
		title.FontFace = BOLD_ITALIC
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Active = true
		title.ZIndex = 2
		title.Parent = titleBar
		makeScaledText(title, 15, 7)
		title.TextWrapped = false

        -- Quick FLY ON/OFF button shown in the minimized title bar.
        flyMiniToggleBtn = Instance.new("TextButton")
        flyMiniToggleBtn.Name = "FlyMiniToggle"
        flyMiniToggleBtn.Position = UDim2.fromOffset(4, 4)
        flyMiniToggleBtn.Size = UDim2.fromOffset(44, 20)
        flyMiniToggleBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 35)
        flyMiniToggleBtn.BorderSizePixel = 0
        flyMiniToggleBtn.AutoButtonColor = false
        flyMiniToggleBtn.Text = "OFF"
        flyMiniToggleBtn.TextColor3 = WHITE
        flyMiniToggleBtn.FontFace = BOLD
        flyMiniToggleBtn.Visible = false
        flyMiniToggleBtn.Parent = titleBar
        flyMiniToggleBtn.ZIndex = 5
        styleButton(flyMiniToggleBtn)
        makeScaledText(flyMiniToggleBtn, 11, 6)
        flyMiniToggleBtn.MouseButton1Click:Connect(toggleFly)

		local close = Instance.new("TextButton")
		close.AnchorPoint = Vector2.new(1, 0)
		close.Position = UDim2.new(1, 0, 0, 0)
		close.Size = UDim2.fromOffset(28, 28)
		close.AutoButtonColor = false
		close.Text = "×"
		close.Parent = titleBar
		close.ZIndex = 5
		styleButton(close); close.BackgroundColor3 = Color3.fromRGB(45, 45, 45); makeScaledText(close, 16, 8)
		close.MouseButton1Click:Connect(function() flyGui.Enabled = false end)

		local minBtn = Instance.new("TextButton")
		minBtn.AnchorPoint = Vector2.new(1, 0)
		minBtn.Position = UDim2.new(1, -28, 0, 0)
		minBtn.Size = UDim2.fromOffset(28, 28)
		minBtn.AutoButtonColor = false
		minBtn.Text = "—"
		minBtn.Parent = titleBar
		minBtn.ZIndex = 5
		styleButton(minBtn); minBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 45); makeScaledText(minBtn, 16, 8)

		local body = Instance.new("Frame")
		body.Position = UDim2.fromOffset(0, 28)
		body.Size = UDim2.new(1, 0, 1, -28)
		body.BackgroundTransparency = 1
		body.ClipsDescendants = true
		body.Parent = frame

		local expandedW, expandedH = 0.24, 0.36
		local minimized = false
		local resizeHandle = addResizeHandle(frame, function() return minimized end, function(width, height)
			expandedW, expandedH = width, height
		end)
		minBtn.MouseButton1Click:Connect(function()
			minimized = not minimized
			body.Visible = not minimized
			frame.Size = minimized and UDim2.new(expandedW, 0, 0, 28) or UDim2.fromScale(expandedW, expandedH)
			titleBar.Size = UDim2.new(1, 0, 0, 28)
            flyMiniToggleBtn.Visible = minimized
			title.Position = UDim2.fromOffset(minimized and 52 or 8, 0)
			resizeHandle.Visible = not minimized
			minBtn.Text = minimized and "+" or "—"
		end)

		flyToggleBtn = Instance.new("TextButton")
		flyToggleBtn.Size = UDim2.new(0.92, 0, 0.2, 0)
		flyToggleBtn.Position = UDim2.new(0.04, 0, 0.04, 0)
		flyToggleBtn.AutoButtonColor = false
		flyToggleBtn.Text = "FLY: OFF"
		flyToggleBtn.Parent = body
		styleButton(flyToggleBtn); makeScaledText(flyToggleBtn, 18, 8)
		flyToggleBtn.MouseButton1Click:Connect(toggleFly)

		local speedRow = Instance.new("Frame")
		speedRow.Size = UDim2.new(0.92, 0, 0.2, 0)
		speedRow.Position = UDim2.new(0.04, 0, 0.28, 0)
		speedRow.BackgroundTransparency = 1
		speedRow.Parent = body

		local minus = Instance.new("TextButton")
		minus.Size = UDim2.new(0.2, 0, 1, 0)
		minus.AutoButtonColor = false
		minus.Text = "-"
		minus.Parent = speedRow
		styleButton(minus); makeScaledText(minus, 16, 8)
		minus.MouseButton1Click:Connect(function()
			FLY_SPEED = math.clamp(FLY_SPEED - 10, 10, 500)
			if flySpeedBox then flySpeedBox.Text = tostring(FLY_SPEED) end
		end)

		flySpeedBox = Instance.new("TextBox")
		flySpeedBox.Size = UDim2.new(0.56, 0, 1, 0)
		flySpeedBox.Position = UDim2.new(0.22, 0, 0, 0)
		flySpeedBox.Text = tostring(FLY_SPEED)
		flySpeedBox.ClearTextOnFocus = false
		flySpeedBox.Parent = speedRow
		styleButton(flySpeedBox); makeScaledText(flySpeedBox, 18, 8)
		flySpeedBox.FocusLost:Connect(function()
			local n = tonumber(flySpeedBox.Text)
			if n then FLY_SPEED = math.clamp(n, 10, 500) end
			flySpeedBox.Text = tostring(FLY_SPEED)
		end)

		local plus = Instance.new("TextButton")
		plus.Size = UDim2.new(0.2, 0, 1, 0)
		plus.Position = UDim2.new(0.8, 0, 0, 0)
		plus.AutoButtonColor = false
		plus.Text = "+"
		plus.Parent = speedRow
		styleButton(plus); makeScaledText(plus, 16, 8)
		plus.MouseButton1Click:Connect(function()
			FLY_SPEED = math.clamp(FLY_SPEED + 10, 10, 500)
			if flySpeedBox then flySpeedBox.Text = tostring(FLY_SPEED) end
		end)

		flyNoclipBtn = Instance.new("TextButton")
		flyNoclipBtn.Size = UDim2.new(0.92, 0, 0.18, 0)
		flyNoclipBtn.Position = UDim2.new(0.04, 0, 0.50, 0)
		flyNoclipBtn.AutoButtonColor = false
		flyNoclipBtn.Text = "NOCLIP: OFF"
		flyNoclipBtn.Parent = body
		styleButton(flyNoclipBtn); makeScaledText(flyNoclipBtn, 16, 8)
		flyNoclipBtn.MouseButton1Click:Connect(function() setFlyNoclip(not flyNoclipEnabled) end)

		flyKeyBtn = Instance.new("TextButton")
		flyKeyBtn.Size = UDim2.new(0.92, 0, 0.18, 0)
		flyKeyBtn.Position = UDim2.new(0.04, 0, 0.75, 0)
		flyKeyBtn.AutoButtonColor = false
		flyKeyBtn.Text = "Key: [None]"
		flyKeyBtn.Parent = body
		styleButton(flyKeyBtn); makeScaledText(flyKeyBtn, 18, 8)
		flyKeyBtn.MouseButton1Click:Connect(function()
			flyListening = true
			flyKeyBtn.Text = "Key: [...]"
		end)
		flyKeyBtn.MouseButton2Click:Connect(function()
			FLY_KEY = nil
			flyKeyBtn.Text = "Key: [None]"
		end)

		makeDraggable(frame, dragArea, title)
		refreshScaledText()
		return flyGui
	end
	local function showFlyGui()
		buildFlyGui()
		flyGui.Enabled = true
        if flyMiniToggleBtn then
            flyMiniToggleBtn.Text = flyActive and "ON" or "OFF"
            paintState(flyMiniToggleBtn, flyActive)
        end
		if flyNoclipBtn then flyNoclipBtn.Text = "NOCLIP: " .. (flyNoclipEnabled and "ON" or "OFF") end
	end

	trackConn(UIS.InputBegan:Connect(function(input, gp)
		if flyListening then
			-- WASD and mouse buttons clear the Fly keybind too.
			if isForbiddenKey(input) then
				FLY_KEY = nil
				flyListening = false
				if flyKeyBtn then flyKeyBtn.Text = "Key: [None]" end
				return
			end
			if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
			if input.KeyCode == Enum.KeyCode.Escape then
				flyListening = false
				if flyKeyBtn then flyKeyBtn.Text = FLY_KEY and ("Key: [" .. FLY_KEY.Name .. "]") or "Key: [None]" end
				return
			end
			FLY_KEY = input.KeyCode
			flyListening = false
			if flyKeyBtn then flyKeyBtn.Text = "Key: [" .. FLY_KEY.Name .. "]" end
			return
		end
		if input.UserInputType == Enum.UserInputType.Keyboard and FLY_KEY and input.KeyCode == FLY_KEY and not gp then
			toggleFly()
		end
	end))

	player.CharacterAdded:Connect(function() stopFly() end)
	_G.AKU_FLY = { showGui = showFlyGui, toggle = toggleFly, stop = stopFly }
end

-- ANIMATION PACKS
do
	local PACKS = {
		["Adidas Sports"] = { WalkAnim=18537392113, RunAnim=18537384940, JumpAnim=18537380791, FallAnim=18537367238, SwimIdle=18537387180, Swim=18537389531, Animation1=18537376492, Animation2=18537371272, ClimbAnim=18537363391 },
		["Adidas Community"] = { WalkAnim=122150855457006, RunAnim=82598234841035, JumpAnim=75290611992385, FallAnim=98600215928904, SwimIdle=109346520324160, Swim=133308483266208, Animation1=122257458498464, Animation2=102357151005774, ClimbAnim=88763136693023 },
		["Adidas Aura"] = { WalkAnim=83842218823011, RunAnim=118320322718866, JumpAnim=109996626521204, FallAnim=95603166884636, SwimIdle=94922130551805, Swim=134530128383903, Animation1=110211186840347, Animation2=114191137265065, ClimbAnim=97824616490448 },
		["Wicked Popular"] = { WalkAnim=92072849924640, RunAnim=72301599441680, JumpAnim=104325245285198, FallAnim=121152442762481, SwimIdle=113199415118199, Swim=99384245425157, Animation1=118832222982049, Animation2=76049494037641, ClimbAnim=131326830509784 },
		["Elder"] = { WalkAnim=10921111375, RunAnim=10921104374, JumpAnim=10921107367, FallAnim=10921105765, SwimIdle=10921110146, Swim=10921108971, ClimbAnim=10921100400, Animation1=10921101664, Animation2=10921102574 },
		["Zombie"] = { WalkAnim=10921355261, RunAnim=616163682, JumpAnim=10921351278, FallAnim=10921350320, SwimIdle=10921353442, Swim=10921352344, ClimbAnim=10921343576, Animation1=10921344533, Animation2=10921345304 },
		["Mage"] = { WalkAnim=10921152678, RunAnim=10921148209, JumpAnim=10921149743, FallAnim=10921148939, SwimIdle=10921151661, Swim=10921150788, ClimbAnim=10921143404, Animation1=10921144709, Animation2=10921145797 },
		["Catwalk Glam"] = { WalkAnim=109168724482748, RunAnim=81024476153754, JumpAnim=116936326516985, FallAnim=92294537340807, SwimIdle=98854111361360, Swim=134591743181628, ClimbAnim=119377220967554, Animation1=133806214992291, Animation2=94970088341563 },
		["Astronaut"] = { WalkAnim=10921046031, RunAnim=10921039308, JumpAnim=10921042494, FallAnim=10921040576, SwimIdle=10921045006, Swim=10921044000, ClimbAnim=10921032124, Animation1=10921034824, Animation2=10921036806 },
		['Wicked "Dancing Through Life"'] = { WalkAnim=73718308412641, RunAnim=135515454877967, JumpAnim=78508480717326, FallAnim=78147885297412, SwimIdle=129183123083281, Swim=110657013921774, ClimbAnim=129447497744818, Animation1=92849173543269, Animation2=132238900951109 },
		["Werewolf"] = { WalkAnim=10921342074, RunAnim=10921336997, FallAnim=10921337907, SwimIdle=10921341319, Swim=10921340419, ClimbAnim=10921329322, Animation1=10921330408, Animation2=10921333667 },
		["Superhero"] = { WalkAnim=10921298616, RunAnim=10921291831, JumpAnim=10921294559, FallAnim=10921293373, SwimIdle=10921297391, Swim=10921295495, ClimbAnim=10921286911, Animation1=10921288909, Animation2=10921290167 },
		["Toy"] = { WalkAnim=10921312010, RunAnim=10921306285, JumpAnim=10921308158, FallAnim=10921307241, SwimIdle=10921310341, Swim=10921309319, ClimbAnim=10921300839, Animation1=10921301576 },
		["No Boundaries"] = { WalkAnim=18747074203, RunAnim=18747070484, JumpAnim=18747069148, FallAnim=18747062535, SwimIdle=18747071682, Swim=18747073181, ClimbAnim=18747060903, Animation1=18747067405, Animation2=18747063918 },
		["NFL"] = { WalkAnim=110358958299415, RunAnim=117333533048078, JumpAnim=119846112151352, FallAnim=129773241321032, SwimIdle=79090109939093, Swim=132697394189921, ClimbAnim=134630013742019, Animation1=92080889861410, Animation2=74451233229259 },
		["Amazon Unboxed"] = { WalkAnim=90478085024465, RunAnim=134824450619865, JumpAnim=121454505477205, FallAnim=94788218468396, SwimIdle=129126268464847, Swim=105962919001086, ClimbAnim=121145883950231, Animation1=98281136301627 },
		["Vampire"] = { WalkAnim=10921326949, RunAnim=10921320299, JumpAnim=10921322186, FallAnim=10921321317, SwimIdle=10921325443, Swim=10921324408, ClimbAnim=10921314188, Animation1=10921315373 },
		["Ninja"] = { RunAnim=656118852, WalkAnim=656121766, JumpAnim=656117878, FallAnim=656115606, Swim=656119721, SwimIdle=656121397, ClimbAnim=656114359, Idle={656117400,656118341,886742569} },
		["Robot"] = { RunAnim=616091570, WalkAnim=616095330, JumpAnim=616090535, FallAnim=616087089, Swim=616092998, SwimIdle=616094091, ClimbAnim=616086039, Idle={616088211,616089559,885531463} },
		["Levitation"] = { RunAnim=616010382, WalkAnim=616013216, JumpAnim=616008936, FallAnim=616005863, Swim=616011509, SwimIdle=616012453, ClimbAnim=616003713, Idle={616006778,616008087,886862142} },
		["Stylish"] = { RunAnim=616140816, WalkAnim=616146177, JumpAnim=616139451, FallAnim=616134815, Swim=616143378, SwimIdle=616144772, ClimbAnim=616133594, Idle={616136790,616138447,886888594} },
		["Bubbly"] = { RunAnim=910025107, WalkAnim=910034870, JumpAnim=910016857, FallAnim=910001910, Swim=910028158, SwimIdle=910030921, ClimbAnim=909997997, Idle={910004836,910009958,1018536639} },
		["Cartoon"] = { RunAnim=742638842, WalkAnim=742640026, JumpAnim=742637942, FallAnim=742637151, Swim=742639220, SwimIdle=742639812, ClimbAnim=742636889, Idle={742637544,742638445,885477856} },
	}
	local function waitAnimate(char)
		for _=1,40 do
			local a = char:FindFirstChild("Animate")
			if a and a:FindFirstChild("idle") and a:FindFirstChild("run") and a:FindFirstChild("walk") then return a end
			task.wait(0.1)
		end
		return nil
	end
	local function setAnim(obj, id) if obj and id then obj.AnimationId = "rbxassetid://" .. tostring(id) end end
	local function ensureAnim(folder, name)
		if not folder then return nil end
		local a = folder:FindFirstChild(name)
		if not a then a = Instance.new("Animation"); a.Name = name; a.Parent = folder end
		return a
	end
	local function applyPack(name)
		local pack = PACKS[name]
		if not pack then return false end
		local char = player.Character
		if not char then return false end
		local animate = waitAnimate(char)
		if not animate then return false end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			for _, t in ipairs(hum:GetPlayingAnimationTracks()) do pcall(function() t:Stop(0) end) end
		end
		setAnim(ensureAnim(animate:FindFirstChild("walk"), "WalkAnim"), pack.WalkAnim)
		setAnim(ensureAnim(animate:FindFirstChild("run"), "RunAnim"), pack.RunAnim)
		setAnim(ensureAnim(animate:FindFirstChild("jump"), "JumpAnim"), pack.JumpAnim)
		setAnim(ensureAnim(animate:FindFirstChild("fall"), "FallAnim"), pack.FallAnim)
		setAnim(ensureAnim(animate:FindFirstChild("climb"), "ClimbAnim"), pack.ClimbAnim)
		setAnim(ensureAnim(animate:FindFirstChild("swim"), "Swim"), pack.Swim)
		setAnim(ensureAnim(animate:FindFirstChild("swimidle"), "SwimIdle"), pack.SwimIdle)
		local idle = animate:FindFirstChild("idle")
		if idle then
			if pack.Idle then
				ensureAnim(idle, "Animation1")
				ensureAnim(idle, "Animation2")
				setAnim(idle:FindFirstChild("Animation1"), pack.Idle[1])
				setAnim(idle:FindFirstChild("Animation2"), pack.Idle[2] or pack.Idle[1])
			else
				setAnim(ensureAnim(idle, "Animation1"), pack.Animation1)
				setAnim(ensureAnim(idle, "Animation2"), pack.Animation2 or pack.Animation1)
			end
		end
		animate.Disabled = true; task.wait(0.06); animate.Disabled = false
		if hum then
			pcall(function()
				hum:ChangeState(Enum.HumanoidStateType.Landed)
				task.wait(0.03)
				hum:ChangeState(Enum.HumanoidStateType.Running)
			end)
		end
		pcall(function() player:SetAttribute("AkuAnimPack", name) end)
		return true
	end

	local animGui, currentLbl
	local buttons = {}
	local function buildAnimGui()
		if animGui and animGui.Parent then return animGui end
		animGui = Instance.new("ScreenGui")
		animGui.Name = "AkuAnimGui"
		animGui.Enabled = false
		animGui.IgnoreGuiInset = true
		animGui.ResetOnSpawn = false
		animGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		animGui.Parent = playerGui
		table.insert(allGuis, animGui)

		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0, 0)
		frame.Position = UDim2.fromScale(0.36, 0.275)
		frame.Size = UDim2.fromScale(0.28, 0.45)
		frame.BackgroundColor3 = BLACK
		frame.BackgroundTransparency = 0.25
		frame.BorderSizePixel = 0
		frame.Active = true
		frame.ClipsDescendants = true
		frame.Parent = animGui

		local titleBar = Instance.new("Frame")
		titleBar.Size = UDim2.new(1, 0, 0, 28)
		titleBar.BackgroundColor3 = Color3.fromRGB(28, 28, 28)
		titleBar.BackgroundTransparency = 0
		titleBar.Active = true
		titleBar.Parent = frame

		local dragArea = Instance.new("Frame")
		dragArea.Name = "DragArea"
		dragArea.Size = UDim2.new(1, -58, 1, 0)
		dragArea.BackgroundTransparency = 1
		dragArea.Active = true
		dragArea.ZIndex = 1
		dragArea.Parent = titleBar

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(1, -112, 1, 0)
		title.Position = UDim2.fromOffset(8, 0)
		title.BackgroundTransparency = 1
		title.Text = "ANIMATION PACKS"
		title.TextColor3 = WHITE
		title.FontFace = BOLD_ITALIC
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Active = true
		title.ZIndex = 2
		title.Parent = titleBar
		makeScaledText(title, 15, 7)
		title.TextWrapped = false

		local close = Instance.new("TextButton")
		close.AnchorPoint = Vector2.new(1, 0)
		close.Position = UDim2.new(1, 0, 0, 0)
		close.Size = UDim2.fromOffset(28, 28)
		close.AutoButtonColor = false
		close.Text = "×"
		close.Parent = titleBar
		close.ZIndex = 5
		styleButton(close); close.BackgroundColor3 = Color3.fromRGB(45, 45, 45); makeScaledText(close, 16, 8)
		close.MouseButton1Click:Connect(function() animGui.Enabled = false end)

		local minBtn = Instance.new("TextButton")
		minBtn.AnchorPoint = Vector2.new(1, 0)
		minBtn.Position = UDim2.new(1, -28, 0, 0)
		minBtn.Size = UDim2.fromOffset(28, 28)
		minBtn.AutoButtonColor = false
		minBtn.Text = "—"
		minBtn.Parent = titleBar
		minBtn.ZIndex = 5
		styleButton(minBtn); minBtn.BackgroundColor3 = Color3.fromRGB(45, 45, 45); makeScaledText(minBtn, 16, 8)

		local body = Instance.new("Frame")
		body.Position = UDim2.fromOffset(0, 28)
		body.Size = UDim2.new(1, 0, 1, -28)
		body.BackgroundTransparency = 1
		body.ClipsDescendants = true
		body.Parent = frame

		local expandedW, expandedH = 0.28, 0.45
		local minimized = false
		local resizeHandle = addResizeHandle(frame, function() return minimized end, function(width, height)
			expandedW, expandedH = width, height
		end)
		minBtn.MouseButton1Click:Connect(function()
			minimized = not minimized
			body.Visible = not minimized
			frame.Size = minimized and UDim2.new(expandedW, 0, 0, 28) or UDim2.fromScale(expandedW, expandedH)
			titleBar.Size = UDim2.new(1, 0, 0, 28)
			resizeHandle.Visible = not minimized
			minBtn.Text = minimized and "+" or "—"
		end)

		local search = Instance.new("TextBox")
		search.Size = UDim2.new(0.92, 0, 0.08, 0)
		search.Position = UDim2.new(0.04, 0, 0.01, 0)
		search.PlaceholderText = "Search pack..."
		search.ClearTextOnFocus = false
		search.Text = ""
		search.Parent = body
		styleButton(search); makeScaledText(search, 16, 8)

		currentLbl = Instance.new("TextLabel")
		currentLbl.Size = UDim2.new(0.92, 0, 0.06, 0)
		currentLbl.Position = UDim2.new(0.04, 0, 0.1, 0)
		currentLbl.BackgroundTransparency = 1
		currentLbl.Text = "Current: (none)"
		currentLbl.TextColor3 = Color3.fromRGB(200,200,200)
		currentLbl.FontFace = BOLD
		currentLbl.TextXAlignment = Enum.TextXAlignment.Left
		currentLbl.Parent = body
		makeScaledText(currentLbl, 14, 8)

		local scroll = Instance.new("ScrollingFrame")
		scroll.Position = UDim2.new(0.04, 0, 0.17, 0)
		scroll.Size = UDim2.new(0.92, 0, 0.82, 0)
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.ScrollBarThickness = 4
		scroll.ScrollBarImageColor3 = WHITE
		scroll.CanvasSize = UDim2.new()
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.ClipsDescendants = true
		scroll.Parent = body

		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 5)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = scroll
		layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
			task.defer(function()
				if scroll.Parent then scroll.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y + 16) end
			end)
		end)

		local names = {}
		for n in pairs(PACKS) do table.insert(names, n) end
		table.sort(names, function(a, b)
			if a:lower():find("adidas") and not b:lower():find("adidas") then return true end
			if b:lower():find("adidas") and not a:lower():find("adidas") then return false end
			return a:lower() < b:lower()
		end)

		for i, n in ipairs(names) do
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, 0, 0, 28)
			btn.AutoButtonColor = false
			btn.Text = n
			btn.Parent = scroll
			styleButton(btn)
			btn.LayoutOrder = i
			makeScaledText(btn, 15, 8)
			btn.MouseButton1Click:Connect(function()
				-- Selecting a pack applies it; clicking the same pack again never toggles it off.
				if applyPack(n) then
					currentLbl.Text = "Current: " .. n
					for packName, packButton in pairs(buttons) do
						packButton.BackgroundTransparency = (packName == n) and 0.18 or 0.5
					end
				else
					currentLbl.Text = "Failed: " .. n
				end
			end)
			buttons[n] = btn
		end

		search:GetPropertyChangedSignal("Text"):Connect(function()
			local q = search.Text:lower()
			for n, b in pairs(buttons) do
				b.Visible = (q == "" or n:lower():find(q, 1, true) ~= nil)
			end
		end)

		makeDraggable(frame, dragArea, title)
		refreshScaledText()
		return animGui
	end
	local function showAnimGui()
		buildAnimGui()
		animGui.Enabled = true
		local saved = player:GetAttribute("AkuAnimPack")
		if type(saved) == "string" and PACKS[saved] then
			currentLbl.Text = "Current: " .. saved
			for packName, packButton in pairs(buttons) do
				packButton.BackgroundTransparency = (packName == saved) and 0.18 or 0.5
			end
		end
	end
	local function toggleAnimGui()
		buildAnimGui()
		-- The Animation Pack control is a true GUI toggle: every click flips
		-- visibility, without changing or stopping the currently applied pack.
		if animGui.Enabled then
			animGui.Enabled = false
			return false
		end
		showAnimGui()
		return true
	end
	_G.AKU_ANIM = { showGui = showAnimGui, toggleGui = toggleAnimGui, apply = applyPack }
end

-- CHAT COMMANDS
local runSearchCommand
do
	local function doHide(q)
		if q == "all" then
			for _, p in ipairs(Players:GetPlayers()) do if p ~= player then hidePlayer(p) end end
			return
		end
		local t = findPlayer(q); if t then hidePlayer(t) end
	end
	local function doUnhide(q)
		if q == "all" then
			for p in pairs(hiddenPlayers) do unhidePlayer(p) end
			return
		end
		local t = findPlayer(q); if t then unhidePlayer(t) end
	end

	local commands, noArgs = {}, {}
	commands.to = function(q)
		if q:match("^[%-%d%.%s,]+$") then
			local v = parseCoords(q); if v then teleportTo(v, nil, true); return end
		end
		local t = findPlayer(q); if not t then return end
		local pos = waitPlayerPosition(t, 1.5)
		if pos then teleportTo(pos + Vector3.new(3, 2, 0), nil, true) end
	end
	commands["goto"] = function(q)
		local v = parseCoords(q); if v then teleportTo(v, nil, true) end
	end
	commands.mute = function(q) local t = findPlayer(q); if t then setMuted(t, true) end end
	commands.unmute = function(q) local t = findPlayer(q); if t then setMuted(t, false) end end
	commands.vu = function(q) local t = findPlayer(q); if t then viewPlayer(t) end end
	commands.c = commands.vu
	commands.unvu = function() unview() end
	commands.unc = commands.unvu
	commands.add = function(q)
		local t = findPlayer(q); if not t then return end
		local ok = pcall(function() StarterGui:SetCore("PromptSendFriendRequest", t) end)
		if not ok then pcall(function() player:RequestFriendship(t) end) end
	end
	commands.re = function() respawn() end
	commands.rj = function() rejoin() end
	commands.hide = doHide; commands.hd = doHide; commands.dlt = doHide; commands.delete = doHide
	commands.block = doHide; commands.unblock = doUnhide
	commands.unhide = doUnhide; commands.unhd = doUnhide
	commands.hp = setHp; commands.health = setHp
	commands.ws = setWs; commands.walkspeed = setWs; commands.speed = setWs; commands.spid = setWs
	commands.jp = setJp; commands.jumppower = setJp
	local function cord() showCoords() end
	commands.cord = cord; commands.cordinate = cord; commands.coordinate = cord
	commands.coordinates = cord; commands.coords = cord

	commands.iy = function() loadExternal("iy", EXT_IY, "Infinite Yield") end
	commands.dex = function() loadExternal("dex", EXT_DEX, "Dex") end
	commands.mdex = commands.dex
	commands.fly = function() if _G.AKU_FLY then _G.AKU_FLY.showGui() end end
	commands.sfly = commands.fly
	commands.anim = function() if _G.AKU_ANIM then _G.AKU_ANIM.toggleGui() end end
	commands.animationpack = commands.anim
	commands.emote = function(q) ensureEmotesLoaded(q, false) end
	commands.emoteloader = function() if _G.AKU_EMOTE_LOADER then _G.AKU_EMOTE_LOADER.toggle() end end
	commands.el = commands.emoteloader
	local function leaveGame()
		pcall(function() player:Kick("You left the game.") end)
		doUnload()
	end
	commands.leave = leaveGame
	commands.exit = leaveGame

	for _, n in ipairs({ "unvu", "unc", "re", "rj", "cord", "cordinate", "coordinate",
		"coordinates", "coords", "iy", "dex", "mdex", "fly", "sfly",
		"anim", "animationpack", "emoteloader", "el", "leave", "exit" }) do
		noArgs[n] = true
	end

	local selfNames = {}
	for k in pairs(commands) do table.insert(selfNames, k) end
	table.sort(selfNames, function(a, b) return #a > #b end)

	local function matchName(body, names, exact)
		if exact then
			local word = body:match("^(%a+)")
			if not word then return nil end
			for _, n in ipairs(names) do
				if n == word then return n, trim(body:sub(#n + 1)) end
			end
			return nil
		end
		for _, n in ipairs(names) do
			if body:sub(1, #n) == n then return n, trim(body:sub(#n + 1)) end
		end
		return nil
	end

	local function openPartialPanel(body)
		body = trim(body):lower()
		if body == "" then return false end

		-- Panel/button aliases use prefix matching. Existing argument commands
		-- such as !c name and !to name keep their original meaning.
		local function prefix(value, aliases)
			for _, alias in ipairs(aliases) do
				if #body >= 2 and alias:sub(1, #body) == body then return true end
				if body == alias then return true end
			end
			return false
		end

		if prefix(body, {"settings", "setting", "set"}) then
			settingsPanel.toggle(); return true
		elseif prefix(body, {"environment", "env"}) then
			envPanel.toggle(); return true
		elseif prefix(body, {"teleport", "tp"}) then
			tpPanel.toggle(); return true
		elseif prefix(body, {"chatcommands", "chatcmd", "chat"}) then
			cmdPanel.toggle(); return true
		elseif prefix(body, {"trip"}) then
			tripPanel.toggle(); return true
		elseif prefix(body, {"serverstatus", "status"}) then
			statusPanel.toggle(); return true
		elseif prefix(body, {"showfps", "fps"}) then
			settingsPanel.open(true)
			return true
		elseif prefix(body, {"commands", "main"}) then
			main.toggle(); return true
		elseif prefix(body, {"infiniteyield", "iy"}) then
			loadExternal("iy", EXT_IY, "Infinite Yield"); return true
		elseif prefix(body, {"dexexplorer", "mdex", "dex"}) then
			loadExternal("dex", EXT_DEX, "Dex"); return true
		elseif prefix(body, {"fly", "sfly"}) then
			if _G.AKU_FLY then _G.AKU_FLY.showGui() end
			return true
		elseif prefix(body, {"animationpack", "anim"}) then
			if _G.AKU_ANIM then _G.AKU_ANIM.toggleGui() end
			return true
		elseif prefix(body, {"emoteloader", "el"}) then
			if _G.AKU_EMOTE_LOADER then _G.AKU_EMOTE_LOADER.toggle() end
			return true
		elseif prefix(body, {"emotes"}) then
			toggleEmotesMenu(); return true
		end
		return false
	end

	local function handleChat(text)
		text = trim(text)
		if text:sub(1, 1) ~= "!" then return end
		local body = text:sub(2):lower()
		if openPartialPanel(body) then return end
		local name, rest = matchName(body, selfNames, false)
		if not name then return end
		if noArgs[name] and rest ~= "" then return end
		commands[name](rest)
	end

	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		trackConn(TextChatService.SendingMessage:Connect(function(msg) handleChat(msg.Text) end))
	else
		trackConn(player.Chatted:Connect(handleChat))
	end

	runSearchCommand = function(text)
		text = trim(text)
		if text == "" then return false end
		local bang = text:sub(1, 1) == "!"
		local body = trim(bang and text:sub(2) or text):lower()
		if openPartialPanel(body) then return true end
		
		local name, rest = matchName(body, selfNames, not bang)
		if not name then return false end
		commands[name](rest)
		return true
	end

	local searchBox = main.searchBox

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local q = trim(searchBox.Text):lower()
		local anyMatch = false
		local matches = {}
		for _, b in ipairs(mainButtons) do
			local m = (q == "") or b.Name:lower():find(q, 1, true) ~= nil
			matches[b] = m
			if m then anyMatch = true end
		end
		if q:sub(1, 1) == "!" then anyMatch = false end
		for _, b in ipairs(mainButtons) do
			b.Visible = (not anyMatch) or matches[b]
		end
	end)

	searchBox.FocusLost:Connect(function(enter)
		if not enter then return end
		if runSearchCommand(searchBox.Text) then
			searchBox.Text = ""
		end
	end)
end

-- CHAT COMMANDS PANEL
do
	local function header(text) addSection(cmdPanel.scroll, text) end
	local cmdIndex = 0

	local function row(cmd)
		cmdIndex += 1
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, 0, 0, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.BackgroundTransparency = 1
		l.RichText = true
		l.Text = cmdIndex .. ". <b>" .. cmd .. "</b>"
		l.TextColor3 = WHITE
		l.TextSize = 14
		l.FontFace = BOLD
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = cmdPanel.scroll
	end

	header("CHAT COMMANDS")
	row("!add name")
	row("!block playername  (hide + mute + hide chat)")
	row("Quick Chat panel  (type message + Send; 2s cooldown)")
	row("!unblock playername")
	row("!emote name")
	row("!emoteloader / !el  (open Emote Loader)")
	row("!c name / !vu name")
	row("!cord / !cordinate")
	row("!delete / !dlt / !hd / !hide name")
	row("!dex / !mdex")
	row("!exit / !leave")
	row("!goto x y z")
	row("!hp 173 / !health 173")
	row("!iy")
	row("!jp 100 / !jumppower 100")
	row("!mute name")
	row("!re")
	row("!rj")
	row("!to name / !to x y z")
	row("!unc / !unvu")
	row("!unhd / !unhide name")
	row("!unmute name")
	row("!ws 50 / !walkspeed / !speed / !spid")

	regMain(addButton(main.scroll, "Chat Commands", function() cmdPanel.toggle() end, 0.16))
	regMain(addButton(main.scroll, "Settings", function() settingsPanel.toggle() end, 0.16))
end

-- MAIN PANEL BUTTONS
regMain(addButton(main.scroll, "Infinite Yield", function() loadExternal("iy", EXT_IY, "Infinite Yield") end, 0.16))
regMain(addButton(main.scroll, "Dex Explorer", function() loadExternal("dex", EXT_DEX, "Dex") end, 0.16))
regMain(addButton(main.scroll, "Fly", function() if _G.AKU_FLY then _G.AKU_FLY.showGui() end end, 0.16))
regMain(addButton(main.scroll, "Animation Pack", function() if _G.AKU_ANIM then _G.AKU_ANIM.toggleGui() end end, 0.16))
regMain(addButton(main.scroll, "Emotes/Anim", toggleEmotesMenu, 0.16))

table.sort(mainButtons, function(a, b) return a.Name:lower() < b.Name:lower() end)
for i, b in ipairs(mainButtons) do
	b.Parent = (i % 2 == 1) and main.scroll or main.rightScroll
	b.LayoutOrder = math.ceil(i / 2)
end

-- TAG CUSTOMIZATION (edit these values)
-- GiveTag("Aku_http")                         -- enable a tag for this username
-- TagTitle("Aku_http", "Aku")                -- text shown on the tag
-- TagBgColor("Aku_http", 20, 20, 20)          -- background RGB (0-255)
-- TagTextColor("Aku_http", 255, 255, 255)     -- text RGB (0-255)
-- TagEffectColor("Aku_http", 255, 0, 0)       -- particle/effect RGB (0-255)
-- TagParticle("Aku_http", "heart")            -- cube, heart, circle, triangle
-- TagShape("Aku_http", "round")              -- rect, round, pill
-- TagEffect("Aku_http", "stars")              -- stars, pulse, none
-- TagFont("Aku_http", "GothamBold")           -- any valid Enum.Font name
-- RemoveTag("Aku_http")                       -- remove the tag

GiveTag("Aku_http")
TagParticle("Aku_http", "heart")
TagEffectColor("Aku_http", 255, 0, 0)


refreshScaledText()

--==================================================
-- AKU WELCOME ANIMATION (INTEGRATED)
-- Uses existing player, playerGui, TweenService and allGuis.
--==================================================
do
    local WELCOME_DISPLAY_TIME = 6
    local WELCOME_FADE_IN = 1.3
    local WELCOME_FADE_OUT = 1.4
    local WELCOME_MAX_PARTICLES = 180

    local welcomeWhite = Color3.fromRGB(255, 255, 255)
    local welcomeRed = Color3.fromRGB(255, 35, 55)
    local welcomeParticleColors = {
        welcomeWhite,
        Color3.fromRGB(190, 190, 190),
        welcomeRed,
        Color3.fromRGB(145, 145, 145),
        Color3.fromRGB(180, 25, 40)
    }
    local welcomeCharacters = {
        "A", "B", "C", "D", "E", "F", "G", "X", "Y", "Z", "R", "S", "K",
        "+", "-", "×", "÷", "=", "√", "π", "∞", "∆", "θ", "λ", "Σ",
        "0", "1", "2", "3", "4", "5", "6", "7", "8", "9"
    }

    local oldWelcome = playerGui:FindFirstChild("AkuParticleWelcome")
    if oldWelcome then oldWelcome:Destroy() end

    local welcomeGui = Instance.new("ScreenGui")
    welcomeGui.Name = "AkuParticleWelcome"
    welcomeGui.IgnoreGuiInset = true
    welcomeGui.ResetOnSpawn = false
    welcomeGui.DisplayOrder = 999999
    welcomeGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    welcomeGui.Parent = playerGui
    table.insert(allGuis, welcomeGui)

    local welcomeBackground = Instance.new("Frame")
    welcomeBackground.Name = "Background"
    welcomeBackground.Size = UDim2.fromScale(1, 1)
    welcomeBackground.BackgroundColor3 = Color3.new(0, 0, 0)
    welcomeBackground.BackgroundTransparency = 1
    welcomeBackground.BorderSizePixel = 0
    welcomeBackground.Parent = welcomeGui

    local welcomeContainer = Instance.new("Frame")
    welcomeContainer.Name = "TextContainer"
    welcomeContainer.AnchorPoint = Vector2.new(0.5, 0.5)
    welcomeContainer.Position = UDim2.fromScale(0.5, 0.5)
    welcomeContainer.Size = UDim2.new(0.96, 0, 0, 310)
    welcomeContainer.BackgroundTransparency = 1
    welcomeContainer.Parent = welcomeBackground

    local welcomeLayout = Instance.new("UIListLayout")
    welcomeLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    welcomeLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    welcomeLayout.SortOrder = Enum.SortOrder.LayoutOrder
    welcomeLayout.Padding = UDim.new(0, 12)
    welcomeLayout.Parent = welcomeContainer

    local function welcomeEscape(value)
        value = tostring(value)
        value = value:gsub("&", "&amp;")
        value = value:gsub("<", "&lt;")
        value = value:gsub(">", "&gt;")
        value = value:gsub('"', "&quot;")
        return value
    end

    local function welcomeColor(value, hex)
        return '<font color="' .. hex .. '">' .. welcomeEscape(value) .. '</font>'
    end

    local function welcomeWhiteText(value)
        return welcomeColor(value, "#FFFFFF")
    end

    local function welcomeRedText(value)
        return welcomeColor(value, "#FF2337")
    end

    local welcomeHeading = Instance.new("TextLabel")
    welcomeHeading.Name = "WelcomeHeading"
    welcomeHeading.LayoutOrder = 1
    welcomeHeading.Size = UDim2.new(1, 0, 0, 78)
    welcomeHeading.BackgroundTransparency = 1
    welcomeHeading.BorderSizePixel = 0
    welcomeHeading.Font = Enum.Font.GothamBlack
    welcomeHeading.TextSize = 52
    welcomeHeading.TextScaled = true
    welcomeHeading.TextColor3 = welcomeWhite
    welcomeHeading.TextStrokeTransparency = 1
    welcomeHeading.TextTransparency = 1
    welcomeHeading.RichText = true
    welcomeHeading.TextWrapped = true
    welcomeHeading.TextXAlignment = Enum.TextXAlignment.Center
    welcomeHeading.TextYAlignment = Enum.TextYAlignment.Center
    welcomeHeading.Text = welcomeWhiteText("Welco") .. welcomeRedText("me") ..
        welcomeWhiteText(" back, " .. player.DisplayName)
    welcomeHeading.Parent = welcomeContainer

    local welcomeHeadingConstraint = Instance.new("UITextSizeConstraint")
    welcomeHeadingConstraint.MinTextSize = 28
    welcomeHeadingConstraint.MaxTextSize = 56
    welcomeHeadingConstraint.Parent = welcomeHeading

    local welcomeDescription = Instance.new("TextLabel")
    welcomeDescription.Name = "Description"
    welcomeDescription.LayoutOrder = 2
    welcomeDescription.Size = UDim2.new(1, 0, 0, 48)
    welcomeDescription.BackgroundTransparency = 1
    welcomeDescription.BorderSizePixel = 0
    welcomeDescription.Font = Enum.Font.GothamBold
    welcomeDescription.TextSize = 32
    welcomeDescription.TextScaled = true
    welcomeDescription.TextColor3 = welcomeWhite
    welcomeDescription.TextTransparency = 1
    welcomeDescription.TextStrokeTransparency = 1
    welcomeDescription.RichText = true
    welcomeDescription.Text = welcomeWhiteText("This is a basic sc") ..
        welcomeRedText("rip") .. welcomeWhiteText("t")
    welcomeDescription.Parent = welcomeContainer

    local welcomeDescriptionConstraint = Instance.new("UITextSizeConstraint")
    welcomeDescriptionConstraint.MinTextSize = 23
    welcomeDescriptionConstraint.MaxTextSize = 34
    welcomeDescriptionConstraint.Parent = welcomeDescription

    local welcomeSocial = Instance.new("TextLabel")
    welcomeSocial.Name = "Social"
    welcomeSocial.LayoutOrder = 3
    welcomeSocial.Size = UDim2.new(1, 0, 0, 42)
    welcomeSocial.BackgroundTransparency = 1
    welcomeSocial.BorderSizePixel = 0
    welcomeSocial.Font = Enum.Font.GothamBold
    welcomeSocial.TextSize = 25
    welcomeSocial.TextScaled = true
    welcomeSocial.TextColor3 = welcomeWhite
    welcomeSocial.TextTransparency = 1
    welcomeSocial.TextStrokeTransparency = 1
    welcomeSocial.RichText = true
    welcomeSocial.Text = welcomeWhiteText("Instagram: aku.lua   |   Discord: aku.lua")
    welcomeSocial.Parent = welcomeContainer

    local welcomeSocialConstraint = Instance.new("UITextSizeConstraint")
    welcomeSocialConstraint.MinTextSize = 17
    welcomeSocialConstraint.MaxTextSize = 27
    welcomeSocialConstraint.Parent = welcomeSocial

    local welcomeParticleLayer = Instance.new("Frame")
    welcomeParticleLayer.Name = "ParticleLayer"
    welcomeParticleLayer.Size = UDim2.fromScale(1, 1)
    welcomeParticleLayer.BackgroundTransparency = 1
    welcomeParticleLayer.ClipsDescendants = true
    welcomeParticleLayer.ZIndex = 5
    welcomeParticleLayer.Parent = welcomeBackground

    local welcomeParticles = {}
    local welcomeParticleCount = 0
    local welcomeRunning = true

    local function createWelcomeParticle()
        if not welcomeRunning or welcomeParticleCount >= WELCOME_MAX_PARTICLES then return end
        welcomeParticleCount += 1

        local isCharacter = math.random() < 0.45
        local particle = Instance.new("TextLabel")
        particle.Name = "Particle"
        particle.BackgroundTransparency = 1
        particle.BorderSizePixel = 0
        local particleColor = welcomeParticleColors[math.random(1, #welcomeParticleColors)]
        particle.TextColor3 = particleColor
        particle.TextTransparency = 1
        particle.Font = Enum.Font.GothamBlack
        particle.TextStrokeTransparency = 1
        particle.ZIndex = 5

        if isCharacter then
            particle.Text = welcomeCharacters[math.random(1, #welcomeCharacters)]
            particle.TextSize = math.random(18, 58)
            particle.Size = UDim2.fromOffset(math.random(30, 75), math.random(30, 75))
        else
            particle.Text = ""
            local dotSize = math.random(2, 23)
            particle.Size = UDim2.fromOffset(dotSize, dotSize)
            particle.BackgroundTransparency = 1
            particle.BackgroundColor3 = particleColor
            local corner = Instance.new("UICorner")
            corner.CornerRadius = UDim.new(1, 0)
            corner.Parent = particle
        end

        local side = math.random(1, 4)
        local startX, startY
        if side == 1 then
            startX, startY = math.random(-10, 110) / 100, -0.1
        elseif side == 2 then
            startX, startY = math.random(-10, 110) / 100, 1.1
        elseif side == 3 then
            startX, startY = -0.1, math.random(0, 100) / 100
        else
            startX, startY = 1.1, math.random(0, 100) / 100
        end

        particle.Position = UDim2.fromScale(startX, startY)
        particle.Rotation = math.random(-180, 180)
        particle.Parent = welcomeParticleLayer
        table.insert(welcomeParticles, particle)

        TweenService:Create(particle, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            TextTransparency = isCharacter and 0.15 or 1,
            BackgroundTransparency = isCharacter and 1 or 0.15
        }):Play()

        local duration = math.random(250, 650) / 100
        TweenService:Create(particle, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
            Position = UDim2.fromScale(math.random(-10, 110) / 100, math.random(-10, 110) / 100),
            Rotation = particle.Rotation + math.random(-180, 180),
            TextTransparency = 0.3,
            BackgroundTransparency = isCharacter and 1 or 0.3
        }):Play()

        task.delay(duration, function()
            if particle and particle.Parent then particle:Destroy() end
            welcomeParticleCount = math.max(0, welcomeParticleCount - 1)
        end)
    end

    -- Smoothly reveal the half-transparent background and all text.
    local welcomeFadeInInfo = TweenInfo.new(WELCOME_FADE_IN, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
    TweenService:Create(welcomeBackground, welcomeFadeInInfo, {BackgroundTransparency = 0.5}):Play()
    TweenService:Create(welcomeHeading, welcomeFadeInInfo, {TextTransparency = 0}):Play()
    TweenService:Create(welcomeDescription, welcomeFadeInInfo, {TextTransparency = 0}):Play()
    TweenService:Create(welcomeSocial, welcomeFadeInInfo, {TextTransparency = 0}):Play()

    task.spawn(function()
        while welcomeRunning do
            for _ = 1, 3 do createWelcomeParticle() end
            task.wait(0.035)
        end
    end)

    task.wait(WELCOME_DISPLAY_TIME)
    welcomeRunning = false

    local welcomeFadeOutInfo = TweenInfo.new(WELCOME_FADE_OUT, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    local welcomeFadeTweens = {
        TweenService:Create(welcomeBackground, welcomeFadeOutInfo, {BackgroundTransparency = 1}),
        TweenService:Create(welcomeHeading, welcomeFadeOutInfo, {TextTransparency = 1}),
        TweenService:Create(welcomeDescription, welcomeFadeOutInfo, {TextTransparency = 1}),
        TweenService:Create(welcomeSocial, welcomeFadeOutInfo, {TextTransparency = 1})
    }

    for _, particle in ipairs(welcomeParticles) do
        if particle and particle.Parent then
            table.insert(welcomeFadeTweens, TweenService:Create(particle, welcomeFadeOutInfo, {
                TextTransparency = 1,
                BackgroundTransparency = 1
            }))
        end
    end

    for _, tween in ipairs(welcomeFadeTweens) do tween:Play() end
    task.wait(WELCOME_FADE_OUT + 0.1)
    if welcomeGui and welcomeGui.Parent then welcomeGui:Destroy() end
end
