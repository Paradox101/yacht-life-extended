--!nonstrict
-- Yacht Refuel 3.9: refuel any boat near a pump, remember the tank of your yacht, warn when it runs low,
-- and put every boat pump you come across on the map.
-- Leonida Fuel does all of this too, for boats and aircraft. It sends a sign of life every 5 seconds; while that keeps coming
-- this script does nothing. When it stops, this script takes over with the same tank and the same pumps.
local Lang = require("yl_lang")
local RANGE = 35 -- metres from the middle of the yacht (the Dibnah itself is over 25 m long)
local BOAT_RANGE = 15 -- the same for small boats
local SECONDS = 15 -- for a completely empty tank
local FULL_PRICE = { dibnah = 500, calder = 350, yakuruna = 500 } -- dollars for an empty tank; you pay for the missing part
local UNIT_PRICE = 500 / 450 -- other boats: dollars per unit, the same as for the Dibnah
local YACHT_USE = 1 / 3 -- part of the normal fuel consumption that a yacht uses (1 = as the game does it)
local WARN = { 0.2, 0.1 }
local RESERVE = 0.1 -- a respawned yacht never comes back with less than this
-- Every search takes a place in a list of the game for each thing it sees (1850 places for all scripts together).
-- That list full = the game stops (crash in the city, 2026-12-29). So search wide only from a boat, on foot only by the water.
local DISCOVER, ON_FOOT = 35, 12 -- metres from the player
local GAP = 20 -- pumps closer together than this are one station; a harbour can have several docks with their own
local Core = require("jacht_tanken_kern")
local Fleet = require("yl_fleet")
local N, ui = vise.native.call, vise.gameui
local CONTEXT, LABEL = 0xD51B784F, 0x594C3A01 -- E, or D-pad right; our own text number
local kinds, pumps = {}, {}
for name, p in FULL_PRICE do kinds[vise.mm3_64(name)] = { full = p, yacht = true, range = RANGE } end
local function boat(m)
	if kinds[m] == nil then
		kinds[m] = if N("VEHICLE::IS_THIS_MODEL_A_BOAT", "u64->b", m) or N("VEHICLE::_IS_THIS_MODEL_A_JETSKI", "u64->b", m) then { range = BOAT_RANGE } else false
	end
	return kinds[m] or nil
end
local marina = { [vise.mm3_64("prop_am_marina_gaspump_01a")] = true }
for _, n in { "prop_am_marina_gaspump_01a", "prop_am_gaspump_01a", "prop_am_gaspump_247_01a", "prop_am_gaspump_ltd_01a", "prop_am_gaspump_ron_01a",
	"prop_am_gaspump_xero_01a", "prop_am_gaspump_vintage_01a", "prop_am_gaspump_vintage_02a" } do pumps[vise.mm3_64(n)] = true end
local Notice = require("yl_notice").new()
local function log(s) vise.log("[Yacht Refuel] " .. s) end
local function say(s) Notice.show(s) end

-- Bank account of the game, as Leonida Yachts uses it: returns the new balance, or nil.
local function bank(d)
	local ok, v = pcall(N, "VISE::_ADD_CASH", "u32,i64->i64", 0x545AA73A, d)
	if ok and type(v) == "number" and v >= 0 then return v end
	return nil
end
local function tank(h)
	local cap, level = buffer.create(16), buffer.create(16)
	N("VEHICLE::_GET_VEHICLE_PETROL_CAPACITY_AND_LEVEL", "h,buf,buf->", h, cap, level)
	return buffer.readf32(cap, 0), buffer.readf32(level, 0)
end

-- Prompt
local id, gen, shown
local function hide()
	if id and gen == ui.generation() and N("HUD::_UI_PROMPT_IS_VALID", "i32->b", id) then N("HUD::_UI_PROMPT_DELETE", "i32->", id) end
	if id then ui.text_clear(LABEL) end
	id, shown = nil, nil
