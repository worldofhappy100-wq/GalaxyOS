local require,module=...
local Logic=module("logic.lua")()
local Files=require("core.files")
local Game={}
local App={}
App.__index=App
Game.logic=Logic
local path="/galaxy/users/gridblast.json"

function Game.mount(host)
    local ok,s=pcall(function() return textutils.unserializeJSON(Files.read(path,20000)) end)
    if not ok or not s or type(s.board)~="table" or type(s.hand)~="table" then s=Logic.new() end
    return setmetatable({host=host,d=host.d,s=s,x=1,y=1,mode="menu",slot=1},App)
end
function App:keepBest()
    self.s.best=math.max(self.s.best or 0,self.s.score)
    Files.replace(path,textutils.serializeJSON(self.s),false,true)
end
function App:frame() return false end
function App:place()
    local lines=Logic.place(self.s,self.slot,self.x,self.y)
    if lines==nil then return end
    self.d.audio:play(self.s.over and "gameover" or lines>0 and "tilesMerge" or "tilesMove")
    for i,id in ipairs(self.s.hand) do if id>0 then self.slot=i; break end end
    self:keepBest()
end
function App:full()
    if self.host.window then self.d.wm:fullscreen(self.host.window) end
end

function App:draw(v)
    local s,p=self.s,v.p
    v:label(1,1,("Block Grid  %d  x%d"):format(s.score,s.streak):sub(1,v.w),p.accent)
    if self.mode~="play" or s.over then
        local msg=s.over and "No moves left" or self.mode=="pause" and "Paused" or "Arrange blocks, clear lines"
        v:label(1,2,msg:sub(1,v.w),p.ink)
        if v.h>=5 then v:label(1,3,("Record: %d"):format(s.best or 0),p.quiet) end
        v:bar(v.h,{{"Play",not s.over and function() self.mode="play" end},
            {"Restart",function() local best=s.best; self.s=Logic.new(); self.s.best=best; self.mode="play"; self:keepBest() end},
            {"Games",function() self.host:home() end}})
        return
    end
    if v.h<12 or v.w<14 then
        v:label(1,2,"Enlarge the window",p.quiet)
        v:button(1,v.h,"Full screen",function() self:full() end,v.w)
        return
    end
    local tile=math.max(1,math.min(4,math.floor((v.w-2)/8),math.floor((v.h-5)/8)))
    local bx=math.floor((v.w-8*tile)/2)+1
    self.board={x=bx,y=4,tile=tile}
    local palette={p.good,p.logo,p.accent,p.gold,p.danger,p.warning,p.accentSoft,p.star,p.quiet,p.ink}
    local preview={}
    local id=s.hand[self.slot]
    local fits=Logic.fits(s,id,self.x,self.y)
    for _,cell in ipairs(Logic.shapes[id] or {}) do preview[(self.y+cell[2]-1)*8+self.x+cell[1]]=true end
    for y=1,8 do for x=1,8 do
        local value=s.board[y][x]
        local color=value>0 and palette[value] or (x+y)%2==0 and p.raised or p.panel
        if preview[(y-1)*8+x] then color=fits and p.border or p.danger end
        v:fill(bx+(x-1)*tile,4+(y-1)*tile,tile,tile,color)
    end end
    v:bar(2,{{"1",function() self.slot,self.drag=1,true end,self.slot==1},
        {"2",function() self.slot,self.drag=2,true end,self.slot==2},
        {"3",function() self.slot,self.drag=3,true end,self.slot==3}})
    for i,n in ipairs(s.hand) do
        local x=math.floor((i-.5)*v.w*2/3)-3
        for _,cell in ipairs(Logic.shapes[n] or {}) do
            v:pixel(x+cell[1]*2,7+cell[2],2,1,palette[n])
        end
    end
    v:bar(v.h,{{"Pause",function() self.mode="pause" end},{"Place",function() self:place() end},
        {"Controls",function() self.d:info("Block Grid",{"1-3 select. Arrows aim. Enter places.","Drag a piece from its button, or click a board cell.","P pauses. F enlarges the window."}) end}})
end

function App:input(input)
    if input.kind=="key" then
        local name=keys.getName(input.code)
        if name=="f" then self:full(); return end
        if name=="p" or name=="escape" then self.mode=self.mode=="play" and "pause" or "play"; return end
        if self.mode~="play" then return end
        if name=="one" or name=="two" or name=="three" then self.slot=({one=1,two=2,three=3})[name]
        elseif name=="enter" or name=="space" then self:place()
        elseif name=="left" then self.x=math.max(1,self.x-1)
        elseif name=="right" then self.x=math.min(8,self.x+1)
        elseif name=="up" then self.y=math.max(1,self.y-1)
        elseif name=="down" then self.y=math.min(8,self.y+1) end
        return
    end
    local b=self.board
    if self.mode~="play" or not b or not input.localX or not input.localY then return end
    if input.kind~="drag" and input.kind~="click" and input.kind~="release" then return end
    local x,y=math.floor((input.localX-b.x)/b.tile)+1,math.floor((input.localY-b.y)/b.tile)+1
    if x>=1 and x<=8 and y>=1 and y<=8 then
        self.x,self.y=x,y
        if input.kind=="click" or input.kind=="release" and self.drag then self:place() end
    end
    if input.kind=="release" then self.drag=nil end
end
return Game
