--!nonstrict
-- Keeps the interior of the yacht. The game furnishes every new hull differently, with loose objects attached to it.
-- Measured in game (2026-12-29): attaching an object again moves it exactly, a copy of the same model stands exactly
-- where it is put, and switching off the collision of a factory object with SET_ENTITY_COLLISION lets it fall off the
-- yacht for good. So factory furniture is only moved or hidden, never deleted and never loosened.
local K = {}
local TAU = 2 * math.pi
K.levels = {
	dibnah = { { "Saloon and stern", 1.39, 0, -5 }, { "Bow", 2.2, 0, 7 }, { "Upper deck", 3.8, 0, -5 } },
	yakuruna = { { "Saloon", 2.08, 0, -3 }, { "Aft deck", 2.08, 0, -7 }, { "Upper deck", 4.37, 0, -5 } },
	calder = { { "Lower deck", 0.33, 0, -5 }, { "Saloon", 1.0, 0, 0 }, { "Upper deck", 3.15, 0, -2 } },
}
local MAX = 150
-- The sink in the front counter of the Dibnah: without it you look through the counter at the water. Versions up to 1.12
-- put it out of sight, and it stays that way when only the scripts are loaded again. So it is shown wherever it is found.
K.sink = { m = "0xB709221DAC1B9B2C", x = -1.28, y = 2.39, z = 2.69 }
-- The counter of the galley. What the yard built in there (the hob, for one) covers an opening: never put it out of sight.
K.galley = { dibnah = { -1.9, 1.45, 0.1, 2.75, 1.6, 3 }, calder = { -2.4, -0.4, -1.4, -0.4, 0.9, 1.5 }, yakuruna = { 1.05, 2.1, -1.6, -0.4, 2.6, 3.6 } }
local function num(v, l) return type(v) == "number" and v == v and math.abs(v) <= l end
function K.clean(raw)
	if type(raw) ~= "table" then return nil end
	local t = {}
	for _, i in ipairs(raw) do
		if type(i) == "table" and type(i.m) == "string" and string.match(i.m, "^0x%x+$") and num(i.x, 8) and num(i.y, 20) and num(i.z, 12) and num(i.h, 7) and #t < MAX then
			table.insert(t, { m = i.m, x = i.x, y = i.y, z = i.z, h = i.h })
		end
	end
	return if #t > 0 then t else nil
