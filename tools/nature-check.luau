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
			-- 축마다 가장 끝에 있는 꼭짓점: 원본 GLB와 견주면 뒤집히거나 돌아갔는지 알 수 있다
			local read, mesh = pcall(function()
				return AssetService:CreateEditableMeshAsync(d.MeshContent)
			end)
			if read and mesh then
				local ends = {}
				for _, vertex in mesh:GetVertices() do
					local p = mesh:GetPosition(vertex)
					for axis, v in { p.X, p.Y, p.Z } do
						if not ends[axis] or v < ends[axis][1][axis] then
							ends[axis] = ends[axis] or {}
							ends[axis][1] = { p.X, p.Y, p.Z }
						end
						if not ends[axis][2] or v > ends[axis][2][axis] then
							ends[axis][2] = { p.X, p.Y, p.Z }
						end
					end
				end
				info.ends = ends
				info.triangles = #mesh:GetFaces()
				mesh:Destroy()
			else
				info.readError = tostring(mesh)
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