end
local function prompt(text)
	if not text then hide() return false end
	if id and (text ~= shown or gen ~= ui.generation() or not N("HUD::_UI_PROMPT_IS_VALID", "i32->b", id)) then hide() end
	if id then return N("HUD::_UI_PROMPT_IS_JUST_PRESSED", "i32->b", id) == true end
	if not ui.text_set(LABEL, Lang.t(text)) then return false end
	local j = N("HUD::_UI_PROMPT_REGISTER_BEGIN", "->i32")
	if not j or j == 0 then ui.text_clear(LABEL) return false end
	id, gen, shown = j, ui.generation(), text
	N("HUD::_UI_PROMPT_SET_TYPE", "i32,i32->", j, 7)
	N("HUD::_UI_PROMPT_SET_TYPE", "i32,i32->", j, 17)
	N("HUD::_UI_PROMPT_SET_CONTROL_ACTION", "i32,u32->i32", j, CONTEXT)
	N("HUD::_UI_PROMPT_SET_STANDARD_MODE", "i32,i32->", j, 0)
	N("HUD::UI_PROMPT_SET_TEXT", "i32,i32->", j, LABEL)
	N("HUD::_UI_PROMPT_END_REGISTRATION", "i32->", j)
	return false
end

-- Map
local MAP_STYLE = 0xC277C3A0 -- blip_style_activity: only shows when zoomed in (the gas station style stayed hidden, seen in game)
local stations = {}
do
	local ok, v = pcall(vise.storage.get, "stations")
	if ok and type(v) == "table" then
		for _, s in v do if type(s) == "table" and type(s.x) == "number" and type(s.y) == "number" then Core.add(stations, s, GAP) end end
	end
	Core.add(stations, { x = 1369.2, y = -142.3 }, GAP) -- Vice Beach Marina
end
local blips, sprite, style, label, drawn = {}, nil, nil, nil, false
local function icon()
	drawn = true
	local map = ui.map
	if not map or not map.sprite_add then return end
	local pix = {}
	for y = 0, 31 do
		for x = 0, 31 do
			local body = x >= 9 and x <= 18 and y >= 7 and y <= 23 and not (x >= 11 and x <= 16 and y >= 9 and y <= 13)
			local base = x >= 7 and x <= 20 and y >= 24 and y <= 25
			local hose = (x >= 22 and x <= 23 and y >= 11 and y <= 21) or (y >= 20 and y <= 21 and x >= 19 and x <= 23) or (x >= 20 and x <= 22 and y >= 9 and y <= 10)
			table.insert(pix, if body or base or hose then string.char(255, 255, 255, 255) else string.char(196, 84, 28, 255))
		end
	end
	local s = map.sprite_add("jt_pump_icon", { rgba = table.concat(pix), width = 32, height = 32, shape = "rounded", rim = 7, rim_color = 0xFFFFFF, fit = "cover" })
	if type(s) == "number" and s ~= 0 then
		sprite = s
		-- The parent style decides at which zoom level the icon shows, and its map filter.
		local t, why = map.style_add("jt_pump", { parent = MAP_STYLE, sprite = s, sprite_color = 0xFFFFFF })
		if type(t) == "number" and t ~= 0 then style = t else log("map style failed: " .. tostring(why)) end
	end
end
local function mark()
	if not drawn then pcall(icon) end
	label = label or ui.text_key(Lang.t("Boat Fuel"))
	for i, s in stations do
		if not blips[i] or not N("MAP::DOES_BLIP_EXIST", "i32->b", blips[i]) then
			local b = N("MAP::BLIP_ADD_FOR_COORDS", "u32,v3->i32", style or MAP_STYLE, s.x, s.y, 1)
			blips[i] = if b and b ~= 0 then b else nil
			if blips[i] and label then N("MAP::_BLIP_SET_TEXT_BY_HASH", "i32,u32->", b, label) end
			if blips[i] then log(string.format("on the map: %.0f, %.0f", s.x, s.y)) end
		end
	end
end
local function found(q)
	if not Core.add(stations, q, GAP) then return end
	local ok, e = pcall(vise.storage.set, "stations", stations)
	if not ok then log("could not save the station: " .. tostring(e)) end
	log(string.format("new station: %.1f, %.1f", q.x, q.y))
	mark()
	say("Boat fuel station added to your map.")
end

local E = { N = N, valid = vise.native.handle_valid, boat = boat, unit = UNIT_PRICE, bank = bank, tank = tank, pumps = pumps, 
	seconds = SECONDS, prompt = prompt, say = say, log = log, found = found,
	save = function(t) local ok, e = pcall(vise.storage.set, "fuel", t) if not ok then log("could not save the tank: " .. tostring(e)) end end }