end
-- E: N, valid, log
function K.new(E)
	local N, D = E.N, { items = {}, lost = {}, hull = nil, ready = false, way = 1, loose = {} }
	local plan, seen, nextScan, count, calm = nil, {}, 0, -1, 0
	local told = {} -- factory pieces already reported for this hull
	local function ok(o) return o ~= nil and E.valid(o) and N("ENTITY::DOES_ENTITY_EXIST", "h->b", o) == true end
	local function where(o)
		local x, y, z = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", o, true)
		local u, v, w = N("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", D.hull, x, y, z)
		return u, v, w, (N("ENTITY::GET_ENTITY_HEADING", "h->f32", o) - N("ENTITY::GET_ENTITY_HEADING", "h->f32", D.hull)) % TAU
	end
	-- Ways to fix a piece to the hull so that it also stops you. Which one the game honours is found by trying, on
	-- copies only: a ray has to hit the piece where it hit before it was attached. flags: the four of the attach call.
	local WAYS = { { false, false, true, false }, { false, false, true, false, init = true }, { true, false, true, false, off = true }, { false, true, true, false }, { true, true, true, false, init = true } }
	local function fix(o, x, y, z, h, loose, way)
		local w = WAYS[way or D.way]
		N("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", o, D.hull, -1, x, y, z, 0, 0, h, w[1], w[2], not loose, false, 2)
	end
	-- Where a ray down through this world point first hits; second value: whether that is object o.
	local function drill(x, y, top, bottom, o)
		local hit, point, normal, entity = buffer.create(32), buffer.create(32), buffer.create(32), buffer.create(32)
		local ray = N("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", x, y, top, x, y, bottom, -1, N("PLAYER::PLAYER_PED_ID", "->h"), 4)
		if N("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", ray, hit, point, normal, entity, false) ~= 2 or buffer.readi32(hit, 0) == 0 then return nil, false end
		return buffer.readf32(point, 8), type(o) == "string" and #o <= 32 and buffer.readstring(entity, 0, #o) == o
	end
	-- A new copy hangs loose above the yacht for a moment, with its own collision: the one time it can be measured.
	-- The model's own zero can be anywhere, also at the head of a bed, so feel all along it.
	-- shape: at = a point that is hit {x, y, height}; top = its usual height; x1..x2, y1..y2; side = where a headboard is.
	D.shapes = {}
	local function measure(i, now)
		if i.felt and now < i.felt then return false end
		i.felt = now + 0.15
		local x, y, z = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", i.o, true)
		local a = N("ENTITY::GET_ENTITY_HEADING", "h->f32", i.o)
		local function at(u, v)
			local top, mine = drill(x + u * math.cos(a) - v * math.sin(a), y + u * math.sin(a) + v * math.cos(a), z + 2.4, z - 0.4, i.o)
			return if top and mine then top - z else nil
		end
		-- Lengthways through the middle, or a little beside it.
		local s, hits
		for _, u in { 0, 0.35, -0.35 } do
			hits = {}
			for n = -34, 34 do local h = at(u, n * 0.07) if h then table.insert(hits, { u, n * 0.07, h }) end end -- a headboard is thin
			if #hits > 0 then break end
		end
		local n = #hits
		if n > 0 then
			local sorted = {}
			for _, q in hits do table.insert(sorted, q[3]) end
			table.sort(sorted)
			s = { n = n, top = sorted[(n + 1) // 2], y1 = hits[1][2] - 0.035, y2 = hits[n][2] + 0.035, side = 0 }
			if hits[n][3] > s.top + 0.12 then s.side = 1 elseif hits[1][3] > s.top + 0.12 then s.side = -1 end
			for _, q in hits do if not s.at and math.abs(q[3] - s.top) < 0.06 and q[2] >= (s.y1 + s.y2) / 2 - 0.15 then s.at = q end end
			s.at = s.at or hits[(n + 1) // 2]
			local first, last
			for m = -20, 20 do
				local u = m * 0.07
				local h = at(u, s.at[2])
				if h then
					first, last = first or h, h
					s.x1, s.x2 = math.min(s.x1 or 9, u - 0.035), math.max(s.x2 or -9, u + 0.035)
				end
			end
			s.x1, s.x2 = s.x1 or s.at[1] - 0.1, s.x2 or s.at[1] + 0.1
			-- Where the head goes: 1 +y, -1 -y, 2 +x, 3 -x. The raised end, or else the end at the model's zero (the wall).
			if s.x2 - s.x1 > (s.y2 - s.y1) * 1.2 then
				s.head = if last and last > s.top + 0.12 then 2 elseif first and first > s.top + 0.12 then 3 elseif math.abs(s.x1) < 0.15 then 3 else 2
			else s.head = if s.side ~= 0 then s.side elseif math.abs(s.y1) < 0.15 then -1 else 1 end
		end
		-- Twice the same, for its collision may still be coming in.
		local same = s and i.shape and s.n == i.shape.n and math.abs(s.top - i.shape.top) < 0.02
		i.shape = s
		if not same and now - i.hang < 1.2 then return false end
		D.shapes[i.m] = s or {}
		E.log(string.format("measured %s: %s", i.m, if s then string.format("height %.2f, x %.2f to %.2f, y %.2f to %.2f, head %d", s.top, s.x1, s.x2, s.y1, s.y2, s.head) else "a ray does not find it"))
		return true
	end
	local function solidify(i, way)
		local w = WAYS[way]
		N("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", i.o, false)
		if w.off then N("ENTITY::DETACH_ENTITY", "h,b,b->", i.o, false, false) end
		N("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", i.o, true, true, false)
		if w.init then N("OBJECT::_INIT_OBJECT_PHYSICS", "h->b", i.o) end
		fix(i.o, i.x, i.y, i.z, i.h, i.loose, way)
		N("ENTITY::_SET_ENTITY_COLLIDES_WHEN_ATTACHED", "h,b->", i.o, true)
		if w.init then N("OBJECT::_OBJECT_FORCE_PHYSICS_INSTANCE", "h->b", i.o) end
	end
	-- Does it stop things now? If not, the next way.
	local function test(i, now)
		local s = D.shapes[i.m]
		if not i.own or i.hidden or i.loose or i.tested or i.hang or not s or not s.at or D.unsolid then return end
		if not i.settled then i.settled = now + 0.6 return end
		if now < i.settled then return end
		local q = s.at
		local x, y = i.x + q[1] * math.cos(i.h) - q[2] * math.sin(i.h), i.y + q[1] * math.sin(i.h) + q[2] * math.cos(i.h)
		local a, b, c = N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", D.hull, x, y, i.z)
		local top, mine = drill(a, b, c + q[3] + 0.25, c - 0.2, i.o)
		if top and not mine and math.abs(top - c - q[3]) <= 0.06 then
			-- Something thin on it, such as a cushion or a rug: feel right below that, and a little to both sides.
			for _, u in { 0, -0.3, 0.3 } do
				local e = q[1] + u * ((s.x2 or q[1]) - (s.x1 or q[1]))
				local a2, b2 = N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", D.hull, i.x + e * math.cos(i.h) - q[2] * math.sin(i.h), i.y + e * math.sin(i.h) + q[2] * math.cos(i.h), i.z)
				local from = c + q[3] + 0.25
				for _ = 1, 3 do
					local t2, m2 = drill(a2, b2, from, c + q[3] - 0.12, i.o)
					if m2 then mine = true end
					if m2 or not t2 then break end
					from = t2 - 0.005
				end
				if mine then break end
			end
		end
		local way = i.way or D.way
		if top and not mine and top - c > q[3] + 0.06 then
			-- Somebody lies on it, or something hangs over it: that says nothing about the piece. Look again later.
			if not i.covered then i.covered = true E.log(string.format("solid: %s, cannot tell, covered at %.2f of %.2f", i.m, top - c, q[3])) end
			i.settled = now + 20
			return
		end
		if D.learnt ~= way or not mine then E.log(string.format("solid: %s, way %d: %s", i.m, way, if mine then "yes" elseif top then string.format("no, something at %.2f of %.2f", top - c, q[3]) else "no")) end
		if mine then i.tested, D.way, D.learnt = true, way, way return end
		i.tries = (i.tries or 0) + 1
		if i.tries >= #WAYS then
			i.tested = true
			if not D.learnt then D.unsolid = true E.log("no way makes added furniture solid") end
			return
		end
		i.way = way % #WAYS + 1
		i.settled = nil
		solidify(i, i.way)
	end
	local function show(i, on)
		i.hidden = not on
		if not ok(i.o) then return end
		N("ENTITY::SET_ENTITY_VISIBLE", "h,b->", i.o, on)
		N("ENTITY::_SET_ENTITY_COLLIDES_WHEN_ATTACHED", "h,b->", i.o, on)
	end
	local function drop(i)
		if i.req then
			local s, o = N("VISE::_CREATE_RESULT", "u32->i32,h", i.req)
			N("VISE::_CREATE_RELEASE", "u32->", i.req)
			i.req = nil
			if s == 2 then i.o = o end
		end
		if i.own and ok(i.o) then
			N("ENTITY::DETACH_ENTITY", "h,b,b->", i.o, false, false)
			N("OBJECT::DELETE_OBJECT", "buf->", buffer.fromstring(i.o))
		end
		i.o = nil
	end
	-- Factory objects that are not known yet. Things the mods made themselves are mission entities.
	local function scan()
		local x, y, z = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", D.hull, true)
		local set = N("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
		if not N("ITEMSETS::IS_ITEMSET_VALID", "i32->b", set) then return nil end
		local new, all = {}, 0
		local good, why = pcall(function()
			N("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, 17, set, 3)
			for i = 0, N("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set) - 1 do
				local o = N("MISC::_GET_OBJECT_FROM_INDEXED_ITEM", "i32->h", N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, set))
				if ok(o) and not D.loose[o] and N("ENTITY::IS_ENTITY_ATTACHED_TO_ENTITY", "h,h->b", o, D.hull) then
					all += 1
					if D.id == "dibnah" and not N("ENTITY::IS_ENTITY_VISIBLE", "h->b", o) and N("ENTITY::GET_ENTITY_MODEL", "h->u64", o) == K.sink.m then
						local a, b, c = where(o)
						if math.abs(a - K.sink.x) < 0.8 and math.abs(b - K.sink.y) < 0.8 and math.abs(c - K.sink.z) < 0.4 then
							show({ o = o }, true)
							E.log("the sink is back in the front counter")
						end
					end
					if not seen[o] and not N("ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", o) and N("ENTITY::IS_ENTITY_VISIBLE", "h->b", o) then
						local a, b, c, h = where(o)
						if math.abs(a) < 4.5 and math.abs(b) < 14.5 and c > -1.5 and c < 7 then
							table.insert(new, { o = o, m = N("ENTITY::GET_ENTITY_MODEL", "h->u64", o), x = a, y = b, z = c, h = h, home = { a, b, c, h } })
						end
					end
				end
			end
		end)
		N("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
		if not good then error(why) end
		return new, all
	end
	local function apart(a: any, b: any): number return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2 + (a.z - b.z) ^ 2) end
	local function turned(a, b) local d = (a - b) % TAU return math.min(d, TAU - d) end
	-- Give the new factory objects a place: the nearest saved spot of the same model, or out of sight.
	local function settle(new)
		local pairs_ = {}
		for _, f in new do
			seen[f.o] = true
			-- One that was away is back: its stand-in may go.
			for n = #D.lost, 1, -1 do
				local l = D.lost[n]
				if l.m == f.m and apart(l, f) < 0.3 then table.remove(D.lost, n) break end
			end
			for n = #D.items, 1, -1 do
				local i = D.items[n]
				if not plan and i.standin and i.m == f.m and apart({ x = i.standin[1], y = i.standin[2], z = i.standin[3] }, f) < 0.3 then
					fix(f.o, i.x, i.y, i.z, i.h)
					f.x, f.y, f.z, f.h, f.moved = i.x, i.y, i.z, i.h, true
					if i.hidden then show(f, false) end
					drop(i)
					table.remove(D.items, n)
					break
				end
			end
			if plan then
				for _, s in plan do if not s.item and s.m == f.m then table.insert(pairs_, { d = apart(f, s), f = f, s = s }) end end
			end
			table.insert(D.items, f)
		end
		if not plan then return end
		table.sort(pairs_, function(a, b) return a.d < b.d end)
		for _, q in pairs_ do
			if q.f.used or q.s.item then continue end
			q.f.used, q.s.item = true, q.f
			if q.d > 0.02 or turned(q.f.h, q.s.h) > 0.03 then
				fix(q.f.o, q.s.x, q.s.y, q.s.z, q.s.h)
				q.f.moved = true
			end
			q.f.x, q.f.y, q.f.z, q.f.h = q.s.x, q.s.y, q.s.z, q.s.h
		end
		for _, f in new do
			if f.used then continue end
			local g, stays = K.galley[D.id or ""], false
			if g and f.x > g[1] and f.x < g[2] and f.y > g[3] and f.y < g[4] and f.z > g[5] and f.z < g[6] then
				stays = true
				for _, s in plan do if apart(f, s) < 0.25 then stays = false break end end
			end
			-- The game keeps giving some pieces a new handle: say it once for each piece and place.
			local mark = string.format("%s %.0f %.0f %.0f %s", tostring(f.m), f.x, f.y, f.z, tostring(stays))
			if not told[mark] then
				told[mark] = true
				E.log(string.format("factory piece %s at %.2f %.2f %.2f: %s", tostring(f.m), f.x, f.y, f.z, if stays then "part of the galley, stays" else "not in your interior, out of sight"))
			end
			if stays then f.used = true else show(f, false) end
		end
	end
	function D.make(m, x, y, z, h, now)
		local a, b, c = N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", D.hull, 0, 0, 11)
		local req = N("VISE::_CREATE_OBJECT_TRACKED", "u64,v3,b->u32", m, a, b, c, true)
		if type(req) ~= "number" or req == 0 then return nil end
		local i = { own = true, req = req, since = now, m = m, x = x, y = y, z = z, h = h }
		table.insert(D.items, i)
		return i
	end
	local function settleIn(i)
		i.hang = nil
		solidify(i, D.way)
		if i.hidden then show(i, false) end
	end
	local function arrive(now)
		local waiting = 0
		for _, i in D.items do
			if i.hang then
				if not ok(i.o) then i.hang = nil
				elseif D.shapes[i.m] or measure(i, now) then settleIn(i)
				else waiting += 1 end
			end
			if not i.req then continue end
			local s, o = N("VISE::_CREATE_RESULT", "u32->i32,h", i.req)
			if s == 2 then
				N("VISE::_CREATE_RELEASE", "u32->", i.req)
				i.req, i.o = nil, o
				N("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", o, true, true, false)
				if D.shapes[i.m] then settleIn(i)
				else
					N("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", o, true)
					i.hang = now
					waiting += 1
				end
			elseif s ~= 1 or now - i.since > 8 then
				E.log("a piece could not be made: " .. i.m)
				drop(i)
				i.dead = true
			else waiting += 1 end
		end
		return waiting
	end
	-- Everything back as the game made it.
	function D.reset()
		for _, i in D.items do
			if i.own or i.req then drop(i)
			elseif ok(i.o) and D.hull and ok(D.hull) then
				if i.moved then fix(i.o, i.home[1], i.home[2], i.home[3], i.home[4]) end
				if i.hidden then show(i, true) end
			end
		end
		D.items, D.lost, seen, count, calm, nextScan, D.ready = {}, {}, {}, -1, 0, 0, false
		told = {}
		if plan then for _, s in plan do s.item = nil end end
	end
	-- What stands there now is the saved interior: nothing has to move for that.
	function D.keep()
		local old = plan or {}
		plan = {}
		for _, s in old do if not s.item and not s.gone then table.insert(plan, s) end end -- still to be made
		for _, l in D.lost do table.insert(plan, { m = l.m, x = l.x, y = l.y, z = l.z, h = l.h }) end
		D.lost = {}
		for n = #D.items, 1, -1 do
			local i = D.items[n]
			if i.hidden and (i.own or i.req) then drop(i) table.remove(D.items, n)
			elseif not i.hidden and not i.dead then
				i.used = true
				table.insert(plan, { m = i.m, x = i.x, y = i.y, z = i.z, h = i.h, item = i })
			end
		end
	end
	function D.load(list)
		D.reset()
		plan = nil
		if list then plan = {} for _, s in list do table.insert(plan, table.clone(s)) end end
	end
	function D.take(h, list, id)
		D.reset()
		D.id = id
		D.hull = h
		D.load(list)
	end
	function D.tick(now, editing)
		if not D.hull or not ok(D.hull) then return end
		local waiting = arrive(now)
		-- Under way a ray lags behind the yacht and says nothing: test only when she lies still, and then a moment later.
		if N("ENTITY::GET_ENTITY_SPEED", "h->f32", D.hull) > 0.4 then
			D.sailed = now
			for _, i in D.items do if not i.tested then i.settled = nil end end
		end
		if D.ready and now - (D.sailed or -9) > 1.5 then for _, i in D.items do if not i.req and not i.dead and ok(i.o) then test(i, now) end end end
		for n = #D.items, 1, -1 do
			local i = D.items[n]
			if i.dead or (not i.req and not ok(i.o)) then
				if i.o then seen[i.o] = nil end
				-- The game takes pieces away by itself. That is not the same as you removing them.
				if not plan and not i.dead and not i.hidden and #D.lost < MAX then
					table.insert(D.lost, { m = i.m, x = i.x, y = i.y, z = i.z, h = i.h })
					E.log(string.format("the game took a piece away: %s at %.1f %.1f %.1f", i.m, i.x, i.y, i.z))
				end
				-- A factory object that streamed out comes back as a new one; a copy that vanished is made again.
				if plan then for _, s in plan do if s.item == i then
					s.item = nil s.failed = i.dead
					s.x, s.y, s.z, s.h = i.x, i.y, i.z, i.h -- where you put it last
					s.gone = i.hidden -- removed in the editor: not again
				end end end
				table.remove(D.items, n)
			end
		end
		if editing or now < nextScan then return end
		nextScan = now + (if D.ready then 4 else 0.8)
		local new, all = scan()
		if not new then return end
		-- Wait until the game has finished furnishing.
		if not D.ready then
			calm = if all == count and all > 0 then calm + 1 else 0
			count = all
			if calm < 2 then return end
			D.ready = true
			settle(new)
			D.fresh = plan ~= nil
			local moved, hidden = 0, 0
			for _, i in D.items do if i.moved then moved += 1 end if i.hidden then hidden += 1 end end
			E.log(string.format("%d factory pieces aboard%s", #D.items, if plan then string.format(", your interior: %d kept, %d of them moved, %d hidden", #D.items - hidden, moved, hidden) else ", no saved interior"))
		elseif #new > 0 then settle(new) end
		if plan then
			local made = 0
			for _, s in plan do
				if waiting + made >= 6 then nextScan = now + 0.2 break end
				if not s.item and not s.failed and not s.gone then
					s.item = D.make(s.m, s.x, s.y, s.z, s.h, now)
					if s.item then made += 1 else break end
				end
			end
			if made > 0 then E.log(made .. " pieces of your interior made") end
		end
	end
	-- For the editor
	-- Pieces the game took away stand there again, so that you see and save the whole interior.
	function D.restore(now)
		local n = 0
		for k = #D.lost, 1, -1 do
			local l = D.lost[k]
			local i = D.make(l.m, l.x, l.y, l.z, l.h, now)
			if i then i.standin = { l.x, l.y, l.z } table.remove(D.lost, k) n += 1 end
		end
		return n
	end
	function D.put(i, x, y, z, h)
		i.x, i.y, i.z, i.h, i.moved = x, y, z, h % TAU, true
		i.settled, i.tested, i.tries, i.way = nil, nil, nil, nil
		if ok(i.o) and not i.hang then fix(i.o, x, y, z, i.h, i.loose) end
	end
	-- In your hands (loose) or standing there (solid).
	function D.hold(i, loose)
		if i.loose == loose then return end
		i.loose = loose
		if ok(i.o) and not i.hang then fix(i.o, i.x, i.y, i.z, i.h, loose) end
	end
	-- The height of whatever is under this piece: the deck, or a table it is held over.
	function D.below(i, floor)
		local top = math.min(i.z + 1, floor + 2)
		local x, y, z = N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", D.hull, i.x, i.y, top)
		local hit, point, normal, entity = buffer.create(32), buffer.create(32), buffer.create(32), buffer.create(32)
		local ray = N("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", x, y, z, x, y, z - top + floor - 0.3, -1, i.o or D.hull, 4)
		if N("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", ray, hit, point, normal, entity, false) == 2 and buffer.readi32(hit, 0) ~= 0 then
			return top + buffer.readf32(point, 8) - z
		end
		return nil
	end
	function D.hide(i) show(i, false) end
	function D.unhide(i) show(i, true) end
	function D.nearest(x, y, floor, reach)
		local best, far = nil, reach or 0.9
		for _, i in D.items do
			if i.hidden or i.req or i.z < floor - 0.35 or i.z > floor + 2.1 then continue end
			local d = math.sqrt((i.x - x) ^ 2 + (i.y - y) ^ 2)
			if d < far then best, far = i, d end
		end
		return best
	end
	function D.list()
		local t = {}
		for _, l in D.lost do table.insert(t, { m = l.m, x = l.x, y = l.y, z = l.z, h = l.h }) end
		-- Yours too, but not standing there yet, or it could not be made this time.
		if plan then for _, s in plan do if not s.item and not s.gone and #t < MAX then table.insert(t, { m = s.m, x = s.x, y = s.y, z = s.z, h = s.h }) end end end
		for _, i in D.items do
			if not i.hidden and not i.dead and #t < MAX then table.insert(t, { m = i.m, x = i.x, y = i.y, z = i.z, h = i.h }) end
		end
		return t
	end
	return D
end

-- The editor itself: cursor, what you hold, undo. No drawing, no camera.
function K.editor(D, levels, now)
	local S = { level = 1, x = levels[1][3], y = levels[1][4], dirty = false, held = nil, asking = false, high = false }
	local undo = {}
	local function push(i) table.insert(undo, { i = i, x = i.x, y = i.y, z = i.z, h = i.h, hidden = i.hidden == true }) if #undo > 60 then table.remove(undo, 1) end end
	function S.floor() return levels[S.level][2] end
	function S.name() return levels[S.level][1] end
	function S.near() return if S.held then S.held else D.nearest(S.x, S.y, S.floor()) end
	function S.change(d)
		if S.held then return end
		S.level = (S.level - 1 + d) % #levels + 1
		S.x, S.y = levels[S.level][3], levels[S.level][4]
	end
	function S.move(dx, dy)
		S.x, S.y = math.clamp(S.x + dx, -4, 4), math.clamp(S.y + dy, -13.5, 13.5)
		local i = S.held
		if i then D.put(i, S.x + S.grab[1], S.y + S.grab[2], i.z, i.h) S.dirty = true end
	end
	function S.lift(d) local i = S.held if i then D.put(i, i.x, i.y, math.clamp(i.z + d, S.floor() - 0.3, S.floor() + 2.1), i.h) S.dirty = true end end
	function S.turn(d) local i = S.held if i then D.put(i, i.x, i.y, i.z, i.h + d) S.dirty = true end end
	-- To the next step of 15 degrees.
	function S.snap(way)
		local i, step = S.held, math.pi / 12
		if not i then return end
		local n = i.h / step
		S.turn((if way > 0 then math.floor(n + 1.01) else math.ceil(n - 1.01)) * step - i.h)
	end
	function S.surface()
		local i = S.held
		if not i or not i.o then return false end
		local z = D.below(i, S.floor())
		if not z then return false end
		S.lift(z - i.z)
		return true
	end
	function S.pick()
		local i = D.nearest(S.x, S.y, S.floor())
		if not i then return false end
		push(i)
		S.held, S.high, S.grab = i, false, { i.x - S.x, i.y - S.y }
		D.hold(i, true)
		return true
	end
	function S.release()
		if S.held then D.hold(S.held, false) end
		S.held, S.high = nil, false
	end
	function S.remove()
		local i = S.near()
		if not i then return false end
		if not S.held then push(i) end
		S.release()
		D.hide(i)
		S.dirty = true
		return true
	end
	function S.copy(t)
		local i = S.near()
		if not i or S.held then return false end
		local c = D.make(i.m, i.x + 0.35, i.y, i.z, i.h, t)
		if not c then return false end
		table.insert(undo, { i = c, made = true })
		S.x, S.y, S.dirty = c.x, c.y, true
		return true
	end
	-- A new piece from the catalogue: you hold it right away.
	function S.add(m, up, t)
		if S.held then return false end
		local c = D.make(m, S.x, S.y, S.floor() + up, 0, t)
		if not c then return false end
		table.insert(undo, { i = c, made = true })
		c.loose = true
		S.held, S.high, S.grab, S.dirty = c, false, { 0, 0 }, true
		return true
	end
	function S.undo()
		S.release()
		local u = table.remove(undo)
		if not u then return false end
		if u.made then D.hide(u.i) return true end
		if u.i.hidden and not u.hidden then D.unhide(u.i) end
		D.put(u.i, u.x, u.y, u.z, u.h)
		return true
	end
	return S
end
return K
