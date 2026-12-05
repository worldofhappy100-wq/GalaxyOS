local M={}
function M.key(x,y,z) return ("%d,%d,%d"):format(x,y,z) end
local dirs={{0,-1},{1,0},{0,1},{-1,0}}
function M.color(name,p)
    if not name then return p.panel end
    if name=="air" or name=="minecraft:air" then return p.background end
    if name:find("water",1,true) then return p.logo end
    if name:find("lava",1,true) then return p.warning end
    if name:find("leaves",1,true) then return p.good end
    if name:find("ore",1,true) then return p.gold end
    if name:find("dirt",1,true) or name:find("log",1,true) then return p.accentSoft end
    return p.border
end
function M.draw(v,robot,layer,zoom,first,quality,enhanced)
    local p,at=v.p,robot.pose
    local w,h=v.w*2,(v.h-2)*3
    if h<3 then return end
    if first then
        local f=dirs[at[4]]; local rx,rz=-f[2],f[1]
        local stride=math.max(1,math.ceil(w/(quality or 36)))
        local tall=math.max(1,math.ceil(h/22),math.floor(stride/2))
        for sy=0,h-1,tall do for sx=0,w-1,stride do
            local horizontal=(sx-w/2)/w*1.6
            local vertical=(h/2-sy)/h*1.15
            local shade=p.panel
            for depth=0.5,12,0.5 do
                local x=math.floor(at[1]+0.5+(f[1]+rx*horizontal)*depth)
                local y=math.floor(at[2]+0.5+vertical*depth)
                local z=math.floor(at[3]+0.5+(f[2]+rz*horizontal)*depth)
                local key=M.key(x,y,z)
                local cell=(enhanced or robot.sources[key]~="scan") and robot.cells[key]
                if not cell then break end
                if cell~="air" and cell~="minecraft:air" then
                    shade=depth>7 and p.shadow or M.color(cell,p)
                    break
                end
                shade=p.background
            end
            v:pixel(sx+1,sy+4,math.min(stride,w-sx),math.min(tall,h-sy),shade)
        end end
        v:pixel(math.floor(w/2),math.floor(h/2)+3,3,1,p.ink)
    else
        local cx,cz=math.floor(w/2),math.floor(h/2)+3
        v:pixel(1,4,w,h,p.panel)
        for key,name in pairs(robot.cells) do
            local x,y,z=key:match("^(-?%d+),(-?%d+),(-?%d+)$")
            if tonumber(y)==layer and (enhanced or robot.sources[key]~="scan") then
                local px,pz=cx+(tonumber(x)-at[1])*zoom,cz+(tonumber(z)-at[3])*zoom
                if px>=1 and pz>=4 and px+zoom-1<=w and pz+zoom-1<=h+3 then
                    v:pixel(px,pz,zoom,zoom,M.color(name,p))
                end
            end
        end
        for _,previous in ipairs(robot.trace or {}) do
            if previous[2]==layer then
                local px,pz=cx+(previous[1]-at[1])*zoom,cz+(previous[3]-at[3])*zoom
                if px>=1 and px<=w and pz>=4 and pz<=h+3 then v:pixel(px,pz,1,1,p.accentSoft) end
            end
        end
        if at[2]==layer then
            v:pixel(cx,cz,zoom,zoom,p.accent)
            local f=dirs[at[4]]
            v:pixel(cx+f[1]*zoom,cz+f[2]*zoom,1,1,p.ink)
        end
    end
end
return M
