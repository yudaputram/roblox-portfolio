-- Menyamakan leaderstats, folder Inventory dan Pets, dan atribut EquippedPet dengan data server.
-- Nilai di sini hanya tampilan: server tidak pernah membacanya untuk mengambil keputusan.
local StatsMirror = {}

export type Mirrored = {
	Coins: number,
	Inventory: { [string]: boolean },
	Pets: { [string]: boolean },
	EquippedPet: string?,
}

-- Satu BoolValue per id yang dimiliki. Kepemilikan tidak pernah dicabut, jadi hanya menambah.
local function syncOwned(player: Player, name: string, owned: { [string]: boolean })
	local folder = player:FindFirstChild(name)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = name
	end
	for id in owned do
		if not folder:FindFirstChild(id) then
			local flag = Instance.new("BoolValue")
			flag.Name = id
			flag.Value = true
			flag.Parent = folder
		end
	end
	-- Parent paling akhir: saat pertama dibuat, folder dikirim ke client sudah lengkap
	folder.Parent = player
end

function StatsMirror.sync(player: Player, data: Mirrored)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		stats = Instance.new("Folder")
		stats.Name = "leaderstats" -- nama wajib persis ini supaya muncul di papan skor
		local coins = Instance.new("IntValue")
		coins.Name = "Coins"
		coins.Parent = stats
	end

	(stats :: any).Coins.Value = data.Coins
	syncOwned(player, "Inventory", data.Inventory)
	syncOwned(player, "Pets", data.Pets)
	player:SetAttribute("EquippedPet", data.EquippedPet) -- dibaca semua client untuk menggambar pet
	stats.Parent = player
end

return StatsMirror
