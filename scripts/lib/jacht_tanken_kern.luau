--!nonstrict
-- Core of jacht_tanken.luau. The game, prompt and bank come from outside so it can be tested.
local K = {}
-- Position of the first object within r metres whose model is in `models`.
-- GET_CLOSEST_OBJECT_OF_TYPE misses the marina pumps; the entity list does see them.
function K.find(E, x, y, z, r, models, skip)
	local N = E.N
	local set = N("ITEMSETS::CREATE_ITEMSET", "b->i32", true)
	if not N("ITEMSETS::IS_ITEMSET_VALID", "i32->b", set) then return nil end
	local ok, res = pcall(function()
		N("ENTITY::_GET_ENTITIES_NEAR_POINT", "v3,f32,i32,i32->i32", x, y, z, r, set, 3)
		for i = 0, N("ITEMSETS::GET_ITEMSET_SIZE", "i32->i32", set) - 1 do
			local item = N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "i32,i32->i32", i, set)
			local o = N("MISC::_GET_OBJECT_FROM_INDEXED_ITEM", "i32->h", item)
			if o ~= nil and E.valid(o) and models[N("ENTITY::GET_ENTITY_MODEL", "h->u64", o)] then
				local a, b = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", o, true)
				if not (skip and skip(a, b)) then return { x = a, y = b } end
			end
		end
		return nil
	end)
	N("ITEMSETS::DESTROY_ITEMSET", "i32->", set)
	if not ok then error(res, 0) end
	return res