local S = Core.new(E)
local lastError, nextScan, nextMark, nextFuel, nextSave = nil, 0, 0, 0, 0
local save = Core.saver(E, YACHT_USE)
local fuel = {}
do
	local ok, v = pcall(vise.storage.get, "fuel")
	if ok and type(v) == "table" then for k, f in v do if type(k) == "string" and type(f) == "number" and f >= 0 and f <= 1 then fuel[k] = f end end end
end
local keep, warn, own = Core.keeper(E, fuel, RESERVE), Core.warner(WARN), nil
-- yacht_life.luau answers with the hull it is using; without that answer only the memory is off.
vise.events.on("jacht_tank_schip", function(d) if type(d) == "table" and type(d.boten) == "table" then own = d end end)
local function handle(hex)
	if type(hex) ~= "string" or hex == "" then return nil end
	return (string.gsub(hex, "%x%x", function(b) return string.char(tonumber(b, 16)) end))
end
-- The player's own yacht while a hired captain has the helm.
local mine
local function crewed(p)
	if not mine or not E.valid(mine) or not N("ENTITY::DOES_ENTITY_EXIST", "h->b", mine) then return nil end
	local d = N("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", mine, -1)
	return if d and d ~= p and E.valid(d) then mine else nil
end
local mode = "wait" -- wait, on (this script refuels) or off (Leonida Fuel does)
-- jacht_modshop.luau: no refuel button while its menu is open.
-- yacht_life.luau: the captain lies at the pump and may fill the tank.
vise.events.on("jacht_tank_vul", function(d)
	local h = type(d) == "table" and handle(d.schip)
	if mode == "on" and h and E.valid(h) then S.fill(h, N("MISC::GET_GAME_TIMER", "->i32") / 1000) end
end)
local shop = false
vise.events.on("jacht_modshop_open", function(d)
	shop = type(d) == "table" and d.open == true
	if shop then pcall(S.stop, "mod shop opened") pcall(hide) end
end)
-- Leonida Fuel or this script: exactly one of them does the refueling.
local SILENCE = 12 -- seconds without a sign of life before this script takes over; after loading it waits 6
local quiet, clock = SILENCE - 6, nil
local function unmark()
	for i, b in table.clone(blips) do local buf = buffer.create(4) buffer.writei32(buf, 0, b) pcall(N, "MAP::REMOVE_BLIP", "buf->", buf) blips[i] = nil end
end
local function put(k, v) local ok, e = pcall(vise.storage.set, k, v) if not ok then log("could not save " .. k .. ": " .. tostring(e)) end end
vise.events.on("leonida_fuel", function(d)
	if type(d) ~= "table" then return end
	-- Stopped: take over soon, but leave time for a reload.
	if d.aan ~= true then if mode == "off" then quiet = math.max(quiet, SILENCE - 3) end return end
	quiet = 0
	local hand = false
	if mode ~= "off" then
		if mode == "on" then pcall(S.stop, "Leonida Fuel took over") end
		mode = "off"
		pcall(hide) pcall(Notice.clear) pcall(unmark)
		log("Leonida Fuel is running: refueling is left to that mod")
		local ok, was = pcall(vise.storage.get, "active")
		hand = ok and was == true
	end
	if hand then
		-- This script did the refueling last, so its numbers are the newest.
		put("active", false)
		vise.events.emit("jacht_tank_over", { fuel = table.clone(fuel), stations = table.clone(stations) })
		return
	end
	if type(d.fuel) == "table" then
		local changed = false
		for k in table.clone(fuel) do if d.fuel[k] == nil then fuel[k] = nil changed = true end end
		for k, f in d.fuel do
			if type(k) == "string" and type(f) == "number" and f >= 0 and f <= 1 and (not fuel[k] or math.abs(fuel[k] - f) >= 0.005) then fuel[k] = f changed = true end
		end
		if changed then put("fuel", fuel) end
	end
	if type(d.stations) == "table" then
		local changed = false
		for _, s in d.stations do if type(s) == "table" and type(s.x) == "number" and type(s.y) == "number" and Core.add(stations, s, GAP) then changed = true end end
		if changed then put("stations", stations) end
	end
end)
-- Counts only time in which the game runs, so a pause or a loading screen is no silence. Returns true when this script is in charge.
local function mine_to_do()
	local t = vise.perf.now_ms() / 1000
	quiet += math.clamp(t - (clock or t), 0, 0.25)
	clock = t
	if mode ~= "on" and quiet >= SILENCE then
		log(if mode == "off" then "Leonida Fuel stopped: this script refuels again" else "Leonida Fuel is not running: this script does the refueling")
		mode, own, nextMark = "on", nil, 0
		put("active", true)
	end
	return mode == "on"
