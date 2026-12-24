-- Roblox 서버에서 도는 점검 (tools/roblox-check.py가 NatureKit 코드를 앞에 붙여 보낸다). 게임을 바꾸거나 게시하지 않는다.
-- 올려 둔 모델이 불러와지는지, 이름·크기가 맞는지, 메시 방향이 원본과 같은지 알아본다.
local AssetService = game:GetService("AssetService")
local report = { meshes = {}, notes = {} }

for _, id in NatureKit.KITS do
	local ok, kit = pcall(function()
		return AssetService:LoadAssetAsync(id)
	end)
	if not ok then
		table.insert(report.notes, ("불러오기 실패 %d: %s"):format(id, tostring(kit)))
		continue
	end
	for _, d in kit:GetDescendants() do
		if d:IsA("MeshPart") then
			local info = {
				name = d.Name,
				parent = d.Parent and d.Parent.Name,
				size = { d.Size.X, d.Size.Y, d.Size.Z },
				cf = { d.CFrame:GetComponents() },
				children = #d:GetChildren(),
				texture = d.TextureID,
			}
			-- 위에서 격자로 광선을 쏘아 높이를 잰다. 원본 GLB와 견주면 뒤집히거나 돌아갔는지 알 수 있다
			local made, probe = pcall(function()
				return AssetService:CreateMeshPartAsync(d.MeshContent, {
					CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
				})
			end)
			if made then
				info.rawSize = { probe.Size.X, probe.Size.Y, probe.Size.Z }
				local s = probe.Size
				probe.Size = s * (40 / math.max(s.X, s.Y, s.Z))
				s = probe.Size
				probe.Anchored = true
				probe.CFrame = CFrame.new(0, 3000, 0)
				probe.Parent = workspace
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Include
				params.FilterDescendantsInstances = { probe }
				local heights = {}
				for i = 0, 10 do
					for k = 0, 10 do
						local x, z = ((i + 0.5) / 11 - 0.5) * s.X, ((k + 0.5) / 11 - 0.5) * s.Z
						local hit =
							workspace:Raycast(Vector3.new(x, 3000 + s.Y, z), Vector3.new(0, -2 * s.Y, 0), params)
						-- 0 = 바닥, 1 = 꼭대기, -1 = 안 맞음
						table.insert(
							heights,
							if hit then math.round((((hit.Position.Y - 3000) / s.Y) + 0.5) * 100) / 100 else -1
						)
					end
				end
				info.heights = heights
				probe:Destroy()
			else
				info.readError = tostring(probe)
			end
			table.insert(report.meshes, info)
		end
	end
end

-- 게임과 같은 코드로 불러와서 나무 하나를 놓아 본다
NatureKit.load()
report.adopted = NatureKit.on("PicnicPark")
if report.adopted then
	local placed, why = pcall(NatureKit.tree, workspace, "CheckTree", Vector3.new(0, 500, 0), 1, false)
	report.placed = placed
	if not placed then
		table.insert(report.notes, tostring(why))
	end
end
return game:GetService("HttpService"):JSONEncode(report)
