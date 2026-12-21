local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local TeleportService = game:GetService("TeleportService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Stats = game:GetService("Stats")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local BLACK = Color3.new(0, 0, 0)
local WHITE = Color3.new(1, 1, 1)

local BOLD_ITALIC = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold, Enum.FontStyle.Italic)
local BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)

local isTouch = UIS.TouchEnabled and not UIS.KeyboardEnabled

local MAX_TP_DISTANCE = 1000
local TP_TAP_TIME = 0.3     -- F ek baar dabane pe TP me kitna time (sec)
local TP_HOLD_TIME = 0.18   -- F hold karne pe har TP ka time
local TP_HOLD_DELAY = 0.35  -- F hold karne ke itni der baad lagatar TP shuru
local TP_REPEAT = 0.2       -- lagatar TP me har kitni der baad

local TAG_NEAR_DISTANCE = 80
local TAG_H = 30
local CIRCLE_SIZE = 28

local OWNER_NAME = "aku_http" -- main owner (ye kabhi hat nahi sakta)

local joinTime = os.time()
local currentFps = 0
local frozen = false

----------------------------------------------------------------
-- OWNER LIST + FUNCTIONS
-- Script ke last me:  GiveOwner("username")  /  RemoveOwner("username")
----------------------------------------------------------------
local owners = { [OWNER_NAME] = true }

local function isOwner(p)
	return owners[p.Name:lower()] == true
end

local function GiveOwner(name)
	name = tostring(name):gsub("^%s+", ""):gsub("%s+$", ""):lower()
	if name ~= "" then owners[name] = true end
end

local function RemoveOwner(name)
	name = tostring(name):gsub("^%s+", ""):gsub("%s+$", ""):lower()
	if name ~= OWNER_NAME then owners[name] = nil end
end

----------------------------------------------------------------
-- Helpers
----------------------------------------------------------------
local function trim(s)
	return (tostring(s):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Panel kahin bhi le ja sakte ho (screen ke bahar bhi). Wapas lane ke liye "Com." dabao.
local function makeDraggable(handle, frame)
	local dragging, dragStart, startAbs = false, nil, nil
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startAbs = frame.AbsolutePosition
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch then
			local d = input.Position - dragStart
			frame.Position = UDim2.fromOffset(startAbs.X + d.X, startAbs.Y + d.Y)
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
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

-- Kisi bhi player ki position (door wale ke liye bhi try karta hai)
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

local function waitPlayerPosition(p, timeout)
	local t0 = os.clock()
	repeat
		local pos = playerPosition(p)
		if pos then return pos end
		task.wait(0.1)
	until os.clock() - t0 > timeout
	return nil
end

----------------------------------------------------------------
-- SMOOTH TELEPORT
-- Player 0.15 - 0.45 sec me udta hua jaata hai, raste me objects se atakta nahi,
-- aur pahunchne ke baad character camera ke samne (aage) dekhta hai.
----------------------------------------------------------------
local moveToken = 0
local currentTween = nil
local noclipSaved = {}

local function faceDirection()
	local cam = workspace.CurrentCamera
	local look = cam.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.01 then flat = Vector3.new(0, 0, -1) end
	return flat.Unit
end

-- Agar destination kisi object ke andar ho to thoda upar utha deta hai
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

local function teleportTo(position, duration)
	local root, char = getRoot()
	if not root then return end

	moveToken += 1
	local my = moveToken
	if currentTween then currentTween:Cancel() end

	position = findSafeSpot(position, char)
	local dist = (position - root.Position).Magnitude
	duration = duration or math.clamp(0.15 + dist / 3000, 0.15, 0.45)
	local target = CFrame.lookAt(position, position + faceDirection())

	for _, d in ipairs(char:GetDescendants()) do
		if d:IsA("BasePart") and d.CanCollide then
			noclipSaved[d] = true
			d.CanCollide = false
		end
	end
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero

	local tw = TweenService:Create(root, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = target })
	currentTween = tw
	tw.Completed:Connect(function()
		if my ~= moveToken then return end
		currentTween = nil
		for d in pairs(noclipSaved) do
			if d.Parent then d.CanCollide = true end
			noclipSaved[d] = nil
		end
		root.Anchored = frozen
		root.AssemblyLinearVelocity = Vector3.zero
	end)
	tw:Play()
end

local function respawn()
	local _, char = getRoot()
	if not char then return end
	pcall(function()
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then hum.Health = 0 end
	end)
	pcall(function() char:BreakJoints() end)
end

local function rejoin()
	if #Players:GetPlayers() > 1 then
		TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
	else
		TeleportService:Teleport(game.PlaceId, player)
	end
end

local function sendChat(text)
	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		local channels = TextChatService:FindFirstChild("TextChannels")
		local ch = channels and channels:FindFirstChild("RBXGeneral")
		if ch then pcall(function() ch:SendAsync(text) end) end
	else
		pcall(function()
			ReplicatedStorage.DefaultChatSystemChatEvents.SayMessageRequest:FireServer(text, "All")
		end)
	end
end

-- "255,0,0" / "#ff0000" / {255,0,0} / Color3 sab chalta hai
local function toColor(v, default)
	if typeof(v) == "Color3" then return v end
	if type(v) == "table" and v[1] and v[2] and v[3] then
		return Color3.fromRGB(math.clamp(v[1], 0, 255), math.clamp(v[2], 0, 255), math.clamp(v[3], 0, 255))
	end
	if type(v) == "string" then
		local r, g, b = v:match("(%d+)%D+(%d+)%D+(%d+)")
		if r then
			return Color3.fromRGB(math.clamp(tonumber(r), 0, 255), math.clamp(tonumber(g), 0, 255), math.clamp(tonumber(b), 0, 255))
		end
		local hex = v:match("^#(%x%x%x%x%x%x)$")
		if hex then return Color3.fromHex(hex) end
	end
	return default
end

local function parseCoords(text)
	local nums = {}
	for n in tostring(text):gmatch("-?%d*%.?%d+") do
		table.insert(nums, tonumber(n))
	end
	if #nums >= 3 then return Vector3.new(nums[1], nums[2], nums[3]) end
	return nil
end

----------------------------------------------------------------
-- Functions jo tum script ke LAST me likhoge (definitions neeche hain)
----------------------------------------------------------------
local playerbanned
local GiveTag, RemoveTag, TagTitle, TagBgColor, TagTextColor, TagEffectColor
local TagParticle, TagShape, TagFont, TagEffect

