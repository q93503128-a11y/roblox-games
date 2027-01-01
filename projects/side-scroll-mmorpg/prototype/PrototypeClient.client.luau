--!strict
-- 2D GUI renderer and cross-device input for the first playable slice.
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
	region: string,
	x: number,
	y: number,
	hp: number,
	maxHp: number,
	mp: number,
	maxMp: number,
	level: number,
	xp: number,
	xpToNext: number,
	gold: number,
	shards: number,
	facing: number,
	action: string,
	weaponId: string?,
	weaponColumn: number,
	hurt: boolean,
	attacking: boolean,
	quest: { id: string, title: string, objective: string, progress: number, target: number },
	inventory: { { id: string, name: string, kind: string, quantity: number, equipped: boolean, upgrade: number } },
}
type EnemySnapshot = {
	id: string,
	kind: string,
	name: string,
	x: number,
	y: number,
	hp: number,
	maxHp: number,
	flashUntil: number,
	attackUntil: number,
	telegraphUntil: number?,
	dead: boolean,
}
type WorldPacket = {
	region: string,
	name: string,
	bounds: { Left: number, Right: number },
	platforms: { PlatformData },
	ladders: { LadderData },
	interactables: { { Id: string, X: number, Y: number, Label: string, Icon: string } },
}
type Snapshot = { region: string, players: { PlayerSnapshot }, enemies: { EnemySnapshot }, serverTime: number }
type PlatformVisual = { data: PlatformData, root: Frame, image: ImageLabel }
type LadderVisual = { data: LadderData, root: Frame, leftRail: Frame, rightRail: Frame, rungs: { Frame } }
type MarkerVisual = { data: { Id: string, X: number, Y: number, Label: string, Icon: string }, root: Frame }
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
local monsterSprites: { [string]: any } = {}
local platformVisuals: { PlatformVisual } = {}
local ladderVisuals: { LadderVisual } = {}
local markerVisuals: { MarkerVisual } = {}
local backgroundLayers: { BackgroundLayer } = {}
local currentInteractables: { { Id: string, X: number, Y: number, Label: string, Icon: string } } = {}
local currentRegion = "Village"
local currentRegionName = "솔바람 마을"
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

local function makeMonster(id: string, name: string)
	local root = Instance.new("Frame")
	root.Name = "Enemy_" .. id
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
	local nameplate = addNameplate(root, name)
	nameplate.Position = UDim2.new(0.5, 0, 0, -19)
	nameplate.ZIndex = 4
	local hpBack = makeFrame(root, "HealthBack", UDim2.fromOffset(56, 5), palette.hpBack)
	hpBack.AnchorPoint = Vector2.new(0.5, 1)
	hpBack.Position = UDim2.new(0.5, 0, 0, -3)
	local hpFill = makeFrame(hpBack, "Health", UDim2.fromScale(1, 1), palette.hp)
	return { root = root, scale = scaleObject, image = image, hpBack = hpBack, hpFill = hpFill, nameplate = nameplate }
end

local function makeMarker(data)
	local root = makeFrame(worldLayer, "Interact_" .. data.Id, UDim2.fromOffset(94, 32), palette.ink, 0.14)
	root.AnchorPoint = Vector2.new(0.5, 1)
	addCorner(root, 8)
	local stroke = Instance.new("UIStroke")
	stroke.Color = palette.gold
	stroke.Transparency = 0.25
	stroke.Thickness = 1
	stroke.Parent = root
	local icon = makeLabel(root, "Icon", data.Icon, UDim2.fromOffset(32, 28), palette.gold, 11)
	icon.Position = UDim2.fromOffset(5, 2)
	icon.TextXAlignment = Enum.TextXAlignment.Center
	icon.Font = Enum.Font.GothamBold
	local label = makeLabel(root, "Label", data.Label, UDim2.new(1, -40, 1, 0), palette.cream, 10)
	label.Position = UDim2.fromOffset(36, 0)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	return { data = data, root = root }
end

