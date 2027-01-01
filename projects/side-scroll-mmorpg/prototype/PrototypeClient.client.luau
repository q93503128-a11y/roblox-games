--!strict
-- 2D GUI renderer and cross-device input for the P0 graybox.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local localPlayer = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("PrototypeNet") :: RemoteEvent
local WorldConfig = require(ReplicatedStorage:WaitForChild("PrototypeWorldConfig"))
local Art = WorldConfig.Art
local camera = workspace.CurrentCamera

type PlatformData = { Id: string, Left: number, Right: number, Top: number }
type LadderData = { Id: string, X: number, Low: number, High: number }
type PlayerSnapshot = {
	userId: number,
	name: string,
	x: number,
	y: number,
	hp: number,
	maxHp: number,
	facing: number,
	action: string,
	equipped: number,
	hurt: boolean,
	attacking: boolean,
}
type MonsterSnapshot = {
	x: number,
	y: number,
	hp: number,
	maxHp: number,
	flashUntil: number,
	attackUntil: number,
}
type WorldPacket = {
	version: string,
	bounds: { Left: number, Right: number },
	platforms: { PlatformData },
	ladders: { LadderData },
	anchors: { [string]: { X: number, Y: number } },
	monster: { name: string, maxHp: number },
}
type Snapshot = { players: { PlayerSnapshot }, monster: MonsterSnapshot, serverTime: number }
type PlatformVisual = { data: PlatformData, root: Frame, image: ImageLabel }
type LadderVisual = { data: LadderData, root: Frame, leftRail: Frame, rightRail: Frame, rungs: { Frame } }
type BackgroundLayer = {
	gui: ImageLabel,
	worldX: number,
	factor: number,
	worldWidth: number,
	heightRatio: number,
	centerYRatio: number,
}

local palette = {
	ink = Color3.fromRGB(20, 29, 48),
	night = Color3.fromRGB(25, 39, 67),
	skyTop = Color3.fromRGB(38, 72, 105),
	skyBottom = Color3.fromRGB(100, 143, 157),
	far = Color3.fromRGB(61, 93, 111),
	mid = Color3.fromRGB(43, 83, 90),
	near = Color3.fromRGB(32, 66, 69),
	grass = Color3.fromRGB(113, 153, 112),
	grassLight = Color3.fromRGB(166, 190, 130),
	stone = Color3.fromRGB(57, 67, 83),
	stoneLight = Color3.fromRGB(89, 99, 108),
	gold = Color3.fromRGB(245, 195, 96),
	cream = Color3.fromRGB(250, 239, 209),
	hp = Color3.fromRGB(218, 91, 98),
	hpBack = Color3.fromRGB(62, 45, 58),
	blue = Color3.fromRGB(99, 193, 218),
	green = Color3.fromRGB(156, 208, 131),
}

local gui = Instance.new("ScreenGui")
gui.Name = "SideScrollPrototype"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 20
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = localPlayer:WaitForChild("PlayerGui")

local backdrop = Instance.new("Frame")
backdrop.Name = "Sky"
backdrop.Size = UDim2.fromScale(1, 1)
backdrop.BackgroundColor3 = palette.skyTop
backdrop.BorderSizePixel = 0
backdrop.Parent = gui

local skyGradient = Instance.new("UIGradient")
skyGradient.Rotation = 90
skyGradient.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(37, 67, 101)),
	ColorSequenceKeypoint.new(0.56, Color3.fromRGB(88, 129, 145)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(189, 177, 139)),
})
skyGradient.Parent = backdrop

local worldLayer = Instance.new("Frame")
worldLayer.Name = "World"
worldLayer.Size = UDim2.fromScale(1, 1)
worldLayer.BackgroundTransparency = 1
worldLayer.ClipsDescendants = true
worldLayer.Parent = gui

local fxLayer = Instance.new("Frame")
fxLayer.Name = "Effects"
fxLayer.Size = UDim2.fromScale(1, 1)
fxLayer.BackgroundTransparency = 1
fxLayer.ClipsDescendants = true
fxLayer.Parent = gui

local function makeFrame(parent: Instance, name: string, size: UDim2, color: Color3, transparency: number?)
	local object = Instance.new("Frame")
	object.Name = name
	object.Size = size
	object.BackgroundColor3 = color
	object.BackgroundTransparency = transparency or 0
	object.BorderSizePixel = 0
	object.Parent = parent
	return object
