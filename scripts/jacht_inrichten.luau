--!nonstrict
-- Yacht Interior 1.13: edit the interior of your yacht from above and keep it on every new hull.
-- Open it on the phone: Leonida Yachts > your yacht > Edit interior.
local UI = require("yl_lang").kit(require("ui_kit"))
local Core, Screen = require("jacht_inrichten_kern"), require("jacht_inrichten_scherm")
local Groups = require("jacht_inrichten_catalogus")
local N = vise.native.call
local function log(s) vise.log("[Yacht Interior] " .. s) end
local function time() return N("MISC::GET_GAME_TIMER", "->i32") / 1000 end
local saved = {}
do
	local ok, v = pcall(vise.storage.get, "interior")
	if ok and type(v) == "table" then for id in Core.levels do saved[id] = Core.clean(v[id]) end end
end
local function store()
	local ok, r = pcall(vise.storage.set, "interior", saved)
	if not ok or r == false then log("could not save: " .. tostring(r)) return false end
	return true
end
local E = { N = N, valid = vise.native.handle_valid, log = log }
local D = Core.new(E)
local Loose = require("jacht_los_kern").new({ N = N, valid = E.valid, log = log, D = D, levels = Core.levels, galley = Core.galley,
	load = function() return vise.storage.get("loose") end, save = function(t) pcall(vise.storage.set, "loose", t) end })
