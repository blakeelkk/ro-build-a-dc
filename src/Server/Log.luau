--!strict
-- Log: labelled log lines ("[DC][Service] message key=value") and refusal counts,
-- printed once a minute so one player spamming can't flood the log.

local Log = {}

local refusals: { [string]: number } = {}

local function format(service: string, message: string, fields: { [string]: any }?): string
	local line = `[DC][{service}] {message}`
	if fields then
		local keys = {}
		for key in fields do
			table.insert(keys, key)
		end
		table.sort(keys)
		for _, key in keys do
			line ..= ` {key}={tostring(fields[key])}`
		end
	end
	return line
end

function Log.info(service: string, message: string, fields: { [string]: any }?)
	print(format(service, message, fields))
end

function Log.warn(service: string, message: string, fields: { [string]: any }?)
	warn(format(service, message, fields))
end

-- Counts one refused request, for example Log.refuse("shop.noCash").
function Log.refuse(reason: string)
	refusals[reason] = (refusals[reason] or 0) + 1
end

-- Prints the refusal counts once a minute, then resets them.
function Log.start()
	task.spawn(function()
		while true do
			task.wait(60)
			if next(refusals) then
				Log.info("Log", "refusals", refusals)
				refusals = {}
			end
		end
	end)
end

return Log