----------------------------------------------------------------
-- BAN FUNCTION
----------------------------------------------------------------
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
			t.Size = UDim2.new(0.9, 0, 0, 70)
			t.BackgroundTransparency = 1
			t.Text = BAN_TITLE
			t.TextColor3 = WHITE
			t.TextScaled = true
			t.FontFace = BOLD
			t.Parent = bg
			local c = Instance.new("UITextSizeConstraint")
			c.MaxTextSize = 64
			c.Parent = t

			local m = Instance.new("TextLabel")
			m.AnchorPoint = Vector2.new(0.5, 0.5)
			m.Position = UDim2.fromScale(0.5, 0.52)
			m.Size = UDim2.new(0.8, 0, 0, 110)
			m.BackgroundTransparency = 1
			m.Text = BAN_MESSAGE
			m.TextColor3 = Color3.fromRGB(210, 210, 210)
			m.TextWrapped = true
			m.TextSize = isTouch and 16 or 22
			m.FontFace = BOLD
			m.Parent = bg

			local leave = Instance.new("TextButton")
			leave.AnchorPoint = Vector2.new(0.5, 0.5)
			leave.Position = UDim2.fromScale(0.5, 0.72)
			leave.Size = UDim2.fromOffset(200, 52)
			leave.BackgroundColor3 = WHITE
			leave.BorderSizePixel = 0
			leave.AutoButtonColor = false
			leave.Text = "Leave"
			leave.TextColor3 = BLACK
			leave.TextSize = 22
			leave.FontFace = BOLD
			leave.Parent = bg
			leave.MouseButton1Click:Connect(function()
				player:Kick(BAN_KICK_MESSAGE)
			end)

			sg.Parent = playerGui
		end

		task.spawn(function()
			while true do
				if not playerGui:FindFirstChild("AkuBanScreen") then build() end
				local mainGui = playerGui:FindFirstChild("AkuGui")
				if mainGui then mainGui.Enabled = false end
				pcall(function() StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
				local hum = getHumanoid()
				if hum then
					hum.WalkSpeed = 0
					hum.JumpPower = 0
					hum.JumpHeight = 0
				end
				task.wait(0.3)
			end
		end)
	end

	playerbanned = function(name)
		name = trim(name):lower()
		if name == "" then return end
		if player.Name:lower() == name or player.DisplayName:lower() == name then
			showBanScreen()
		end
	end
end

----------------------------------------------------------------
-- ScreenGui + Com. button + FPS label + coordinate label
----------------------------------------------------------------
local gui = Instance.new("ScreenGui")
gui.Name = "AkuGui"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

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
fpsLabel.Visible = false
fpsLabel.Parent = gui

local coordLabel = Instance.new("TextLabel")
coordLabel.Name = "CoordLabel"
coordLabel.AnchorPoint = Vector2.new(0.5, 0)
coordLabel.Position = UDim2.new(0.5, 0, 0, 60)
coordLabel.Size = UDim2.fromOffset(isTouch and 260 or 320, 40)
coordLabel.BackgroundColor3 = BLACK
coordLabel.BackgroundTransparency = 0.3
coordLabel.BorderSizePixel = 0
coordLabel.Text = ""
coordLabel.TextColor3 = WHITE
coordLabel.TextSize = isTouch and 16 or 20
coordLabel.FontFace = BOLD
coordLabel.Visible = false
coordLabel.Parent = gui

----------------------------------------------------------------
-- UI builders
----------------------------------------------------------------
local function styleButton(btn)
	btn.BackgroundColor3 = BLACK
	btn.BackgroundTransparency = 0.5
	btn.BorderSizePixel = 0
	btn.TextColor3 = WHITE
	btn.TextSize = isTouch and 14 or 16
	btn.FontFace = BOLD
	local stroke = Instance.new("UIStroke")
	stroke.Color = WHITE
	stroke.Transparency = 0.6
	stroke.Thickness = 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = btn
end

local function addBox(parent, placeholder, default, h)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, 0, 0, h or 32)
	box.Text = default or ""
	box.PlaceholderText = placeholder
	box.ClearTextOnFocus = false
	box.Parent = parent
	styleButton(box)
	box.TextSize = 14
	box.PlaceholderColor3 = Color3.fromRGB(150, 150, 150)
	return box
end

local function addButton(parent, text, callback, h)
	local btn = Instance.new("TextButton")
	btn.Name = text
	btn.Size = UDim2.new(1, 0, 0, h or (isTouch and 34 or 38))
	btn.AutoButtonColor = false
	btn.Text = text
	btn.Parent = parent
	styleButton(btn)
	btn.MouseEnter:Connect(function() btn.BackgroundTransparency = 0.3 end)
	btn.MouseLeave:Connect(function() btn.BackgroundTransparency = 0.5 end)
	if callback then btn.MouseButton1Click:Connect(callback) end
	return btn
end

local function addToggle(parent, name, default, onChange)
	local state = default
	local btn
	local function refresh()
		btn.Text = name .. "  [" .. (state and "ON" or "OFF") .. "]"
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
	l.Size = UDim2.new(1, 0, 0, 20)
	l.BackgroundTransparency = 1
	l.Text = text
	l.TextColor3 = Color3.fromRGB(170, 170, 170)
	l.TextSize = 13
	l.FontFace = BOLD
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.Parent = parent
	return l
end

local function addRow(parent)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, 0, 0, 26)
	l.BackgroundTransparency = 1
	l.Text = ""
	l.TextColor3 = WHITE
	l.TextSize = 15
	l.FontFace = BOLD
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

