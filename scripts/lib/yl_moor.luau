-- Lying straight along a quay or jetty. Finds the edge nearby by feeling from above, a few places per frame,
-- and works out where the hull should lie: parallel to it, a step away.
-- G: top(x,y) -> height above the water of what is solid there (nil: open water), deep(x,y) -> true with enough water,
-- free(x,y,hd) -> true without other boats there.
local M={}
M.SIDE,M.GAP,M.LONG=5.3,.9,13.6 -- half the width, room for fenders, half the length
M.REACH=26
M.WORK=24
function M.new(G)
    local S={}
    -- There are no coroutines here: what was felt is remembered, and the search starts again every frame until it is
    -- through. Only the feeling itself costs time.
    local LATER="later"
    local known,args={},nil
    local left=0
    local function ask(kind,x,y)
        local k=string.format("%s%.2f,%.2f",kind,x,y)
        if known[k]==nil then
            left-=1
            if left<0 then error(LATER,0) end
            local v
            if kind=="s" then
                local z=G.top(x,y)
                v=z~=nil and z>.4 and z<4.5
            else v=G.deep(x,y)==true end
            known[k]=v
        end
        return known[k]
    end
    local function solid(x,y)
        -- Not our own yacht, and what stands on it.
        local dx,dy=x-args[1],y-args[2]
        local c,s=math.cos(args[3]),math.sin(args[3])
        if math.abs(dx*c+dy*s)<M.SIDE+.3 and math.abs(dy*c-dx*s)<M.LONG+.6 then return false end
        return ask("s",x,y)
    end
    -- How far off the edge is in this direction; nil when it is open that far.
    local function feel(x,y,a,far,step)
        local dx,dy=math.cos(a),math.sin(a)
        for d=2,far,step do
            if solid(x+dx*d,y+dy*d) then
                for f=d-step+.25,d,.25 do if solid(x+dx*f,y+dy*f) then return f end end
                return d
            end
        end
        return
    end
    local function look(x,y,hd)
        local best,at
        for i=0,23 do
            local a=i*math.pi/12
            local d=feel(x,y,a,math.min(M.REACH,(best or M.REACH)+1),1.5)
            if d and (not best or d<best) then best,at=d,a end
        end
        if not best then return false,"open water all round" end
        -- Along that edge: is it straight?
        local nx,ny=math.cos(at),math.sin(at)
        local pts={}
        for _,s in {0,-3,3,-6,6,-9,9} do
            local d=feel(x-ny*s,y+nx*s,at,best+9,1.5)
            if d then table.insert(pts,{s,d}) end
        end
        if #pts<4 then return false,"too short an edge" end
        local n,ms,md,sd,ss=#pts,0,0,0,0
        for _,p in pts do ms+=p[1]/n md+=p[2]/n end
        for _,p in pts do sd+=(p[1]-ms)*(p[2]-md) ss+=(p[1]-ms)^2 end
        local k=sd/ss
        local off=0
        for _,p in pts do off=math.max(off,math.abs(p[2]-md-k*(p[1]-ms))) end
        if off>1.1 or math.abs(k)>1.2 then return false,string.format("edge is not straight, %.1f m",off) end
        -- The edge runs along (tx,ty); (ux,uy) points from the water to it.
        local w=math.sqrt(1+k*k)
        local tx,ty=(-ny+nx*k)/w,(nx+ny*k)/w
        local ux,uy=-ty,tx
        if ux*nx+uy*ny<0 then ux,uy=-ux,-uy end
        local ex,ey=x-ny*ms+nx*md,y+nx*ms+ny*md
        local away=(ex-x)*ux+(ey-y)*uy
        -- Of the two ways to lie, the one nearest to how we lie now.
        local to=math.atan2(-tx,ty)
        if math.cos(to-hd)<0 then to+=math.pi end
        to=math.atan2(math.sin(to),math.cos(to))
        for _,s in {0,6,-6,12,-12} do
            local cx,cy=x+ux*(away-M.SIDE-M.GAP)+tx*s,y+uy*(away-M.SIDE-M.GAP)+ty*s
            local ok=G.free(cx,cy,to)
            for a=-M.LONG,M.LONG,3.4 do
                if not ok then break end
                for _,b in {-M.SIDE,0,M.SIDE} do
                    local px,py=cx+tx*a+ux*b,cy+ty*a+uy*b
                    if solid(px,py) or not ask("d",px,py) then ok=false break end
                end
            end
            if ok then return {x=cx,y=cy,hd=to,off=away} end
        end
        return false,"no room along it"
    end
    function S.start(x,y,hd)
        known,args={},{x,y,hd}
    end
    -- nil: still feeling; false,why; or {x,y,hd}
    function S.step()
        if not args then return false,"not started" end
        left=M.WORK
        local ok,r,why=pcall(look,args[1],args[2],args[3])
        if not ok and r==LATER then return nil end
        args=nil
        if not ok then return false,tostring(r) end
        return r,why
    end
    return S
end
-- Slides the hull gently to where it should lie: the speeds for this frame, and whether it is there.
function M.glide(x,y,hd,q)
    local dx,dy=q.x-x,q.y-y
    local d=math.sqrt(dx*dx+dy*dy)
    local turn=math.atan2(math.sin(q.hd-hd),math.cos(q.hd-hd))
    local v=if d<.05 then 0 else math.min(d*.4,1.3)
    -- First turn, then come alongside: otherwise a corner touches the quay.
    if math.abs(turn)>.12 then v=math.min(v,.35) end
    return if d>0 then dx/d*v else 0,if d>0 then dy/d*v else 0,math.clamp(turn*.5,-.14,.14),d<.3 and math.abs(turn)<.03
end
return M