local hud = makeFrame(gui, "HudPlate", UDim2.fromOffset(290, 118), palette.ink, 0.12)
hud.Position = UDim2.fromOffset(18, 18)
addCorner(hud, 10)
local hudStroke = Instance.new("UIStroke")
hudStroke.Color = Color3.fromRGB(188, 164, 112)
hudStroke.Transparency = 0.42
hudStroke.Thickness = 1
hudStroke.Parent = hud
local regionName = makeLabel(hud, "RegionName", "솔바람 마을", UDim2.fromOffset(254, 24), palette.cream, 17)
regionName.Position = UDim2.fromOffset(17, 7)
regionName.Font = Enum.Font.GothamBold
local levelText = makeLabel(hud, "LevelText", "Lv. 1    EXP 0 / 120", UDim2.fromOffset(254, 18), palette.gold, 11)
levelText.Position = UDim2.fromOffset(17, 31)
levelText.Font = Enum.Font.GothamBold
local hpText = makeLabel(hud, "HealthText", "HP  100 / 100", UDim2.fromOffset(230, 18), palette.cream, 11)
hpText.Position = UDim2.fromOffset(17, 52)
local hpBack = makeFrame(hud, "HealthBack", UDim2.fromOffset(254, 9), palette.hpBack)
hpBack.Position = UDim2.fromOffset(17, 72)
addCorner(hpBack, 6)
local hpFill = makeFrame(hpBack, "HealthFill", UDim2.fromScale(1, 1), palette.hp)
addCorner(hpFill, 6)
local mpText = makeLabel(hud, "ManaText", "MP  80 / 80", UDim2.fromOffset(230, 17), palette.cream, 10)
mpText.Position = UDim2.fromOffset(17, 85)
local mpBack = makeFrame(hud, "ManaBack", UDim2.fromOffset(254, 7), Color3.fromRGB(27, 49, 78))
mpBack.Position = UDim2.fromOffset(17, 104)
addCorner(mpBack, 5)
local mpFill = makeFrame(mpBack, "ManaFill", UDim2.fromScale(1, 1), palette.blue)
addCorner(mpFill, 5)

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

local questPanel = makeFrame(gui, "QuestTracker", UDim2.fromOffset(270, 78), palette.ink, 0.14)
questPanel.AnchorPoint = Vector2.new(1, 0)
questPanel.Position = UDim2.new(1, -18, 0, 104)
addCorner(questPanel, 10)
local questStroke = Instance.new("UIStroke")
questStroke.Color = palette.gold
questStroke.Transparency = 0.58
questStroke.Thickness = 1
questStroke.Parent = questPanel
local questTitle = makeLabel(questPanel, "QuestTitle", "첫 사냥 준비", UDim2.new(1, -20, 0, 24), palette.gold, 13)
questTitle.Position = UDim2.fromOffset(12, 6)
questTitle.Font = Enum.Font.GothamBold
local questObjective = makeLabel(questPanel, "QuestObjective", "안내자에게 사냥 의뢰를 받으세요", UDim2.new(1, -20, 0, 20), palette.cream, 11)
questObjective.Position = UDim2.fromOffset(12, 30)
local questProgress = makeLabel(questPanel, "QuestProgress", "", UDim2.new(1, -20, 0, 16), palette.grassLight, 10)
questProgress.Position = UDim2.fromOffset(12, 52)
questProgress.TextXAlignment = Enum.TextXAlignment.Right

local inventoryButton = Instance.new("TextButton")
inventoryButton.Name = "InventoryButton"
inventoryButton.Size = UDim2.fromOffset(92, 34)
inventoryButton.AnchorPoint = Vector2.new(1, 0)
inventoryButton.Position = UDim2.new(1, -18, 0, 190)
inventoryButton.BackgroundColor3 = palette.ink
inventoryButton.BackgroundTransparency = 0.1
inventoryButton.BorderSizePixel = 0
inventoryButton.Text = "가방  [I]"
inventoryButton.TextColor3 = palette.cream
inventoryButton.TextSize = 12
inventoryButton.Font = Enum.Font.GothamBold
inventoryButton.Parent = gui
addCorner(inventoryButton, 8)

