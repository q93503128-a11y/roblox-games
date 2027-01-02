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
local Sprites = require(ReplicatedStorage:WaitForChild("SolbaramSprites"))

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
type LadderVisual = { data: LadderData, root: ImageLabel }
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
local currentRegion = "Village"
local currentRegionName = "솔바람 마을"
local cameraX = WorldConfig.Regions.Village.Spawn.X
local cameraY = 0
local function projectY(worldY: number, scale: number, viewportHeight: number)
	return viewportHeight * 0.70 - (worldY - cameraY) * scale
end

local inputState = { left = false, right = false, up = false, down = false }
local lastInputSent = ""
local readyAt: { [string]: number } = {}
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
	local image = Sprites.new(root, "TerrainSprite", "Ridge")
	table.insert(platformVisuals, { data = platform, root = root, image = image })
end

local function makeLadderVisual(ladder: LadderData)
	local root = Sprites.new(worldLayer, ladder.Id, "Ladder", 3)
	table.insert(ladderVisuals, { data = ladder, root = root })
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
	root.ZIndex = 6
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
	root.ZIndex = 5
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

local buildings = { Guide = "Hall", Quartermaster = "Stall", Smith = "Forge" }
local function makeMarker(data)
	local root = makeFrame(worldLayer, "Interact_" .. data.Id, UDim2.fromOffset(1, 1), palette.ink, 1)
	root.AnchorPoint = Vector2.new(0.5, 1)
	root.ZIndex = 2
	local building = buildings[data.Id]
	local decor = Sprites.new(root, "Landmark", building or "Portal")
	decor.AnchorPoint = Vector2.new(0.5, 1)
	decor.Position = UDim2.fromScale(if building then 0.36 else 0.5, 1)
	decor.Size = if building then UDim2.fromScale(1, if data.Id == "Guide" then 0.94 else 0.84) else UDim2.fromScale(0.52, 0.5)
	if building then
		local npc = Sprites.new(root, "Villager", data.Id, 2)
		npc.AnchorPoint = Vector2.new(0.5, 1)
		npc.Position = UDim2.fromScale(0.5, 1)
		npc.Size = UDim2.fromScale(if data.Id == "Smith" then 0.32 else 0.21, 0.33)
	end
	local plate = makeLabel(root, "Label", data.Label, UDim2.fromOffset(112, 25), palette.cream, 14)
	plate.BackgroundColor3 = palette.ink
	plate.BackgroundTransparency = 0.08
	plate.TextXAlignment = Enum.TextXAlignment.Center
	plate.Font = Enum.Font.GothamBold
	plate.ZIndex = 3
	plate.AnchorPoint = Vector2.new(0.5, 1)
	plate.Position = UDim2.new(0.5, 0, if building then 0.62 else 0.48, -4)
	addCorner(plate, 7)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = palette.gold
	stroke.Parent = plate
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

local function clearInput()
	inputState = { left = false, right = false, up = false, down = false }
	lastInputSent = ""
	remote:FireServer("Input", inputState)
end
UserInputService.WindowFocusReleased:Connect(clearInput)

local function openPanel(screen: string)
	clearInput()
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
	if modal.Visible then closePanel() else openPanel("Inventory") end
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

local function timer(button: TextButton)
	local label = makeLabel(button, "Cooldown", "", UDim2.fromScale(1, 1), palette.gold, 15)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Font = Enum.Font.GothamBold
	label.BackgroundColor3 = palette.ink
	label.BackgroundTransparency = 0.04
	label.Visible = false
	addCorner(label, 7)
	return label
end
local cooldownLabels = {
	Skill = { timer(skillButton), timer(touchSkillButton) },
	Dodge = { timer(dodgeButton), timer(touchDodgeButton) },
	Arc = { timer(arcButton), timer(touchArcButton) },
}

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
	if modal.Visible and value then return end
	if inputState[name] == value then
		return
	end
	inputState[name] = value
	sendInput()
end

local function sendAction(action: string)
	if modal.Visible then return end
	remote:FireServer(action)
end

