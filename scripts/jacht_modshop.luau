--!nonstrict
-- Yacht Mod Shop 1.5: change the look of your yacht at a boat pump, and keep that look when Leonida Yachts spawns a new hull.
local RANGE = 35 -- metres from the middle of the yacht to the pump
local SLOW = 0.012 -- seconds; a memory step that takes longer three times switches the memory off
local UI = require("yl_lang").kit(require("ui_kit"))
local Core, Data = require("jacht_modshop_kern"), require("jacht_modshop_data")
local Screen, Tank = require("jacht_modshop_scherm"), require("jacht_tanken_kern")
local N = vise.native.call
local YACHTS = { [vise.mm3_64("dibnah")] = "dibnah", [vise.mm3_64("calder")] = "calder", [vise.mm3_64("yakuruna")] = "yakuruna" }
local pumps = { [vise.mm3_64("prop_am_marina_gaspump_01a")] = true }
local VISIBLE = { [0x805D8F10] = true, [0xA008B82C] = true, [0x8ECA95B0] = true, [0xA6C3459D] = true } -- wrap, tint: may also be none
local clock = vise.time.clock
local function log(s) vise.log("[Yacht Mod Shop] " .. s) end
local function time() return N("MISC::GET_GAME_TIMER", "->i32") / 1000 end
local function bank(d)
	local ok, v = pcall(N, "VISE::_ADD_CASH", "u32,i64->i64", 0x545AA73A, d)
	if ok and type(v) == "number" and v >= 0 then return v end
	return nil
end

-- Arrow down, or D-pad down. Own hint: the game showed no button for this key at the helm.
local wasDown, showing = true, false
local function key()
	local ok, d = pcall(function() return vise.input.is_down("DOWN") or vise.input.pad_is_down("DPAD_DOWN") end)
	d = ok and d == true
	local hit = d and not wasDown
	wasDown = d
	return hit
end
local function hide() showing, wasDown = false, true end
-- Which device was used last, for the icon.
local pad = false
local function device()
	local I = vise.input
	for _, k in { "W", "A", "S", "D", "E", "R", "SPACE", "UP", "DOWN", "LEFT", "RIGHT" } do if I.is_down(k) then pad = false return end end
	for _, a in { "LX", "LY", "RX", "RY" } do if math.abs(I.pad_axis(a) or 0) > 0.4 then pad = true return end end
	for _, b in { "A", "B", "X", "Y", "DPAD_UP", "DPAD_DOWN", "DPAD_LEFT", "DPAD_RIGHT" } do if I.pad_is_down(b) then pad = true return end end
end
UI.hud(function()
	if not showing or UI.busy() then return end
	pcall(device)
	Screen.hint(UI, pad)
end)

local E = { N = N, valid = vise.native.handle_valid, bank = bank, log = log, pumps = pumps, found = function() end,
	boat = function(m) return if YACHTS[m] then { yacht = true, range = RANGE } else nil end,
	save = function() end }
local helm = Tank.new(E).helm

-- Every yacht has its own look.
local looks = {}
local function memory(id)
	if looks[id] then return looks[id] end
	local name = if id == "dibnah" then "look" else "look_" .. id
	local saved = {}
	local ok, v = pcall(vise.storage.get, name)
	if ok and type(v) == "table" then for k, i in v do if type(k) == "string" and type(i) == "number" then saved[k] = i end end end
	local e = table.clone(E)
	e.save = function(t) local fine, why = pcall(vise.storage.set, name, t) if not fine then log("could not save the look: " .. tostring(why)) end end
	e.log = function(s) log(id .. ": " .. s) end
	looks[id] = Core.look(e, Data.look, VISIBLE, saved)
	return looks[id]
end
local L, own = memory("dibnah"), nil
local function handle(hex)
	if type(hex) ~= "string" or hex == "" then return nil end
	return (string.gsub(hex, "%x%x", function(b) return string.char(tonumber(b, 16)) end))
