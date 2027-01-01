-- Where can the yacht come to you? The nearest deep water with a straight way in from open sea.
-- Looks at a few places per frame, so the game does not stutter.
local B={}
B.RUN={140,110,85,55} -- metres of clear water he comes in over
B.FAR=320
function B.new(F)
    local S={}
    local t
    local seen={places=0,open=0,ways=0}
    -- What was looked at last time, for the log.
    function S.why() return string.format("%d places, %d with water, %d ways in tried",seen.places,seen.open,seen.ways) end
    function S.busy() return t~=nil end
    function S.stop() t=nil end
    -- far: no further than this; own: our yacht, which is not in its own way.
    function S.start(x,y,far,own)
        local list={}
        for r=14,far or B.FAR,(if far and far<60 then 6 else 14) do
            local n=math.clamp(math.floor(r/7),8,24)
            for i=0,n-1 do local a=i*math.pi*2/n+r table.insert(list,{x+math.cos(a)*r,y+math.sin(a)*r}) end
        end
        seen={places=#list,open=0,ways=0}
        t={x=x,y=y,list=list,n=0,way=0,own=own}
    end
    local function open(x,y) local bed=F.ground(x,y) return F.water(x,y)~=nil and not (bed and bed>-2.2) end
    -- Clear for the hull: the middle and both sides.
    local function lane(x,y,dx,dy,run)
        for d=12,run+16,12 do
            for _,s in {0,9,-9} do if not open(x+dx*d-dy*s,y+dy*d+dx*s) then return false end end
        end
        return true
    end
    -- No other boats where we want to lie, nor on the way in.
    local function free(x,y,dx,dy,own)
        if not F.vessels then return true end
        for _,d in {0,24,48} do
            local there=F.vessels(x+dx*d,y+dy*d,0,15)
            if there then for h in there do if h~=own then return false end end end
        end
        return true
    end
    -- Once more from close by, when all of the water there is loaded.
    function S.check(q,own) return lane(q.x,q.y,q.dx,q.dy,q.run) and free(q.x,q.y,q.dx,q.dy,own) and F.deep(q.x,q.y,q.hd,true)~=nil end
    -- Home: straight in along the quay he already knows, bow first or, when that is shut, from the other side.
    function S.straight(q,own)
        for _,flip in {0,math.pi} do
            for _,turn in {0,.15,-.15,.35,-.35,.6,-.6} do
                local a=q.hd+flip+turn
                local dx,dy=math.sin(a),-math.cos(a) -- from the berth outwards, over the stern
                for _,run in {120,80,50} do
                    local ok=true
                    for d=16,run+16,8 do
                        for _,s in {0,4.5,-4.5} do if not open(q.x+dx*d-dy*s,q.y+dy*d+dx*s) then ok=false break end end
                        if not ok then break end
                    end
                    if ok and free(q.x,q.y,dx,dy,own) then
                        return {x=q.x,y=q.y,sx=q.x+dx*run,sy=q.y+dy*run,hd=math.atan2(math.sin(a),math.cos(a)),dx=dx,dy=dy,run=run,home=true}
                    end
                end
            end
        end
        return
    end
    -- Room to swim and dive: clear water all round, a bottom you can see, as near to that beach as possible.
    B.SWIM={4,20}
    local swim
    function S.anchorage(x,y,bx,by,own)
        local list={}
        for r=0,270,30 do
            local n=if r==0 then 1 else math.floor(r/12)
            for i=0,n-1 do
                local a=i*math.pi*2/n
                local u,v=x+math.cos(a)*r,y+math.sin(a)*r
                table.insert(list,{u,v,(u-bx)^2+(v-by)^2})
            end
        end
        table.sort(list,function(a,b) return a[3]<b[3] end)
        swim={list=list,n=0,own=own}
    end
    local function calm(x,y,own)
        local bed=F.ground(x,y)
        if not F.water(x,y) or not bed or bed>-B.SWIM[1] or bed<-B.SWIM[2] then return false end
        for i=0,7 do
            local a=i*math.pi/4
            for _,r in {14,26} do
                local u,v=x+math.cos(a)*r,y+math.sin(a)*r
                local d=F.ground(u,v)
                if not F.water(u,v) or (d and d>-2.6) then return false end
            end
        end
        local there=F.vessels and F.vessels(x,y,0,34)
        if there then for h in there do if h~=own then return false end end end
        return true,-bed
    end
    -- nil: still looking; false: none; or {x,y,depth}
    function S.swimming()
        if not swim then return false end
        for _=1,6 do
            swim.n+=1
            local q=swim.list[swim.n]
            if not q then swim=nil return false end
            local ok,depth=calm(q[1],q[2],swim.own)
            if ok then swim=nil return {x=q[1],y=q[2],depth=depth} end
        end
        return nil
    end
    -- nil: still looking; false: nothing; or {x,y (the spot), sx,sy,hd (where the yacht starts)}
    function S.step()
        if not t then return false end
        for _=1,6 do
            if t.way==0 then
                t.n+=1
                local q=t.list[t.n]
                if not q then t=nil return false end
                if open(q[1],q[2]) then t.way=1 seen.open+=1 end
            else
                local q=t.list[t.n]
                -- Away from the player first, then to both sides.
                local out=math.atan2(q[2]-t.y,q[1]-t.x)
                local turn=({0,.5,-.5,1,-1,1.5,-1.5})[t.way]
                if not turn then t.way=0 continue end
                t.way+=1
                seen.ways+=1
                local dx,dy=math.cos(out+turn),math.sin(out+turn)
                for _,run in B.RUN do
                    if lane(q[1],q[2],dx,dy,run) then
                        local sx,sy=q[1]+dx*run,q[2]+dy*run
                        local hd=math.atan2(dx,-dy) -- bow towards the spot
                        if F.deep(sx,sy,hd) and F.deep(q[1],q[2],hd,true) and free(q[1],q[2],dx,dy,t.own) then
                            t=nil
                            return {x=q[1],y=q[2],sx=sx,sy=sy,hd=hd,dx=dx,dy=dy,run=run}
                        end
                    end
                end
                return nil -- that was a lot of looking for one frame
            end
        end
        return nil
    end
    return S
end
return B
