--!nonstrict
-- The editor's picture: the yacht from straight above, the roof cut away, a dot on every piece.
local M = {}
local CREAM, CORAL, PLUM = { 253, 240, 217, 1 }, { 224, 64, 95, 1 }, { 30, 13, 26, 0.88 }
local HEIGHT, FOV, ROOM = 9, 48, 2.15 -- camera above the floor, vertical angle, what stays below the cut
local function soft(c, a) return { c[1], c[2], c[3], a } end
function M.camera(N, h, S, cam)
	local x, y, z = N("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", h, S.cx, S.cy, S.floor() + HEIGHT)
	local yaw = N("ENTITY::GET_ENTITY_HEADING", "h->f32", h)
	if cam and N("CAMERA::DOES_CAM_EXIST", "i32->b", cam) then
		N("CAMERA::SET_CAM_COORD", "i32,v3->", cam, x, y, z)
		N("CAMERA::SET_CAM_ROT", "i32,v3,i32->", cam, -1.5690, 0, yaw, 2)
		return cam
	end
	if not N("CAMERA::IS_GAMEPLAY_CAM_RENDERING", "->b") then return nil end
	local id = N("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32", vise.joaat("DEFAULT_SCRIPTED_CAMERA"), x, y, z, -1.5690, 0, yaw, FOV, false, 2)
	if not id or id == 0 or id == -1 or not N("CAMERA::DOES_CAM_EXIST", "i32->b", id) then return nil end
	N("CAMERA::SET_CAM_NEAR_CLIP", "i32,f32->", id, HEIGHT - ROOM)
	N("CAMERA::SET_CAM_ACTIVE", "i32,b->", id, true)
	N("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
	return id
end
function M.release(N, cam)
	if not cam or not N("CAMERA::DOES_CAM_EXIST", "i32->b", cam) then return end
	if N("CAMERA::IS_CAM_ACTIVE", "i32->b", cam) then
		N("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, false, 0, true, false, 0)
		N("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, false)
	end
	N("CAMERA::DESTROY_CAM", "i32,b->", cam, false)
end
-- Where a point of the yacht is on the screen.
function M.spot(W, H, S, x, y, z)
	local s = H / 2 / math.tan(math.rad(FOV / 2)) / (S.floor() + HEIGHT - z)
	return W / 2 + (x - S.cx) * s, H / 2 - (y - S.cy) * s
end
-- The catalogue: groups with pictures, 8 by 3.
local COLS, TILE, STEPY = 8, 160, 172
function M.catalogue(D, I, o)
	local C = { open = false, group = 1, at = 1 }
	local groups = o.catalogue or {}
	function C.toggle() if #groups > 0 then C.open = not C.open return true end return false end
	-- true: chosen, "copy": copy what lies under the cursor
	function C.update()
		local g = groups[C.group]
		local n = #g[3]
		if I.pressed("tab_left") or I.pressed("tab_right") then
			C.group = (C.group - 1 + (if I.pressed("tab_left") then -1 else 1)) % #groups + 1
			C.at = 1
		elseif I.pressed("right") then C.at = C.at % n + 1
		elseif I.pressed("left") then C.at = (C.at - 2) % n + 1
		elseif I.pressed("down") then if C.at + COLS <= n then C.at += COLS end
		elseif I.pressed("up") then if C.at > COLS then C.at -= COLS end
		elseif I.pressed("back") then C.open = false
		elseif I.pressed("extra") then C.open = false return "copy"
		elseif I.pressed("accept") then C.open = false return g[3][C.at], g[2] end
		return nil
	end
	function C.draw(W, H, pad)
		local g = groups[C.group]
		local w, h = COLS * (TILE + 10) + 70, 3 * STEPY + 190
		local x, y = (W - w) / 2, (H - h) / 2
		D.round_rect(x, y, w, h, 18, soft(PLUM, 0.97))
		D.text(g[1], x + 36, y + 24, { size = 46, color = CREAM, face = "condensed" })
		D.text(C.group .. " / " .. #groups, x + w - 36, y + 38, { size = 26, color = soft(CREAM, 0.7), align = "right" })
		-- One name at a time: the game draws at most 360 sprites a frame, and every letter is one.
		D.text(g[3][C.at][2], W / 2, y + 32, { size = 34, color = CREAM, align = "center" })
		local sheet = D.picture("jacht_meubels/" .. g[4] .. ".png", "yacht_furniture_" .. g[4])
		for n, p in g[3] do
			local a, b = x + 40 + (n - 1) % COLS * (TILE + 10), y + 96 + (n - 1) // COLS * STEPY
			local on = n == C.at
			if on or not sheet then D.rect(a - 4, b - 4, TILE + 8, TILE + 8, if on then CORAL else soft(CREAM, 0.07)) end
			if sheet then
				local c, r = (p[3] - 1) % COLS, (p[3] - 1) // COLS
				D.image(sheet, a, b, TILE, TILE, nil, { c / COLS, r / 3, (c + 1) / COLS, (r + 1) / 3 })
			end
		end
		D.text(if pad then "Stick  Choose     LB/RB  Group     A  Place     Y  Copy     B  Back"
			else "Arrows  Choose     Q/E  Group     Enter  Place     F  Copy     Backspace  Back", W / 2, y + h - 58, { size = 25, color = CREAM, face = "bold", align = "center", max_width = w - 60 })
	end
	return C
end
-- o: state, catalogue, items(), save(), discard(), factory(), closed(), now()
function M.open(UI, o)
	local D, I, S = UI.draw, UI.input, o.state
	local V = { blur = false, t = 0, note = nil, note_at = -9, turning = 0, was = true }
	local C = M.catalogue(D, I, o)
	V.catalogue = C
	function V.say(s) V.note, V.note_at = s, V.t end
	function V.update(self, dt)
		self.t += dt
		if o.closed() then return false end
		if self.t < 0.35 then return true end
		if S.asking then
			if I.pressed("accept") then o.save()
			elseif I.pressed("alt") then o.discard()
			elseif I.pressed("extra") then o.factory()
			elseif I.pressed("back") then S.asking = false end
			return true
		end
		if C.open then
			local p, up = C.update()
			if p == "copy" then if S.copy(o.now()) then V.say("Copied.") else V.say("Nothing here to copy.") end
			elseif p and not S.add(p[1], up, o.now()) then V.say("This piece could not be made.") end
			return true
		end
		local held = S.held ~= nil
		-- The mouse (or the right stick) moves as well; left button picks up and places, right button turns.
		local mx, my, left, right = 0, 0, false, false
		if o.mouse then mx, my, left, right = o.mouse() end
		local click = left and not self.was
		self.was = left
		local mv = math.min(dt, 0.05)
		if mx ~= 0 or my ~= 0 then
			if held and right then S.turn(-mx * 3 * mv)
			elseif held and S.high then S.lift(-my * 1.5 * mv)
			else S.move(mx * 5 * mv, -my * 5 * mv) end
		end
		local v = (if held then 0.9 else 2.6) * math.min(dt, 0.05)
		local dx = (if I.held("right") then v else 0) - (if I.held("left") then v else 0)
		local dy = (if I.held("up") then v else 0) - (if I.held("down") then v else 0)
		if held and S.high then
			if dy ~= 0 then S.lift(dy * 0.5) end
		elseif dx ~= 0 or dy ~= 0 then S.move(dx, dy) end
		if held and S.held.dead then S.release() V.say("This piece could not be made.") return true end
		if held then
			local r = (if I.held("tab_left") then 1 else 0) - (if I.held("tab_right") then 1 else 0)
			-- A tap is 15 degrees, holding turns freely.
			if I.pressed("tab_left") then S.snap(1) elseif I.pressed("tab_right") then S.snap(-1) end
			self.turning = if r ~= 0 then self.turning + dt else 0
			if self.turning > 0.35 then S.turn(r * 1.6 * math.min(dt, 0.05)) end
			if I.pressed("accept") or click then S.release() V.say("Placed.")
			elseif I.pressed("alt") and S.high then V.say(if S.surface() then "On the surface." else "Nothing found under it.")
			elseif I.pressed("alt") then S.remove() V.say("Removed.")
			elseif I.pressed("extra") then S.high = not S.high
			elseif I.pressed("back") then S.undo() V.say("Put back.") end
			return true
		end
		if I.pressed("tab_left") then S.change(-1)
		elseif I.pressed("tab_right") then S.change(1)
		elseif I.pressed("accept") or click then if not S.pick() then V.say("Nothing here to pick up.") end
		elseif I.pressed("alt") then if S.remove() then V.say("Removed.") else V.say("Nothing here to remove.") end
		elseif I.pressed("extra") then if not C.toggle() then V.say("No furniture list found.") end
		elseif I.pressed("back") then if S.dirty then S.asking = true else o.discard() end end
		return true
	end
	function V.draw(self)
		local W, H = D.width(), D.height()
		if C.open then C.draw(W, H, I.device() == "pad") return end
		local target = S.near()
		for _, i in o.items() do
			if i.hidden or i.req or i.z < S.floor() - 0.35 or i.z > S.floor() + 2.1 then continue end
			local x, y = M.spot(W, H, S, i.x, i.y, i.z)
			if x < 0 or y < 0 or x > W or y > H then continue end
			local on = i == target
			-- A round dot is seven sprites and a frame holds 360: only the chosen piece gets one.
			if on then D.round_rect(x - 15, y - 15, 30, 30, 15, CORAL) else D.rect(x - 5, y - 5, 10, 10, soft(CREAM, 0.8)) end
		end
		if not S.held then
			local x, y = M.spot(W, H, S, S.x, S.y, S.floor())
			D.rect(x - 14, y - 1.5, 28, 3, CREAM)
			D.rect(x - 1.5, y - 14, 3, 28, CREAM)
		end
		local pad = I.device() == "pad"
		D.round_rect(60, 70, 520, 118, 16, PLUM)
		D.text("Yacht Interior", 90, 86, { size = 44, color = CREAM, face = "condensed" })
		D.text(S.name(), 90, 142, { size = 26, color = soft(CREAM, 0.8) })
		local hint
		if S.asking then
			local w, h = 760, 250
			local x, y = (W - w) / 2, (H - h) / 2
			D.round_rect(x, y, w, h, 16, soft(PLUM, 0.96))
			D.text("Save this interior?", x + 36, y + 30, { size = 42, color = CREAM, face = "condensed" })
			D.text("It returns on every yacht you get back.", x + 36, y + 96, { size = 25, color = soft(CREAM, 0.8) })
			D.text(if pad then "A  Save     X  Discard     B  Keep editing" else "Enter  Save     Space  Discard     Backspace  Keep editing", x + 36, y + 150, { size = 25, color = CREAM, face = "bold", max_width = w - 72 })
			D.text((if pad then "Y" else "F") .. "  Back to the factory interior", x + 36, y + 194, { size = 25, color = soft(CREAM, 0.8), face = "bold" })
			return
		elseif S.held then
			hint = if pad then "Stick  " .. (if S.high then "Height" else "Move") .. "    LB/RB  Turn    Y  " .. (if S.high then "Move" else "Height") .. "    A  Place    X  " .. (if S.high then "On surface" else "Remove") .. "    B  Undo"
				else "Mouse/Arrows  " .. (if S.high then "Height" else "Move") .. "    Q/E  Turn    F  " .. (if S.high then "Move" else "Height") .. "    Enter  Place    Space  " .. (if S.high then "On surface" else "Remove") .. "    Backspace  Undo"
		else
			hint = if pad then "Stick  Look around    A  Pick up    Y  Add furniture    X  Remove    LB/RB  Deck    B  Done"
				else "Mouse/Arrows  Look around    Enter  Pick up    F  Add furniture    Space  Remove    Q/E  Deck    Backspace  Done"
		end
		local w = 1420
		D.round_rect((W - w) / 2, H - 120, w, 60, 14, PLUM)
		D.text(if self.t - self.note_at < 1.6 then self.note else hint, W / 2, H - 106, { size = 25, color = CREAM, face = "bold", align = "center", max_width = w - 50 })
	end
	UI.focus(V)
	return V
end
return M
