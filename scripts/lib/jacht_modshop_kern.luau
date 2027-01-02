--!nonstrict
-- Core of jacht_modshop.luau. Game calls come in through E.N, so it can be tested outside the game.
-- Every step does a small, fixed number of game calls: walking whole part lists in one go froze the game before.
local K = {}
local function read(E, h, slot)
	local v = E.N("VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE", "h,u32->u32", h, slot)
	if type(v) ~= "number" or v == slot then return 0 end
	return v
end
local function add(E, h, item) E.N("VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32,b->", h, item, false) end
local function remove(E, h, item) E.N("VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE", "h,u32->", h, item) end
K.read = read

-- Puts one part in one slot and checks it. step() returns "busy", "ok" or "refused".
-- Refused: the slot gets back what was in it.
function K.fit(E, h, slot, item, now)
	local job, phase, at, till, was = {}, 0, now, now, 0
	local function put(cur, new, t, wait)
		if new ~= 0 then add(E, h, new) elseif cur ~= 0 then remove(E, h, cur) end
		at, till = t + 0.1, t + wait
	end
	function job.step(t)
		if t < at then return "busy" end
		local cur = read(E, h, slot)
		if phase < 3 and cur == item then return "ok" end
		if phase == 0 then was, phase = cur, 1 put(cur, item, t, 0.4) return "busy" end
		if phase == 3 and cur == was then return "refused" end
		if t < till then at = t + 0.1 return "busy" end
		if phase == 1 then
			-- Not taken: clear the slot first, then try again.
			phase = 2
			if cur ~= 0 then remove(E, h, cur) end
			put(0, item, t, 0.5)
			return "busy"
		elseif phase == 2 then
			phase = 3
			put(cur, was, t, 0.5)
			return "busy"
		end
		return "refused"
	end
	return job
end

-- Some options are bundles: the game takes them apart and fills several slots with loose parts.
-- target: one part per slot; bundle: the option itself, or nil when only the loose parts are known.
local function matches(E, h, slots, target)
	for i, s in slots do if read(E, h, s) ~= target[i] then return false end end
	return true
end
function K.fitset(E, h, slots, target, bundle, now)
	if #slots == 1 then return K.fit(E, h, slots[1], target[1], now) end
	local job, jobs, at, till = {}, nil, now, nil
	function job.step(t)
		if t < at then return "busy" end
		if not jobs then
			if matches(E, h, slots, target) then return "ok" end
			if bundle and not till then add(E, h, bundle) at, till = t + 0.1, t + 0.6 return "busy" end
			if till and t < till then at = t + 0.1 return "busy" end
			jobs = {}
			for i, s in slots do jobs[i] = K.fit(E, h, s, target[i], t) end
		end
		local busy, bad = false, false
		for i, j in jobs do
			local res = if type(j) == "table" then j.step(t) else j
			if res == "busy" then busy = true else jobs[i] = res if res == "refused" then bad = true end end
		end
		return if busy then "busy" elseif bad then "refused" else "ok"
	end
	return job
end

-- The rows this yacht has something in. Not every yacht has every part; optional: slots where "nothing" is a choice.
function K.fitting(E, h, categories, optional)
	local t = {}
	for _, c in categories do
		local has = false
		for _, s in c.slots or { c.slot } do if optional[s] or read(E, h, s) ~= 0 then has = true break end end
		if has then table.insert(t, c) end
	end
	return if #t > 0 then t else categories
end