local function showSlash(action: string, direction: number)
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
	local viewport = worldLayer.AbsoluteSize
	local scale = math.clamp(viewport.Y / 20, 14, 40)
	local skillMove = action ~= "Attack"
	local length = WorldConfig.Actions[action].Range * scale
	local slash = Sprites.new(fxLayer, "SwordArc", if action == "Arc" then "Arc" else "Slash")
	Sprites.set(slash, if action == "Arc" then "Arc" else "Slash", direction < 0)
	slash.Size = UDim2.fromOffset(length, scale * (if skillMove then 3.8 else 2.6))
	slash.AnchorPoint = Vector2.new(0.5, 0.5)
	slash.Position = UDim2.fromOffset(
		viewport.X * 0.5 + (localState.x + direction * (length / scale / 2) - cameraX) * scale,
		projectY(localState.y + 1.35, scale, viewport.Y)
	)
	local tween = TweenService:Create(
		slash,
		TweenInfo.new(if skillMove then 0.28 else 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			Position = slash.Position + UDim2.fromOffset(direction * 18, -8),
			ImageTransparency = 1,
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
	sendAction("Attack")
end
local function skill()
	sendAction("Skill")
end
local function dodge()
	sendAction("Dodge")
end
local function arc()
	sendAction("Arc")
end
local function usePotion()
	sendAction("UsePotion")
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
	if UserInputService:GetFocusedTextBox() then return end
	if modal.Visible then
		if inputObject.KeyCode == Enum.KeyCode.I or inputObject.KeyCode == Enum.KeyCode.E then closePanel() end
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
	local viewport = worldLayer.AbsoluteSize
	local scale = math.clamp(viewport.Y / 20, 14, 40)
	local screenY = projectY(worldY, scale, viewport.Y)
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
	closePanel()
	clearWorld()
	currentRegion = world.region
	cameraX = WorldConfig.Regions[world.region].Spawn.X
	cameraY = 0
	currentRegionName = world.name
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
		local sword = nil
		for _, item in ipairs(localState.inventory) do
			if item.id == "weapon_practice" then sword = item end
		end
		local canUpgrade = sword ~= nil and sword.upgrade < 1
		local cost = WorldConfig.Progression
		if not sword then
			modalSummary.Text = "잎등이 토벌 의뢰를 완료하면 수련 장검을 받을 수 있습니다."
		elseif not canUpgrade then
			modalSummary.Text = "수련 장검 +1  ·  최대 강화 완료"
		else
			modalSummary.Text = string.format("수련 장검  →  수련 장검 +1\n골드 %d / %d    숲의 파편 %d / %d", localState.gold, cost.UpgradeGoldCost, localState.shards, cost.UpgradeShardCost)
		end
		modalActionButton.Text = "수련 장검 +1 강화"
		modalActionButton.Visible = canUpgrade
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
end

remote.OnClientEvent:Connect(function(message: string, payload: any)
	if message == "Init" or message == "Region" then
		applyWorld(payload :: WorldPacket)
	elseif message == "Snapshot" then
		local snapshot = payload :: Snapshot
		currentSnapshot = snapshot
		local present = {}
		for _, state in ipairs(snapshot.players) do
			if state.userId == localPlayer.UserId then updatePanel(state) end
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
	elseif message == "ActionUsed" then
		readyAt[payload.action] = payload.readyAt
		if payload.action ~= "Dodge" then
			showSlash(payload.action, payload.facing)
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


local function updateWorldVisuals(scale: number, viewport: Vector2)
	for _, marker in ipairs(markerVisuals) do
		marker.root.Size = UDim2.fromOffset(9 * scale, 9 * scale)
		marker.root.Position = UDim2.fromOffset(
			projectX(marker.data.X, scale, viewport.X),
			projectY(marker.data.Y, scale, viewport.Y) + 2
		)
	end
	for _, layer in ipairs(backgroundLayers) do
		local width = math.max(layer.worldWidth * scale, viewport.X + 64 * layer.factor * scale, viewport.Y / layer.heightRatio)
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
		local height = scale * (if platform.Top == 0 then 4.8 else 2.8)
		visual.root.Size = UDim2.fromOffset(width, height)
		visual.root.Position =
			UDim2.fromOffset(projectX(platform.Left, scale, viewport.X), projectY(platform.Top, scale, viewport.Y) - height * 0.12)
	end
	for _, visual in ipairs(ladderVisuals) do
		local ladder = visual.data
		local top = projectY(ladder.High, scale, viewport.Y)
		visual.root.Position = UDim2.fromOffset(projectX(ladder.X, scale, viewport.X) - scale * 0.8, top - scale * 0.18)
		visual.root.Size = UDim2.fromOffset(1.6 * scale, (ladder.High - ladder.Low + 0.28) * scale)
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
	local climbing = string.sub(state.action, 1, 6) == "climb_"
	if climbing then
		sprite.image.Image = Art.Traversal.Image
		frame = if state.action == "climb_down" then Art.Traversal.Frames.ClimbDown else Art.Traversal.Frames.ClimbUp
	elseif state.action == "move" then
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
	if climbing or state.action == "jump" or state.action == "fall" then
		cellSize = Art.Traversal.CellSize
	else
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
	sprite.weapon.Visible = not climbing and state.weaponColumn >= 0 and state.action ~= "dead" and not (state.action == "attack" and state.weaponColumn == 0)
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
		local nearest = WorldConfig.nearest(localState.region, localState.x, localState.y)
		interactionHint.Visible = nearest ~= nil and not modal.Visible
		if nearest then
			interactionText.Text = "[E] " .. nearest.Label
		end
		local region = WorldConfig.Regions[localState.region].Bounds
		local xRatio = math.clamp((localState.x - region.Left) / math.max(1, region.Right - region.Left), 0, 1)
		miniDot.Position = UDim2.fromOffset(16 + xRatio * 140, 38)
	end
	local serverTime = workspace:GetServerTimeNow()
	for action, labels in pairs(cooldownLabels) do
		local remaining = (readyAt[action] or 0) - serverTime
		for _, label in ipairs(labels) do
			label.Visible = remaining > 0
			if label.Visible then label.Text = string.format("%.1f", math.ceil(remaining * 10) / 10) end
		end
	end
	if noticePlate.Visible and now >= noticeExpires then
		noticePlate.Visible = false
	end
end

remote:FireServer("Ready")

RunService.RenderStepped:Connect(function(dt)
	if not currentSnapshot then
		return
	end
	local viewport = worldLayer.AbsoluteSize
	local scale = math.clamp(viewport.Y / 20, 14, 40)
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
		-- Stay steady for ground jumps, then keep the upper ledge and the player in view.
		local targetY = math.max(0, localState.y - math.min(7, viewport.Y * 0.32 / scale))
		cameraY += (targetY - cameraY) * (1 - math.exp(-12 * dt))
		cameraY = math.min(cameraY, math.max(0, localState.y + 1.5))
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