-- Panel: upar-left corner fix rehta hai (minimize pe jagah nahi badalti).
-- Mobile pe screen ke hisaab se chhota ho jaata hai.
local function createPanel(titleText, w, h, opts)
	opts = opts or {}
	local curW, curH = w, h

	local function fit()
		local vp = workspace.CurrentCamera.ViewportSize
		curW = math.min(w, vp.X * 0.92)
		curH = math.min(h, vp.Y * 0.85)
	end
	fit()

	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.Size = UDim2.fromOffset(curW, curH)
	frame.BackgroundColor3 = BLACK
	frame.BackgroundTransparency = 0.3
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui

	local stroke = Instance.new("UIStroke")
	stroke.Color = WHITE
	stroke.Thickness = 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame

	local titleBar = Instance.new("Frame")
	titleBar.Size = UDim2.new(1, 0, 0, 44)
	titleBar.BackgroundTransparency = 1
	titleBar.BorderSizePixel = 0
	titleBar.Parent = frame

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -80, 1, 0)
	titleLbl.Position = UDim2.fromOffset(40, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = titleText
	titleLbl.TextColor3 = WHITE
	titleLbl.TextSize = isTouch and 18 or 22
	titleLbl.FontFace = BOLD_ITALIC
	titleLbl.Parent = titleBar

	local divider = Instance.new("Frame")
	divider.Size = UDim2.new(1, -20, 0, 1)
	divider.Position = UDim2.new(0, 10, 1, -1)
	divider.BackgroundColor3 = WHITE
	divider.BackgroundTransparency = 0.5
	divider.BorderSizePixel = 0
	divider.Parent = titleBar

	makeDraggable(titleBar, frame)

	local function smallBtn(text, xOffset)
		local b = Instance.new("TextButton")
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.new(1, xOffset, 0, 8)
		b.Size = UDim2.fromOffset(28, 28)
		b.AutoButtonColor = false
		b.Text = text
		b.Parent = frame
		styleButton(b)
		b.TextSize = 16
		b.MouseEnter:Connect(function() b.BackgroundTransparency = 0.2 end)
		b.MouseLeave:Connect(function() b.BackgroundTransparency = 0.5 end)
		return b
	end

	local body = Instance.new("Frame")
	body.Position = UDim2.fromOffset(0, 44)
	body.Size = UDim2.new(1, 0, 1, -44)
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ClipsDescendants = true
	body.Parent = frame

	local searchBox
	local scrollTop = 0
	if opts.search then
		searchBox = addBox(body, isTouch and "Search / command" or "Search  /  command (F5)", "", 30)
		searchBox.Position = UDim2.fromOffset(12, 4)
		searchBox.Size = UDim2.new(1, -28, 0, 30)
		scrollTop = 40
	end

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(0, scrollTop)
	scroll.Size = UDim2.new(1, 0, 1, -scrollTop)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.ScrollBarImageColor3 = WHITE
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.Parent = body

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 12)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = scroll

	local obj = { frame = frame, scroll = scroll, body = body, searchBox = searchBox }

	function obj.center()
		fit()
		local vp = workspace.CurrentCamera.ViewportSize
		local dx = isTouch and 0 or (opts.dx or 0)
		local dy = isTouch and 0 or (opts.dy or 0)
		local x = math.clamp((vp.X - curW) / 2 + dx, 0, math.max(vp.X - curW, 0))
		local y = math.clamp((vp.Y - curH) / 2 + dy, 0, math.max(vp.Y - curH, 0))
		frame.Size = UDim2.fromOffset(curW, curH)
		frame.Position = UDim2.fromOffset(x, y)
	end

	local minimized = false
	local minBtn
	function obj.setMinimized(m)
		minimized = m
		body.Visible = not m
		frame.Size = UDim2.fromOffset(curW, m and 44 or curH)
		if minBtn then minBtn.Text = m and "+" or "-" end
	end

	if opts.minimize then
		minBtn = smallBtn("-", -40)
		minBtn.MouseButton1Click:Connect(function()
			obj.setMinimized(not minimized)
		end)
	end

	local closeBtn = smallBtn("X", -8)
	closeBtn.MouseButton1Click:Connect(function() frame.Visible = false end)

	-- force = true: khula ho tab bhi screen ke bich me wapas le aata hai
	function obj.open(force)
		if frame.Visible and not force then return end
		obj.center()
		obj.setMinimized(false)
		frame.Visible = true
	end
	function obj.close()
		frame.Visible = false
	end
	function obj.toggle()
		if frame.Visible then obj.close() else obj.open() end
	end

	obj.center()
	return obj
end

----------------------------------------------------------------
-- Panels
----------------------------------------------------------------
local main = createPanel("Commandes", 260, 420, { search = true, minimize = true })
local tpPanel = createPanel("Teleport", 260, 380, { dx = -30, dy = -20 })
local envPanel = createPanel("Environment", 280, 560, { dx = 30, dy = -20 })
local statusPanel = createPanel("Server Status", 290, 380, { dx = -20, dy = 20 })
local cmdPanel = createPanel("Chat Commands", 340, 480, { dx = 20, dy = 20 })

local mainButtons = {}
local function regMain(btn)
	table.insert(mainButtons, btn)
	return btn
end

-- Com. dabane se panel hamesha screen ke bich me aata hai (khula ho tab bhi)
comButton.MouseButton1Click:Connect(function()
	main.open(true)
end)

----------------------------------------------------------------
-- Keybind system
----------------------------------------------------------------
local binds = {}
local listening = nil

local function addKeybind(parent, name, defaultKey, onDown, onUp)
	local entry = { key = defaultKey, down = onDown, up = onUp }
	local btn = addButton(parent, name)
	entry.refresh = function()
		btn.Text = name .. "  [" .. entry.key.Name .. "]"
	end
	entry.refresh()
	btn.MouseButton1Click:Connect(function()
		if listening and listening ~= entry then listening.refresh() end
		listening = entry
		if entry.up then entry.up() end
		btn.Text = name .. "  [...]"
	end)
	table.insert(binds, entry)
	return entry
end

UIS.InputBegan:Connect(function(input, gameProcessed)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end

	if listening then
		local entry = listening
		listening = nil
		if input.KeyCode ~= Enum.KeyCode.Escape then entry.key = input.KeyCode end
		entry.refresh()
		return
	end

	-- F5 = panel + search bar khol do
	if input.KeyCode == Enum.KeyCode.F5 then
		main.open()
		task.defer(function() main.searchBox:CaptureFocus() end)
		return
	end

	if gameProcessed then return end
	for _, b in ipairs(binds) do
		if input.KeyCode == b.key and b.down then b.down() end
	end
end)

UIS.InputEnded:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	for _, b in ipairs(binds) do
		if input.KeyCode == b.key and b.up then b.up() end
	end
end)

