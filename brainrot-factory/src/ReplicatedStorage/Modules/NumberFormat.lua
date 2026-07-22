--[[
	NumberFormat.lua
	Formats the absurdly large money values this game produces (Common cash
	up through Decillion+ end-game income) into short-scale suffixed strings,
	e.g. 1250000 -> "1.25M", 4.2e33 -> "4.2Dc".
]]

local NumberFormat = {}

local SUFFIXES = {
	"", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc",
	"UDc", "DDc", "TDc", "QaDc", "QiDc", "SxDc", "SpDc", "OcDc", "NoDc", "Vg",
}

function NumberFormat.format(n)
	if n ~= n then -- NaN guard
		return "0"
	end
	local sign = ""
	if n < 0 then
		sign = "-"
		n = -n
	end
	if n < 1000 then
		if n == math.floor(n) then
			return sign .. tostring(math.floor(n))
		end
		return sign .. string.format("%.2f", n)
	end

	local tier = math.floor(math.log(n, 10) / 3)
	tier = math.min(tier, #SUFFIXES - 1)
	local scaled = n / (10 ^ (tier * 3))

	-- Rounding to 2 decimals can push scaled up to 1000 (e.g. 999.996 -> 1000.00)
	if scaled >= 1000 and tier < #SUFFIXES - 1 then
		tier += 1
		scaled = n / (10 ^ (tier * 3))
	end

	if tier == 0 then
		return sign .. string.format("%.0f", scaled)
	end

	return sign .. string.format("%.2f%s", scaled, SUFFIXES[tier + 1])
end

function NumberFormat.formatPerSecond(n)
	return NumberFormat.format(n) .. "/s"
end

return NumberFormat
