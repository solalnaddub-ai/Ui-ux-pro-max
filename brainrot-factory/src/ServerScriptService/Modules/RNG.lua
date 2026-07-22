--[[
	RNG.lua (server-only)
	Weighted random rolls for rarity and mutation, factoring in the player's
	Luck and Mutation Chance upgrade levels. This is the only place that
	should ever decide what a spawned Brainrot turns out to be - keeping it
	server-side prevents any client-side roll manipulation.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Modules.Config)
local CostFormulas = require(ReplicatedStorage.Modules.CostFormulas)

local RNG = {}
local random = Random.new()

-- Returns the rarities currently reachable for this player (base 9 tiers
-- plus any Exclusive-tier unlocked by their rebirth count).
local function reachableRarities(rebirthCount)
	local list = {}
	for _, rarity in ipairs(Config.Rarities) do
		if not rarity.unlockRebirth or rebirthCount >= rarity.unlockRebirth then
			table.insert(list, rarity)
		end
	end
	return list
end

-- Luck reweights the table by boosting each tier's weight proportional to
-- its rarity rank (index into the sorted-by-rarity list), so higher luck
-- disproportionately helps the rarest tiers rather than uniformly scaling
-- everything (which would never change the relative odds).
-- extraBoostMultiplier lets gamepasses (e.g. Ultra Luck: +150%) stack on top
-- of the level-based boost without RNG needing to know about Gamepasses.
function RNG.rollRarity(luckLevel, rebirthCount, extraBoostMultiplier)
	local rarities = reachableRarities(rebirthCount)
	local boost = CostFormulas.luckBoost(luckLevel) * (extraBoostMultiplier or 1)

	local weighted = {}
	local total = 0
	for index, rarity in ipairs(rarities) do
		-- index 1 = Common ... higher index = rarer. boost^index grows fast
		-- for rare tiers while barely touching Common/Rare.
		local w = rarity.weight * (boost ^ (index - 1))
		total += w
		table.insert(weighted, { rarity = rarity, weight = w, cumulative = total })
	end

	local roll = random:NextNumber() * total
	for _, entry in ipairs(weighted) do
		if roll <= entry.cumulative then
			return entry.rarity
		end
	end
	return weighted[#weighted].rarity
end

function RNG.rollIncome(rarity)
	local min, max = rarity.income[1], rarity.income[2]
	return random:NextNumber() * (max - min) + min
end

-- Returns a mutation table (possibly "Normal", multiplier x1) based on the
-- player's Mutation Chance level.
function RNG.rollMutation(mutationChanceLevel)
	local chancePercent = CostFormulas.mutationChancePercent(mutationChanceLevel)
	if random:NextNumber() * 100 > chancePercent then
		return Config.Mutations[1] -- Normal
	end

	local pool = {}
	local total = 0
	for _, mutation in ipairs(Config.Mutations) do
		if mutation.weight > 0 then
			total += mutation.weight
			table.insert(pool, { mutation = mutation, cumulative = total })
		end
	end

	local roll = random:NextNumber() * total
	for _, entry in ipairs(pool) do
		if roll <= entry.cumulative then
			return entry.mutation
		end
	end
	return pool[#pool].mutation
end

return RNG