end
-- yacht_life.luau answers the question that jacht_tanken.luau asks every 3 seconds.
local heard = false
vise.events.on("jacht_tank_schip", function(d) heard = true 
	local id = type(d) == "table" and d.id or nil
	local mine = id == "dibnah" or id == "calder" or id == "yakuruna"
	local was = L
	if mine then L = memory(id) end
	if L ~= was then was.tick(nil, 0) end
	own = if mine then handle(d.schip) else nil
end)

local S, screen, cash = nil, nil, nil
local function done()
	S, screen = nil, nil
	vise.events.emit("jacht_modshop_open", { open = false })
end
local function open(h, now)
	hide()
	S, cash = Core.shop(E, h, Core.fitting(E, h, Data.categories, VISIBLE)), bank(0)
	vise.events.emit("jacht_modshop_open", { open = true })
	local id = YACHTS[N("ENTITY::GET_ENTITY_MODEL", "h->u64", h)]
	screen = Screen.open(UI, { shop = S, name = if id == "calder" then "CB69" elseif id == "yakuruna" then "Yakuruna" else "Dibnah", now = time, bank = function() return cash end, closed = function() return S == nil or S.done end,
		leave = function() S.close(time()) end,
		buy = function()
			local ok, r = S.buy(time())
			cash = bank(0)
			if ok then L.bought() screen.say("Paid $" .. r .. ". Looking good!") else screen.say(r) end
		end })
	log("opened")
end

local state
local lastError, nextScan, pump, near, slow, off, extra = nil, 0, nil, false, 0, false, 0
local function guard(f)
	local ok, e = pcall(f)
	if not ok and tostring(e) ~= lastError then lastError = tostring(e) log("error: " .. lastError) end
	return ok
end
vise.on_tick(function(dt)
	if not vise.native.available() then return end
	guard(function()
		local p, now = N("PLAYER::PLAYER_PED_ID", "->h"), time()
		if not p or not E.valid(p) then return end
		local h = helm(p)
		if h and (N("ENTITY::GET_ENTITY_SPEED", "h->f32", h) > 0.85 or not N("VEHICLE::IS_BOAT_ANCHORED", "h->b", h)) then h = nil end
		if S then
			if (h ~= S.h) and not S.closing then S.close(now) end
			S.tick(now)
			if S.done then done() end
		else
			if not h then near, nextScan = false, 0
			elseif now >= nextScan or nextScan - now > 10 then
				nextScan = now + 1.5
				local x, y, z = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
				pump = Tank.find(E, x, y, z, RANGE, pumps) or pump -- the list sometimes skips one; a pump does not move
				near = pump ~= nil and math.sqrt((pump.x - x) ^ 2 + (pump.y - y) ^ 2) <= RANGE + 2
			end
			-- Not before the look of this hull is back, otherwise "Current" would be the random factory colour.
			if heard and near and h and (L.ready or off or h ~= own) then
				showing = true
				if key() then open(h, now) end
			else hide() end
			local why = if not h then "not docked at the helm" elseif not near then "no pump in range" elseif not heard then "no answer from Leonida Yachts"
				elseif not (L.ready or off or h ~= own) then "waiting for the look" else "ready"
			if why ~= state then state = why log(why) end
		end
		if not off then
			local t = clock()
			L.tick(own, now, S ~= nil)
			local took = clock() - t
			if took > SLOW then
				slow += 1
				log(string.format("memory step took %.1f ms", took * 1000))
				if slow >= 3 then off = true log("memory switched off: too slow") end
			end
		end
	end)
	if S or showing then extra = 1.5 end
	if extra > 0 then
		extra -= dt or 0
		pcall(UI.tick, dt)
	end
end)
vise.on_unload(function()
	if S then pcall(S.abort) pcall(UI.close_all) pcall(done) end
	pcall(hide)
end)
log("1.5 loaded")
