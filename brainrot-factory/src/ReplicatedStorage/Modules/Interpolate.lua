--[[
	Interpolate.lua
	Log-linear interpolation across a sparse set of {level, value} keypoints.
	Used so upgrade costs/effects can hit exact designer-specified anchor
	values (e.g. "level 10 costs 50,000", "level 50 costs 10^30") while still
	producing a smooth curve for every level in between, and a sane
	extrapolation past the final keypoint.
]]

local Interpolate = {}

-- points: array of {level = number, value = number}, sorted ascending by level.
function Interpolate.new(points)
	assert(#points >= 2, "Interpolate needs at least 2 keypoints")
	local sorted = table.clone(points)
	table.sort(sorted, function(a, b)
		return a.level < b.level
	end)
	return sorted
end

local function logLerp(level, x0, y0, x1, y1)
	if x1 == x0 then
		return y0
	end
	local t = (level - x0) / (x1 - x0)
	local ly0, ly1 = math.log(math.max(y0, 1e-9)), math.log(math.max(y1, 1e-9))
	return math.exp(ly0 + (ly1 - ly0) * t)
end

-- Evaluates the curve at `level`. Extrapolates beyond the last keypoint using
-- the growth rate of the final segment, and clamps below the first keypoint.
function Interpolate.eval(points, level)
	if level <= points[1].level then
		return points[1].value
	end

	local last = points[#points]
	if level >= last.level then
		local prev = points[#points - 1]
		if last.level == prev.level then
			return last.value
		end
		local perLevelLog = (math.log(math.max(last.value, 1e-9)) - math.log(math.max(prev.value, 1e-9)))
			/ (last.level - prev.level)
		local extra = level - last.level
		return last.value * math.exp(perLevelLog * extra)
	end

	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		if level >= a.level and level <= b.level then
			return logLerp(level, a.level, a.value, b.level, b.value)
		end
	end

	return last.value
end

-- Same idea but plain linear interpolation (for percentages that legitimately
-- start at/near zero, where log-space breaks down).
function Interpolate.evalLinear(points, level)
	if level <= points[1].level then
		return points[1].value
	end
	local last = points[#points]
	if level >= last.level then
		local prev = points[#points - 1]
		if last.level == prev.level then
			return last.value
		end
		local perLevel = (last.value - prev.value) / (last.level - prev.level)
		return last.value + perLevel * (level - last.level)
	end
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		if level >= a.level and level <= b.level then
			local t = (level - a.level) / (b.level - a.level)
			return a.value + (b.value - a.value) * t
		end
	end
	return last.value
end

return Interpolate
