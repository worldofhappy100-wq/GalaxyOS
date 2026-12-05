local require,module=...
local Files=require("core.files")
local View=require("gui.view")
local P=module("protocol.lua")(require("core.sha256"))
local Map=module("map.lua")()
local App={title="robotics",single=true,w=52,h=19}
App.__index=App
local disk="/galaxy/users/robots"
local reverse={forward="back",back="forward",up="down",down="up",left="right",right="left"}
local keyNames={w="forward",s="back",a="left",d="right",space="up",leftShift="down",rightShift="down",f="dig",e="place",r="refuel"}
local function validPose(p)
    if type(p)~="table" or #p~=4 then return false end
    for i=1,4 do if type(p[i])~="number" or p[i]%1~=0 or math.abs(p[i])>30000000 then return false end end
    return p[4]>=1 and p[4]<=4
end
local function read(id)
    local ok,data=pcall(function() return textutils.unserializeJSON(Files.read(disk.."/"..id..".json",400000)) end)
    return ok and type(data)=="table" and data or {}
end

function App.new(d)
    return setmetatable({d=d,peers={},offset=0,status="Pair and scan",background=true,zoom=2,quality=30},App)
end
function App:save(peer)
    fs.makeDir(disk)
    Files.replace(disk.."/"..peer.id..".json",textutils.serializeJSON({
        label=peer.label,run=peer.run,cells=peer.cells,sources=peer.sources,path=peer.path,trace=peer.trace,time=peer.time,
        scanTime=peer.scanTime,errors=peer.errors,routeValid=peer.routeValid,heading=peer.heading,
    }),false,true)
    peer.saved=os.clock()
