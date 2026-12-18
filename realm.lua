local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

local UNFREEZE_AFTER_BUILD = true

local function getF3XEndpoint()
	local containers = {
		LocalPlayer:FindFirstChildOfClass("Backpack"),
		LocalPlayer:FindFirstChildOfClass("PlayerGui"),
		LocalPlayer.Character,
		ReplicatedStorage,
		workspace
	}

	for _, container in ipairs(containers) do
		if container then
			for _, desc in ipairs(container:GetDescendants()) do
				if desc:IsA("RemoteFunction") and (desc.Name == "ServerEndpoint" or desc.Name:lower():find("sync")) then
					return desc
				end
			end
		end
	end
	return nil
end

local endpoint = getF3XEndpoint()
if not endpoint then
	warn("[MAP] F3X ServerEndpoint not found.")
	return
end

local function getPlayerCharacterSet()
	local charSet = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr.Character then
			charSet[plr.Character] = true
		end
	end
	return charSet
end

local function isPartOfAnyPlayer(inst, charSet)
	for charModel in pairs(charSet) do
		if inst == charModel or inst:IsDescendantOf(charModel) then
			return true
		end
	end
	return false
end

local function setAllPlayersFrozen(frozen)
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char then
			local hrp = char:FindFirstChild("HumanoidRootPart")
			if hrp and hrp:IsA("BasePart") then
				pcall(function()
					hrp.Anchored = frozen
					if frozen then
						hrp.AssemblyLinearVelocity = Vector3.zero
						hrp.AssemblyAngularVelocity = Vector3.zero
					end
				end)
			end
		end
	end
end

setAllPlayersFrozen(true)
task.wait(0.15)