end
local sweep = 0
local function guard(f)
	local ok, e = pcall(f)
	if not ok and tostring(e) ~= lastError then lastError = tostring(e) pcall(hide) log("error: " .. lastError) end
end
vise.on_tick(function()
	if not vise.native.available() then return end
	if not mine_to_do() then return end
	local p, now
	guard(function()
		p, now = N("PLAYER::PLAYER_PED_ID", "->h"), N("MISC::GET_GAME_TIMER", "->i32") / 1000
		if not shop then S.tick(p, now) end
	end)
	if not p or not now or not vise.native.handle_valid(p) then return end
	if now >= nextScan or nextScan - now > 10 then
		nextScan = now + 3
		guard(function()
			local x, y, z = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", p, true)
			local function known(a, b) local d = Core.nearest(stations, a, b) return d ~= nil and d < GAP end
			local q
			if S.helm(p) or crewed(p) then
				q = Core.find(E, x, y, z, DISCOVER, marina, known)
				if not q then q, sweep = Core.sweep(E, x, y, z, DISCOVER, marina, sweep, 3, known) end
			elseif not N("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false) and Core.shore(Fleet.water, Fleet.ground, x, y) then
				q = Core.find(E, x, y, z, ON_FOOT, marina, known)
			end
			if q then found(q) end
		end)
	end
	if now >= nextSave or nextSave - now > 10 then
		nextSave = now + 1
		guard(function()
			local h, kind = S.helm(p)
			if not h then h, kind = crewed(p), { yacht = true } end
			save(if h and kind.yacht then h else nil, S.busy())
		end)
	end
	if now >= nextFuel or nextFuel - now > 10 then
		nextFuel = now + 3
		guard(function()
			if own then
				local owned = {}
				for _, k in own.boten do owned[k] = true end
				mine = handle(own.schip)
				keep(own.id, mine, owned, now)
			end
			own = nil
			-- For the captain: how much is left, and where the nearest pump is.
			if mine and E.valid(mine) and N("ENTITY::DOES_ENTITY_EXIST", "h->b", mine) then
				local cap, level = tank(mine)
				local x, y = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", mine, true)
				local s = Core.closest(stations, x, y)
				vise.events.emit("jacht_tank_stand", { deel = if cap > 0 and level >= 0 and level <= cap * 1.01 then level / cap else -1, x = s and s.x or 0, y = s and s.y or 0, pomp = s ~= nil })
			end
			vise.events.emit("jacht_tank_vraag", { vraag = true })
			local h = S.helm(p) or crewed(p)
			if not h then return end
			local cap, level = tank(h)
			if cap <= 0 or level < 0 or level > cap * 1.01 then return end
			local hit = warn(h, level / cap)
			if hit then
				local x, y = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
				local d = Core.nearest(stations, x, y)
				say(string.format("%s: %d%%.%s", if h ~= S.helm(p) then (if hit <= 0.1 then "Captain: we are almost out of fuel" else "Captain: fuel is getting low. Shall I find a pump") elseif hit <= 0.1 then "Fuel almost empty" else "Low fuel", math.floor(level / cap * 100),
					if d then (if d < 1000 then string.format(" Nearest known station: %.0f m.", d) else string.format(" Nearest known station: %.1f km.", d / 1000)) else ""))
				log(string.format("low fuel warning at %.0f%%", level / cap * 100))
			end
		end)
	end
	if now >= nextMark or nextMark - now > 20 then nextMark = now + 10 guard(mark) end
end)
vise.on_unload(function()
	pcall(S.stop, "script reloaded")
	pcall(hide)
	unmark()
	if label then pcall(ui.text_key_release, label) end
	if style then pcall(ui.map.style_remove, style) end
	if sprite then pcall(ui.map.sprite_remove, sprite) end
end)
log("3.9 loaded")