----------------------------------------------------------------
-- TELEPORT panel
----------------------------------------------------------------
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
		return result.Position + Vector3.new(0, 3, 0), root
	end

	local function mouseTP(duration)
		local point, root = getMousePoint()
		if not point then return end
		if (point - root.Position).Magnitude > MAX_TP_DISTANCE then return end
		teleportTo(point, duration)
	end

	local tpHeld, tpHoldStart, tpLast = false, 0, 0

	addKeybind(tpPanel.scroll, "TP", Enum.KeyCode.F,
		function()
			tpHeld = true
			tpHoldStart = os.clock()
			tpLast = os.clock()
			mouseTP(TP_TAP_TIME)
		end,
		function() tpHeld = false end
	)

	RunService.Heartbeat:Connect(function()
		if not tpHeld then return end
		local now = os.clock()
		if now - tpHoldStart >= TP_HOLD_DELAY and now - tpLast >= TP_REPEAT then
			tpLast = now
			mouseTP(TP_HOLD_TIME)
		end
	end)

	local saved = {}
	addKeybind(tpPanel.scroll, "SP1", Enum.KeyCode.P, function()
		local root = getRoot()
		if root then saved[1] = root.Position end
	end)
	addKeybind(tpPanel.scroll, "TP1", Enum.KeyCode.Q, function()
		if saved[1] then teleportTo(saved[1]) end
	end)
	addKeybind(tpPanel.scroll, "SP2", Enum.KeyCode.L, function()
		local root = getRoot()
		if root then saved[2] = root.Position end
	end)
	addKeybind(tpPanel.scroll, "TP2", Enum.KeyCode.T, function()
		if saved[2] then teleportTo(saved[2]) end
	end)

	addSection(tpPanel.scroll, "GO TO  (X Y Z, space ya comma dono chalte hain)")
	local goBox = addBox(tpPanel.scroll, "Go to: 0 0 0", "")
	local function goTo()
		local v = parseCoords(goBox.Text)
		if v then teleportTo(v) end
	end
	goBox.FocusLost:Connect(function(enter)
		if enter then goTo() end
	end)
	addButton(tpPanel.scroll, "Go", goTo, 34)

	regMain(addButton(main.scroll, "Teleport", function() tpPanel.toggle() end))
end

----------------------------------------------------------------
-- Invisicam + Show FPS
----------------------------------------------------------------
regMain((addToggle(main.scroll, "Invisicam", true, function(on)
	player.DevCameraOcclusionMode = on
		and Enum.DevCameraOcclusionMode.Invisicam
		or Enum.DevCameraOcclusionMode.Zoom
end)))

local fpsEnabled = false
do
	local frames, lastTick = 0, os.clock()
	RunService.RenderStepped:Connect(function()
		frames += 1
		local now = os.clock()
		if now - lastTick >= 0.5 then
			currentFps = math.floor(frames / (now - lastTick) + 0.5)
			frames = 0
			lastTick = now
			if fpsEnabled then
				fpsLabel.Text = "FPS " .. currentFps
				if currentFps >= 50 then
					fpsLabel.TextColor3 = Color3.fromRGB(0, 255, 90)
				elseif currentFps >= 20 then
					fpsLabel.TextColor3 = Color3.fromRGB(255, 220, 0)
				else
					fpsLabel.TextColor3 = Color3.fromRGB(255, 50, 50)
				end
			end
		end
	end)
end

regMain((addToggle(main.scroll, "Show FPS", false, function(on)
	fpsEnabled = on
	fpsLabel.Visible = on
end)))

----------------------------------------------------------------
-- ENVIRONMENT panel (graphics, skybox, fog, time)
----------------------------------------------------------------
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

	------------------------------------------------ Low graphics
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
		if not store then
			store = {}
			lowOrig[inst] = store
		end
		if store[prop] == nil then
			local ok, cur = pcall(function() return inst[prop] end)
			if not ok then return end
			store[prop] = cur
		end
		pcall(function() inst[prop] = value end)
	end

	local function lowifyInstance(inst)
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
			for _, inst in ipairs(Lighting:GetChildren()) do lowifyInstance(inst) end
			for _, inst in ipairs(workspace:GetDescendants()) do
				if not lowOn then return end
				lowifyInstance(inst)
				n += 1
				if n % 400 == 0 then task.wait() end
			end
		end)

		lowConn = workspace.DescendantAdded:Connect(function(inst)
			task.defer(lowifyInstance, inst)
		end)
	end

	local function disableLow()
		if lowConn then lowConn:Disconnect() lowConn = nil end
		task.spawn(function()
			local n = 0
			for inst, props in pairs(lowOrig) do
				for prop, value in pairs(props) do
					pcall(function() inst[prop] = value end)
				end
				lowOrig[inst] = nil
				n += 1
				if n % 400 == 0 then task.wait() end
			end
		end)
		if origShadows ~= nil then pcall(function() Lighting.GlobalShadows = origShadows end) end
		if origQuality then pcall(function() settings().Rendering.QualityLevel = origQuality end) end
	end

	------------------------------------------------ High graphics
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
		if on then
			highSet(false)
			enableLow()
		else
			disableLow()
		end
	end)
	highBtn, highSet = addToggle(envPanel.scroll, "High Graphics", false, function(on)
		if on == highOn then return end
		highOn = on
		if on then
			lowSet(false)
			enableHigh()
		else
			disableHigh()
		end
	end)

	------------------------------------------------ Skybox
	local hiddenSkies = {}
	local akuSky

	local function restoreSky()
		if akuSky then akuSky:Destroy() akuSky = nil end
		for _, s in ipairs(hiddenSkies) do s.Parent = Lighting end
		hiddenSkies = {}
	end

	local function newSky()
		for _, s in ipairs(Lighting:GetChildren()) do
			if s:IsA("Sky") and s ~= akuSky then
				table.insert(hiddenSkies, s)
				s.Parent = nil
			end
		end
		if akuSky then akuSky:Destroy() end
		akuSky = Instance.new("Sky")
		akuSky.Name = "AkuSky"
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
		if kind == "Default" then
			restoreSky()
			resetLighting()
		elseif kind == "Day" then
			newSky()
			resetLighting()
			Lighting.ClockTime = 14
		elseif kind == "Sunset" then
			newSky()
			resetLighting()
			Lighting.ClockTime = 17.9
			Lighting.OutdoorAmbient = Color3.fromRGB(190, 120, 100)
		elseif kind == "Night" then
			newSky()
			resetLighting()
			Lighting.ClockTime = 0
		elseif kind == "Space" then
			local s = newSky()
			for _, f in ipairs(faces) do s[f] = "" end
			s.StarCount = 5000
			s.CelestialBodiesShown = false
			resetLighting()
			Lighting.ClockTime = 0
		end
	end

	addSection(envPanel.scroll, "SKYBOX")
	for _, kind in ipairs({ "Default", "Day", "Sunset", "Night", "Space" }) do
		addButton(envPanel.scroll, "Sky: " .. kind, function() skyPreset(kind) end, 30).TextSize = 14
	end

	local skyBox = addBox(envPanel.scroll, "Custom skybox image ID", "")
	skyBox.FocusLost:Connect(function(enter)
		if not enter then return end
		local num = skyBox.Text:match("%d+")
		if not num then return end
		local s = newSky()
		for _, f in ipairs(faces) do s[f] = "rbxassetid://" .. num end
	end)

	------------------------------------------------ Time
	addSection(envPanel.scroll, "TIME OF DAY (0 - 24)")
	local timeBox = addBox(envPanel.scroll, "e.g. 14  (Enter dabao)", "")
	timeBox.FocusLost:Connect(function(enter)
		if not enter then return end
		local n = tonumber(timeBox.Text)
		if n then Lighting.ClockTime = math.clamp(n, 0, 24) end
	end)

	------------------------------------------------ Fog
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
	local fogBtn, fogSet = addToggle(envPanel.scroll, "Fog", false, function(on)
		fogOn = on
		applyFog()
	end)
	local fogDistBox = addBox(envPanel.scroll, "Fog distance (studs)", "300")
	fogDistBox.FocusLost:Connect(function()
		local n = tonumber(fogDistBox.Text)
		if n then fogDist = math.clamp(n, 10, 100000) end
		applyFog()
	end)
	local fogColBox = addBox(envPanel.scroll, "Fog color  R,G,B", "180,180,180")
	fogColBox.FocusLost:Connect(function()
		fogColor = toColor(fogColBox.Text, fogColor)
		applyFog()
	end)

	addButton(envPanel.scroll, "Reset Environment", function()
		restoreSky()
		resetLighting()
		fogSet(false)
		lowSet(false)
		highSet(false)
	end, 34)

	regMain(addButton(main.scroll, "Environment", function() envPanel.toggle() end))