local interactionHint = makeFrame(gui, "InteractionHint", UDim2.fromOffset(270, 36), palette.ink, 0.12)
interactionHint.AnchorPoint = Vector2.new(0.5, 1)
interactionHint.Position = UDim2.new(0.5, 0, 1, -94)
interactionHint.Visible = false
addCorner(interactionHint, 9)
local interactionText = makeLabel(interactionHint, "Text", "", UDim2.new(1, -78, 1, 0), palette.cream, 12)
interactionText.Position = UDim2.fromOffset(10, 0)
interactionText.TextXAlignment = Enum.TextXAlignment.Center
interactionText.Font = Enum.Font.GothamBold
local interactionTapButton = Instance.new("TextButton")
interactionTapButton.Name = "Interact"
interactionTapButton.Size = UDim2.fromOffset(62, 28)
interactionTapButton.Position = UDim2.new(1, -68, 0.5, -14)
interactionTapButton.BackgroundColor3 = Color3.fromRGB(119, 91, 48)
interactionTapButton.BorderSizePixel = 0
interactionTapButton.Text = "E  이동"
interactionTapButton.TextColor3 = palette.cream
interactionTapButton.TextSize = 10
interactionTapButton.Font = Enum.Font.GothamBold
interactionTapButton.Parent = interactionHint
addCorner(interactionTapButton, 6)
interactionTapButton.Activated:Connect(function()
	remote:FireServer("Interact")
end)

local noticePlate = makeFrame(gui, "NoticeToast", UDim2.fromOffset(360, 38), palette.ink, 0.1)
noticePlate.AnchorPoint = Vector2.new(0.5, 0)
noticePlate.Position = UDim2.new(0.5, 0, 0, 74)
noticePlate.Visible = false
addCorner(noticePlate, 9)
local noticeText = makeLabel(noticePlate, "Text", "", UDim2.new(1, -20, 1, 0), palette.cream, 12)
noticeText.Position = UDim2.fromOffset(10, 0)
noticeText.TextXAlignment = Enum.TextXAlignment.Center
noticeText.Font = Enum.Font.GothamBold
local noticeExpires = 0

local bossBar = makeFrame(gui, "BossBar", UDim2.fromOffset(430, 50), palette.ink, 0.12)
bossBar.AnchorPoint = Vector2.new(0.5, 0)
bossBar.Position = UDim2.new(0.5, 0, 0, 18)
bossBar.Visible = false
addCorner(bossBar, 10)
local bossName = makeLabel(bossBar, "BossName", "숲의 수호자", UDim2.new(1, -24, 0, 20), palette.cream, 13)
bossName.Position = UDim2.fromOffset(12, 4)
bossName.Font = Enum.Font.GothamBold
local bossBack = makeFrame(bossBar, "HealthBack", UDim2.new(1, -24, 0, 12), palette.hpBack)
bossBack.Position = UDim2.fromOffset(12, 30)
addCorner(bossBack, 6)
local bossFill = makeFrame(bossBack, "Health", UDim2.fromScale(1, 1), Color3.fromRGB(183, 93, 177))
addCorner(bossFill, 6)

