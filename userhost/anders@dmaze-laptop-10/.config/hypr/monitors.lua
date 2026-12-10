hl.monitor({
	output = "eDP-1",
	mode = "3840x2400@60",
	position = "0x0",
	scale = 2,
})

hl.monitor({
	output = "desc:Samsung Electric Company LS27A800U HNMW800038",
	mode = "3840x2160@60",
	position = "1920x0",
	scale = 2,
})

hl.monitor({
	output = "desc:Samsung Electric Company LS27A800U HNMW800032",
	mode = "3840x2160@60",
	position = "3840x0",
	scale = 2,
})

hl.monitor({
	output = "desc:Samsung Electric Company LC49G95T H4ZNC06918",
	mode = "3840x1080@120",
	position = "1920x0",
	scale = 1,
})

hl.monitor({
	output = "",
	mode = "preferred",
	position = "auto",
	scale = 1,
})

-- Workspaces are assigned in blocks of 5 to the monitors that are actually
-- connected, in the priority order below, so numbering is always contiguous.
-- Static per-monitor ranges leave gaps when a monitor is absent (e.g. 1-5 +
-- 16-20 at home), and Hyprland's r~N binds treat IDs bound to a disconnected
-- monitor as available to any monitor - so r~1 resolved to 6 instead of 16.
local priority = {
	"eDP-1",
	"desc:Samsung Electric Company LS27A800U HNMW800038",
	"desc:Samsung Electric Company LS27A800U HNMW800032",
	"desc:Samsung Electric Company LC49G95T H4ZNC06918",
}

local function monitor_key(mon)
	local desc = "desc:" .. mon.description
	for _, key in ipairs(priority) do
		if key == mon.name or key == desc then
			return key
		end
	end
	return desc
end

local function priority_rank(key)
	for i, p in ipairs(priority) do
		if p == key then
			return i
		end
	end
	return #priority + 1
end

-- workspace id -> { key = monitor key, rule = HL.WorkspaceRule }
local rules = {}

local function set_rule(id, key, is_default)
	local cur = rules[id]
	if cur and cur.key == key then
		return
	end
	if cur then
		cur.rule:set_enabled(false)
	end
	rules[id] = {
		key = key,
		rule = hl.workspace_rule({
			workspace = tostring(id),
			default = is_default,
			persistent = true,
			monitor = key,
		}),
	}
end

-- Blocks are recomputed from scratch on every attach/detach. Keeping them
-- sticky for the session meant a detached monitor (e.g. a meeting-room screen)
-- kept its range, so its orphaned workspaces drifted onto the remaining
-- monitors and pushed later monitors' ranges up, breaking the r~N binds.
-- `removed` is skipped explicitly in case it is still listed while
-- monitor.removed fires.
local function reassign(removed)
	-- The laptop panel is always reserved 1-5, even when it isn't listed.
	local keys = { "eDP-1" }
	for _, mon in ipairs(hl.get_monitors()) do
		local key = monitor_key(mon)
		if not mon.is_mirror and key ~= "eDP-1" and not (removed and mon.name == removed.name) then
			table.insert(keys, key)
		end
	end
	table.sort(keys, function(a, b)
		local ra, rb = priority_rank(a), priority_rank(b)
		if ra ~= rb then
			return ra < rb
		end
		return a < b
	end)

	local last = 0
	for idx, key in ipairs(keys) do
		local base = (idx - 1) * 5 + 1
		for i = 0, 4 do
			set_rule(base + i, key, i == 0)
		end
		last = base + 4
	end
	for id, cur in pairs(rules) do
		if id > last then
			cur.rule:set_enabled(false)
			rules[id] = nil
		end
	end
end

-- Monitors may not exist yet when the config runs at boot - each one fires
-- monitor.added as it comes up. Scan now (covers reloads) and on every change.
reassign()
hl.on("monitor.added", function()
	reassign()
end)
hl.on("monitor.removed", function(mon)
	reassign(mon)
end)