local ship, id, wanted, S, screen, cam, froze = nil, nil, nil, nil, nil, nil, false
local function exists(h) return h ~= nil and vise.native.handle_valid(h) and N("ENTITY::DOES_ENTITY_EXIST", "h->b", h) == true end
vise.events.on("jacht_tank_schip", function(d)
	if S or type(d) ~= "table" then return end
	local h = if type(d.schip) == "string" and #d.schip == 32 then (string.gsub(d.schip, "%x%x", function(b) return string.char(tonumber(b, 16)) end)) else nil
	if h ~= ship or d.id ~= id then
		ship, id = h, d.id
		D.take(h, if id then saved[id] else nil, id)
		Loose.take(h, id)
	end
end)
-- What this build of the game does not have is left out. 4 = number of the picture sheet, 3 = place on it.
local catalogue
local function furniture()
	if catalogue then return catalogue end
	catalogue = {}
	local missing = 0
	for n, g in Groups do
		local t = {}
		for k, p in g[3] do
			if N("STREAMING::IS_MODEL_VALID", "u64->b", p[1]) then table.insert(t, { p[1], p[2], k }) else missing += 1 end
		end
		if #t > 0 then table.insert(catalogue, { g[1], g[2], t, n }) end
	end
	log(#catalogue .. " furniture groups, " .. missing .. " pieces not in this game")
	return catalogue
end
-- The look controls work for a mouse and for the right stick.
local lookLR, lookUD = vise.joaat("INPUT_LOOK_LR"), vise.joaat("INPUT_LOOK_UD")
local hands = { vise.joaat("INPUT_ATTACK"), vise.joaat("INPUT_ATTACK2"), vise.joaat("INPUT_AIM"), vise.joaat("INPUT_MELEE_ATTACK_LIGHT"), vise.joaat("INPUT_MELEE_ATTACK_HEAVY") }
local function axis(c)
	N("PAD::ENABLE_CONTROL_ACTION", "i32,u32->", 0, c)
	local v = N("PAD::GET_CONTROL_UNBOUND_NORMAL", "i32,u32->f32", 0, c)
	if type(v) ~= "number" or v ~= v or math.abs(v) < 0.01 then v = N("PAD::GET_CONTROL_NORMAL", "i32,u32->f32", 0, c) end
	return if type(v) == "number" and v == v and math.abs(v) > 0.01 then math.clamp(v, -2, 2) else 0
end
local function mouse()
	for _, c in hands do N("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, c, false) end
	return axis(lookLR), axis(lookUD), vise.input.is_down("LMB") == true, vise.input.is_down("RMB") == true
end
-- yacht_life.luau lights the lamps and offers music and fishing where that furniture stands.
local Extra = require("yl_extra")
local kinds, nextTell = {}, 0
for _, g in Groups do
	for _, p in g[3] do
		kinds[p[1]] = if g[1] == "Lights" then "L" elseif g[1] == "Speakers" then "S" elseif p[2] == "Television" then "T" elseif p[2] == "Grill" then "G" elseif p[2] == "Bar" then "B" elseif p[2] == "DJ deck" or p[2] == "Vinyl records" then "M" elseif p[2] == "Fishing gear" then "F" else nil
	end
end
local beds = {}
for _, g in Groups do for _, p in g[3] do if string.find(p[2], " bed$") or p[2] == "Sun lounger" then beds[p[1]] = true end end end
-- "0xMODEL,height of the mattress,where the head goes,middle x,middle y,width;"
local function mattresses()
	local s, seen = "", {}
	for _, i in D.items do
		local q = D.shapes[i.m]
		if beds[i.m] and q and q.top and not seen[i.m] and exists(i.o) then
			seen[i.m] = true
			s ..= string.format("%s,%.2f,%d,%.2f,%.2f,%.2f;", N("ENTITY::GET_ENTITY_MODEL", "h->u64", i.o), q.top, q.head, (q.x1 + q.x2) / 2, (q.y1 + q.y2) / 2, if q.head > 1 then q.y2 - q.y1 else q.x2 - q.x1)
		end
	end
	return s
end
local function tell()
	local t, loud, screens = {}, {}, {}
	for _, i in D.items do
		if kinds[i.m] == "T" and i.own and not i.hidden and exists(i.o) then table.insert(screens, { m = N("ENTITY::GET_ENTITY_MODEL", "h->u64", i.o), x = i.x, y = i.y, z = i.z, h = i.h }) end
	end
	for _, i in D.items do if kinds[i.m] == "S" and not i.hidden and exists(i.o) then table.insert(loud, i.o) end end
	for _, i in D.items do if kinds[i.m] and kinds[i.m] ~= "T" and not i.hidden and not i.req then table.insert(t, { k = kinds[i.m], x = i.x, y = i.y, z = i.z }) end end
	vise.events.emit("jacht_meubels", { lijst = Extra.write(t) })
	vise.events.emit("jacht_apparaten", { luid = Extra.pack(loud), tv = Extra.writeScreens(screens), bed = mattresses() })
end
local function close()
	Screen.release(N, cam)
	if froze and exists(ship) then N("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ship, false) end
	S, screen, cam, froze = nil, nil, nil, false
	vise.events.emit("jacht_inrichten_status", { open = false })
	vise.events.emit("jacht_inrichten_klaar", {})
end
local function open(now)
	S = Core.editor(D, Core.levels[id], now)
	S.cx, S.cy = S.x, S.y
	local back = D.restore(now)
	if back > 0 then log(back .. " pieces the game took away put back") end
	if not N("ENTITY::_IS_ENTITY_FROZEN", "h->b", ship) then N("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ship, true) froze = true end
	vise.events.emit("jacht_inrichten_status", { open = true })
	screen = Screen.open(UI, { state = S, now = time, mouse = mouse, catalogue = furniture(), items = function() return D.items end, closed = function() return S == nil end,
		save = function()
			local before = saved[id]
			saved[id] = Core.clean(D.list())
			if store() then log("saved: " .. #(saved[id] or {}) .. " pieces") D.keep() close()
			else saved[id] = before S.asking = false screen.say("Could not save.") end
		end,
		discard = function() if S.dirty then D.load(saved[id]) end close() end,
		factory = function() saved[id] = nil store() D.load(nil) log("factory interior") close() end })
	log("editor open, " .. #D.items .. " pieces")
end
vise.events.on("jacht_inrichten_open", function() wanted = time() end)
local lastError, extra = nil, 0
vise.on_tick(function(dt)
	if not vise.native.available() then return end
	local ok, e = pcall(function()
		local now, p = time(), N("PLAYER::PLAYER_PED_ID", "->h")
		if not exists(p) or not exists(ship) then
			if S then close() end
			return
		end
		local a, b, c = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", p, true)
		local x, y, z = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", ship, true)
		local far = math.sqrt((a - x) ^ 2 + (b - y) ^ 2 + (c - z) ^ 2)
		if S and (far > 25 or N("ENTITY::IS_ENTITY_DEAD", "h->b", p) or N("PED::IS_PED_RAGDOLL", "h->b", p)) then
			-- Something happened to you: never keep the camera then.
			if S.dirty then D.load(saved[id]) end
			close()
		end
		if far < 60 then Loose.tick(now, S ~= nil) D.tick(now, S ~= nil) end
		if D.ready and now >= nextTell then nextTell = now + 3 tell() end
		if D.fresh then D.fresh = nil vise.events.emit("jacht_inrichten_klaar", {}) end
		if wanted and not S then
			if now - wanted > 10 then wanted = nil log("editor did not open")
			elseif not vise.gameui.phone.is_open() and now - wanted > 0.8 and D.ready and id and Core.levels[id] then wanted = nil open(now) end
		end
		if S then
			-- The camera follows smoothly.
			local k = math.min(1, (dt or 0.016) * 6)
			S.cx += (S.x - S.cx) * k
			S.cy += (S.y - S.cy) * k
			cam = Screen.camera(N, ship, S, cam)
		end
	end)
	if not ok and tostring(e) ~= lastError then
		lastError = tostring(e)
		log("error: " .. lastError)
		if S then pcall(close) end
	end
	if S then extra = 1.5 end
	if extra > 0 then
		extra -= dt or 0
		pcall(UI.tick, dt)
	end
end)
vise.on_unload(function(reason)
	if S then pcall(close) pcall(UI.close_all) end
	if reason ~= "shutdown" then pcall(Loose.stop) pcall(D.reset) end
end)
log("1.13 loaded")
