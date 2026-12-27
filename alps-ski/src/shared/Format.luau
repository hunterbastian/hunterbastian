--!strict
local Format = {}

-- 72.418 -> "1:12.41". Truncates to hundredths, like race timing.
function Format.time(seconds: number): string
	local hundredths = math.floor(seconds * 100 + 1e-6)
	local minutes = hundredths // 6000
	local rest = hundredths % 6000
	return string.format("%d:%02d.%02d", minutes, rest // 100, rest % 100)
end

function Format.thousands(value: number): string
	local whole = math.floor(value + 0.5)
	if whole < 1000 then
		return tostring(whole)
	end
	return string.format("%d,%03d", whole // 1000, whole % 1000)
end

return Format