-- One visit to the shop. Option 0 of a row is what the yacht had.
function K.shop(E, h, categories)
	local S = { rows = {}, closing = false, done = false, h = h }
	local function parts(r, item)
		if item[3] then return item[3] end
		local t = {}
		for i in r.slots do t[i] = if #r.slots == 1 then item[1] else 0 end
		return t
	end
	local function same(a, b) for i, v in a do if b[i] ~= v then return false end end return true end
	-- The option the yacht has now, when the shop knows it.
	local function known(r)
		r.name, r.bundle = "Current", nil
		for _, item in r.items do
			if same(parts(r, item), r.original) then
				r.name, r.bundle = "Current: " .. item[2], if item[3] then item[1] else nil
				return
			end
		end
	end
	for _, c in categories do
		local r = { title = c.title, slots = c.slots or { c.slot }, price = c.price, items = c.items, index = 0, original = {}, state = "ok", at = 0 }
		for i, s in r.slots do r.original[i] = read(E, h, s) end
		r.want = r.original
		known(r)
		table.insert(S.rows, r)
	end
	local function changed(r) return not same(r.want, r.original) end
	S.changed = changed
	function S.pick(r, delta, now)
		if S.closing then return end
		r.index = (r.index + delta) % (#r.items + 1)
		r.want = if r.index == 0 then r.original else parts(r, r.items[r.index])
		r.state, r.at, r.job, r.note = "wait", now + 0.18, nil, nil
	end
	function S.name(r) return if r.index == 0 then r.name else r.items[r.index][2] end
	function S.total()
		local sum, ready = 0, true
		for _, r in S.rows do
			if r.state ~= "ok" then ready = false end
			if changed(r) then sum += r.price end
		end
		return sum, ready
	end
	local function back(r, now)
		r.index, r.want, r.state, r.at, r.job = 0, r.original, "wait", now, nil
	end
	function S.revert(now) for _, r in S.rows do if changed(r) or r.state ~= "ok" then back(r, now) end r.index = 0 end end
	-- Script unloads: no time for checks, put the old parts back in one go.
	function S.abort()
		if S.done or not E.valid(h) then return end
		for _, r in S.rows do
			if changed(r) or r.state ~= "ok" then
				if r.bundle then add(E, h, r.bundle) end
				for i, s in r.slots do
					local cur = read(E, h, s)
					if r.original[i] ~= 0 then add(E, h, r.original[i]) elseif cur ~= 0 then remove(E, h, cur) end
				end
			end
		end
		S.done = true
	end
	function S.close(now) S.closing = true S.revert(now) end
	function S.tick(now)
		if not E.valid(h) then S.done = true return end
		local open = false
		for _, r in S.rows do
			if r.state == "wait" and now >= r.at then
				local bundle = if not changed(r) then r.bundle elseif r.index ~= 0 and r.items[r.index][3] then r.items[r.index][1] else nil
				r.job, r.state = K.fitset(E, h, r.slots, r.want, bundle, now), "fit"
			end
			if r.state == "fit" then
				local res = r.job.step(now)
				if res == "ok" then r.state, r.job = "ok", nil
				elseif res == "refused" then
					if not changed(r) then
						r.state, r.job = "ok", nil
						E.log(r.title .. ": could not put the old part back")
						r.note = "Old part could not be put back"
					else
						E.log(string.format("%s: %08X (%s) refused", r.title, r.items[r.index][1], S.name(r)))
						back(r, now)
						r.note = "Does not fit this yacht"
					end
				end
			end
			if r.state ~= "ok" then open = true end
		end
		if S.closing and not open then S.done = true end
	end
	-- Returns true and the price, or false and a message. The look stays only after an exact payment.
	function S.buy(now)
		local price, ready = S.total()
		if not ready then return false, "One moment..." end
		if price <= 0 then return false, "Nothing selected." end
		for _, r in S.rows do
			if changed(r) and not matches(E, h, r.slots, r.want) then return false, "One moment..." end
		end
		local before = E.bank(0)
		if not before then return false, "Bank unavailable." end
		if before < price then return false, "Not enough money in your bank account." end
		local after = E.bank(-price)
		if after ~= before - price then
			E.log("payment failed: " .. tostring(before) .. " -> " .. tostring(after))
			S.revert(now)
			return false, "Payment failed. Nothing was changed."
		end
		for _, r in S.rows do
			if changed(r) then r.original = r.want known(r) end
			r.index = 0
		end
		E.log(string.format("sold for $%d, bank %d -> %d", price, before, after))
		return true, price
	end
	return S
end

-- Remembers the look of the player's own yacht. saved: { [slot as hex] = item }, empty when nothing is known.
-- visible: slots where "nothing" is a real choice, so an empty one may be emptied again.
function K.look(E, slots, visible, saved)
	local L = { ready = false }
	local force = false
	local hull, at, i, scan, phase, job, todo, refused, last = nil, 0, 1, {}, "idle", nil, {}, {}, nil
	local function key(s) return string.format("%08X", s) end
	local function known() return next(saved) ~= nil end
	local function store(now_)
		for k in table.clone(saved) do saved[k] = nil end
		for _, s in slots do saved[key(s)] = now_[s] end
		E.save(saved)
	end
	function L.tick(h, now, paused)
		if not h or not E.valid(h) then hull, L.ready = nil, false return end
		if h ~= hull then
			hull, at, i, scan, phase, job, todo, refused, last, L.ready = h, now + 3, 1, {}, "scan", nil, {}, {}, nil, false
			L.second = nil
		end
		if paused then
			if L.ready then i, scan, last, at = 1, {}, nil, now + 1 end
			return
		end
		if now < at then return end
		if phase == "scan" then
			for _ = 1, 3 do
				local s = slots[i]
				if not s then break end
				scan[s] = read(E, h, s)
				i += 1
			end
			if slots[i] then return end
			local full, any = scan, false
			scan, i = {}, 1
			for _, v in full do if v ~= 0 then any = true break end end
			if not any then at = now + 5 return end -- not loaded yet
			if L.ready then
				at = now + 8
				-- Changed elsewhere (Kerosene, Brian's Marina): keep it once two scans agree.
				local changed, same = false, last ~= nil
				for _, s in slots do
					if last and last[s] ~= full[s] then same = false end
					if full[s] ~= saved[key(s)] and refused[s] ~= full[s] then changed = true end
				end
				if changed and (same or force) then
					force = false
					for s, v in refused do if full[s] == v then full[s] = saved[key(s)] end end
					store(full)
					E.log("look saved")
				end
				last = full
				return
			end
			if not known() then
				store(full)
				L.ready, at = true, now + 8
				E.log("first look saved")
				return
			end
			todo = {}
			for _, s in slots do
				local want = saved[key(s)]
				if want and want ~= full[s] and (want ~= 0 or visible[s]) then table.insert(todo, { s, want }) end
			end
			L.count = #todo
			phase, job, i = "apply", nil, 1
		elseif phase == "apply" then
			local t = todo[i]
			if not t then
				-- Presets can change slots that were already right: look once more.
				phase, i = "check", 1
				at = now + 0.6
				return
			end
			if not job then job = K.fit(E, h, t[1], t[2], now) end
			local res = job.step(now)
			if res ~= "busy" then job = nil i += 1 end
		else
			for _ = 1, 3 do
				local s = slots[i]
				if not s then break end
				scan[s] = read(E, h, s)
				i += 1
			end
			if slots[i] then return end
			local again, bad = {}, 0
			for _, s in slots do
				local want = saved[key(s)]
				if want and want ~= scan[s] and (want ~= 0 or visible[s]) then table.insert(again, { s, want }) bad += 1 end
			end
			if bad > 0 and not L.second then
				L.second, todo, phase, i, scan = true, again, "apply", 1, {}
				return
			end
			for _, t in again do refused[t[1]] = scan[t[1]] end
			for _, s in slots do if saved[key(s)] == 0 and scan[s] ~= 0 and not visible[s] then refused[s] = scan[s] end end
			E.log(string.format("look restored: %d parts changed, %d refused", L.count or 0, bad))
			L.second, L.ready, phase, i, scan, last, at = nil, true, "scan", 1, {}, nil, now + 8
		end
	end
	-- After a purchase: the next scan is saved without waiting for a second one.
	function L.bought() force, refused = true, {} if L.ready then at, i, scan = 0, 1, {} end end
	return L
end
return K