end

local function makeImageLabel(parent: Instance, name: string, image: string)
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.Image = image
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.ScaleType = Enum.ScaleType.Stretch
	label.Parent = parent
	return label
end

local function makeLabel(parent: Instance, name: string, text: string, size: UDim2, color: Color3, fontSize: number)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = color
	label.TextSize = fontSize
	label.Font = Enum.Font.GothamMedium
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.Parent = parent
	return label
end

local function addCorner(object: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = object
end

local currentSnapshot: Snapshot? = nil
local playerSprites: { [number]: any } = {}
local platformVisuals: { PlatformVisual } = {}
local ladderVisuals: { LadderVisual } = {}
local backgroundLayers: { BackgroundLayer } = {}
local cameraX = -22
local inputState = { left = false, right = false, up = false, down = false }
local lastInputSent = ""
local skillCooldownUntil = 0
local periodicInputElapsed = 0

-- One image per depth band keeps the meadow style consistent while each band scrolls independently.
for _, properties in ipairs({
	{ name = "FarParallax", image = Art.Background.Far, factor = 0.12, heightRatio = 941 / 1672 },
	{ name = "MidParallax", image = Art.Background.Mid, factor = 0.34, heightRatio = 941 / 1672 },
	{ name = "NearParallax", image = Art.Background.Foreground, factor = 0.54, heightRatio = 941 / 1672 },
}) do
	local layer = makeImageLabel(worldLayer, properties.name, properties.image)
	layer.AnchorPoint = Vector2.new(0.5, 0.5)
	table.insert(backgroundLayers, {
		gui = layer,
		worldX = 0,
		factor = properties.factor,
		worldWidth = 62,
		heightRatio = properties.heightRatio,
		centerYRatio = 0.5,
	})
end

local function makePlatformVisual(platform: PlatformData)
	local root = Instance.new("Frame")
	root.Name = platform.Id
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = worldLayer
	local image = makeImageLabel(root, "TerrainSprite", Art.Platform.Image)
	image.Size = UDim2.fromScale(1, 1)
	image.ScaleType = Enum.ScaleType.Tile
	image.ImageRectOffset = Art.Platform.SourceOffset
	image.ImageRectSize = Art.Platform.SourceRectSize
	image.TileSize = UDim2.fromOffset(249, 54)
	table.insert(platformVisuals, { data = platform, root = root, image = image })
end

local function makeLadderVisual(ladder: LadderData)
	local root = Instance.new("Frame")
	root.Name = ladder.Id
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = worldLayer
	local leftRail = makeFrame(root, "LeftRail", UDim2.fromOffset(4, 1), Color3.fromRGB(169, 132, 86))
	local rightRail = makeFrame(root, "RightRail", UDim2.fromOffset(4, 1), Color3.fromRGB(169, 132, 86))
	local rungs = {}
	for index = 1, math.max(2, math.floor((ladder.High - ladder.Low) * 1.2)) do
		local rung = makeFrame(root, "Rung_" .. tostring(index), UDim2.fromOffset(1, 3), Color3.fromRGB(211, 177, 121))
		table.insert(rungs, rung)
	end
	table.insert(
		ladderVisuals,
		{ data = ladder, root = root, leftRail = leftRail, rightRail = rightRail, rungs = rungs }
	)
end

local function addNameplate(sprite, name: string)
	local plate = makeLabel(sprite, "Nameplate", name, UDim2.fromOffset(120, 18), palette.cream, 11)
	plate.AnchorPoint = Vector2.new(0.5, 1)
	plate.Position = UDim2.new(0.5, 0, 0, -2)
	plate.TextXAlignment = Enum.TextXAlignment.Center
	return plate
end

local function makePlayerSprite(userId: number, name: string)
	local root = Instance.new("Frame")
	root.Name = "Player_" .. tostring(userId)
	root.Size = UDim2.fromOffset(96, 96)
	root.AnchorPoint = Vector2.new(0.5, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = worldLayer

	local scaleObject = Instance.new("UIScale")
	scaleObject.Name = "SpriteScale"
	scaleObject.Parent = root

	local shadow = makeFrame(root, "Shadow", UDim2.fromOffset(54, 10), Color3.fromRGB(22, 36, 41), 0.42)
	shadow.AnchorPoint = Vector2.new(0.5, 0.5)
	shadow.Position = UDim2.new(0.5, 0, 1, -1)
	addCorner(shadow, 100)

	local image = makeImageLabel(root, "CharacterSprite", Art.Character.Image)
	image.AnchorPoint = Vector2.new(0.5, 1)
	image.Position = UDim2.new(0.5, 0, 1, 0)
	image.Size = UDim2.fromScale(1, 1)
	image.ImageRectSize = Art.Character.CellSize
	image.ZIndex = 2

	local weapon = makeImageLabel(root, "EquipmentWeapon", Art.Weapon.Image)
	weapon.Size = UDim2.fromOffset(58, 58)
	weapon.AnchorPoint = Vector2.new(0.04, 0.5)
	weapon.Position = UDim2.new(0.58, 0, 0.67, 0)
	weapon.ImageRectSize = Art.Weapon.CellSize
	weapon.ZIndex = 3

	local nameplate = addNameplate(root, name)
	nameplate.ZIndex = 4

	return {
		root = root,
		scale = scaleObject,
		shadow = shadow,
		image = image,
		weapon = weapon,
		nameplate = nameplate,
	}
end

local function makeMonster()
	local root = Instance.new("Frame")
	root.Name = "Monster_Leafback"
	root.Size = UDim2.fromOffset(84, 78)
	root.AnchorPoint = Vector2.new(0.5, 1)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = worldLayer
	local scaleObject = Instance.new("UIScale")
	scaleObject.Name = "SpriteScale"
	scaleObject.Parent = root
	local image = makeImageLabel(root, "MonsterSprite", Art.Monster.Image)
	image.AnchorPoint = Vector2.new(0.5, 1)
	image.Position = UDim2.new(0.5, 0, 1, 0)
	image.Size = UDim2.fromScale(1, 1)
	image.ImageRectSize = Art.Monster.CellSize
	image.ZIndex = 2
	local hpBack = makeFrame(root, "HealthBack", UDim2.fromOffset(56, 5), palette.hpBack)
	hpBack.AnchorPoint = Vector2.new(0.5, 1)
	hpBack.Position = UDim2.new(0.5, 0, 0, -3)
	local hpFill = makeFrame(hpBack, "Health", UDim2.fromScale(1, 1), palette.hp)
	return { root = root, scale = scaleObject, image = image, hpBack = hpBack, hpFill = hpFill }
end

local monsterSprite = makeMonster()

local hud = makeFrame(gui, "HudPlate", UDim2.fromOffset(266, 86), palette.ink, 0.12)
hud.Position = UDim2.fromOffset(18, 18)
addCorner(hud, 10)
local hudStroke = Instance.new("UIStroke")
hudStroke.Color = Color3.fromRGB(188, 164, 112)
hudStroke.Transparency = 0.42
hudStroke.Thickness = 1
hudStroke.Parent = hud
local regionName = makeLabel(hud, "RegionName", "솔바람 들판", UDim2.fromOffset(232, 24), palette.cream, 17)
regionName.Position = UDim2.fromOffset(17, 8)
regionName.Font = Enum.Font.GothamBold
local hpText = makeLabel(hud, "HealthText", "HP  100 / 100", UDim2.fromOffset(170, 19), palette.cream, 12)
hpText.Position = UDim2.fromOffset(17, 39)
local hpBack = makeFrame(hud, "HealthBack", UDim2.fromOffset(230, 11), palette.hpBack)
hpBack.Position = UDim2.fromOffset(17, 63)
addCorner(hpBack, 6)
local hpFill = makeFrame(hpBack, "HealthFill", UDim2.fromScale(1, 1), palette.hp)
addCorner(hpFill, 6)

local miniMap = makeFrame(gui, "MiniMap", UDim2.fromOffset(176, 76), palette.ink, 0.16)
miniMap.AnchorPoint = Vector2.new(1, 0)
miniMap.Position = UDim2.new(1, -18, 0, 18)
addCorner(miniMap, 10)
local miniTitle = makeLabel(miniMap, "Title", "FIELD MAP", UDim2.fromOffset(145, 17), palette.grassLight, 10)
miniTitle.Position = UDim2.fromOffset(13, 7)
miniTitle.Font = Enum.Font.GothamBold
for i = 1, 3 do
	local track = makeFrame(miniMap, "Track_" .. tostring(i), UDim2.fromOffset(142, 3), Color3.fromRGB(99, 113, 112))
	track.Position = UDim2.fromOffset(17, 28 + (i - 1) * 13)
end
local miniDot = makeFrame(miniMap, "PlayerMarker", UDim2.fromOffset(7, 7), palette.gold)
addCorner(miniDot, 100)

local skillDock = makeFrame(gui, "SkillDock", UDim2.fromOffset(224, 62), palette.ink, 0.12)
skillDock.AnchorPoint = Vector2.new(1, 1)
skillDock.Position = UDim2.new(1, -18, 1, -18)
addCorner(skillDock, 10)
local skillTitle = makeLabel(skillDock, "SkillTitle", "기술", UDim2.fromOffset(40, 20), palette.grassLight, 11)
skillTitle.Position = UDim2.fromOffset(12, 7)
skillTitle.Font = Enum.Font.GothamBold

local function makeActionButton(parent: Instance, name: string, text: string, x: number, w: number, keyHint: string)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.fromOffset(w, 38)
	button.Position = UDim2.fromOffset(x, 18)
	button.BackgroundColor3 = Color3.fromRGB(50, 68, 79)
	button.BackgroundTransparency = 0.05
	button.BorderSizePixel = 0
	button.Text = text .. "  " .. keyHint
	button.TextColor3 = palette.cream
	button.TextSize = 11
	button.Font = Enum.Font.GothamBold
	button.AutoButtonColor = true
	button.Parent = parent
	addCorner(button, 7)
	return button
end

local attackButton = makeActionButton(skillDock, "AttackButton", "검격", 54, 74, "J")
local skillButton = makeActionButton(skillDock, "SkillButton", "돌풍", 134, 78, "K")
local skillTimer = makeLabel(skillButton, "Cooldown", "", UDim2.fromScale(1, 1), palette.gold, 11)
skillTimer.TextXAlignment = Enum.TextXAlignment.Center
skillTimer.Font = Enum.Font.GothamBold

local touchControls = makeFrame(gui, "TouchControls", UDim2.fromScale(1, 1), Color3.new(1, 1, 1), 1)
touchControls.Visible = false
touchControls.Parent = gui
local movePad = makeFrame(touchControls, "MovePad", UDim2.fromOffset(178, 88), palette.ink, 0.22)
movePad.AnchorPoint = Vector2.new(0, 1)
movePad.Position = UDim2.new(0, 16, 1, -18)
addCorner(movePad, 14)
local actionPad = makeFrame(touchControls, "ActionPad", UDim2.fromOffset(226, 88), palette.ink, 0.22)
actionPad.AnchorPoint = Vector2.new(1, 1)
actionPad.Position = UDim2.new(1, -16, 1, -18)
addCorner(actionPad, 14)

local function makeTouchButton(parent: Instance, name: string, text: string, x: number, y: number, w: number, h: number)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.fromOffset(w, h)
	button.Position = UDim2.fromOffset(x, y)
	button.BackgroundColor3 = Color3.fromRGB(66, 84, 91)
	button.BackgroundTransparency = 0.04
	button.BorderSizePixel = 0
	button.Text = text
	button.TextColor3 = palette.cream
	button.TextSize = 16
	button.Font = Enum.Font.GothamBold
	button.AutoButtonColor = true
	button.Parent = parent
	addCorner(button, 12)
	return button
end

local leftButton = makeTouchButton(movePad, "Left", "◀", 8, 14, 54, 60)
local rightButton = makeTouchButton(movePad, "Right", "▶", 68, 14, 54, 60)
local upButton = makeTouchButton(movePad, "ClimbUp", "↑", 128, 8, 42, 34)
local downButton = makeTouchButton(movePad, "ClimbDown", "↓", 128, 48, 42, 34)
local jumpButton = makeTouchButton(actionPad, "Jump", "점프", 8, 14, 66, 60)
local touchAttackButton = makeTouchButton(actionPad, "Attack", "검격", 80, 14, 66, 60)
local touchSkillButton = makeTouchButton(actionPad, "Skill", "돌풍", 152, 14, 66, 60)

local function refreshDeviceLayout()
	local ok, preferred = pcall(function()
		return UserInputService.PreferredInput
	end)
	touchControls.Visible = ok and preferred == Enum.PreferredInput.Touch
	skillDock.Visible = not touchControls.Visible
end
refreshDeviceLayout()
pcall(function()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshDeviceLayout)
end)

local function sendInput(force: boolean?)
	local key = string.format(
		"%s%s%s%s",
		tostring(inputState.left),
		tostring(inputState.right),
		tostring(inputState.up),
		tostring(inputState.down)
	)
	if key == lastInputSent and not force then
		return
	end
	lastInputSent = key
	remote:FireServer("Input", {
		left = inputState.left,
		right = inputState.right,
		up = inputState.up,
		down = inputState.down,
	})
end

local function setInput(name: string, value: boolean)
	if inputState[name] == value then
		return
	end
	inputState[name] = value
	sendInput()
end

local function sendAction(action: string)
	remote:FireServer(action)
end

local function showSlash(skillMove: boolean)
	if not currentSnapshot then
		return
	end
	local localState: PlayerSnapshot? = nil
	for _, state in ipairs(currentSnapshot.players) do
		if state.userId == localPlayer.UserId then
			localState = state
			break
		end
	end
	if not localState then
		return
	end
	local viewport = camera.ViewportSize
	local scale = math.clamp(viewport.Y / 20, 18, 40)
	local direction = localState.facing >= 0 and 1 or -1
	local length = (if skillMove then 5.3 else 4.4) * scale
	local thickness = if skillMove then 9 else 6
	local slashColor = if skillMove then palette.blue else palette.cream
	local slashName = if skillMove then "GaleArc" else "SwordArc"
	local slash = makeFrame(fxLayer, slashName, UDim2.fromOffset(length, thickness), slashColor, 0.05)
	slash.AnchorPoint = Vector2.new(0.5, 0.5)
	slash.Position = UDim2.fromOffset(
		viewport.X * 0.5 + (localState.x + direction * 2.65 - cameraX) * scale,
		viewport.Y * 0.70 - (localState.y + 1.35) * scale
	)
	slash.Rotation = direction * (if skillMove then -23 else 19)
	addCorner(slash, 5)
	local tween = TweenService:Create(
		slash,
		TweenInfo.new(if skillMove then 0.28 else 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Position = slash.Position + UDim2.fromOffset(direction * 18, -8),
			BackgroundTransparency = 1,
		}
	)
	tween:Play()
	task.delay(0.32, function()
		if slash.Parent then
			slash:Destroy()
		end
	end)
end

local function bindHold(button: TextButton, inputName: string)
	button.InputBegan:Connect(function(inputObject)
		if
			inputObject.UserInputType == Enum.UserInputType.Touch
			or inputObject.UserInputType == Enum.UserInputType.MouseButton1
		then
			setInput(inputName, true)
		end
	end)
	button.InputEnded:Connect(function(inputObject)
		if
			inputObject.UserInputType == Enum.UserInputType.Touch
			or inputObject.UserInputType == Enum.UserInputType.MouseButton1
		then
			setInput(inputName, false)
		end
	end)
end

bindHold(leftButton, "left")
bindHold(rightButton, "right")
bindHold(upButton, "up")
bindHold(downButton, "down")

local function jump()
	sendAction("Jump")
end
local function attack()
	showSlash(false)
	sendAction("Attack")
end
local function skill()
	skillCooldownUntil = os.clock() + 3.0
	showSlash(true)
	sendAction("Skill")
end

jumpButton.InputBegan:Connect(function(inputObject)
	if
		inputObject.UserInputType == Enum.UserInputType.Touch
		or inputObject.UserInputType == Enum.UserInputType.MouseButton1
	then
		jump()
	end
end)
touchAttackButton.Activated:Connect(attack)
touchSkillButton.Activated:Connect(skill)
attackButton.Activated:Connect(attack)
skillButton.Activated:Connect(skill)

local keyInputs = {
	[Enum.KeyCode.A] = "left",
	[Enum.KeyCode.Left] = "left",
	[Enum.KeyCode.D] = "right",
	[Enum.KeyCode.Right] = "right",
	[Enum.KeyCode.W] = "up",
	[Enum.KeyCode.Up] = "up",
	[Enum.KeyCode.S] = "down",
	[Enum.KeyCode.Down] = "down",
}

UserInputService.InputBegan:Connect(function(inputObject, _processed)
	if inputObject.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	local inputName = keyInputs[inputObject.KeyCode]
	if inputName then
		setInput(inputName, true)
		return
	end
	if inputObject.KeyCode == Enum.KeyCode.Space then
		jump()
	elseif inputObject.KeyCode == Enum.KeyCode.J then
		attack()
	elseif inputObject.KeyCode == Enum.KeyCode.K then
		skill()
	elseif inputObject.KeyCode == Enum.KeyCode.E then
		sendAction("Equip")
	end
end)

UserInputService.InputEnded:Connect(function(inputObject)
	if inputObject.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	local inputName = keyInputs[inputObject.KeyCode]
	if inputName then
		setInput(inputName, false)
	end
end)

local function showPopup(text: string, worldX: number, worldY: number, color: Color3)
	local popup = makeLabel(fxLayer, "FloatingText", text, UDim2.fromOffset(80, 24), color, 16)
	popup.AnchorPoint = Vector2.new(0.5, 1)
	popup.TextXAlignment = Enum.TextXAlignment.Center
	popup.Font = Enum.Font.GothamBold
	local viewport = camera.ViewportSize
	local scale = math.clamp(viewport.Y / 20, 18, 40)
	local screenY = viewport.Y * 0.70 - worldY * scale
	popup.Position = UDim2.fromOffset(viewport.X / 2 + (worldX - cameraX) * scale, screenY - 20)
	local tween = TweenService:Create(popup, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = popup.Position - UDim2.fromOffset(0, 36),
		TextTransparency = 1,
	})
	tween:Play()
	task.delay(0.6, function()
		if popup.Parent then
			popup:Destroy()
		end
	end)
