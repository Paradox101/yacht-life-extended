-- Bow and stern thrusters. At the helm, nearly still: hold 1 (LB) to go to port, 2 (RB) to go to starboard.
-- Steering and throttle keep working meanwhile.
-- E: at(h)->x,y  heading(h)  velocity(h)->x,y  push(h,x,y,turn)  steer()-> -1 (left) to 1 (right)
--    room(h,side,half,long) -> free metres beside the hull on that side (nil: open)  say(text)  log(text)
local M={}
M.SIZE={dibnah={3.6,12.8},calder={4.4,10.5},yakuruna={3.9,14}} -- half the width, half the length
M.SLOW=1.4 -- m/s ahead or astern: above this they do nothing
M.TOP,M.UP,M.DOWN=1,.5,.8 -- m/s sideways, and how fast it comes and goes
M.TURN,M.SWING=.14,.12 -- rad/s while steering, and how fast that comes and goes
M.KEEP=.4 -- this much water stays between the hull and what lies there
function M.new(E)
    local S={active=false}
    local v,ship,look,gap,told,hinted=0,nil,0,nil,false,false
    local w,before=0,nil
    function S.stop() v,S.active,told,look,gap,w,before=0,false,false,0,nil,0,nil end
    -- allow: the player steers this yacht and nothing else is going on. want: -1 port, 1 starboard, 0 nothing.
    function S.step(h,id,allow,want,now,dt)
        if h~=ship then S.stop() ship=h end
        if not h or not allow then S.stop() return end
        local hd=E.heading(h)
        -- How fast it is turning already, so taking over is not felt.
        local spin=if before and dt>0 then math.atan2(math.sin(hd-before),math.cos(hd-before))/dt else 0
        before=hd
        local vx,vy=E.velocity(h)
        local ahead=-vx*math.sin(hd)+vy*math.cos(hd)
        if math.abs(ahead)>M.SLOW then S.stop() return end
        if not hinted then hinted=true E.say("Hold 1 or 2 (LB or RB) to move the yacht sideways.") end
        if want==0 and v==0 then S.active,told,look=false,false,0 return end
        local side=if want~=0 then want elseif v<0 then -1 else 1
        if v~=0 and side*v<0 then side=if v<0 then -1 else 1 want=0 end -- first stop, then the other way
        if not S.active then S.active,look,w=true,0,math.clamp(spin,-.4,.4) E.log("thrusters "..(if side<0 then "to port" else "to starboard")) end
        if now>=look or S.side~=side then
            look,S.side=now+.12,side
            local q=M.SIZE[id] or M.SIZE.calder
            gap=E.room(h,side,q[1],q[2])
        end
        local most=if gap then math.clamp((gap-M.KEEP)*.6,0,M.TOP) else M.TOP
        local goal=side*(if want~=0 then most else 0)
        local rate=(if math.abs(goal)>math.abs(v) then M.UP else M.DOWN)*math.min(dt,.1)
        v+=math.clamp(goal-v,-rate,rate)
        if math.abs(v)>most then v=side*most end -- never faster than there is room for
        if want~=0 and most<.03 then
            v=0
            if not told then told=true E.say("No more room on that side.") end
        end
        if want==0 and math.abs(v)<.02 then v=0 end
        local turn=-math.clamp(E.steer(),-1,1)*M.TURN
        w+=math.clamp(turn-w,-M.SWING*math.min(dt,.1),M.SWING*math.min(dt,.1))
        E.push(h,-ahead*math.sin(hd)+v*math.cos(hd),ahead*math.cos(hd)+v*math.sin(hd),w)
        return v
    end
    return S
end
-- Feels beside the hull, at five places along it and just above the water and at deck height.
-- ray(ax,ay,az,bx,by,bz) -> x,y of the first thing there that is not this yacht.
function M.feel(ray,x,y,z,hd,side,half,long)
    local c,s=math.cos(hd),math.sin(hd)
    local best
    for _,a in {-.85,-.45,0,.45,.8} do
        for _,up in {.5,1.7} do
            local from,to=half-.4,half+2.4
            local px,py=x-s*a*long,y+c*a*long
            local u,w=ray(px+c*side*from,py+s*side*from,z+up,px+c*side*to,py+s*side*to,z+up)
            if u then
                local d=((u-px)*c+(w-py)*s)*side-half
                if not best or d<best then best=d end
            end
        end
    end
    return best
end
return M