local function clearMapExceptPlayers()
	local charSet = getPlayerCharacterSet()
	local toRemove = {}

	for _, desc in ipairs(workspace:GetDescendants()) do
		if desc:IsA("BasePart") and not desc:IsA("Terrain") then
			if not isPartOfAnyPlayer(desc, charSet) then
				table.insert(toRemove, desc)
			end
		end
	end

	local batchSize = 80
	for i = 1, #toRemove, batchSize do
		local batch = {}
		for j = i, math.min(i + batchSize - 1, #toRemove) do
			table.insert(batch, toRemove[j])
		end
		pcall(function()
			endpoint:InvokeServer("Remove", batch)
		end)
		task.wait(0.05)
	end
end

clearMapExceptPlayers()
task.wait(0.15)

local function makePart(size, cf, material, color, partType, transparency)
	local ok, part = pcall(function()
		return endpoint:InvokeServer("CreatePart", partType or "Normal", cf, workspace)
	end)
	if not ok or not part then
		return nil
	end

	pcall(function()
		endpoint:InvokeServer("SyncResize", { { Part = part, Size = size, CFrame = cf } })
		endpoint:InvokeServer("SyncAnchor", { { Part = part, Anchored = true } })
		if material or transparency ~= nil then
			local matPayload = { Part = part }
			if material then
				matPayload.Material = material
			end
			if transparency ~= nil then
				matPayload.Transparency = transparency
			end
			endpoint:InvokeServer("SyncMaterial", { matPayload })
		end
		if color then
			endpoint:InvokeServer("SyncColor", { { Part = part, Color = color, UnionColoring = true } })
		end
	end)

	return part
end

local function applyRotationWithDoubleCheck(part, targetCF, rxDeg, ryDeg, rzDeg)
	if not part or not endpoint then
		return
	end

	local function pushRotate()
		pcall(function()
			endpoint:InvokeServer("SyncRotate", { { Part = part, CFrame = targetCF } })
			endpoint:InvokeServer("SyncMove", { { Part = part, CFrame = targetCF } })
		end)
	end

	pushRotate()
	task.wait(0.08)

	local curX, curY, curZ = part.CFrame:ToOrientation()
	local dx = math.abs(math.deg(curX) - rxDeg)
	local dy = math.abs(math.deg(curY) - ryDeg)
	local dz = math.abs(math.deg(curZ) - rzDeg)

	if dx > 0.5 or dy > 0.5 or dz > 0.5 then
		pushRotate()
		task.wait(0.05)
	end

	pushRotate()
end

local function applyDecal(targetPart, assetId, side)
	if not targetPart or not assetId or tostring(assetId) == "" then
		return
	end
	local raw = tostring(assetId)
	local tex = raw:find("://") and raw or ("rbxassetid://" .. raw)
	local face = side or Enum.NormalId.Front

	pcall(function()
		endpoint:InvokeServer("CreateTextures", {
			{ Part = targetPart, Face = face, TextureType = "Decal" }
		})
		task.wait(0.05)
		endpoint:InvokeServer("SyncTexture", {
			{ Part = targetPart, Face = face, TextureType = "Decal", Texture = tex }
		})
	end)
end

local char = LocalPlayer.Character
local hrp = char and char:FindFirstChild("HumanoidRootPart")
local origin = hrp and hrp.Position or Vector3.new(0, 10, 0)

local baseSize = Vector3.new(60, 2, 60)
local wallHeight = 12
local wallThick = 2
local boxCenter = Vector3.new(origin.X, origin.Y - 4, origin.Z)
local offset = (baseSize.X / 2) - (wallThick / 2)
local wallY = boxCenter.Y + (baseSize.Y / 2) + (wallHeight / 2)
local floorTopY = boxCenter.Y + (baseSize.Y / 2)

makePart(baseSize, CFrame.new(boxCenter), Enum.Material.Concrete, Color3.fromRGB(110, 110, 115))
makePart(Vector3.new(baseSize.X, wallHeight, wallThick), CFrame.new(boxCenter.X, wallY, boxCenter.Z - offset), Enum.Material.Concrete, Color3.fromRGB(145, 150, 155))
makePart(Vector3.new(baseSize.X, wallHeight, wallThick), CFrame.new(boxCenter.X, wallY, boxCenter.Z + offset), Enum.Material.Concrete, Color3.fromRGB(145, 150, 155))
makePart(Vector3.new(wallThick, wallHeight, baseSize.Z), CFrame.new(boxCenter.X - offset, wallY, boxCenter.Z), Enum.Material.Concrete, Color3.fromRGB(145, 150, 155))
makePart(Vector3.new(wallThick, wallHeight, baseSize.Z), CFrame.new(boxCenter.X + offset, wallY, boxCenter.Z), Enum.Material.Concrete, Color3.fromRGB(145, 150, 155))

local centerPlateSize = Vector3.new(20, 0, 25)
local centerPlateCF = CFrame.new(boxCenter.X, floorTopY + 0.05, boxCenter.Z)
local centerPlate = makePart(centerPlateSize, centerPlateCF, Enum.Material.SmoothPlastic, Color3.fromRGB(130, 132, 136))
applyDecal(centerPlate, "rbxassetid://77585370910486", Enum.NormalId.Top)

local scale = 3
local statueCenterPos = Vector3.new(boxCenter.X, floorTopY, boxCenter.Z - offset + (wallThick / 2) + 8)
local statueRot = CFrame.lookAt(statueCenterPos, Vector3.new(statueCenterPos.X, statueCenterPos.Y, statueCenterPos.Z + 10)).Rotation

local pedSize = Vector3.new(11, 2.4, 9)
local pedCF = CFrame.new(statueCenterPos.X, floorTopY + pedSize.Y / 2, statueCenterPos.Z) * statueRot
makePart(pedSize, pedCF, Enum.Material.Concrete, Color3.fromRGB(85, 88, 92))

local standY = floorTopY + pedSize.Y
local skinCol = Color3.fromRGB(205, 205, 205)
local torsoCol = Color3.fromRGB(75, 151, 75)
local pantsCol = Color3.fromRGB(110, 153, 202)

makePart(Vector3.new(1, 2, 1) * scale, CFrame.new(statueCenterPos.X, standY + 1 * scale, statueCenterPos.Z) * statueRot * CFrame.new(-0.5 * scale, 0, 0), nil, pantsCol)
makePart(Vector3.new(1, 2, 1) * scale, CFrame.new(statueCenterPos.X, standY + 1 * scale, statueCenterPos.Z) * statueRot * CFrame.new(0.5 * scale, 0, 0), nil, pantsCol)

local torso = makePart(Vector3.new(2, 2, 1) * scale, CFrame.new(statueCenterPos.X, standY + 3 * scale, statueCenterPos.Z) * statueRot, nil, torsoCol)
applyDecal(torso, "rbxassetid://1028594", Enum.NormalId.Front)

makePart(Vector3.new(1, 2, 1) * scale, CFrame.new(statueCenterPos.X, standY + 3 * scale, statueCenterPos.Z) * statueRot * CFrame.new(-1.5 * scale, 0, 0), nil, skinCol)
makePart(Vector3.new(1, 2, 1) * scale, CFrame.new(statueCenterPos.X, standY + 3 * scale, statueCenterPos.Z) * statueRot * CFrame.new(1.5 * scale, 0, 0), nil, skinCol)

local head = makePart(Vector3.new(3, 3, 3), CFrame.new(statueCenterPos.X, standY + 4 * scale + 1.5, statueCenterPos.Z) * statueRot, nil, skinCol)
pcall(function()
	endpoint:InvokeServer("CreateMeshes", { { Part = head } })
	endpoint:InvokeServer("SyncMesh", { { Part = head, MeshType = Enum.MeshType.Head, Scale = Vector3.new(1.25, 1.25, 1.25) } })
end)
applyDecal(head, "rbxassetid://138661288427611", Enum.NormalId.Front)

local statueTorsoPos = Vector3.new(statueCenterPos.X, standY + 3 * scale, statueCenterPos.Z)
local chairPos = Vector3.new(boxCenter.X - offset + 10, floorTopY, boxCenter.Z - offset + 11)
local chairCF = CFrame.lookAt(chairPos, Vector3.new(statueTorsoPos.X, chairPos.Y, statueTorsoPos.Z))

local nearWallSize = Vector3.new(12, 12, 0.2)
local straightRot = CFrame.Angles(0, math.rad(-90), 0)
local nearWallPos = Vector3.new(boxCenter.X - offset + (wallThick / 2) + 6, floorTopY + nearWallSize.Y / 2, boxCenter.Z - 4)
local nearWallCF = CFrame.new(nearWallPos) * straightRot
local nearWall = makePart(nearWallSize, nearWallCF, Enum.Material.SmoothPlastic, Color3.fromRGB(122, 120, 124))
applyDecal(nearWall, "rbxassetid://72819153052609", Enum.NormalId.Front)

local extraGreyWallCF = nearWallCF * CFrame.new(nearWallSize.X, 0, 0)
local extraGreyWall = makePart(nearWallSize, extraGreyWallCF, Enum.Material.SmoothPlastic, Color3.fromRGB(122, 120, 124))
applyDecal(extraGreyWall, "rbxassetid://94044860053022", Enum.NormalId.Front)

local spawnPartSize = Vector3.new(10, 0, 10)
local spawnPartCF = CFrame.new(
	boxCenter.X,
	floorTopY + 0.05,
	boxCenter.Z + offset - (wallThick / 2) - 7
)
local spawnPart = makePart(spawnPartSize, spawnPartCF, Enum.Material.SmoothPlastic, Color3.fromRGB(140, 140, 145), "Spawn", 1)
applyDecal(spawnPart, "rbxassetid://100641889927532", Enum.NormalId.Top)

local woodCol = Color3.fromRGB(105, 58, 28)
local legH, seatT, seatW, seatD, backH = 1.8, 0.45, 2.8, 2.8, 3.4
local seatTopY = floorTopY + legH + seatT

makePart(Vector3.new(seatW, seatT, seatD), chairCF * CFrame.new(0, legH + seatT / 2, 0), Enum.Material.WoodPlanks, woodCol, "Seat")
for _, lx in ipairs({ -1.15, 1.15 }) do
	for _, lz in ipairs({ -1.15, 1.15 }) do
		makePart(Vector3.new(0.4, legH, 0.4), chairCF * CFrame.new(lx, legH / 2, lz), Enum.Material.WoodPlanks, woodCol)
	end
end
makePart(Vector3.new(seatW, backH, 0.42), chairCF * CFrame.new(0, legH + seatT + backH / 2, seatD / 2 - 0.22), Enum.Material.WoodPlanks, woodCol)

local sScale = 1.4
local hipY = seatTopY + (0.65 * sScale)

local sTorso = makePart(
	Vector3.new(2, 2, 1) * sScale,
	chairCF * CFrame.new(0, (hipY + 1.0 * sScale) - chairPos.Y, 0.35 * sScale),
	nil,
	torsoCol
)
applyDecal(sTorso, "rbxassetid://113965354324912", Enum.NormalId.Front)

local sHead = makePart(
	Vector3.new(1.2, 1.2, 1.2) * sScale,
	chairCF * CFrame.new(0, (hipY + 2.6 * sScale) - chairPos.Y, 0.35 * sScale),
	nil,
	skinCol
)
pcall(function()
	endpoint:InvokeServer("CreateMeshes", { { Part = sHead } })
	endpoint:InvokeServer("SyncMesh", { { Part = sHead, MeshType = Enum.MeshType.Head, Scale = Vector3.new(1.25, 1.25, 1.25) } })
end)

local leftArmCF = CFrame.new((chairCF * CFrame.new(1.5 * sScale, (hipY + 1.0 * sScale) - chairPos.Y, -0.45 * sScale)).Position)
	* CFrame.fromOrientation(math.rad(0), math.rad(0), math.rad(90))
local leftArm = makePart(Vector3.new(1, 2, 1) * sScale, leftArmCF, nil, skinCol)
applyRotationWithDoubleCheck(leftArm, leftArmCF, 0, 0, 90)

makePart(
	Vector3.new(1, 2, 1) * sScale,
	chairCF * CFrame.new(-1.5 * sScale, (hipY + 1.0 * sScale) - chairPos.Y, 0.35 * sScale),
	nil,
	skinCol
)

for _, side in ipairs({ -1, 1 }) do
	makePart(
		Vector3.new(1, 2, 1) * sScale,
		chairCF * CFrame.new(side * 0.5 * sScale, (seatTopY + 0.5 * sScale) - chairPos.Y, -0.35 * sScale) * CFrame.Angles(math.rad(-90), 0, 0),
		nil,
		Color3.fromRGB(45, 95, 165)
	)
end

local colaScaleVec = Vector3.new(2, 2, 2)
local colaMeshOffset = Vector3.new(2, 3.5, 0)
local colaCF = chairCF * CFrame.new(0, 1.5, -2.5)
local colaPart = makePart(Vector3.new(1, 1.5, 1), colaCF, nil, Color3.fromRGB(255, 255, 255))
if colaPart then
	pcall(function()
		endpoint:InvokeServer("CreateMeshes", { { Part = colaPart } })
		task.wait(0.05)
		endpoint:InvokeServer("SyncMesh", {
			{
				Part = colaPart,
				MeshType = Enum.MeshType.FileMesh,
				MeshId = "rbxassetid://120102816117948",
				TextureId = "rbxassetid://79662324252391",
				Scale = colaScaleVec,
				Offset = colaMeshOffset
			}
		})
	end)
end

if UNFREEZE_AFTER_BUILD then
	task.wait(0.2)
	setAllPlayersFrozen(false)
end