end
function App:pair()
    self.d:prompt(self.d:t("pairPhrase"),"",function(secret)
        assert(#secret>=8 and #secret<=64,self.d:t("invalidPairPhrase"))
        self:disconnect()
        self.key=P.key(secret)
        self:discover()
    end,true)
end
function App:discover()
    if not self.key then return self:pair() end
    if not self.d.net.online then self.status="Offline"; return end
    self:disconnect()
    self.discovery,self.discoveredAt,self.peers=P.token(),os.clock(),{}
    rednet.broadcast(P.pack(self.key,os.getComputerID(),-1,self.discovery,0,"hello",{issued=os.epoch("utc")}),P.name)
    self.status="Scanning"
end
function App:send(peer,action,arg)
    peer.seq=peer.seq+1
    return rednet.send(peer.id,P.pack(self.key,os.getComputerID(),peer.id,peer.session,peer.seq,"command",
        {action=action,argument=arg,issued=os.epoch("utc")}),P.name)
end
function App:command(action,arg)
    if not self.selected or self.pending or not self.d.net.online then return end
    if (action=="scan" or action=="scanpage") and not self.d.prefs.values.advanced then return end
    local peer=self.peers[self.selected]
    if self:send(peer,action,arg) then
        self.pending={seq=peer.seq,action=action,at=os.clock()}
        return true
    end
    self:disconnect(true)
end
function App:disconnect(lost)
    local peer=self.peers[self.selected]
    if peer then
        if not lost and self.d.net.online and self.key then self:send(peer,"stop") end
        self:save(peer)
    end
    self.selected,self.pending,self.returning,self.scanIndex=nil,nil,nil,nil
    self.status=lost and "Link lost - stopped" or "Disconnected"
    self.d.hooks.invalidate()
end
function App:stop() self:disconnect() end

local function mergeCells(peer,cells,source)
    if type(cells)~="table" then return end
    local total=peer.cellCount or 0
    for _,cell in ipairs(cells) do
        if type(cell)=="table" and type(cell[4])=="string" and #cell[4]<=90 and
            validPose({cell[1],cell[2],cell[3],1}) then
            local key=Map.key(cell[1],cell[2],cell[3])
            if not peer.cells[key] then
                if total>=2800 then local oldest=next(peer.cells); peer.cells[oldest],peer.sources[oldest]=nil,nil
                else total=total+1 end
            end
            peer.cells[key],peer.sources[key]=cell[4],source
        end
    end
    peer.cellCount=total
end

function App:message(event)
    if not self.key then return end
    local id,packet=event[1],event[2]
    local body=P.unpack(self.key,id,os.getComputerID(),packet)
    if not body or packet.to~=os.getComputerID() then return end
    if packet.kind=="found" and body.discovery==self.discovery and self.discovery and os.clock()-self.discoveredAt<5
        and type(body.name)=="string" and type(body.run)=="string" then
        local saved=read(id)
        local same=saved.run==body.run
        if not same and type(saved.run)=="string" and saved.run:match("^[%w%-]+$") and saved.cells then
            Files.replace(disk.."/"..id.."-"..saved.run..".json",textutils.serializeJSON(saved),false,true)
        end
        local peer={id=id,seq=0,session=packet.session,run=body.run,label=saved.label or body.name:sub(1,32),
            cells=same and saved.cells or {},path=same and saved.path or {},trace=same and saved.trace or {}, errors=same and saved.errors or {},
            routeValid=not same or saved.routeValid~=false,heading=same and saved.heading or nil}
        peer.cells,peer.path,peer.trace=peer.cells or {},peer.path or {},peer.trace or {}
        peer.sources=same and saved.sources or {}
        peer.sources=peer.sources or {}
        for _ in pairs(peer.cells) do peer.cellCount=(peer.cellCount or 0)+1 end
        self.peers[id]=peer
        self.status="Select a robot"
    elseif packet.kind=="result" and self.selected==id and self.pending and packet.seq==self.pending.seq then
        local peer=self.peers[id]
        if packet.session~=peer.session or body.run~=peer.run or not validPose(body.pose) then return end
        local pending=self.pending
        self.pending=nil
        peer.pose,peer.fuel,peer.slot=body.pose,body.fuel,body.slot
        peer.time,peer.ms=os.epoch("utc"),math.floor((os.clock()-pending.at)*1000+0.5)
        mergeCells(peer,body.cells)
        if not body.ok then
            peer.errors[#peer.errors+1]=tostring(body.text or "Blocked"):sub(1,100)
            if #peer.errors>20 then table.remove(peer.errors,1) end
            self.returning,self.scanIndex=nil,nil
            self.status=peer.errors[#peer.errors]
        else
            local op=pending.action
            if reverse[op] then
                if self.returning then table.remove(peer.path)
                elseif peer.routeValid and #peer.path<512 then peer.path[#peer.path+1]=reverse[op]
                else peer.routeValid=false end
                peer.trace[#peer.trace+1]={table.unpack(peer.pose)}
                if #peer.trace>512 then table.remove(peer.trace,1) end
                self.layer=peer.pose[2]
            elseif op=="inventory" then peer.inventory=body.extra
            elseif op=="scan" and self.d.prefs.values.advanced and body.extra then
                self.scanIndex=type(body.extra.total)=="number" and body.extra.total>0 and 1 or nil
                peer.scanTime=body.extra.time
            elseif op=="scanpage" and self.d.prefs.values.advanced and body.extra and type(body.extra.cells)=="table" then
                mergeCells(peer,body.extra.cells,"scan")
                self.scanIndex=not body.extra.last and self.scanIndex and self.scanIndex+#body.extra.cells or nil
            end
            self.status=type(peer.fuel)=="number" and peer.fuel<8 and "Low fuel" or "Connected"
        end
    end
    self.d.hooks.invalidate()
end

function App:frame(now)
    local peer=self.peers[self.selected]
    if not peer then return false end
    if not self.d.net.online or self.pending and now-self.pending.at>3.5 then self:disconnect(true); return false end
    if peer.pose and now-(peer.saved or -100)>5 then self:save(peer) end
    if not self.pending then
        if self.returning then
            local op=peer.path and peer.path[#peer.path]
            if op then
                if type(peer.fuel)=="number" and peer.fuel==0 then self.returning=nil; self.status="No fuel"
                else self:command(op) end
            else self.returning=nil end
        elseif self.scanIndex and self.d.prefs.values.advanced then self:command("scanpage",self.scanIndex)
        elseif now-(self.poll or 0)>1.8 then self.poll=now; self:command("state") end
    end
    return false
end

function App:controls(v,peer)
    local d=self.d
    local items={}
    for _,action in ipairs({"forward","back","left","right","up","down","dig","place","refuel","inventory"}) do
        items[#items+1]={action,function() self:command(action) end}
    end
    items[#items+1]={"Slots",function()
        local slots={}
        for i=1,16 do
            local item=peer.inventory and peer.inventory[i]
            local label=item and item[1] and (" "..item[1].." x"..item[2]) or ""
            slots[i]={("%d%s%s"):format(i,i==peer.slot and "*" or "",label),function() self:command("slot",i) end}
        end
        d:menu(v.x,v.y+1,slots)
    end}
    items[#items+1]={"Rename",function() d:prompt("Robot name",peer.label,function(label)
        peer.label=label:sub(1,32); self:save(peer)
    end) end}
    items[#items+1]={"History / errors",function()
        local rows={}
        for i=math.max(1,#peer.trace-15),#peer.trace do
            local p=peer.trace[i]; rows[#rows+1]=("%d,%d,%d heading %d"):format(table.unpack(p))
        end
        for _,err in ipairs(peer.errors) do rows[#rows+1]=err end
        d:info("Robot log",rows)
    end}
    items[#items+1]={"Blocks",peer.pose and function()
        local x,y,z,heading=table.unpack(peer.pose)
        local f=({{0,-1},{1,0},{0,1},{-1,0}})[heading]
        local function name(px,py,pz) return peer.cells[Map.key(px,py,pz)] or "Unknown" end
        d:info("Known blocks",{"Front: "..name(x+f[1],y,z+f[2]),"Above: "..name(x,y+1,z),"Below: "..name(x,y-1,z)})
    end}
    items[#items+1]={"Return to start",peer.routeValid and #peer.path>0 and function()
        local cost=0
        for _,op in ipairs(peer.path) do if op~="left" and op~="right" then cost=cost+1 end end
        if type(peer.fuel)=="number" and peer.fuel<cost then self.status="Not enough fuel"
        else self.returning=true end
    end}
    items[#items+1]={"Save map",function() self:save(peer) end}
    items[#items+1]={"Scan range 3",d.prefs.values.advanced and function()
        if peer.heading then self:command("scan",peer.heading); return end
        local headings={}
        for i,name in ipairs({"North","East","South","West"}) do
            headings[i]={name,function() peer.heading=i; self:command("scan",i) end}
        end
        d:menu(v.x,v.y+1,headings)
        d.modal.message="Heading at robot boot"
    end}
    items[#items+1]={"Render quality "..self.quality,function() self.quality=self.quality==30 and 48 or 30 end}
    items[#items+1]={"Layer +",function() self.layer=(self.layer or 0)+1 end}
    items[#items+1]={"Layer -",function() self.layer=(self.layer or 0)-1 end}
    items[#items+1]={"Zoom",function() self.zoom=self.zoom%4+1 end}
    d:menu(v.x,v.y+1,items)
end

function App:draw(v)
    local peer=self.peers[self.selected]
    local d=self.d
    v:label(1,1,self.status:sub(1,v.w),v.p.quiet)
    if not peer then
        local ids,rows={},{}
        for id in pairs(self.peers) do ids[#ids+1]=id end
        table.sort(ids)
        for i,id in ipairs(ids) do rows[i]=self.peers[id].label.." #"..id end
        v:page(2,rows,self,function(i) self.selected=ids[i]; self:command("state") end,
            {"Pair / scan",function() if self.key then self:discover() else self:pair() end end})
        return
    end
    if peer.pose then
        local pose=peer.pose
        local heading=({"N*","E*","S*","W*"})[pose[4]]
        local line=("%d,%d,%d %s F:%s %dms %s"):format(pose[1],pose[2],pose[3],heading,tostring(peer.fuel),peer.ms,
            d.prefs.values.advanced and peer.scanTime and ("%ds ago"):format(math.max(0,math.floor((os.epoch("utc")-peer.scanTime)/1000))) or "")
        v:label(1,1,line:sub(1,v.w),v.p.ink)
        Map.draw(v,peer,self.layer or pose[2],self.zoom,self.first,self.quality,d.prefs.values.advanced)
    end
    v:bar(v.h,{{"Controls",function() self:controls(v,peer) end},
        {self.first and "Map" or "View",function() self.first=not self.first end},
        {"STOP",function() self:disconnect() end,true}})
end
function App:input(input)
    if self.selected and input.kind=="key" then
        local name=keys.getName(input.code)
        if name=="escape" then self:disconnect()
        elseif not self.returning and keyNames[name] then self:command(keyNames[name]) end
    elseif not self.selected then View.scroll(self,input) end
end
return App
