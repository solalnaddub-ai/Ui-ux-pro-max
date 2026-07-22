--[[
	BrainrotCatalog.lua
	Original, invented "Brainrot" creature names grouped by rarity tier
	(intentionally silly/absurdist in the style of the genre, but not copies
	of any specific existing meme character). Swap `model` for a real
	ServerStorage model name once art is available; until then PlotService
	builds a simple placeholder Part for every Brainrot.
]]

local BrainrotCatalog = {}

BrainrotCatalog.byRarity = {
	Common = {
		"Spaghettoni Bicicletto",
		"Tippy Toppa Frittata",
		"Bombardino Slippers",
		"Nonno Turbo Ciabatta",
	},
	Rare = {
		"Cappuccino Assassino",
		"Ravioli Ballerino",
		"Zuccotto Motorino",
		"Salame Volante",
	},
	Epic = {
		"Trombolino Espressivo",
		"Girandola Pomodoro",
		"Fracassa Cannolo",
		"Vortexo Parmigiano",
	},
	Legendary = {
		"Imperatore Mozzarello",
		"Draghetto Panettone",
		"Colosseo Turbato",
		"Magnifico Tortellini",
	},
	Mythic = {
		"Titanoso Focaccino",
		"Eclisse Carbonara",
		"Fenice Amaretto",
		"Leviatano Grissino",
	},
	Secret = {
		"Ombra Segreta Biscottino",
		"Enigma Cornettone",
		"Sussurro Croissantico",
	},
	Divine = {
		"Divino Panforte Celeste",
		"Angelo Custode Cannolone",
		"Serafino Gelatone",
	},
	Celestial = {
		"Costellazione Tiramisu",
		"Supernova Struffoli",
		"Galassia Babà",
	},
	OG = {
		"Il Primo Bombardino",
		"Origine Assoluta Pandoro",
		"Genesi Cassatella",
	},
	Exclusive = {
		"Fenomeno Riservato Sfogliatella",
		"Reliquia Esclusiva Millefoglie",
	},
	["Ultra Exclusive"] = {
		"Mito Vivente Babbagump",
		"Leggenda Ultra Cannoletto",
	},
	Ultimate = {
		"L'Assoluto Definitivo Zeppolone",
	},
}

function BrainrotCatalog.randomName(rarityName)
	local pool = BrainrotCatalog.byRarity[rarityName]
	if not pool or #pool == 0 then
		return rarityName .. " Brainrot"
	end
	return pool[math.random(1, #pool)]
end

return BrainrotCatalog