local modal = makeFrame(gui, "GamePanel", UDim2.fromOffset(360, 390), palette.ink, 0.04)
modal.AnchorPoint = Vector2.new(0.5, 0.5)
modal.Position = UDim2.fromScale(0.5, 0.5)
modal.Visible = false
modal.ZIndex = 40
addCorner(modal, 12)
local modalStroke = Instance.new("UIStroke")
modalStroke.Color = palette.gold
modalStroke.Thickness = 1.5
modalStroke.Transparency = 0.28
modalStroke.Parent = modal
local modalTitle = makeLabel(modal, "Title", "가방", UDim2.new(1, -70, 0, 34), palette.gold, 18)
modalTitle.Position = UDim2.fromOffset(18, 12)
modalTitle.Font = Enum.Font.GothamBold
modalTitle.ZIndex = 41
local closePanelButton = Instance.new("TextButton")
closePanelButton.Name = "Close"
closePanelButton.Size = UDim2.fromOffset(38, 32)
closePanelButton.Position = UDim2.new(1, -52, 0, 10)
closePanelButton.BackgroundColor3 = Color3.fromRGB(63, 73, 89)
closePanelButton.BorderSizePixel = 0
closePanelButton.Text = "X"
closePanelButton.TextColor3 = palette.cream
closePanelButton.TextSize = 14
closePanelButton.Font = Enum.Font.GothamBold
closePanelButton.ZIndex = 41
closePanelButton.Parent = modal
addCorner(closePanelButton, 7)
local modalSummary = makeLabel(modal, "Summary", "", UDim2.new(1, -36, 0, 54), palette.cream, 11)
modalSummary.Position = UDim2.fromOffset(18, 52)
modalSummary.TextYAlignment = Enum.TextYAlignment.Top
modalSummary.TextWrapped = true
modalSummary.ZIndex = 41
local selectedScreen: string? = nil
local itemRows = {}
for index = 1, 6 do
	local row = Instance.new("TextButton")
	row.Name = "ItemRow_" .. tostring(index)
	row.Size = UDim2.new(1, -36, 0, 38)
	row.Position = UDim2.fromOffset(18, 110 + (index - 1) * 42)
	row.BackgroundColor3 = Color3.fromRGB(43, 55, 77)
	row.BackgroundTransparency = 0.05
	row.BorderSizePixel = 0
	row.Text = ""
	row.TextColor3 = palette.cream
	row.TextSize = 12
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.Font = Enum.Font.GothamMedium
	row.ZIndex = 41
	row.Visible = false
	row.Parent = modal
	addCorner(row, 7)
	table.insert(itemRows, row)
	row.Activated:Connect(function()
		local id = row:GetAttribute("ItemId")
		local kind = row:GetAttribute("ItemKind")
		if selectedScreen == "Inventory" and kind == "weapon" and type(id) == "string" then
			remote:FireServer("EquipItem", { id = id })
		elseif selectedScreen == "Inventory" and kind == "consumable" then
			remote:FireServer("UsePotion")
		end
	end)
end
local modalActionButton = Instance.new("TextButton")
modalActionButton.Name = "Action"
modalActionButton.Size = UDim2.new(1, -36, 0, 38)
modalActionButton.Position = UDim2.new(0, 18, 1, -52)
modalActionButton.BackgroundColor3 = Color3.fromRGB(119, 91, 48)
modalActionButton.BorderSizePixel = 0
modalActionButton.Text = ""
modalActionButton.TextColor3 = palette.cream
modalActionButton.TextSize = 12
modalActionButton.Font = Enum.Font.GothamBold
modalActionButton.ZIndex = 41
modalActionButton.Parent = modal
addCorner(modalActionButton, 8)

local function openPanel(screen: string)
	selectedScreen = screen
	modal.Visible = true
	modalTitle.Text = if screen == "Shop" then "보급 상점" elseif screen == "Upgrade" then "장비 강화" else "가방 / 장비"
end

local function closePanel()
	selectedScreen = nil
	modal.Visible = false
end

closePanelButton.Activated:Connect(closePanel)
inventoryButton.Activated:Connect(function()
	openPanel("Inventory")
	remote:FireServer("OpenInventory")
end)
modalActionButton.Activated:Connect(function()
	if selectedScreen == "Shop" then
		remote:FireServer("BuyPotion")
	elseif selectedScreen == "Upgrade" then
		remote:FireServer("UpgradeWeapon")
	end
end)

local skillDock = makeFrame(gui, "SkillDock", UDim2.fromOffset(374, 62), palette.ink, 0.12)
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

local attackButton = makeActionButton(skillDock, "AttackButton", "검격", 48, 72, "Z")
local skillButton = makeActionButton(skillDock, "SkillButton", "돌풍", 123, 72, "X")
local skillTimer = makeLabel(skillButton, "Cooldown", "", UDim2.fromScale(1, 1), palette.gold, 11)
skillTimer.TextXAlignment = Enum.TextXAlignment.Center
skillTimer.Font = Enum.Font.GothamBold
local dodgeButton = makeActionButton(skillDock, "DodgeButton", "회피", 198, 72, "C")
local arcButton = makeActionButton(skillDock, "ArcButton", "연속", 273, 82, "V")

