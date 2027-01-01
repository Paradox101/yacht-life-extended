-- What the thrusters sound and look like. The game's own engine cannot be revved from a script (tried 2026-12-29).
-- E: play(file,x,y,z)->id  move(id,x,y,z)  quiet(id)  ears()
--    foam(h,name,x,y,z,turn,size)->id  alive(id)  still(id)  low(h)-> height of the water seen from the ship's own middle
--    at(h)->x,y,z  log(text)
local M={}
M.LONG,M.OVER=12,.5 -- seconds of thruster.wav, and how long two of them overlap (tools/thruster_sound.py)
M.FOAM="veh_boat_bow" -- veh_boat_wash starts too, but nothing is seen of it
M.SIZE=.8 -- 1.4 was nearly as wide as the yacht
function M.new(E)
    local S={}
    local sound,again,foam,ship,side,look,told=nil,0,{},nil,0,0,false
    local function clear() for _,id in foam do E.still(id) end table.clear(foam) end
    function S.stop()
        if sound then
            E.quiet(sound) sound=nil
            local x,y,z
            if ship then x,y,z=E.at(ship) end
            if x then E.play("yacht_sounds/thruster_end.wav",x,y,z) end
        end
        clear() ship,again=nil,0
    end
    -- to: -1 port, 1 starboard. size: {half width, half length}
    function S.step(h,to,size,now)
        if h~=ship or to~=side then clear() look=0 end
        ship,side=h,to
        local x,y,z=E.at(h)
        E.ears()
        if now>=again then
            sound=E.play("yacht_sounds/thruster.wav",x,y,z)
            again=now+(if sound then M.LONG-M.OVER else 2)
        elseif sound then E.move(sound,x,y,z) end
        if now>=look then
            look=now+1
            local all=#foam>0
            for _,id in foam do all=all and E.alive(id) end
            if not all then
                clear()
                -- The water is thrown out on the side the yacht moves away from, at the bow and at the stern.
                for _,a in {.7,-.75} do
                    local id=E.foam(h,M.FOAM,-to*size[1]*(if a>0 then .55 else .85),a*size[2],E.low(h)+.1,math.pi/2*to,M.SIZE)
                    if id then table.insert(foam,id) end
                end
            end
            if not told then told=true E.log(string.format("thrusters: sound %s, foam %d",if sound then "on" else "failed",#foam)) end
        end
    end
    return S
end
return M