end

local function hitFlash(userId: number)
	local sprite = playerSprites[userId]
	if not sprite then
		return
	end
	sprite.image.ImageColor3 = palette.hp
	local tween = TweenService:Create(sprite.image, TweenInfo.new(0.16), { ImageColor3 = Color3.new(1, 1, 1) })
	tween:Play()
end

remote.OnClientEvent:Connect(function(message: string, payload: any)
	if message == "Init" then
		local initialWorld = payload :: WorldPacket
		for _, platform in ipairs(initialWorld.platforms) do
			makePlatformVisual(platform)
		end
		for _, ladder in ipairs(initialWorld.ladders) do
			makeLadderVisual(ladder)
		end
	elseif message == "Snapshot" then
		local snapshot = payload :: Snapshot
		currentSnapshot = snapshot
		local present = {}
		for _, state in ipairs(snapshot.players) do
			present[state.userId] = true
			if not playerSprites[state.userId] then
				playerSprites[state.userId] = makePlayerSprite(state.userId, state.name)
			end
		end
		for userId, sprite in pairs(playerSprites) do
			if not present[userId] then
				sprite.root:Destroy()
				playerSprites[userId] = nil
			end
		end
	elseif message == "Hit" and type(payload) == "table" then
		if payload.target == "monster" then
			showPopup("-" .. tostring(payload.damage), payload.x, payload.y + 1.4, palette.gold)
		else
			local userId = tonumber(payload.target)
			if userId then
				hitFlash(userId)
				showPopup("-" .. tostring(payload.damage), payload.x, payload.y + 2.0, palette.hp)
			end
		end
	end
end)