local touchControls = makeFrame(gui, "TouchControls", UDim2.fromScale(1, 1), Color3.new(1, 1, 1), 1)
touchControls.Visible = false
touchControls.Parent = gui
local movePad = makeFrame(touchControls, "MovePad", UDim2.fromOffset(178, 88), palette.ink, 0.22)
movePad.AnchorPoint = Vector2.new(0, 1)
movePad.Position = UDim2.new(0, 16, 1, -18)
addCorner(movePad, 14)
local actionPad = makeFrame(touchControls, "ActionPad", UDim2.fromOffset(282, 88), palette.ink, 0.22)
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
local jumpButton = makeTouchButton(actionPad, "Jump", "점프", 4, 14, 44, 60)
local touchAttackButton = makeTouchButton(actionPad, "Attack", "검격", 50, 14, 44, 60)
local touchSkillButton = makeTouchButton(actionPad, "Skill", "돌풍", 96, 14, 44, 60)
local touchDodgeButton = makeTouchButton(actionPad, "Dodge", "회피", 142, 14, 44, 60)
local touchArcButton = makeTouchButton(actionPad, "Arc", "연속", 188, 14, 44, 60)
local touchPotionButton = makeTouchButton(actionPad, "Potion", "물약", 234, 14, 44, 60)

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
local function dodge()
	sendAction("Dodge")
end
local function arc()
	skillCooldownUntil = os.clock() + 7.0
	showSlash(true)
	sendAction("Arc")
end
local function usePotion()
	remote:FireServer("UsePotion")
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
touchDodgeButton.Activated:Connect(dodge)
touchArcButton.Activated:Connect(arc)
touchPotionButton.Activated:Connect(usePotion)
attackButton.Activated:Connect(attack)
skillButton.Activated:Connect(skill)
dodgeButton.Activated:Connect(dodge)
arcButton.Activated:Connect(arc)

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
	elseif inputObject.KeyCode == Enum.KeyCode.J or inputObject.KeyCode == Enum.KeyCode.Z then
		attack()
	elseif inputObject.KeyCode == Enum.KeyCode.K or inputObject.KeyCode == Enum.KeyCode.X then
		skill()
	elseif inputObject.KeyCode == Enum.KeyCode.C then
		dodge()
	elseif inputObject.KeyCode == Enum.KeyCode.V then
		arc()
	elseif inputObject.KeyCode == Enum.KeyCode.B then
		usePotion()
	elseif inputObject.KeyCode == Enum.KeyCode.E then
		sendAction("Interact")
	elseif inputObject.KeyCode == Enum.KeyCode.I then
		openPanel("Inventory")
		remote:FireServer("OpenInventory")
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

local function clearWorld()
	for _, visual in ipairs(platformVisuals) do
		visual.root:Destroy()
	end
	for _, visual in ipairs(ladderVisuals) do
		visual.root:Destroy()
	end
	for _, visual in ipairs(markerVisuals) do
		visual.root:Destroy()
	end
	table.clear(platformVisuals)
	table.clear(ladderVisuals)
	table.clear(markerVisuals)
end

local function applyWorld(world: WorldPacket)
	clearWorld()
	currentRegion = world.region
	currentRegionName = world.name
	currentInteractables = world.interactables
	regionName.Text = world.name
	for _, platform in ipairs(world.platforms) do
		makePlatformVisual(platform)
	end
	for _, ladder in ipairs(world.ladders) do
		makeLadderVisual(ladder)
	end
	for _, target in ipairs(world.interactables) do
		table.insert(markerVisuals, makeMarker(target))
	end
	if world.region == "Village" then
		miniTitle.Text = "VILLAGE"
	elseif world.region == "Boss" then
		miniTitle.Text = "BOSS HALL"
	else
		miniTitle.Text = "FIELD MAP"
	end
end

