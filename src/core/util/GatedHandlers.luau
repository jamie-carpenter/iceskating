-- A stand-in handler table for Networker.client.new: server calls reach `target`'s methods only
-- while `isOpen()` is true and are dropped otherwise. Lets a client feature ignore the server for
-- a while (the tutorial drives the match clients locally) without touching its handlers.
return function<T>(target: T, isOpen: () -> boolean): T
	return setmetatable({}, {
		__index = function(_, key)
			local value = (target :: any)[key]
			if type(value) ~= "function" then
				return value
			end
			return function(_, ...)
				if isOpen() then
					return value(target, ...)
				end
				return nil
			end
		end,
	}) :: any
end