local function projectX(worldX: number, scale: number, viewportWidth: number, factor: number?)
	local scrollFactor = factor or 1
	return viewportWidth * 0.5 + (worldX - cameraX * scrollFactor) * scale
end

local function projectY(worldY: number, scale: number, viewportHeight: number)
	return viewportHeight * 0.70 - worldY * scale
end

local function updateWorldVisuals(scale: number, viewport: Vector2)
	for _, layer in ipairs(backgroundLayers) do
		local width = layer.worldWidth * scale
		local height = width * layer.heightRatio
		layer.gui.Size = UDim2.fromOffset(width, height)
		layer.gui.Position = UDim2.fromOffset(
			projectX(layer.worldX, scale, viewport.X, layer.factor),
			viewport.Y * layer.centerYRatio
		)
	end
	for _, visual in ipairs(platformVisuals) do
		local platform = visual.data
		local width = (platform.Right - platform.Left) * scale
		local height = math.max(24, scale * Art.Platform.VisualHeightInWorld)
		visual.root.Size = UDim2.fromOffset(width, height)
		visual.root.Position =
			UDim2.fromOffset(projectX(platform.Left, scale, viewport.X), projectY(platform.Top, scale, viewport.Y))
		visual.image.TileSize = UDim2.fromOffset(height * Art.Platform.TileAspect, height)
	end
	for _, visual in ipairs(ladderVisuals) do
		local ladder = visual.data
		local left = projectX(ladder.X, scale, viewport.X) - scale * 0.43
		local top = projectY(ladder.High, scale, viewport.Y)
		local height = (ladder.High - ladder.Low) * scale
		visual.root.Position = UDim2.fromOffset(left, top)
		visual.root.Size = UDim2.fromOffset(scale * 0.86, height)
		visual.leftRail.Size = UDim2.fromOffset(math.max(3, scale * 0.1), height)
		visual.leftRail.Position = UDim2.fromOffset(0, 0)
		visual.rightRail.Size = UDim2.fromOffset(math.max(3, scale * 0.1), height)
		visual.rightRail.Position = UDim2.new(1, -math.max(3, scale * 0.1), 0, 0)
		for index, rung in ipairs(visual.rungs) do
			local y = height * (index / (#visual.rungs + 1))
			rung.Size = UDim2.fromOffset(scale * 0.75, math.max(2, scale * 0.08))
			rung.Position = UDim2.fromOffset(scale * 0.05, y)
		end
	end
end

local function updateSprite(
	sprite: any,
	state: PlayerSnapshot,
	screenX: number,
	screenY: number,
	scale: number,
	now: number
)
	local motionScale = math.clamp(scale / 31, 0.72, 1.22)
	sprite.scale.Scale = motionScale
	local bob = 0
	if state.action == "idle" then
		bob = math.sin(now * 2.4 + state.userId) * 1.2
	elseif state.action == "move" then
		bob = math.abs(math.sin(now * 10 + state.userId)) * 3
	elseif state.action == "jump" then
		bob = -2
	elseif state.action == "fall" then
		bob = 1
	elseif state.action == "attack" then
		bob = -1
	elseif state.action == "climb_up" or state.action == "climb_down" then
		bob = math.sin(now * 8 + state.userId) * 2
	end
	sprite.root.Position = UDim2.fromOffset(screenX, screenY - bob * motionScale)
	sprite.nameplate.Text = state.name

	local row = if state.facing >= 0 then 0 else 1
	local atlas = Art.Character
	local frame = Art.Character.Frames.Idle
	if state.action == "move" then
		frame = Art.Character.Frames.Run
	elseif state.action == "attack" then
		frame = Art.Character.Frames.Attack
	elseif state.action == "hit" then
		frame = Art.Character.Frames.Hit
	elseif state.action == "jump" then
		atlas = Art.Traversal
		frame = Art.Traversal.Frames.Jump
	elseif state.action == "fall" then
		atlas = Art.Traversal
		frame = Art.Traversal.Frames.Fall
	elseif state.action == "climb_down" then
		atlas = Art.Traversal
		frame = Art.Traversal.Frames.ClimbDown
	elseif state.action == "climb_up" then
		atlas = Art.Traversal
		frame = Art.Traversal.Frames.ClimbUp
	elseif state.action == "climb_idle" or state.action == "climb" then
		atlas = Art.Traversal
		frame = Art.Traversal.Frames.ClimbUp
	end
	local cellSize = atlas.CellSize
	local facingRow = if atlas == Art.Character then row else 0
	sprite.image.Image = atlas.Image
	sprite.image.ImageRectSize = cellSize
	sprite.image.ImageRectOffset = Vector2.new(frame.X * cellSize.X, (frame.Y + facingRow) * cellSize.Y)
	sprite.image.ImageColor3 = if state.hurt then Color3.fromRGB(255, 178, 178) else Color3.new(1, 1, 1)

	local equipmentColumn = if state.equipped == 1 then 1 else 0
	local equipmentRow = if state.facing >= 0 then 0 else 1
	sprite.weapon.ImageRectOffset = Vector2.new(
		equipmentColumn * Art.Weapon.CellSize.X,
		equipmentRow * Art.Weapon.CellSize.Y
	)
	sprite.weapon.Visible = state.action ~= "attack"
	if state.facing >= 0 then
		sprite.weapon.AnchorPoint = Vector2.new(0.04, 0.5)
		sprite.weapon.Position = UDim2.new(0.58, 0, 0.67, 0)
	else
		sprite.weapon.AnchorPoint = Vector2.new(0.96, 0.5)
		sprite.weapon.Position = UDim2.new(0.42, 0, 0.67, 0)
	end
end

local previousMonsterX: number? = nil
local previousMonsterHp = 0
local monsterDefeatedAt = 0

local function updateMonster(snapshot: Snapshot, scale: number, viewport: Vector2, now: number)
	if not snapshot or not snapshot.monster then
		monsterSprite.root.Visible = false
		return
	end
	local mob = snapshot.monster
	if previousMonsterHp > 0 and mob.hp <= 0 then
		monsterDefeatedAt = now
	end
	previousMonsterHp = mob.hp
	local isDefeated = mob.hp <= 0
	monsterSprite.root.Visible = not isDefeated or now - monsterDefeatedAt < 1.8
	monsterSprite.root.Position =
		UDim2.fromOffset(projectX(mob.x, scale, viewport.X), projectY(mob.y, scale, viewport.Y))
	monsterSprite.root.Size = UDim2.fromOffset(84, 78)
	monsterSprite.scale.Scale = math.clamp(scale / 31, 0.72, 1.22)
	monsterSprite.hpFill.Size = UDim2.fromScale(math.clamp(mob.hp / math.max(1, mob.maxHp), 0, 1), 1)
	local frame = Art.Monster.Frames.Idle
	if isDefeated then
		frame = Art.Monster.Frames.Defeat
	elseif mob.flashUntil > workspace:GetServerTimeNow() then
		frame = Art.Monster.Frames.Hit
	elseif mob.attackUntil > workspace:GetServerTimeNow() then
		frame = Art.Monster.Frames.Attack
	elseif previousMonsterX and math.abs(mob.x - previousMonsterX) > 0.025 then
		frame = Art.Monster.Frames.Move
	end
	previousMonsterX = mob.x
	monsterSprite.image.ImageRectOffset = Vector2.new(
		frame.X * Art.Monster.CellSize.X,
		frame.Y * Art.Monster.CellSize.Y
	)
	monsterSprite.image.ImageColor3 = if mob.flashUntil > workspace:GetServerTimeNow()
		then Color3.fromRGB(255, 238, 194)
		else Color3.new(1, 1, 1)
	monsterSprite.hpBack.Visible = not isDefeated
end

local function updateHud(localState: PlayerSnapshot?, snapshot: Snapshot, now: number)
	if localState then
		hpText.Text = string.format("HP  %d / %d", localState.hp, localState.maxHp)
		hpFill.Size = UDim2.fromScale(math.clamp(localState.hp / math.max(1, localState.maxHp), 0, 1), 1)
		hpFill.BackgroundColor3 = if localState.hp <= 30 then palette.hp else palette.green
	end
	local remaining = math.max(0, skillCooldownUntil - now)
	skillTimer.Text = if remaining > 0.02 then string.format("%.1f", remaining) else ""
	if snapshot and snapshot.monster then
		miniDot.Position = UDim2.fromOffset(
			16 + math.clamp((localState and localState.x or 0) + 34, 0, 68) * 1.96,
			25 + math.clamp(2 - math.floor((localState and localState.y or 0) / 6 + 0.5), 0, 2) * 13
		)
	end
end

remote:FireServer("Ready")

RunService.RenderStepped:Connect(function(dt)
	if not currentSnapshot then
		return
	end
	local viewport = camera.ViewportSize
	local scale = math.clamp(viewport.Y / 20, 18, 40)
	local now = os.clock()
	local localState: PlayerSnapshot? = nil
	for _, state in ipairs(currentSnapshot.players) do
		if state.userId == localPlayer.UserId then
			localState = state
			break
		end
	end
	if localState then
		cameraX += (localState.x - cameraX) * math.min(1, 9 * dt)
	end
	updateWorldVisuals(scale, viewport)
	for _, state in ipairs(currentSnapshot.players) do
		local sprite = playerSprites[state.userId]
		if sprite then
			local screenX = projectX(state.x, scale, viewport.X)
			local screenY = projectY(state.y, scale, viewport.Y)
			sprite.root.Visible = screenX > -100 and screenX < viewport.X + 100
			updateSprite(sprite, state, screenX, screenY, scale, now)
		end
	end
	updateMonster(currentSnapshot, scale, viewport, now)
	updateHud(localState, currentSnapshot, now)
	periodicInputElapsed += dt
	if periodicInputElapsed >= 0.18 then
		periodicInputElapsed = 0
		sendInput(true)
	end
end)