local function updatePanel(localState: PlayerSnapshot?)
	if not selectedScreen or not localState then
		return
	end
	for _, row in ipairs(itemRows) do
		row.Visible = false
		row:SetAttribute("ItemId", nil)
		row:SetAttribute("ItemKind", nil)
	end
	if selectedScreen == "Shop" then
		modalSummary.Text = string.format("회복 물약\nHP를 45 회복합니다. 보유 Gold: %d", localState.gold)
		modalActionButton.Text = "회복 물약 구매 · 5 Gold"
		modalActionButton.Visible = true
	elseif selectedScreen == "Upgrade" then
		local swordText = if localState.weaponId == "weapon_practice" then "수련 장검 장착 중" else "수련 장검을 인벤토리에 보유"
		modalSummary.Text = swordText .. string.format("\n필요: 20 Gold + 숲의 파편 1개 · 보유 %d Gold / %d 파편", localState.gold, localState.shards)
		modalActionButton.Text = "수련 장검 +1 강화"
		modalActionButton.Visible = true
	else
		modalSummary.Text = string.format("Lv.%d    HP %d/%d    MP %d/%d\nGold %d    숲의 파편 %d", localState.level, localState.hp, localState.maxHp, localState.mp, localState.maxMp, localState.gold, localState.shards)
		modalActionButton.Visible = false
		for index, item in ipairs(localState.inventory) do
			local row = itemRows[index]
			if row then
				row.Visible = true
				row:SetAttribute("ItemId", item.id)
				row:SetAttribute("ItemKind", item.kind)
				if item.kind == "weapon" then
					local status = if item.equipped then "장착 중" else "장착"
					local upgrade = if item.upgrade > 0 then "  +" .. tostring(item.upgrade) else ""
					row.Text = string.format("   %s  %s%s", status, item.name, upgrade)
				elseif item.kind == "consumable" then
					row.Text = string.format("   사용  %s  x%d", item.name, item.quantity)
				else
					row.Text = string.format("   재료  %s  x%d", item.name, item.quantity)
				end
			end
		end
	end
	for _, marker in ipairs(markerVisuals) do
		marker.root.Position = UDim2.fromOffset(
			projectX(marker.data.X, scale, viewport.X),
			projectY(marker.data.Y, scale, viewport.Y) - 14
		)
	end
end

