--!nonstrict
-- Loose things aboard (cushions above all). The game lays them on its own furniture without fixing them, so
-- they slide off under way, and drop when that furniture is moved or hidden. Here everything loose is fixed to the
-- hull where it lies, goes along with the furniture it lies on, and a cushion found on the floor goes back on a seat.
local L = {}
local TAU = 2 * math.pi
L.cushions = {}
for _, m in { "0x500BCC19E5D5DD0A", "0x5AD98802AE77BC8A", "0x0C641D28302F899A", "0x358C96D03931BE47", "0xFE4D384F11329DEB",
	"0x6D26603A51A36886", "0xDB7D4A03DE0A4F65", "0x91735A85F65EA26A", "0xDF0BFA4F39A22836", "0x7514EA8DE6090EB7" } do L.cushions[m] = true end
local SPOTS = { { 0, -8, 2.5 }, { 0, -4, 2.5 }, { 0, 0, 2.5 }, { 0, 5, 2.8 }, { 0, -4, 4.4 } }
local MAX = 60
-- E: N, valid, log, load, save, D (the interior), levels
function L.new(E)
	local N, D = E.N, E.D
	local S = { items = {} }
	local hull, floors, spot, look, looks = nil, {}, 0, 0, {}
	local store = E.load()
	if type(store) ~= "table" then store = {} end
	local homes = if store.v == 2 and type(store.homes) == "table" then store.homes else {}
	local id
	local function ok(o) return type(o) == "string" and E.valid(o) and N("ENTITY::DOES_ENTITY_EXIST", "h->b", o) == true end
	local function hex(h) return (string.gsub(h, ".", function(q) return string.format("%02X", string.byte(q)) end)) end
	local function write()
		local objs = {}
		for o in S.items do table.insert(objs, hex(o)) end
		-- Kept here as well: the same yacht can be announced twice.
		store = { v = 2, homes = homes, hull = hull and hex(hull), objs = objs }
		E.save(store)
	end
	local function where(o)
		local x, y, z = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", o, true)
		local u, v, w = N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", hull, x, y, z)
		return u, v, w, (N("ENTITY::GET_ENTITY_HEADING", "h->f32", o) - N("ENTITY::GET_ENTITY_HEADING", "h->f32", hull)) % TAU
	end
	-- What is under this point of the yacht: height, and the thing itself. skip: do not see this one.
	local function under(u, v, top, bottom, skip)
		local x, y, a = N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", hull, u, v, top)
		local _, _, b = N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", hull, u, v, bottom)
		local hit, point, normal, entity = buffer.create(32), buffer.create(32), buffer.create(32), buffer.create(32)
		local ray = N("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", x, y, a, x, y, b, -1, skip, 4)
		if N("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", ray, hit, point, normal, entity, false) ~= 2 or buffer.readi32(hit, 0) == 0 then return nil end
		return top - (a - buffer.readf32(point, 8)), buffer.readstring(entity, 0, 16)
	end
	local function onFloor(h) for _, f in floors do if math.abs(h - f) < 0.12 then return true end end return false end
	local function fix(o, q)
		N("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", o, hull, -1, q[1], q[2], q[3], q[5], q[6], q[4], false, false, false, false, 2)
	end
	local function show(r, on)
		if r.hidden == not on then return end
		r.hidden = not on
		N("ENTITY::SET_ENTITY_VISIBLE", "h,b->", r.o, on)
	end
	local function free(q)
		for _, r in S.items do
			if not r.hidden and r.at and math.abs(r.at[3] - q[3]) < 0.4 and (r.at[1] - q[1]) ^ 2 + (r.at[2] - q[2]) ^ 2 < 0.12 then return false end
		end
		return true
	end
	-- A place for a cushion without one: where this one lay before, or else on a sofa or a bed.
	local function seat(r)
		for _, q in homes[id] and homes[id][r.m] or {} do
			local h = under(q[1], q[2], q[3] + 0.3, q[3] - 0.45, r.o)
			if h and not onFloor(h) and free(q) then return table.clone(q) end
		end
		local best, near
		for _, i in D.items do
			if i.hidden or i.req or i.hang or not ok(i.o) then continue end
			local s = D.shapes[i.m]
			for _, side in { 0, 0.45, -0.45 } do
				local a, b = if s and s.at then s.at[1] else 0, if s and s.at then s.at[2] else 0
				local wide = s and s.x1 and s.x2 - s.x1 > 1
				if side ~= 0 and not wide then continue end
				a += side
				local u, v = i.x + a * math.cos(i.h) - b * math.sin(i.h), i.y + a * math.sin(i.h) + b * math.cos(i.h)
				local d = (u - r.x) ^ 2 + (v - r.y) ^ 2
				if (near and d >= near) or math.abs(i.z - r.z) > 1.2 then continue end
				local h, e = under(u, v, i.z + 1.2, i.z - 0.1, r.o)
				if h and e == i.o and h - i.z > 0.25 and h - i.z < 0.75 then
					local q = { u, v, h + 0.08, r.h, 0, 0 }
					if free(q) then best, near = q, d end
				end
			end
		end
		return best
	end
	local function lay(r, q)
		r.at = q
		show(r, true)
		fix(r.o, q)
	end
	local function piece(o) for _, i in D.items do if i.o == o then return i end end return nil end
	local function take(o)
		local u, v, w, h = where(o)
		if math.abs(u) > 3.2 or math.abs(v) > 13 or w < 0 or w > 6.5 then return end
		local last = looks[o]
		looks[o] = { u, v, w }
		local model = string.format("0x%s", tostring(N("ENTITY::GET_ENTITY_MODEL", "h->u64", o)):upper():gsub("^0X", ""))
		local soft = L.cushions[model] == true
		-- Still on the move: somebody dropped or threw it. A cushion under way is caught at once.
		if not soft and not (last and math.abs(last[1] - u) + math.abs(last[2] - v) + math.abs(last[3] - w) < 0.06) then return end
		local height, on = under(u, v, w + 0.05, w - 1.3, o)
		-- Only what lies on the yacht: not something of the quay beside it.
		if not height or not (on == hull or ok(on) and N("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", on, hull)) then return end
		-- All three from one reading: for something that leans, the separate heading can be another one.
		local a, b, yaw = N("ENTITY::GET_ENTITY_ROTATION", "h,i32->v3", o, 2)
		if type(yaw) == "number" then h = (yaw - N("ENTITY::GET_ENTITY_HEADING", "h->f32", hull)) % TAU end
		local r = { o = o, m = model, x = u, y = v, z = w, h = h }
		local q = { u, v, w, h, a or 0, b or 0 }
		S.items[o], D.loose[o] = r, true
		looks[o] = nil
		local down = on == hull and onFloor(height)
		if soft and down then
			r.lost = true
			E.log(string.format("loose: cushion %s on the floor at %.1f %.1f", model, u, v))
		else
			lay(r, q)
			if on ~= hull then
				local x, y, z, d = where(on)
				r.on, r.base, r.rest = on, { x, y, z, d }, q
			end
			if soft then
				homes[id] = homes[id] or {}
				local list = homes[id][model] or {}
				homes[id][model] = list
				local known = false
				for _, p in list do if (p[1] - u) ^ 2 + (p[2] - v) ^ 2 < 0.04 then known = true break end end
				if not known and #list < 8 then table.insert(list, q) end
			end
			E.log(string.format("loose: %s fixed at %.1f %.1f %.1f%s", model, u, v, w, if on ~= hull then ", on furniture" else ""))
		end
		return true
	end
	-- Once per hull: what stands in the galley, also what cannot be seen. For finding out what is missing there.
	local told
	-- And the glass of the yacht: the hob may be part of that.
	local function glass()
		local s = ""
		for n = 0, 11 do s ..= if N("VEHICLE::IS_VEHICLE_WINDOW_INTACT", "h,i32->b", hull, n) then "1" else "0" end
		E.log(string.format("glass: whole %s, all %s, tint %s", s, tostring(N("VEHICLE::ARE_ALL_VEHICLE_WINDOWS_INTACT", "h->b", hull)), tostring(N("VEHICLE::_GET_VEHICLE_WINDOW_TINT", "h->i32", hull))))
	end
	local function tell(o)
		local g = E.galley and E.galley[id]
		if not g then return end
		local u, v, w = where(o)
		if u < g[1] - 0.3 or u > g[2] + 0.3 or v < g[3] - 0.8 or v > g[4] + 0.5 or w < 1 or w > 3.2 then return end
		if told[o] then return end
		told[o] = true
		-- The game keeps giving these pieces a new handle: report the same thing in the same place once.
		local mark = string.format("%s %.0f %.0f %.0f", tostring(N("ENTITY::GET_ENTITY_MODEL", "h->u64", o)), u, v, w)
		if told[mark] then return end
		told[mark] = true
		E.log(string.format("galley: %s at %.2f %.2f %.2f%s%s%s", tostring(N("ENTITY::GET_ENTITY_MODEL", "h->u64", o)), u, v, w, if N("ENTITY::IS_ENTITY_VISIBLE", "h->b", o) then "" else ", invisible",
			if N("ENTITY::IS_ENTITY_ATTACHED", "h->b", o) then "" else ", loose", if N("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", o) then ", of a script" else ""))
	end
	local function scan()
		spot = spot % #SPOTS + 1
		local c = SPOTS[spot]
		local x, y, z = N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", hull, c[1], c[2], c[3])
		local set = N("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
		if not N("ITEMSETS::IS_ITEMSET_VALID", "i32->b", set) then return end
		local new, count = false, 0
		for _ in S.items do count += 1 end
		local good, why = pcall(function()
			N("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, 3.6, set, 3)
			for i = 0, N("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set) - 1 do
				local o = N("MISC::_GET_OBJECT_FROM_INDEXED_ITEM", "i32->h", N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, set))
				if ok(o) then tell(o) end
				if count < MAX and ok(o) and not S.items[o] and not N("ENTITY::IS_ENTITY_ATTACHED", "h->b", o)
					and not N("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", o) and N("ENTITY::IS_ENTITY_VISIBLE", "h->b", o) and take(o) then new = true count += 1 end
			end
		end)
		N("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
		if new then write() end
		if not good then error(why) end
	end
	-- The furniture under it was moved, hidden or shown again: go along.
	local function follow(r)
		local i = r.on and piece(r.on)
		if not i then return end
		local mark = string.format("%s %.2f %.2f %.2f %.2f", tostring(i.hidden == true), i.x, i.y, i.z, i.h)
		if mark == r.mark then return end
		r.mark = mark
		if i.hidden then
			show(r, false)
			if r.at then r.at = nil end
			if L.cushions[r.m] then r.lost = true end
			return
		end
		r.lost = nil
		local b, q = r.base, r.rest
		local t = i.h - b[4]
		local dx, dy = q[1] - b[1], q[2] - b[2]
		lay(r, { i.x + dx * math.cos(t) - dy * math.sin(t), i.y + dx * math.sin(t) + dy * math.cos(t), i.z + q[3] - b[3], (q[4] + t) % TAU, q[5], q[6] })
	end
	function S.take(h, which)
		for o in S.items do D.loose[o] = nil end
		S.items, looks, look, told = {}, {}, 0, {}
		hull, id, floors = h, which, {}
		if not h then return end
		for _, l in E.levels[which] or {} do table.insert(floors, l[2]) end
		-- After a reload: these were fixed before, they are not furniture.
		if store.hull == hex(h) then
			for _, s in store.objs or {} do
				local o = (string.gsub(s, "%x%x", function(q) return string.char(tonumber(q, 16)) end))
				if ok(o) then S.items[o] = { o = o, m = "", old = true } D.loose[o] = true end
			end
		end
	end
	function S.tick(now, editing)
		if not hull or not ok(hull) then return end
		for o, r in S.items do
			if not ok(o) then S.items[o], D.loose[o] = nil, nil
			else follow(r) end
		end
		if editing or now < look then return end
		look = now + (if D.ready then 1 else 0.3)
		if D.ready and not told.glass then told.glass = true glass() end
		if D.ready then
			for _, r in S.items do
				if r.lost and (r.tries or 0) < 4 then
					r.tries = (r.tries or 0) + 1
					local q = seat(r)
					if q then
						r.lost = nil
						lay(r, q)
						E.log(string.format("loose: cushion put at %.1f %.1f %.1f", q[1], q[2], q[3]))
					elseif r.tries == 4 then
						show(r, false)
						fix(r.o, { r.x, r.y, r.z, r.h, 0, 0 })
						E.log("loose: no seat for a cushion, put away")
					end
					break
				end
			end
		end
		scan()
	end
	function S.stop() for o, r in S.items do if r.hidden and ok(o) then show(r, true) end end end
	return S
end
return L
