--!nonstrict
-- Slaapplek: onthoudt waar je het laatst sliep en zet je daar na het opstarten neer.
-- Kern zonder vaste koppeling aan het spel (N, opslag en events komen van buiten), zodat hij te testen is.
local K = {}
local function dist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end

function K.new(E)
	local N, S = E.N, {}
	local spot = E.load()
	if type(spot) ~= "table" or not (spot.jacht or (type(spot.x) == "number" and type(spot.y) == "number" and type(spot.z) == "number")) then spot = nil end
	local start, asked = E.fresh, false
	local prev, cand, refine, ready, first, job
	local yachtAt, still, restAt = -1e9, 0, -1e9
	local campClock, campNight = nil, nil
	S.spot = function() return spot end
	S.busy = function() return job ~= nil end
	S.dark = function() return job ~= nil and job.phase < 3 end
	-- Gekozen op het startscherm: breng de speler naar q.
	function S.naar(p, q, now)
		job = { p = p, start = now, phase = 1, origin = E.pos(p), to = q }
	end

	local at
	E.pos = function(p) return at(p) end
	at = function(p)
		local x, y, z = N("ENTITY::GET_ENTITY_COORDS", "h,b->v3", p, true)
		return { x = x, y = y, z = z, h = N("ENTITY::GET_ENTITY_HEADING", "h->f32", p) }
	end
	local function free(p)
		if not E.valid(p) or N("STREAMING::IS_PLAYER_SWITCH_IN_PROGRESS", "->b") or N("ENTITY::IS_ENTITY_DEAD", "h->b", p)
			or N("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b") or N("VISE::_IS_MISSION_ACTIVE", "->b")
			or not N("PED::IS_PED_ON_FOOT", "h->b", p) then return false end
		return true
	end
	-- Ligt er vloer onder deze plek? (zelfde meting als Leonida Yachts)
	local function floor(p, q)
		local hit, a, b, c = buffer.create(32), buffer.create(32), buffer.create(32), buffer.create(32)
		local ray = N("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", q.x, q.y, q.z + 0.4, q.x, q.y, q.z - 1.8, -1, p, 4)
		return N("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->u32", ray, hit, a, b, c, false) == 2 and buffer.readi32(hit, 0) ~= 0
	end
	local function move(p, q)
		N("STREAMING::REQUEST_COLLISION_AT_COORD", "v3->", q.x, q.y, q.z)
		N("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", p, q.x, q.y, q.z, false, false, false, 0)
		N("ENTITY::SET_ENTITY_HEADING", "h,f32->", p, q.h or 0)
	end
	local function keep(q)
		spot = q
		E.save(q)
	end

	function S.yacht(now)
		yachtAt, cand, refine = now, nil, nil
		keep({ jacht = true })
		E.log("laatst geslapen: op je jacht")
	end
	function S.stop()
		if job then
			if job.scene then N("STREAMING::LOAD_SCENE_STOP", "->") end
			if E.valid(job.p) then N("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", job.p, false) end
		end
		job = nil
	end

	-- Een nacht in de camper (Immersive Camping): de klok springt terwijl je daar in bed ligt, ook bij een zwart scherm.
	local function camp(p, now)
		if not E.camping or not E.camping(now) then campClock = nil return end
		local clock = N("CLOCK::GET_CLOCK_HOURS", "->i32") * 60 + N("CLOCK::GET_CLOCK_MINUTES", "->i32")
		local jump = campClock and (clock - campClock) % 1440 or 0
		campClock = clock
		if jump >= 30 and jump <= 1435 then campNight = at(p) end
	end
	local function watch(p, now)
		if campNight then
			local q = campNight
			campNight, cand, prev = nil, nil, nil
			q.camper = true
			keep(q)
			refine = { q = q, till = now + 600 }
			E.land(true)
			E.log(string.format("laatst geslapen: in je camper, %.1f %.1f %.1f", q.x, q.y, q.z))
			if E.aan == nil or E.aan() then E.say("Sleep spot saved: your camper.") end
			return
		end
		local q = at(p)
		local clock = N("CLOCK::GET_CLOCK_HOURS", "->i32") * 60 + N("CLOCK::GET_CLOCK_MINUTES", "->i32")
		if E.resting(p) then restAt = now end
		if prev and prev.p == p and now - prev.now < 3 and dist(prev.q, q) < 3 and math.abs(prev.q.z - q.z) < 2 then
			still += now - prev.now
			if dist(prev.q, q) > 0.25 then still = 0 end
			local jump = (clock - prev.clock) % 1440
			-- Vooruit: slapen kan tot bijna een etmaal, terugzetten of gewone klok telt niet.
			if jump >= 30 and jump <= 1435 and now - first > 20 then
				local bed = now - restAt < 40
				local inside = N("0xA3B96F8F322C9361", "v3->i32", q.x, q.y, q.z)
				inside = type(inside) == "number" and inside ~= 0
				if bed or (inside and still > 1.5) then
					cand = cand or { q = q, now = now }
					cand.now = now
					E.log(string.format("klok +%d min, bed=%s binnen=%s", jump, tostring(bed), tostring(inside)))
				else
					E.log(string.format("klok +%d min genegeerd: geen bed, binnen=%s, stil=%.1f s", jump, tostring(inside), still))
				end
			end
		else
			still = 0
		end
		prev = { p = p, now = now, q = q, clock = clock }
		-- Even wachten: slapen op het jacht meldt Leonida Yachts zelf.
		if cand and now - cand.now > 3 then
			if now - yachtAt > 25 then
				keep(cand.q)
				refine = { q = cand.q, till = now + 600 }
				E.land()
				E.log(string.format("laatst geslapen: %.1f %.1f %.1f", cand.q.x, cand.q.y, cand.q.z))
				if E.aan == nil or E.aan() then E.say("Sleep spot saved. You will start here next time.") end
			end
			cand = nil
		end
		-- Zodra je opstaat en wegloopt: bewaar de plek naast het bed in plaats van erop.
		if refine then
			local d = dist(refine.q, q)
			-- Bij de camper: pas erbuiten, want bij een volgende start staat hij er misschien nog niet.
			local near, far = 0.8, 6
			if refine.q.camper then near, far = 4, 12 end
			if now > refine.till or d > far then refine = nil
			elseif d > near and N("ENTITY::GET_ENTITY_SPEED", "h->f32", p) > 0.5 and not E.resting(p) then
				q.camper = refine.q.camper
				keep(q)
				refine = nil
				E.log("plek naast het bed bewaard")
			end
		end
	end

	local function go(p, now)
		local t = job
		local spot = t.to
		if p ~= t.p or N("ENTITY::IS_ENTITY_DEAD", "h->b", p) then return S.stop() end
		local age = now - t.start
		if t.phase == 1 then
			if not t.scene and not N("STREAMING::IS_LOAD_SCENE_ACTIVE", "->b") then
				t.scene = N("STREAMING::LOAD_SCENE_START_SPHERE", "v3,f32,i32->b", spot.x, spot.y, spot.z, 60, 0)
			end
			if (t.scene and N("STREAMING::IS_LOAD_SCENE_LOADED", "->b") and age > 0.8) or age > 8 then
				N("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", p, true)
				move(p, spot)
				t.phase, t.moved = 2, now
			end
		elseif t.phase == 2 then
			N("STREAMING::REQUEST_COLLISION_AT_COORD", "v3->", spot.x, spot.y, spot.z)
			if now - t.moved > 1.5 and floor(p, spot) then
				if t.scene then N("STREAMING::LOAD_SCENE_STOP", "->") t.scene = nil end
				N("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", p, false)
				t.phase, t.moved = 3, now
			elseif now - t.moved > 12 then
				move(p, t.origin)
				S.stop()
				E.log("geen vloer gevonden, terug naar de gewone startplek")
			end
		elseif now - t.moved > 1.5 then
			if at(p).z < spot.z - 3 then
				move(p, t.origin)
				E.log("door de vloer gezakt, terug naar de gewone startplek")
			else E.log("aangekomen op de gekozen plek") end
			S.stop()
		end
	end

	function S.tick(p, now)
		if job then
			local ok, err = pcall(go, p, now)
			if not ok then S.stop() E.log("fout: " .. tostring(err)) end
			return
		end
		camp(p, now)
		if not free(p) or N("CAMERA::IS_SCREEN_FADED_OUT", "->b") then prev, ready, cand, still = nil, nil, nil, 0 return end
		first = first or now
		if start then
			ready = ready or now
			if now - first > 60 or E.phone() or N("PLAYER::GET_PLAYER_WANTED_LEVEL", "h->i32", p) ~= 0 then start = false
			elseif now - ready >= 1.5 and asked and N("CAMERA::IS_SCREEN_FADED_IN", "->b") then
				start = false
				E.kies(spot, at(p))
			elseif now - ready >= 0.25 and not asked then
				asked = true
				E.vraag()
			end
			return
		end
		watch(p, now)
	end
	return S
end
return K
