local RandomUtils = {}

function RandomUtils.shuffle<T>(array: { T }, rng: Random): { T }
	for i = #array, 2, -1 do
		local j = rng:NextInteger(1, i)
		array[i], array[j] = array[j], array[i]
	end
	return array
end

function RandomUtils.pick<T>(array: { T }, rng: Random): T
	return array[rng:NextInteger(1, #array)]
end

return RandomUtils
