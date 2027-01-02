-- Atlas cutouts, measured in source pixels. Roblox delivers these sheets at 1024 px wide.
-- Keep transparent padding out of sockets and walking surfaces.
local Sprites = {}
local frames = {}

local function sheet(asset, width, rects)
	local ratio = 1024 / width
	for name, rect in pairs(rects) do
		local x, y = math.round(rect[1]*ratio), math.round(rect[2]*ratio)
		local w, h = math.round(rect[3]*ratio)-x, math.round(rect[4]*ratio)-y
		frames[name] = { image = "rbxassetid://" .. asset, offset = Vector2.new(x,y), size = Vector2.new(w,h) }
	end
end

sheet("88234736207688", 1254, {
	Hall = {5,3,625,592}, Stall = {670,75,1234,591},
	Forge = {5,656,637,1200}, Portal = {641,649,1246,1201},
})
sheet("101610781444201", 1254, {
	Guide = {59,4,358,468}, Quartermaster = {469,10,775,469}, Smith = {849,4,1248,467},
	Beetle = {44,507,376,780}, BeetleReady = {450,531,792,780}, BeetleHit = {886,509,1228,786},
	Warden = {2,834,397,1235}, WardenReady = {428,828,827,1239}, WardenHit = {840,852,1253,1237},
})
sheet("93421536323861", 1254, {
	Attack = {9,9,406,404}, Skill = {428,7,828,409}, Dodge = {850,8,1245,408},
	Arc = {9,430,405,802}, UsePotion = {469,428,786,803}, Bag = {846,432,1236,795},
	Slash = {9,836,407,1231}, Impact = {431,835,826,1234}, Spikes = {852,827,1245,1237},
})
sheet("98722687434524", 1536, {
	Ridge = {13,148,1523,405}, Ladder = {101,461,263,987},
	Lamp = {353,443,655,986}, Fence = {661,742,1072,986}, Crystal = {1098,640,1527,986},
})

function Sprites.set(label, name, left)
	local cell = frames[name]
	label.Image = cell.image
	label.ImageRectSize = if left then Vector2.new(-cell.size.X, cell.size.Y) else cell.size
	label.ImageRectOffset = if left then cell.offset + Vector2.new(cell.size.X,0) else cell.offset
end

function Sprites.new(parent, name, key, z)
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Size = UDim2.fromScale(1,1)
	label.ZIndex = z or 1
	if key then Sprites.set(label,key) end
	label.Parent = parent
	return label
end

return Sprites