end

----------------------------------------------------------------
-- TAG SYSTEM (functions neeche, calls script ke last me)
----------------------------------------------------------------
do
	local tagEnabled = true
	local tagCfg = {}   -- [username lower] = config
	local built = {}    -- [player] = tag data

	local function tagKey(name) return trim(name):lower() end

	local function defaultTagCfg(name)
		return {
			title = name, bg = BLACK, text = WHITE, font = Enum.Font.GothamBold,
			shape = "rect", particle = "cube", pcolor = WHITE, effect = "stars",
		}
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
			if kind == "circle" then
				Instance.new("UICorner", f).CornerRadius = UDim.new(1, 0)
			end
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
		if built[p] then
			built[p].gui:Destroy()
			built[p] = nil
		end
	end

	local function buildTag(p)
		removeTagGui(p)
		local cfg = tagCfg[p.Name:lower()]
		local head = p.Character and p.Character:FindFirstChild("Head")
		if not cfg or not head then return end

		local titleText = cfg.title
		local W = math.max(120, #titleText * 11 + 26)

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
		rect.BorderSizePixel = 0
		rect.Parent = bb
		if cfg.shape == "round" then
			Instance.new("UICorner", rect).CornerRadius = UDim.new(0, 8)
		elseif cfg.shape == "pill" then
			Instance.new("UICorner", rect).CornerRadius = UDim.new(1, 0)
		end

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
		rt.TextSize = 18
		rt.Font = cfg.font
		rt.ZIndex = 3
		rt.Parent = rect

		local circle = Instance.new("Frame")
		circle.AnchorPoint = Vector2.new(0.5, 0.5)
		circle.Position = UDim2.fromScale(0.5, 0.5)
		circle.Size = UDim2.fromOffset(CIRCLE_SIZE, CIRCLE_SIZE)
		circle.BackgroundColor3 = cfg.bg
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
		cb.TextSize = 16
		cb.Font = cfg.font
		cb.ZIndex = 3
		cb.Parent = circle
		cb.MouseButton1Click:Connect(function()
			if p == player then return end
			local pos = playerPosition(p)
			if pos then teleportTo(pos + Vector3.new(3, 2, 0)) end
		end)

		built[p] = {
			gui = bb, head = head, rect = rect, circle = circle, rh = rh, ch = ch,
			near = true, W = W, cfg = cfg,
		}
	end

	local function refreshTag(p)
		if tagCfg[p.Name:lower()] and p.Character and p.Character:FindFirstChild("Head") then
			buildTag(p)
		else
			removeTagGui(p)
		end
	end

	local function refreshTagsFor(key)
		for _, p in ipairs(Players:GetPlayers()) do
			if p.Name:lower() == key then refreshTag(p) end
		end
	end

	local function watchTag(p)
		p.CharacterAdded:Connect(function(char)
			char:WaitForChild("Head", 10)
			refreshTag(p)
		end)
		if p.Character then task.spawn(refreshTag, p) end
	end
	for _, p in ipairs(Players:GetPlayers()) do watchTag(p) end
	Players.PlayerAdded:Connect(watchTag)
	Players.PlayerRemoving:Connect(removeTagGui)

	RunService.RenderStepped:Connect(function()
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
	end)

	task.spawn(function()
		while true do
			task.wait(0.07)
			if tagEnabled then
				for _, d in pairs(built) do
					if d.cfg.effect == "stars" and d.gui.Parent and d.gui.Enabled then
						if d.near then
							spawnParticle(d.rh, d.W, TAG_H, d.cfg.particle, d.cfg.pcolor)
						else
							spawnParticle(d.ch, CIRCLE_SIZE, CIRCLE_SIZE, d.cfg.particle, d.cfg.pcolor)
						end
					end
				end
			end
		end
	end)

	regMain((addToggle(main.scroll, "Tag", true, function(on)
		tagEnabled = on
		for _, d in pairs(built) do d.gui.Enabled = on end
	end)))

	-------------------------------------------------- Tag functions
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
	TagTitle = function(name, text) setField(name, "title", tostring(text)) end
	TagBgColor = function(name, value) setField(name, "bg", toColor(value, BLACK)) end
	TagTextColor = function(name, value) setField(name, "text", toColor(value, WHITE)) end
	TagEffectColor = function(name, value) setField(name, "pcolor", toColor(value, WHITE)) end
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

----------------------------------------------------------------
-- SERVER STATUS panel
----------------------------------------------------------------
do
	local function fmt(sec)
		sec = math.max(0, math.floor(sec))
		return string.format("%02d:%02d:%02d", sec // 3600, (sec % 3600) // 60, sec % 60)
	end

	local keys = { "uptime", "you", "players", "ping", "fps", "memory", "type", "place", "job", "time" }
	local rows = {}
	for _, k in ipairs(keys) do rows[k] = addRow(statusPanel.scroll) end

	local function serverType()
		if game.PrivateServerId ~= "" then
			return game.PrivateServerOwnerId ~= 0 and "Private" or "Reserved"
		end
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
	end))