end
-- In a full harbour the game leaves things out of one big search. Small ones, side by side, do find them:
-- `count` of them per call, the next ones the next time. Returns the pump, and where to go on.
function K.sweep(E, x, y, z, r, models, from, count, skip)
	local spots, small, step = {}, 9, 11
	local n = math.ceil(r / step)
	for u = -n, n do for v = -n, n do
		local d = math.sqrt(u * u + v * v) * step
		if d <= r then table.insert(spots, { u * step, v * step, d }) end
	end end
	table.sort(spots, function(a, b) if a[3] ~= b[3] then return a[3] < b[3] elseif a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
	for i = 0, math.min(count, #spots) - 1 do
		local q = spots[(from + i) % #spots + 1]
		local pump = K.find(E, x + q[1], y + q[2], z, small, models, skip)
		if pump and math.sqrt((pump.x - x) ^ 2 + (pump.y - y) ^ 2) <= r then return pump, 0 end
	end
	return nil, (from + count) % #spots
end
-- Whether there is open water within about 25 m. `water` and `ground` give a height or nil at x, y.
function K.shore(water, ground, x, y)
	for _, r in { 0, 12, 25 } do
		for i = 0, if r == 0 then 0 else 7 do
			local a, b = x + r * math.cos(i * math.pi / 4), y + r * math.sin(i * math.pi / 4)
			local w = water(a, b)
			if w then
				local g = ground(a, b)
				if not g or g < w - 0.5 then return true end -- under dry land the game may report water too
			end
		end
	end
	return false
end
-- Adds q to the list unless a station within `gap` metres is already known.
function K.add(list, q, gap)
	for _, s in list do if math.sqrt((s.x - q.x) ^ 2 + (s.y - q.y) ^ 2) < gap then return false end end
	table.insert(list, { x = q.x, y = q.y })
	return true
end
-- The nearest known station itself, or nil.
function K.closest(list, x, y)
	local best, far
	for _, s in list do
		local d = math.sqrt((s.x - x) ^ 2 + (s.y - y) ^ 2)
		if not far or d < far then best, far = s, d end
	end
	return best, far
end
-- Distance to the nearest known station, or nil.
function K.nearest(list, x, y)
	local best
	for _, s in list do
		local d = math.sqrt((s.x - x) ^ 2 + (s.y - y) ^ 2)
		if not best or d < best then best = d end
	end
	return best
end
-- Low fuel: returns the threshold that was just crossed, once per crossing.
function K.warner(levels)
	local boat, told = nil, {}
	return function(h, f)
		if h ~= boat then boat, told = h, {} end
		local hit
		for _, l in levels do
			if f > l + 0.05 then told[l] = nil
			elseif f <= l and not told[l] then told[l] = true hit = if hit then math.min(hit, l) else l end
		end
		return hit
	end
end
-- Remembers the tank of the player's own yacht, because Leonida Yachts spawns a new hull.
-- saved = { [boat id] = fraction }. After a respawn at least `floor` comes back, so nobody strands.
function K.keeper(E, saved, floor)
	local hull, since = nil, 0
	return function(id, h, owned, now)
		local changed = false
		for k in table.clone(saved) do if not owned[k] then saved[k] = nil changed = true end end
		if id and h and E.valid(h) then
			if h ~= hull then hull, since = h, now end
			local cap, level = E.tank(h)
			if cap and cap > 0 and level >= 0 and level <= cap * 1.01 then
				local f = math.min(1, level / cap)
				if since then
					if now - since >= 2 then -- let the new hull settle first
						since = nil
						local want = saved[id] and math.max(saved[id], floor)
						if want and math.abs(want - f) > 0.01 then
							E.N("VEHICLE::_SET_PETROL_LEVEL_FRACTION", "h,f32->", h, want)
							E.log(string.format("tank restored: %.0f%% -> %.0f%%", f * 100, want * 100))
							f = want
						end
					end
				end
				if not since and (not saved[id] or math.abs(saved[id] - f) >= 0.01) then saved[id] = f changed = true end
			end
		else hull = nil end
		if changed then E.save(saved) end
	end
end
-- Gives back part of what the engine burned, so only `use` of the normal consumption remains.
-- Big drops (a leak, another mod) and refueling are left alone.
function K.saver(E, use)
	local boat, last = nil, nil
	return function(h, paused)
		if not h or paused then boat, last = nil, nil return end
		local cap, level = E.tank(h)
		if not cap or cap <= 0 or level < 0 or level > cap * 1.01 then boat, last = nil, nil return end
		if h == boat and level > 0 then
			local burned = last - level
			if burned > 0 and burned < cap * 0.01 then
				level += burned * (1 - use)
				E.N("VEHICLE::_SET_PETROL_LEVEL_FRACTION", "h,f32->", h, math.min(1, level / cap))
			end
		end
		boat, last = h, level
	end
end
function K.new(E)
	local N, S = E.N, {}
	local order -- the captain asks: { h, t }
	local next_, seen, offer, busy, state, last = 0, nil, nil, nil, nil, nil
	local sweep = 0
	-- The boat the player steers, with its price and pump range; still, and for a yacht at anchor.
	function S.helm(p)
		if not E.valid(p) or not N("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", p, false, false, false) then return end
		local h = N("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", p, false)
		if h == nil or not E.valid(h) then return end
		local kind = E.boat(N("ENTITY::GET_ENTITY_MODEL", "h->u64", h))
		if not kind or N("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h,i32->h", h, -1) ~= p then return end
		return h, kind
	end
	local function docked(p)
		local h, kind = S.helm(p)
		if order then
			h = if E.valid(order.h) and N("ENTITY::DOES_ENTITY_EXIST", "h->b", order.h) then order.h else nil
			kind = h and E.boat(N("ENTITY::GET_ENTITY_MODEL", "h->u64", h))
			if not kind then h = nil end
		end
		if not h or N("ENTITY::GET_ENTITY_SPEED", "h->f32", h) > 0.85 or (kind.yacht and not N("VEHICLE::IS_BOAT_ANCHORED", "h->b", h)) then return end
		return h, kind
	end
	local function read(h)
		local cap, level = E.tank(h)
		if not cap or cap <= 0 or level < 0 or level > cap * 1.01 then return nil end
		return cap, level
	end
	local function cost(units, unit) return if units <= 0 then 0 else math.max(1, math.ceil(units * unit - 0.001)) end
	-- Fuel goes in first and is measured, then exactly that is paid. No payment: the tank goes back.
	local function settle(why)
		local b = busy
		busy, offer, next_, order = nil, nil, 0, nil
		if E.valid(b.h) then local _, l = read(b.h) if l then b.level = l end end
		local price = math.min(cost(b.level - b.from, b.unit), b.budget)
		if b.level - b.from < b.cap * 0.002 then
			E.say("No fuel added. You paid nothing.")
			E.log("no fuel added (" .. why .. ")")
			return
		end
		local before = E.bank(0)
		local after = before and before >= price and E.bank(-price)
		if after and after == before - price then
			E.say((if b.level >= b.cap * 0.98 then "Tank full. Paid $" else "Refueling stopped. Paid $") .. price .. ".")
			E.log(string.format("%s: %.1f -> %.1f of %.1f for $%d, bank %d -> %d", why, b.from, b.level, b.cap, price, before, after))
		else
			if E.valid(b.h) then N("VEHICLE::_SET_PETROL_LEVEL_FRACTION", "h,f32->", b.h, b.from / b.cap) end
			E.say("Payment failed. No fuel added.")
			E.log("payment failed: " .. tostring(before) .. " -> " .. tostring(after))
		end
	end
	function S.busy() return busy ~= nil end
	-- Fill up without anybody at the button: you sent the captain here for it.
	function S.fill(h, now) if not busy then order, seen = { h = h, t = now }, nil end end
	function S.ordered() return order ~= nil end
	function S.stop(why) if busy then settle(why) end end
	function S.tick(p, now)
		local h, kind = docked(p)
		if h ~= seen then
			if busy then settle("left the pump") end
			seen, next_, offer, state = h, 0, nil, nil
		end
		if order and not busy and now - order.t > 25 then
			order = nil
			E.say("Captain: I can't get fuel here.")
			E.log("the captain got no fuel: " .. tostring(state))
		end
		if not h then E.prompt(nil) return end
		if busy then
			local b = busy
			if E.prompt(if order then nil else b.text or "Stop refueling") then E.prompt(nil) settle("stopped") return end
			if now < b.step then return end
			b.step = now + 0.25
			local cap, level = read(h)
			if not cap then settle("tank unreadable") return end
			b.level = level
			if level >= b.goal - cap * 0.003 then settle("done") return end
			if now - b.t > 2 and level - b.from < cap * 0.01 then settle("tank does not fill") return end
			if now - b.t > E.seconds + 10 then settle("took too long") return end
			local want = math.min(b.goal, b.from + cap * (now - b.t) / E.seconds)
			if want > level then N("VEHICLE::_SET_PETROL_LEVEL_FRACTION", "h,f32->", h, math.min(1, want / cap)) end
			if now >= b.tell then
				b.tell = now + 2
				b.text = string.format("Stop refueling (%d%%, $%d)", math.floor(level / cap * 100), cost(level - b.from, b.unit))
			end
			return
		end
		if now >= next_ then
			next_ = now + 1.5
			local x, y, z = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", h, true)
			local reach = kind.range + (if order then 8 else 0)
			local pump, why = K.find(E, x, y, z, reach, E.pumps), "no pump in range"
			offer = nil
			-- The game's list sometimes skips an object. A pump does not move, so one seen here stays valid.
			if pump then last = pump E.found(pump)
			elseif last and math.sqrt((last.x - x) ^ 2 + (last.y - y) ^ 2) <= kind.range + (if order then 10 else 2) then pump = last
			else
				pump, sweep = K.sweep(E, x, y, z, reach, E.pumps, sweep, 10)
				if pump then last = pump E.found(pump) end
			end
			if pump then
				local cap, level = read(h)
				if not cap then why = "tank unreadable" elseif level > cap * 0.98 then why = "tank full" if order then order = nil E.say("Captain: the tank is full already.") end
				else offer, why = cost(cap - level, kind.full and kind.full / cap or E.unit), string.format("tank %.1f / %.1f", level, cap) end
			end
			local key = if offer then "ready" else why
			if key ~= state then state = key E.log(if offer then why .. ", $" .. offer else why) end
		end
		if (E.prompt(if offer and not order then "Refuel ($" .. offer .. ")" else nil) or order) and offer then
			E.prompt(nil)
			local money = E.bank(0)
			local cap, level = read(h)
			if not cap then return end
			if not money or money < 1 then order = nil E.say(if money then "Not enough money in your bank account." else "Bank unavailable.") return end
			local unit = kind.full and kind.full / cap or E.unit
			-- Too little money for a full tank: fill up to what the balance covers.
			busy = { h = h, t = now, step = now, tell = now, cap = cap, from = level, level = level, unit = unit, budget = money, goal = math.min(cap, level + money / unit) }
		end
	end
	return S
end
return K