remote.OnClientEvent:Connect(function(message: string, payload: any)
	if message == "Init" or message == "Region" then
		applyWorld(payload :: WorldPacket)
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
		local liveEnemies = {}
		for _, enemy in ipairs(snapshot.enemies) do
			liveEnemies[enemy.id] = true
			if not monsterSprites[enemy.id] then
				monsterSprites[enemy.id] = makeMonster(enemy.id, enemy.name)
			end
		end
		for id, sprite in pairs(monsterSprites) do
			if not liveEnemies[id] then
				sprite.root:Destroy()
				monsterSprites[id] = nil
			end
		end
	elseif message == "Hit" and type(payload) == "table" then
		local userId = tonumber(payload.target)
		if userId then
			hitFlash(userId)
			showPopup("-" .. tostring(payload.damage), payload.x, payload.y + 2.0, palette.hp)
		else
			showPopup("-" .. tostring(payload.damage), payload.x, payload.y + 1.4, palette.gold)
		end
	elseif message == "Notice" and type(payload) == "table" then
		noticeText.Text = tostring(payload.text or "")
		noticeText.TextColor3 = if payload.tone == "reward" or payload.tone == "level" then palette.gold else palette.cream
		noticePlate.Visible = true
		noticeExpires = os.clock() + 2.8
	elseif message == "Gain" and type(payload) == "table" then
		if payload.xp then
			showPopup("+" .. tostring(payload.xp) .. " EXP", cameraX, 2.8, palette.green)
		end
		if payload.gold then
			showPopup("+" .. tostring(payload.gold) .. " Gold", cameraX, 2.1, palette.gold)
		end
	elseif message == "Open" and type(payload) == "table" then
		openPanel(tostring(payload.screen or "Inventory"))
	elseif message == "Miss" then
		showPopup("빗나감", cameraX, 2.0, palette.cream)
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

	local cellSize = Art.Character.CellSize
	local frame = if state.facing >= 0 then Art.Character.Frames.Idle else Art.Character.Frames.IdleLeft
	if state.action == "move" or state.action == "climb_up" or state.action == "climb_down" then
		frame = if state.facing >= 0 then Art.Character.Frames.Move else Art.Character.Frames.MoveLeft
	elseif state.action == "attack" and state.weaponColumn == 0 then
		frame = if state.facing >= 0 then Art.Character.Frames.Attack else Art.Character.Frames.AttackLeft
	elseif state.action == "attack" then
		frame = if state.facing >= 0 then Art.Character.Frames.Move else Art.Character.Frames.MoveLeft
	elseif state.action == "hit" or state.action == "dead" then
		frame = if state.facing >= 0 then Art.Character.Frames.Hit else Art.Character.Frames.HitLeft
	elseif state.action == "jump" then
		sprite.image.Image = Art.Traversal.Image
		frame = Art.Traversal.Frames.Jump
	elseif state.action == "fall" then
		sprite.image.Image = Art.Traversal.Image
		frame = Art.Traversal.Frames.Fall
	end
	if state.action ~= "jump" and state.action ~= "fall" then
		sprite.image.Image = Art.Character.Image
	end
	sprite.image.ImageRectSize = cellSize
	sprite.image.ImageRectOffset = Vector2.new(frame.X * cellSize.X, frame.Y * cellSize.Y)
	sprite.image.ImageColor3 = if state.hurt then Color3.fromRGB(255, 178, 178) else Color3.new(1, 1, 1)
	sprite.root.Rotation = if state.action == "dead" then 90 else 0

	local equipmentColumn = math.max(0, state.weaponColumn)
	local equipmentRow = if state.facing >= 0 then 0 else 1
	sprite.weapon.ImageRectOffset = Vector2.new(
		equipmentColumn * Art.Weapon.CellSize.X,
		equipmentRow * Art.Weapon.CellSize.Y
	)
	sprite.weapon.Visible = state.weaponColumn >= 0 and state.action ~= "dead" and not (state.action == "attack" and state.weaponColumn == 0)
	if state.facing >= 0 then
		sprite.weapon.AnchorPoint = Vector2.new(0.04, 0.5)
		sprite.weapon.Position = UDim2.new(0.58, 0, 0.67, 0)
	else
		sprite.weapon.AnchorPoint = Vector2.new(0.96, 0.5)
		sprite.weapon.Position = UDim2.new(0.42, 0, 0.67, 0)
	end
	sprite.weapon.Rotation = if state.action == "attack" then state.facing * -24 else 0
end

local enemyTracks: { [string]: { lastX: number?, defeatedAt: number } } = {}
local function updateMonsters(snapshot: Snapshot, scale: number, viewport: Vector2, now: number)
	local nowServer = workspace:GetServerTimeNow()
	local bossShown = false
	for _, mob in ipairs(snapshot.enemies) do
		local sprite = monsterSprites[mob.id]
		if sprite then
			local track = enemyTracks[mob.id]
			if not track then
				track = { lastX = nil, defeatedAt = 0 }
				enemyTracks[mob.id] = track
			end
			if mob.hp <= 0 and track.lastX ~= nil and not sprite.root:GetAttribute("WasDefeated") then
				track.defeatedAt = now
				sprite.root:SetAttribute("WasDefeated", true)
			elseif mob.hp > 0 and sprite.root:GetAttribute("WasDefeated") then
				sprite.root:SetAttribute("WasDefeated", false)
			end
			local isDefeated = mob.hp <= 0
			sprite.root.Visible = not isDefeated or now - track.defeatedAt < 1.1
			sprite.root.Position = UDim2.fromOffset(projectX(mob.x, scale, viewport.X), projectY(mob.y, scale, viewport.Y))
			local size = if mob.kind == "boss" then 142 else if mob.kind == "moss" then 92 else 82
			sprite.root.Size = UDim2.fromOffset(size, size * 0.9)
			sprite.scale.Scale = math.clamp(scale / 31, 0.72, 1.22)
			sprite.nameplate.Text = mob.name
			sprite.hpFill.Size = UDim2.fromScale(math.clamp(mob.hp / math.max(1, mob.maxHp), 0, 1), 1)
			local moving = track.lastX ~= nil and math.abs(mob.x - track.lastX) > 0.025
			track.lastX = mob.x
			local frames = Art.Monster.Frames
			local frame = if mob.hp <= 0 then frames.Death else if mob.flashUntil > nowServer then frames.Hit else if mob.attackUntil > nowServer then frames.Attack else if moving then frames.Move else frames.Idle
			sprite.image.ImageRectSize = Art.Monster.CellSize
			sprite.image.ImageRectOffset = Vector2.new(frame.X * Art.Monster.CellSize.X, frame.Y * Art.Monster.CellSize.Y)
			if mob.kind == "moss" then
				sprite.image.ImageColor3 = Color3.fromRGB(219, 246, 195)
			elseif mob.kind == "boss" then
				sprite.image.ImageColor3 = Color3.fromRGB(211, 184, 255)
			else
				sprite.image.ImageColor3 = if mob.flashUntil > nowServer then Color3.fromRGB(255, 238, 194) else Color3.new(1, 1, 1)
			end
			sprite.hpBack.Visible = not isDefeated
			if mob.kind == "boss" then
				bossShown = true
				bossBar.Visible = currentRegion == "Boss"
				bossName.Text = string.format("%s  ·  %d / %d", mob.name, mob.hp, mob.maxHp)
				bossFill.Size = UDim2.fromScale(math.clamp(mob.hp / math.max(1, mob.maxHp), 0, 1), 1)
				if mob.telegraphUntil and mob.telegraphUntil > nowServer then
					noticeText.Text = "수호자의 휘두르기 · 점프로 피하세요"
					noticeText.TextColor3 = palette.hp
					noticePlate.Visible = true
					noticeExpires = now + 0.12
				end
			end
		end
	end
	if not bossShown then
		bossBar.Visible = false
	end
end

local function updateHud(localState: PlayerSnapshot?, snapshot: Snapshot, now: number)
	if localState then
		hpText.Text = string.format("HP  %d / %d", localState.hp, localState.maxHp)
		hpFill.Size = UDim2.fromScale(math.clamp(localState.hp / math.max(1, localState.maxHp), 0, 1), 1)
		hpFill.BackgroundColor3 = if localState.hp <= 30 then palette.hp else palette.green
		mpText.Text = string.format("MP  %d / %d", localState.mp, localState.maxMp)
		mpFill.Size = UDim2.fromScale(math.clamp(localState.mp / math.max(1, localState.maxMp), 0, 1), 1)
		levelText.Text = string.format("Lv. %d    EXP %d / %d    Gold %d", localState.level, localState.xp, localState.xpToNext, localState.gold)
		questTitle.Text = localState.quest.title
		questObjective.Text = localState.quest.objective
		questProgress.Text = string.format("%d / %d", localState.quest.progress, localState.quest.target)
		updatePanel(localState)
		local nearest = nil
		local nearestDistance = 4.2
		for _, target in ipairs(currentInteractables) do
			local dx = target.X - localState.x
			local dy = target.Y - localState.y
			local distance = math.sqrt(dx * dx + dy * dy)
			if math.abs(dy) <= 2 and distance <= nearestDistance then
				nearest = target
				nearestDistance = distance
			end
		end
		interactionHint.Visible = nearest ~= nil
		if nearest then
			interactionText.Text = "[E] " .. nearest.Label
		end
		local region = if currentRegion == "Village" then { Left = -32, Right = 32 } else if currentRegion == "Boss" then { Left = -32, Right = 32 } else { Left = -34, Right = 34 }
		local xRatio = math.clamp((localState.x - region.Left) / math.max(1, region.Right - region.Left), 0, 1)
		miniDot.Position = UDim2.fromOffset(16 + xRatio * 140, 38)
	end
	local remaining = math.max(0, skillCooldownUntil - now)
	skillTimer.Text = if remaining > 0.02 then string.format("%.1f", remaining) else ""
	if noticePlate.Visible and now >= noticeExpires then
		noticePlate.Visible = false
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
	updateMonsters(currentSnapshot, scale, viewport, now)
	updateHud(localState, currentSnapshot, now)
	periodicInputElapsed += dt
	if periodicInputElapsed >= 0.18 then
		periodicInputElapsed = 0
		sendInput(true)
	end
end)