end

----------------------------------------------------------------
-- OWNER COMMANDS (sirf owners ki chalti hain, partial naam chalta hai)
-- !bring / !kick / !friz(!freaze) / !unfriz(!unfreaze) / !rs / !rjt  naam ya all
-- Owner ke commands un sabke chat me hide ho jaate hain jinke paas ye script hai.
----------------------------------------------------------------
local ownerNames = {}
local isOwnerCmdText
local broadcastPos

do
	local ownerPos = {} -- [userId] = { pos, t }   (door wale owner ki position ke liye)

	local function ownerPosition(sender)
		local t0 = os.clock()
		repeat
			local pos = playerPosition(sender)
			if pos then return pos end
			local d = ownerPos[sender.UserId]
			if d and os.clock() - d.t < 3 then return d.pos end
			task.wait(0.15)
		until os.clock() - t0 > 2.5
		return nil
	end

	-- Owner apni position chat se bhejta hai (hide hoti hai), taaki door hone pe bhi bring chale
	local lastPosSent = 0
	broadcastPos = function()
		if os.clock() - lastPosSent < 1 then return end
		lastPosSent = os.clock()
		local r = getRoot()
		if not r then return end
		local p = r.Position
		task.delay(0.25, function()
			sendChat(string.format("!pos %.1f %.1f %.1f", p.X, p.Y, p.Z))
		end)
	end

	local ownerActions = {
		bring = function(sender)
			local pos = ownerPosition(sender)
			if pos then teleportTo(pos + Vector3.new(3, 2, 0)) end
		end,
		kick = function()
			player:Kick("You were removed by an owner")
		end,
		freeze = function()
			frozen = true
			local r = getRoot()
			if r then r.Anchored = true end
		end,
		unfreeze = function()
			frozen = false
			local r = getRoot()
			if r then r.Anchored = false end
		end,
		respawn = function() respawn() end,
		rejoin = function() rejoin() end,
	}

	local ownerAliases = {
		bring = "bring",
		kick = "kick",
		friz = "freeze", freaze = "freeze", freeze = "freeze",
		unfriz = "unfreeze", unfreaze = "unfreeze", unfreeze = "unfreeze",
		rs = "respawn",
		rjt = "rejoin",
	}

	for k in pairs(ownerAliases) do table.insert(ownerNames, k) end
	table.sort(ownerNames, function(a, b) return #a > #b end)

	isOwnerCmdText = function(text)
		text = trim(text)
		if text:sub(1, 1) ~= "!" then return false end
		local body = text:sub(2):lower()
		if body:match("^pos%s") then return true end
		for _, n in ipairs(ownerNames) do
			if body:sub(1, #n) == n then return true end
		end
		return false
	end

	local function handleOwnerCommand(sender, text)
		if sender == player then return end
		if not isOwner(sender) then return end

		text = trim(text)
		if text:sub(1, 1) ~= "!" then return end
		local body = text:sub(2):lower()

		local pb = body:match("^pos%s+(.+)$")
		if pb then
			local v = parseCoords(pb)
			if v then ownerPos[sender.UserId] = { pos = v, t = os.clock() } end
			return
		end

		for _, name in ipairs(ownerNames) do
			if body:sub(1, #name) == name then
				local target = trim(body:sub(#name + 1))
				if target == "" then return end
				if target == "all" or isMe(target) then
					ownerActions[ownerAliases[name]](sender)
				end
				return
			end
		end
	end

	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		TextChatService.MessageReceived:Connect(function(msg)
			local src = msg.TextSource
			local p = src and Players:GetPlayerByUserId(src.UserId)
			if p then handleOwnerCommand(p, msg.Text) end
		end)
	else
		local function hookChat(p)
			p.Chatted:Connect(function(t) handleOwnerCommand(p, t) end)
		end
		for _, p in ipairs(Players:GetPlayers()) do hookChat(p) end
		Players.PlayerAdded:Connect(hookChat)
	end
end

----------------------------------------------------------------
-- Mute + owner commands chat se hide
----------------------------------------------------------------
local mutedUsers = {}

local function setMuted(target, state)
	mutedUsers[target.UserId] = state or nil
	for _, d in ipairs(target:GetDescendants()) do
		if d:IsA("AudioDeviceInput") then
			pcall(function() d.Muted = state end)
		end
	end
end

if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
	TextChatService.OnIncomingMessage = function(message)
		local src = message.TextSource
		if not src then return nil end
		local hide = mutedUsers[src.UserId] ~= nil
		if not hide then
			local sp = Players:GetPlayerByUserId(src.UserId)
			if sp and isOwner(sp) and isOwnerCmdText(message.Text) then hide = true end
		end
		if hide then
			local props = Instance.new("TextChatMessageProperties")
			props.Text = ""
			props.PrefixText = ""
			return props
		end
		return nil
	end
end

----------------------------------------------------------------
-- View / Unview
----------------------------------------------------------------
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

local function viewPlayer(target) viewing = target applyView() end
local function unview() viewing = nil applyView() end

do
	local function watchCharacter(p)
		p.CharacterAdded:Connect(function()
			if viewing == p or (p == player and viewing) then
				task.wait(0.5)
				applyView()
			end
		end)
	end
	for _, p in ipairs(Players:GetPlayers()) do watchCharacter(p) end
	Players.PlayerAdded:Connect(watchCharacter)
	Players.PlayerRemoving:Connect(function(p)
		if viewing == p then unview() end
	end)
end

----------------------------------------------------------------
-- Hide / Unhide player (sirf tumhari screen pe)
----------------------------------------------------------------
local hiddenPlayers = {}
local hidePlayer, unhidePlayer

do
	local hideOrig = setmetatable({}, { __mode = "k" })

	local function hideOne(d)
		if d:IsA("BasePart") then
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
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Decal") or d:IsA("Texture") then
			if hideOrig[d] ~= nil then d.Transparency = hideOrig[d] hideOrig[d] = nil end
		elseif d:IsA("Humanoid") then
			if hideOrig[d] ~= nil then d.DisplayDistanceType = hideOrig[d] hideOrig[d] = nil end
		elseif d:IsA("BillboardGui") then
			if hideOrig[d] ~= nil then d.Enabled = hideOrig[d] hideOrig[d] = nil end
		end
	end

	hidePlayer = function(p)
		if hiddenPlayers[p] then return end
		local entry = { conns = {}, char = nil }
		hiddenPlayers[p] = entry
		local function hookChar(char)
			entry.char = char
			for _, d in ipairs(char:GetDescendants()) do hideOne(d) end
			table.insert(entry.conns, char.DescendantAdded:Connect(function(d) task.defer(hideOne, d) end))
		end
		if p.Character then hookChar(p.Character) end
		table.insert(entry.conns, p.CharacterAdded:Connect(hookChar))
	end

	unhidePlayer = function(p)
		local entry = hiddenPlayers[p]
		if not entry then return end
		for _, c in ipairs(entry.conns) do c:Disconnect() end
		hiddenPlayers[p] = nil
		if entry.char then
			for _, d in ipairs(entry.char:GetDescendants()) do showOne(d) end
		end
		if p.Character then
			for _, d in ipairs(p.Character:GetDescendants()) do showOne(d) end
		end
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

	Players.PlayerRemoving:Connect(function(p)
		if hiddenPlayers[p] then unhidePlayer(p) end
	end)
end

----------------------------------------------------------------
-- HP / WalkSpeed / JumpPower (apne character pe, respawn ke baad bhi lagta hai)
----------------------------------------------------------------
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
	if persist.jp then
		h.UseJumpPower = true
		h.JumpPower = persist.jp
	end
	if persist.hp then
		h.MaxHealth = persist.hp
		h.Health = persist.hp
	end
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
			if persist.hp and h.Health > 0 and h.Health < h.MaxHealth then
				h.Health = h.MaxHealth
			end
		end)
	end
	player.CharacterAdded:Connect(hookCharacter)
	if player.Character then task.spawn(hookCharacter, player.Character) end
end

local function setHp(q)
	local v = parseValue(q, true)
	local h = getHumanoid()
	if v == "reset" then
		persist.hp = nil
		if h then h.MaxHealth = 100 h.Health = 100 end
		return
	end
	if not v then return end
	if v <= 0 then
		-- !hp 0 = player mar jaata hai
		persist.hp = nil
		respawn()
		return
	end
	if v ~= math.huge then v = math.clamp(v, 1, 1e9) end
	persist.hp = v
	if h then h.MaxHealth = v h.Health = v end
end

local function setWs(q)
	local v = parseValue(q, false)
	local h = getHumanoid()
	if v == "reset" then
		persist.ws = nil
		if h then h.WalkSpeed = 16 end
		return
	end
	if not v then return end
	persist.ws = math.clamp(v, 0, 1000)
	if h then h.WalkSpeed = persist.ws end
end

local function setJp(q)
	local v = parseValue(q, false)
	local h = getHumanoid()
	if v == "reset" then
		persist.jp = nil
		if h then h.UseJumpPower = true h.JumpPower = 50 end
		return
	end
	if not v then return end
	persist.jp = math.clamp(v, 0, 1000)
	if h then
		h.UseJumpPower = true
		h.JumpPower = persist.jp
	end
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
	task.delay(4, function()
		if coordToken == mine then coordLabel.Visible = false end
	end)
end

----------------------------------------------------------------
-- Chat commands (apne liye) + search bar se bhi chalte hain
-- Chat me "!" zaroori hai. Search bar (F5) me "!" ke bina bhi chalte hain.
-- Search bar ki self-commands chat me kabhi nahi jaati.
----------------------------------------------------------------
local runSearchCommand

do
	local function doHide(q)
		if q == "all" then
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= player then hidePlayer(p) end
			end
			return
		end
		local t = findPlayer(q)
		if t then hidePlayer(t) end
	end

	local function doUnhide(q)
		if q == "all" then
			for p in pairs(hiddenPlayers) do unhidePlayer(p) end
			return
		end
		local t = findPlayer(q)
		if t then unhidePlayer(t) end
	end

	local commands = {}
	local noArgs = {}

	commands.to = function(q)
		-- !to 0 0 0  -> coordinates | !to naam -> player (door ho tab bhi)
		if q:match("^[%-%d%.%s,]+$") then
			local v = parseCoords(q)
			if v then teleportTo(v) return end
		end
		local t = findPlayer(q)
		if not t then return end
		local pos = waitPlayerPosition(t, 1.5)
		if pos then teleportTo(pos + Vector3.new(3, 2, 0)) end
	end
	commands["goto"] = function(q)
		local v = parseCoords(q)
		if v then teleportTo(v) end
	end
	commands.mute = function(q)
		local t = findPlayer(q)
		if t then setMuted(t, true) end
	end
	commands.unmute = function(q)
		local t = findPlayer(q)
		if t then setMuted(t, false) end
	end
	commands.vu = function(q)
		local t = findPlayer(q)
		if t then viewPlayer(t) end
	end
	commands.c = commands.vu
	commands.unvu = function() unview() end
	commands.unc = commands.unvu
	commands.add = function(q)
		local t = findPlayer(q)
		if not t then return end
		local ok = pcall(function() StarterGui:SetCore("PromptSendFriendRequest", t) end)
		if not ok then pcall(function() player:RequestFriendship(t) end) end
	end
	commands.re = function() respawn() end
	commands.rj = function() rejoin() end
	commands.hide = doHide
	commands.hd = doHide
	commands.dlt = doHide
	commands.delete = doHide
	commands.unhide = doUnhide
	commands.unhd = doUnhide

	commands.hp = setHp
	commands.health = setHp
	commands.ws = setWs
	commands.walkspeed = setWs
	commands.speed = setWs
	commands.spid = setWs
	commands.jp = setJp
	commands.jumppower = setJp

	local function cord() showCoords() end
	commands.cord = cord
	commands.cordinate = cord
	commands.coordinate = cord
	commands.coordinates = cord
	commands.coords = cord

	for _, n in ipairs({ "unvu", "unc", "re", "rj", "cord", "cordinate", "coordinate", "coordinates", "coords" }) do
		noArgs[n] = true
	end

	local selfNames = {}
	for k in pairs(commands) do table.insert(selfNames, k) end
	table.sort(selfNames, function(a, b) return #a > #b end)

	-- exact = true: pehla shabd poora command ka naam hona chahiye
	-- exact = false: body command ke naam se shuru ho (chat jaise "!toaku")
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

	local function handleChat(text)
		text = trim(text)
		if text:sub(1, 1) ~= "!" then return end
		local body = text:sub(2):lower()

		-- owner commands (jaise !rjt, !bring) apne aap pe na chal jayein
		local on = matchName(body, ownerNames, false)
		if on then
			if on == "bring" and isOwner(player) then broadcastPos() end
			return
		end

		local name, rest = matchName(body, selfNames, false)
		if not name then return end
		if noArgs[name] and rest ~= "" then return end
		commands[name](rest)
	end

	if TextChatService.ChatVersion == Enum.ChatVersion.TextChatService then
		TextChatService.SendingMessage:Connect(function(msg)
			handleChat(msg.Text)
		end)
	else
		player.Chatted:Connect(handleChat)
	end

	-- Search bar se command (true = command thi)
	-- Owner commands search me sirf "!" ke saath chalti hain (kyunki wo chat me jaati hain)
	runSearchCommand = function(text)
		text = trim(text)
		if text == "" then return false end
		local bang = text:sub(1, 1) == "!"
		local body = trim(bang and text:sub(2) or text):lower()

		if bang then
			local on = matchName(body, ownerNames, false)
			if on then
				if isOwner(player) then
					sendChat("!" .. body)
					if on == "bring" then broadcastPos() end
				end
				return true
			end
		end

		local name, rest = matchName(body, selfNames, not bang)
		if not name then return false end
		commands[name](rest)
		return true
	end

	-------------------------------------------------- Search bar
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

----------------------------------------------------------------
-- CHAT COMMANDS panel (list)
----------------------------------------------------------------
do
	local function header(text) addSection(cmdPanel.scroll, text) end

	local function row(cmd, desc)
		local l = Instance.new("TextLabel")
		l.Size = UDim2.new(1, 0, 0, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.BackgroundTransparency = 1
		l.RichText = true
		l.Text = "<b>" .. cmd .. "</b>  -  " .. desc
		l.TextColor3 = WHITE
		l.TextSize = 14
		l.FontFace = BOLD
		l.TextWrapped = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.Parent = cmdPanel.scroll
	end

	header("SABKE LIYE  (chat me ! ke saath, F5 search me ! ke bina bhi)")
	row("!add naam", "friend request")
	row("!c naam / !vu naam", "us player ko view karo")
	row("!cord / !cordinate", "apne coordinates 4 sec screen pe")
	row("!delete / !dlt / !hd / !hide naam", "player hide (all bhi chalta hai)")
	row("!goto x y z", "coordinates pe TP")
	row("!hp 173 / !health 173", "health set (0 = mar jao, inf = infinite, reset = normal)")
	row("!jp 100 / !jumppower 100", "jump power (reset = normal)")
	row("!mute naam", "us player ka chat hide")
	row("!re", "respawn")
	row("!rj", "rejoin")
	row("!to naam", "us player ke paas TP")
	row("!to x y z", "coordinates pe TP")
	row("!unc / !unvu", "view band")
	row("!unhd / !unhide naam", "player wapas dikhao")
	row("!unmute naam", "mute hatao")
	row("!ws 50 / !walkspeed / !speed / !spid", "walk speed (reset = normal)")

	header("OWNER COMMANDS  (sirf owners chala sakte hain, search me ! ke saath likhna)")
	row("!bring naam", "tum owner ke paas TP ho jaoge")
	row("!friz / !freaze naam", "freeze")
	row("!kick naam", "tum game se leave ho jaoge")
	row("!rjt naam", "rejoin")
	row("!rs naam", "respawn")
	row("!unfriz / !unfreaze naam", "unfreeze")

	regMain(addButton(main.scroll, "Chat Commands", function() cmdPanel.toggle() end))
end

----------------------------------------------------------------
-- Main panel ke buttons A-Z order me
----------------------------------------------------------------
table.sort(mainButtons, function(a, b) return a.Name:lower() < b.Name:lower() end)
for i, b in ipairs(mainButtons) do b.LayoutOrder = i end

--####################################################################
--##  >>>>>>>>>>>>>>>>>>>  FUNCTIONS YAHA LIKHO  <<<<<<<<<<<<<<<<<<<< ##
--##  (ye saari calls script ki sabse LAST me hi likhna)            ##
--##                                                                ##
--##  OWNER:                                                        ##
--##  GiveOwner("username")          owner bana do                  ##
--##  RemoveOwner("username")        owner hata do                  ##
--##                                                                ##
--##  BAN:  playerbanned("username")                                ##
--##                                                                ##
--##  TAG (username exact likhna, bade/chhote letters ka farak nahi)##
--##  GiveTag("name")                tag de do                      ##
--##  RemoveTag("name")              tag hata do                    ##
--##  TagTitle("name", "text")       tag pe kya likha ho            ##
--##  TagBgColor("name", "R,G,B")    background color               ##
--##  TagTextColor("name", "R,G,B")  text color                     ##
--##  TagEffectColor("name","R,G,B") particles ka color             ##
--##  TagParticle("name", "heart")   cube / heart / circle / triangle##
--##  TagShape("name", "pill")       rect / round / pill            ##
--##  TagEffect("name", "pulse")     stars / pulse / none           ##
--##  TagFont("name", "Arcade")      koi bhi Enum.Font ka naam      ##
--####################################################################

GiveTag("Aku_http")
TagTitle("Aku_http", "Nigger")
TagParticle("Aku_http", "heart")
 TagEffectColor("Aku_http",255,0,0)
-- Owner dene ka example (# hatao to chalu):
-- GiveOwner("dost_ka_username")

-- Tag example:
-- GiveTag("dost_ka_username")
-- TagTitle("dost_ka_username", "VIP")
-- TagBgColor("dost_ka_username", "147,51,234")
-- TagTextColor("dost_ka_username", "255,255,255")
-- TagEffectColor("dost_ka_username", "255,120,200")
-- TagParticle("dost_ka_username", "heart")
-- TagShape("dost_ka_username", "pill")
-- TagEffect("dost_ka_username", "stars")
-- TagFont("dost_ka_username", "Arcade")

-- playerbanned("username_yaha")
