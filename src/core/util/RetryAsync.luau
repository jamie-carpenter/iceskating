-- Calls fn until it succeeds, waiting a little longer between each attempt.
return function<T>(fn: () -> T, attempts: number?, baseDelay: number?): (boolean, T | string)
	local maxAttempts = attempts or 5
	local delay = baseDelay or 1
	local lastError
	for attempt = 1, maxAttempts do
		local success, result = pcall(fn)
		if success then
			return true, result
		end
		lastError = result
		if attempt < maxAttempts then
			task.wait(delay * attempt)
		end
	end
	return false, lastError
end
