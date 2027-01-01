-- Finds the captain a way over the water: around land, around bridges the yacht does not fit under, and
-- around other boats. The game's boat task only steers in a straight line to a point; this says which point.
-- The water is felt in squares, a few per frame. What is not loaded yet counts as open, and is felt again on the way.
-- A low bridge may be one that opens: he waits before it, and only goes round when it stays shut (S.gate).
-- G (the game): water(x,y), bed(x,y), hit(ax,ay,az,bx,by,bz) -> height of what is in the way or nil,
-- boats(x,y,r) -> list of {h,x,y,vx,vy,r}; log(text);
-- bridges: what is known of earlier trips, {x,y,n} with n>0 opens and n<0 the times it stayed shut; save(bridges).
local R={}
R.CELL,R.NEAR,R.FAR=12,230,900 -- metres
R.WORK=9 -- squares felt per frame
local HALF=6.5 -- half the width of the hull, with some room
local WIDE=17 -- cutting a corner: the stern swings out as well
local DIRS={{1,0,1},{-1,0,1},{0,1,1},{0,-1,1},{1,1,1.42},{1,-1,1.42},{-1,1,1.42},{-1,-1,1.42}}
function R.new(G)
    local S={}
    local C=R.CELL
    local cells={} -- key -> {level (1: water and bottom, 2: also what stands in it or hangs over it), open}
    local bans={} -- where he got stuck, for this trip
    local goal,plan,path,leg,top,boats
    local low -- a bridge that is too low: for the message
    local known=G.bridges or {}
    local closest -- we have been to the goal
    local shut={} -- stayed shut on this trip
    local work=0
    boats={}
    local function key(i,j) return i*100000+j end
    local function at(x) return math.floor(x/C+.5) end
    function S.reset() cells,bans,shut,path,plan,leg,goal,low,closest={},{},{},nil,nil,nil,nil,nil,nil end
    function S.low() return low end
    function S.top(z) top=z end
    local function bridge(x,y)
        for _,q in known do if (q[1]-x)^2+(q[2]-y)^2<70^2 then return q end end
        return
    end
    -- What going under this one costs, in metres; nil: not at all.
    local function toll(x,y)
        for _,q in shut do if (q[1]-x)^2+(q[2]-y)^2<70^2 then return nil end end
        local q=bridge(x,y)
        return if not q then 300 elseif q[3]>0 then 30 elseif q[3]<=-2 then nil else 900
    end
    -- One square: is there water, deep enough, with nothing in it and nothing too low over it? Second: only a bridge.
    local function feel(i,j,level,narrow)
        work+=if level>1 then 1 else .25
        local x,y=i*C,j*C
        local z=G.water(x,y)
        if not z then return false end
        local bed=G.bed(x,y)
        if bed and bed>z-2.2 then return false end
        if level<2 then return true end
        local high=top or 9.5
        local h=if narrow then 3.5 else C/2
        local over=G.hit(x,y,z+.8,x,y,high)
        for _,q in {high-.4,(z+high)/2,z+1.4} do
            if over then break end
            over=G.hit(x-h,y,q,x+h,y,q) or G.hit(x,y-h,q,x,y+h,q)
        end
        if over then
            if over>z+3 and not low then
                low={x,y}
                G.log(string.format("captain: something %.1f m above the water at %.0f %.0f, we need %.1f",over-z,x,y,high-z))
            end
            return false,over>z+2.6 and not (G.hit(x-h,y,z+1.4,x+h,y,z+1.4) or G.hit(x,y-h,z+1.4,x,y+h,z+1.4))
        end
        return true
    end
    local function open(i,j,sx,sy)
        local k=key(i,j)
        if bans[k] then return false end
        local x,y=i*C,j*C
        local d=math.max(math.abs(x-sx),math.abs(y-sy))
        local want=if d<R.NEAR then 2 elseif d<R.FAR then 1 else 0
        local c=cells[k]
        if not c or (c.open and c.level<want) then
            if want==0 then return true end
            local free,over=feel(i,j,want)
            c={level=want,open=free,gate=not free and over==true}
            cells[k]=c
        end
        if c.gate then
            local m=toll(x,y)
            return m~=nil,m
        end
        return c.open
    end
    -- Lying still or nearly: those we go around. The others move on, for them we slow down (S.ahead).
    local function busy(x,y)
        for _,b in boats do
            if b.vx^2+b.vy^2<1 and (b.x-x)^2+(b.y-y)^2<(b.r+HALF+3)^2 then return true end
        end
        return false
    end
    function S.seen(list) boats=list end
    -- Starts looking for a way from here to there. near: close enough to the goal.
    function S.start(x,y,gx,gy,near)
        if goal and (goal[1]-gx)^2+(goal[2]-gy)^2>625 then low,closest=nil,nil end
        goal={gx,gy}
        local i,j=at(x),at(y)
        local d=math.sqrt((gx-x)^2+(gy-y)^2)
        closest=math.min(closest or d,d)
        plan={x=x,y=y,near=near,n=0,heap={},g={[key(i,j)]=0},from={},shut={},best=d,start=d,bestCell=nil}
        table.insert(plan.heap,{d,i,j})
    end
    function S.busy() return plan~=nil end
    local function push(heap,q)
        local n=#heap+1
        heap[n]=q
        while n>1 do
            local m=n//2
            if heap[m][1]<=heap[n][1] then break end
            heap[m],heap[n]=heap[n],heap[m]
            n=m
        end
    end
    local function pop(heap)
        local q=heap[1]
        local e=table.remove(heap)
        if #heap>0 then
            heap[1]=e
            local n=1
            while true do
                local m=n*2
                if not heap[m] then break end
                if heap[m+1] and heap[m+1][1]<heap[m][1] then m+=1 end
                if heap[n][1]<=heap[m][1] then break end
                heap[m],heap[n]=heap[n],heap[m]
                n=m
            end
        end
        return q
    end
    -- Room for the hull along a straight line, over squares that are known to be open.
    local function clear(ax,ay,bx,by)
        local d=math.sqrt((bx-ax)^2+(by-ay)^2)
        if d<1 then return true end
        local ux,uy=(bx-ax)/d,(by-ay)/d
        local s=0
        while s<=d do
            for _,w in {0,HALF,-HALF,WIDE,-WIDE} do
                local x,y=ax+ux*s-uy*w,ay+uy*s+ux*w
                local k=key(at(x),at(y))
                local c=cells[k]
                if bans[k] or (c and not c.open) then if s>C or (c and c.gate) then return false end end
            end
            if s>C and busy(ax+ux*s,ay+uy*s) then return false end
            s+=C/2
        end
        return true
    end
    local function finish(q)
        local list={}
        local k=key(q[1],q[2])
        local i,j=q[1],q[2]
        while true do
            table.insert(list,1,{i*C,j*C})
            local f=plan.from[k]
            if not f then break end
            i,j=f[1],f[2]
            k=key(i,j)
        end
        if q.goal then table.insert(list,{goal[1],goal[2]}) end
        path,leg={list=list,n=1,whole=q.goal==true},nil
        plan=nil
    end
    -- Every frame while it looks. nil: still looking; true: there is a way (S.leg); false: none.
    function S.step()
        if not plan then return path~=nil end
        work=0
        local steps=0
        while work<R.WORK and steps<120 do
            steps+=1
            local q=pop(plan.heap)
            if not q or plan.n>9000 then
                -- As near as it goes, when that is nearer than here.
                local b=plan.bestCell
                if b and plan.best<plan.start-25 then finish(b) return true end
                plan,path=nil,nil
                return false
            end
            local i,j=q[2],q[3]
            local k=key(i,j)
            if plan.shut[k] then continue end
            plan.shut[k]=true
            plan.n+=1
            local x,y=i*C,j*C
            local left=math.sqrt((goal[1]-x)^2+(goal[2]-y)^2)
            if plan.n>1 and left<plan.best then plan.best,plan.bestCell=left,{i,j} end
            if left<=math.max(plan.near,C) then
                -- A long way round is no way: a place on land would have him sail along the whole coast.
                if plan.g[k]>(if closest<400 then closest*1.6+200 else closest*2.5+700) then plan,path=nil,nil return false end
                finish({i,j,goal=clear(x,y,goal[1],goal[2])})
                return true
            end
            local tight=0
            local around,extra={},{}
            for n,o in DIRS do
                local ok,m=open(i+o[1],j+o[2],plan.x,plan.y)
                ok=ok and not busy((i+o[1])*C,(j+o[2])*C)
                around[n],extra[n]=ok,m or 0
                if not ok then tight+=1 end
            end
            for n,o in DIRS do
                local a,b=i+o[1],j+o[2]
                local m=key(a,b)
                -- Not diagonally past a corner.
                local ok=around[n] and (n<5 or (around[if o[1]>0 then 1 else 2] and around[if o[2]>0 then 3 else 4]))
                if ok and not plan.shut[m] then
                    local g=plan.g[k]+extra[n]+o[3]*C*(1+tight*.8) -- rather in the middle of the water
                    if not plan.g[m] or g<plan.g[m] then
                        plan.g[m],plan.from[m]=g,{i,j}
                        push(plan.heap,{g+math.sqrt((goal[1]-a*C)^2+(goal[2]-b*C)^2)*1.02,a,b})
                    end
                end
            end
        end
        return nil
    end
    -- The point to steer for from here, and how sharp the turn after it is.
    function S.leg(x,y)
        if not path then return end
        local list=path.list
        local near,far=path.n,nil
        for n=path.n,math.min(#list,path.n+12) do
            local d=(list[n][1]-x)^2+(list[n][2]-y)^2
            if not far or d<far then near,far=n,d end
        end
        path.n=near
        path.off=math.sqrt(far or 0)
        local to=math.min(near+1,#list)
        for n=near+2,#list do
            local d=math.sqrt((list[n][1]-x)^2+(list[n][2]-y)^2)
            if d>260 then break end
            if not clear(x,y,list[n][1],list[n][2]) then break end
            to=n
        end
        leg=list[to]
        return leg[1],leg[2],to==#list
    end
    -- The way still to go, from here: for the map and for how long it takes.
    function S.rest(x,y)
        if not path then return end
        local out={{x,y}}
        for n=path.n+1,#path.list do table.insert(out,path.list[n]) end
        return out
    end
    function S.whole() return path~=nil and path.whole end
    function S.off() return path and path.off or 0 end
    -- Feels the way ahead again now that it is nearer. False: something is in the way after all.
    function S.check(x,y)
        if not path then return true end
        work=0
        local list=path.list
        for n=path.n+1,#list do
            local q=list[n]
            local d=math.sqrt((q[1]-x)^2+(q[2]-y)^2)
            if d>R.NEAR or work>R.WORK then break end
            if (n<#list or not path.whole) and not open(at(q[1]),at(q[2]),x,y) then return false end
            if d>C*1.5 and d<200 and busy(q[1],q[2]) then return false end
        end
        return true
    end
    -- A bridge on our way that is too low as it is now: how far off, and where. Nil when it is open or there is none.
    function S.gate(x,y)
        if not path then return end
        local list=path.list
        local first
        for n=path.n,#list do
            local q=list[n]
            local d=math.sqrt((q[1]-x)^2+(q[2]-y)^2)
            if d>130 then break end
            local i,j=at(q[1]),at(q[2])
            local c=cells[key(i,j)]
            if c and c.gate then
                if feel(i,j,2,true) then
                    if not c.was then c.was=true S.remember(q[1],q[2],true) end
                elseif d>9 or first then first=first or {d,q[1],q[2]} end
            end
        end
        if first then return first[1],first[2],first[3] end
        return
    end
    function S.remember(x,y,opens)
        local q=bridge(x,y)
        if not q then q={x,y,0} table.insert(known,q) end
        local was=q[3]
        q[3]=if opens then 1 else math.min(q[3],0)-1
        if not opens then table.insert(shut,{x,y}) end
        if was~=q[3] then
            G.log(string.format("captain: the bridge at %.0f %.0f %s",x,y,if opens then "opens" else "stays shut"))
            if G.save then G.save(known) end
        end
    end
    -- Stuck here: whatever it is just before the bow, not that way again.
    function S.ban(x,y,hd)
        for _,d in {20,30} do
            for _,w in {-8,0,8} do
                bans[key(at(x-math.sin(hd)*d-math.cos(hd)*w),at(y+math.cos(hd)*d-math.sin(hd)*w))]=true
            end
        end
    end
    -- Room to keep to the right of one that comes towards us: a point to steer for, or nil.
    function S.dodge(x,y,hd)
        for _,w in {32,-32} do
            local a,b=x-math.sin(hd)*60+math.cos(hd)*w,y+math.cos(hd)*60+math.sin(hd)*w
            if clear(x,y,a,b) then return a,b end
        end
        return
    end
    -- Another boat before the bow, now or in a few seconds: how far off (from bow to boat), and does it lie still?
    function S.ahead(x,y,hd,v)
        local fx,fy=-math.sin(hd),math.cos(hd)
        local near,still,meets
        for _,b in boats do
            for _,s in {0,3,6} do
                local dx,dy=b.x+b.vx*s-x-fx*v*s,b.y+b.vy*s-y-fy*v*s
                local a,w=dx*fx+dy*fy,math.abs(dy*fx-dx*fy)
                local d=a-14-b.r
                if a>0 and w<HALF+b.r+2 and d<v*5+15 then
                    -- Later on: the way we still have until then counts as well.
                    d+=v*s
                    if not near or d<near then near,still,meets=d,b.vx^2+b.vy^2<1,b.vx*fx+b.vy*fy<-1 end
                end
            end
        end
        return near,still,meets
    end
    return S
end
-- The game side of it.
function R.game(N,F,log)
    local hit,point,normal,entity=buffer.create(32),buffer.create(64),buffer.create(64),buffer.create(32)
    local ship
    local kinds={}
    local G={log=log}
    function G.own(h) ship=h end
    G.water,G.bed=F.water,F.ground
    function G.hit(ax,ay,az,bx,by,bz)
        local ray=N("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE","v3,v3,i32,h,i32->i32",ax,ay,az,bx,by,bz,-1,ship,4)
        if N("SHAPETEST::GET_SHAPE_TEST_RESULT","i32,buf,buf,buf,buf,b->u32",ray,hit,point,normal,entity,false)~=2 or buffer.readi32(hit,0)==0 then return nil end
        local h=buffer.tostring(entity):sub(1,16)
        -- Boats and whoever is on them move on; those are looked at separately.
        if h~=string.rep("\0",16) and vise.native.handle_valid(h) and N("ENTITY::DOES_ENTITY_EXIST","h->b",h)
            and (N("ENTITY::IS_ENTITY_A_VEHICLE","h->b",h) or N("ENTITY::IS_ENTITY_A_PED","h->b",h)) then return nil end
        return buffer.readf32(point,8)
    end
    -- Half the length and the height above its middle, from the game's own measurements.
    local function size(m)
        if kinds[m]==nil then
            local boat=N("VEHICLE::IS_THIS_MODEL_A_BOAT","u64->b",m) or N("VEHICLE::_IS_THIS_MODEL_A_JETSKI","u64->b",m)
            local k=boat and {8,3}
            if boat then
                pcall(N,"MISC::GET_MODEL_DIMENSIONS","u64,buf,buf->",m,normal,point)
                local y,z=buffer.readf32(point,4),buffer.readf32(point,8)
                if y>1 and y<60 then k[1]=y end
                if z>.3 and z<40 then k[2]=z end
            end
            kinds[m]=k or false
        end
        return kinds[m]
    end
    function G.height(h)
        local k=size(N("ENTITY::GET_ENTITY_MODEL","h->u64",h))
        return if k and k[2]>4 then k[2] else 9
    end
    function G.boats(x,y,r)
        local list={}
        for h in F.vessels(x,y,0,r) or {} do
            if h~=ship then
                local k=size(N("ENTITY::GET_ENTITY_MODEL","h->u64",h))
                if k then
                    local a,b,c=F.at(h)
                    if math.abs(c)<5 then
                        local u,v=N("ENTITY::GET_ENTITY_VELOCITY","h,i32->v3",h,-1)
                        table.insert(list,{h=h,x=a,y=b,vx=u or 0,vy=v or 0,r=math.min(k[1],20)})
                    end
                end
            end
        end
        return list
    end
    return G
end
return R
