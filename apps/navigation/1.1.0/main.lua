local require = ...
local View = require("gui.view")
local Advanced=require("drivers.advanced")
local Files = require("core.files")
local App = { title = "navigation", single = true, w = 47, h = 16 }
App.__index = App
local path = "/galaxy/users/navigation.json"

local function vector(x,y,z)
    for _, n in ipairs({x,y,z}) do if type(n) ~= "number" or math.abs(n) > 30000000 or n ~= n then return end end
    if x and y and z then return {x=x,y=y,z=z} end
end

function App.new(d)
    local self = setmetatable({d=d, points={}, offset=0, zoom=4, page="map", dimension="overworld", panX=0, panZ=0}, App)
    local ok, saved = pcall(function() return textutils.unserializeJSON(Files.read(path, 20000)) end)
    if ok and type(saved) == "table" then
        if type(saved.origin) == "table" then
            self.origin = vector(saved.origin.x,saved.origin.y,saved.origin.z)
            if self.origin then self.origin.dimension=saved.origin.dimension or "overworld" end
        end
        if type(saved.dimension)=="string" then self.dimension=saved.dimension end
        for _, point in ipairs(type(saved.points)=="table" and saved.points or {}) do
            if type(point) == "table" and type(point.name) == "string" then
                local xyz = vector(point.x,point.y,point.z)
                if xyz then xyz.dimension=point.dimension or "overworld"; xyz.color=point.color; xyz.name = point.name:gsub("[%c]"," "):sub(1,28); self.points[#self.points+1] = xyz end
            end
        end
    end
    return self
end

function App:save()
    Files.replace(path, textutils.serializeJSON({ origin=self.origin, points=self.points,dimension=self.dimension }),false,true)
end

function App:coordinates(name, initial, callback)
    self.d:prompt(name, initial and ("%g %g %g"):format(initial.x,initial.y,initial.z) or "", function(s)
        local a,b,c = s:match("^%s*(%S+)[ ,]+(%S+)[ ,]+(%S+)%s*$")
        local xyz = vector(tonumber(a),tonumber(b),tonumber(c))
        assert(xyz, self.d:t("enterXYZ"))
        callback(xyz)
    end)
end

function App:gps()
    local d=self.d
    if self.locating then return end
    self.locating = true
    d.scheduler:spawn("GPS", function()
        local ok,x,y,z
        if gps and gps.locate then ok,x,y,z = pcall(gps.locate, 3, false) end
        self.locating = false
        local xyz = ok and vector(x,y,z)
        if xyz then xyz.dimension=self.dimension; self.origin=xyz; self:save() else d:notify(self.d:t("gpsUnavailable")) end
        d.hooks.invalidate()
    end)
end

function App:add()
    local d=self.d
    d:prompt(self.d:t("waypointName"), "", function(name)
        assert(name:match("%S") and #name <= 28 and #self.points < 48, self.d:t("waypointInvalid"))
        self:coordinates(self.d:t("waypointXYZ"), self.origin, function(xyz)
            xyz.name,xyz.dimension,xyz.color=name,self.dimension,"logo"
            self.points[#self.points+1]=xyz
            self.selected=#self.points
            self:save()
        end)
    end)
end

function App:pointMenu(index, v)
    local d, point = self.d, self.points[index]
    self.selected = index
    d:menu(v.x,v.y+1,{
        { self.d:t("showOnMap"), function() self.page="map" end },
        { self.d:t("rename"), function() d:prompt(self.d:t("waypointName"), point.name, function(name)
            assert(name:match("%S") and #name<=28)
            point.name=name
            self:save()
        end) end },
        { "Marker color", function()
            local choices={}
            for _,color in ipairs({"accent","logo","good","gold","danger"}) do
                choices[#choices+1]={self.d:t("folder_"..color),function() point.color=color; self:save() end}
            end
            d:menu(v.x,v.y+1,choices)
        end },
        { self.d:t("removeWaypoint"), function() d:confirm("Remove " .. point.name .. "?",function()
            table.remove(self.points,index); self.selected=nil; self:save()
        end) end },
    })
end

local function direction(dx,dz)
    if dx==0 and dz==0 then return "-" end
    local degrees=math.deg(math.atan2(dx,-dz))
    return ({"N","NE","E","SE","S","SW","W","NW"})[math.floor((degrees+22.5)/45)%8+1]
end

function App:draw(v)
    local p, origin, target = v.p, self.origin, self.points[self.selected]
    if origin and origin.dimension and origin.dimension~=self.dimension then origin=nil end
    if target and target.dimension~=self.dimension then target=nil end
    v:bar(1, {
        { self.d:t("navMap"), function() self.page="map" end, self.page=="map" },
        { self.d:t("navWaypoints"), function() self.page="points" end, self.page=="points" },
        { self.d:t("navPosition"), function() self:coordinates(self.d:t("positionXYZ"),origin,function(xyz) xyz.dimension=self.dimension; self.origin=xyz; self:save() end) end },
        { self.locating and "GPS..." or "GPS", not self.locating and function() self:gps() end },
    })
    if self.page=="points" then
        local rows,ids={},{}
        for i,point in ipairs(self.points) do
            if point.dimension==self.dimension and (not self.query or point.name:lower():find(self.query,1,true)) then
                rows[#rows+1]=("%s   %g %g %g"):format(point.name,point.x,point.y,point.z)
                ids[#ids+1]=i
            end
        end
        v:page(2,rows,self,function(i) self:pointMenu(ids[i],v) end,{ "Find / Add",function()
            self.d:menu(v.x,v.y+1,{{"Search",function() self.d:prompt("Search",self.query or "",function(q)
                self.query=q:lower(); self.offset=0
            end) end},{self.d:t("navAdd"),function() self:add() end}})
        end })
        return
    end
    if origin and target then
        local x,y,z=target.x-origin.x,target.y-origin.y,target.z-origin.z
        v:label(1,2,("%s %.1f m %s"):format(target.name,math.sqrt(x*x+y*y+z*z),direction(x,z)):sub(1,v.w),p.ink)
    elseif origin then v:label(1,2,("X%g Y%g Z%g"):format(origin.x,origin.y,origin.z):sub(1,v.w),p.ink)
    else v:label(1,2,self.d:t("setPosition"),p.quiet) end
    if v.h >= 5 then
        local width,height=v.w*2,(v.h-3)*3
        local cx,cy=math.floor(width/2),math.floor(height/2)
        v:fill(1,3,v.w,v.h-3,p.background)
        v:pixel(cx,7,width-cx,1,p.border)
        v:pixel(1,cy+6,width,1,p.border)
        v:pixel(cx,7,1,height,p.border)
        local center=origin or target or {x=0,z=0}
        local function screen(x,z)
            return cx+math.floor((x-center.x-self.panX)/self.zoom+0.5),
                cy+math.floor((z-center.z-self.panZ)/self.zoom+0.5)
        end
        local function visible(x,y) return x>=1 and x<=width and y>=1 and y<=height end
        for x=4,width,8 do v:pixel(x,7,1,height,p.shadow) end
        for y=4,height,6 do v:pixel(1,y+6,width,1,p.shadow) end
        for key in pairs(self.overlay and self.overlay.dimension==self.dimension and self.overlay.cells or {}) do
            local x,y,z=key:match("^(-?%d+),(-?%d+),(-?%d+)$")
            if x and tonumber(y)==(self.overlay.layer or 0) then
                local px,py=screen(tonumber(x),tonumber(z))
                if visible(px,py) then
                    local name=self.overlay.cells[key]
                    v:pixel(px,py+6,1,1,(name=="air" or name=="minecraft:air") and p.raised or p.border)
                end
            end
        end
        if target and origin then
            local x,y=screen(origin.x,origin.z)
            local tx,ty=screen(target.x,target.z)
            if visible(x,y) and visible(tx,ty) then
                local steps=math.max(math.abs(x-tx),math.abs(y-ty),1)
                for i=0,steps,2 do
                    v:pixel(math.floor(x+(tx-x)*i/steps),math.floor(y+(ty-y)*i/steps)+6,1,1,p.accentSoft)
                end
            end
        end
        for i,point in ipairs(self.points) do
            local x,y=screen(point.x,point.z)
            if point.dimension==self.dimension and visible(x,y) then
                v:pixel(x,y+6,1,1,target==point and p.good or p[point.color] or p.logo)
                v:hit(math.ceil(x/2), math.ceil(y/3)+2, 1, 1, function() self.selected=i end)
            end
        end
        if origin then
            local x,y=screen(origin.x,origin.z)
            if visible(x,y) then v:pixel(x,y+6,1,1,p.accent) end
        end
        v:label(v.w,3,"N",p.logo)
    end
    v:bar(v.h,{
        { "-",function() self.zoom=math.min(512,self.zoom*2) end },
        { ("%g m/px"):format(self.zoom) },
        { "+",function() self.zoom=math.max(0.25,self.zoom/2) end },
        { "Layers",function() self:layers(v) end },
    })
end

function App:layers(v)
    local d=self.d
    local items={{"Dimension: "..self.dimension,function()
        d:prompt("Dimension name",self.dimension,function(name)
            assert(name:match("^[%w_:%-]+$") and #name<=32,d:t("invalidValue"))
            self.dimension,self.selected,self.panX,self.panZ=name,nil,0,0
            self:save()
        end)
    end},{"Add waypoint",function() self:add() end},{"Import robot map",function()
        local options={}
        local directory="/galaxy/users/robots"
        for _,name in ipairs(fs.exists(directory) and fs.list(directory) or {}) do
            if name:match("^[%w%-]+%.json$") then options[#options+1]={name,function()
                local imported=textutils.unserializeJSON(Files.read(directory.."/"..name,400000))
                assert(imported and type(imported.cells)=="table","Invalid map")
                imported.dimension="robot-"..name:gsub("%.json$",""):sub(1,24)
                if not d.prefs.values.advanced and imported.sources then
                    for key,source in pairs(imported.sources) do if source=="scan" then imported.cells[key]=nil end end
                end
                local stamp=os.date and imported.time and os.date("!%Y-%m-%d %H:%M",math.floor(imported.time/1000))
                imported.caption=(imported.label or name).." "..(stamp or "")
                imported.layer=0
                self.overlay,self.dimension,self.panX,self.panZ=imported,imported.dimension,0,0
                d:notify(imported.caption)
            end} end
        end
        d:menu(v.x,v.y+1,options)
    end}}
    if self.overlay then
        items[#items+1]={"Layer +/-",function() d:prompt("Layer Y",tostring(self.overlay.layer),function(value)
            local y=tonumber(value); assert(y and y%1==0,d:t("invalidValue")); self.overlay.layer=y
        end) end}
        items[#items+1]={self.overlay.caption}
    end
    if d.prefs.values.advanced then items[#items+1]={"Detect dimension",function()
        local device=Advanced.find(true,peripheral,"getDimension")
        if not device then d:notify("Environment Detector unavailable"); return end
        local ok,dimension=pcall(device.getDimension)
        if ok and type(dimension)=="string" then self.dimension=dimension; self:save() else d:notify("Dimension unavailable") end
    end} end
    d:menu(v.x,v.y+1,items)
end

function App:input(input)
    if self.page=="points" then View.scroll(self,input); return end
    if input.kind=="drag" and input.localY and input.localY>=3 then
        local current={input.x,input.y}
        if self.drag then
            self.panX=self.panX-(current[1]-self.drag[1])*self.zoom*2
            self.panZ=self.panZ-(current[2]-self.drag[2])*self.zoom*3
        end
        self.drag=current
    elseif input.kind=="release" then self.drag=nil
    elseif input.kind=="scroll" then self.zoom=math.max(.25,math.min(512,self.zoom*2^input.direction))
    elseif input.kind=="key" then
        local step=self.zoom*6
        if input.code==keys.left then self.panX=self.panX-step
        elseif input.code==keys.right then self.panX=self.panX+step
        elseif input.code==keys.up then self.panZ=self.panZ-step
        elseif input.code==keys.down then self.panZ=self.panZ+step end
    end
end
return App
