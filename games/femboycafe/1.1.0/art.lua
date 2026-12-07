local Art = {}

function Art.colors(p)
    local light = p.colors[p.background] > p.colors[p.ink]
    return {
        canvas=p.background, wall=p.panel, board=p.raised, trim=p.border, shadow=p.shadow,
        outline=light and p.ink or p.accentInk, cream=light and p.accentInk or p.ink,
        peach=light and p.gold or p.warning, rose=p.danger, plum=p.accentSoft, lilac=p.accent,
        glass=p.logo, green=p.good, gold=p.gold, quiet=p.quiet,
        hair={light and p.warning or p.raised,p.accentSoft,light and p.accent or p.border,light and p.logo or p.quiet},
        skin={light and p.gold or p.warning,light and p.panel or p.ink},
    }
end

local function painter(v,x,y)
    return function(px,py,w,h,color) v:pixel(x+px,y+py,w,h,color) end
end

function Art.cup(v,x,y,steam,small)
    local c=Art.colors(v.p)
    local r=painter(v,x,y)
    if small then
        r(1,6,14,2,c.rose); r(3,3,9,3,c.peach)
        r(12,3,3,2,c.peach); r(13,4,1,1,c.canvas)
        r(3,3,9,1,c.outline); r(7,4,2,1,c.rose)
        r(6,steam and 0 or 1,1,2,c.quiet)
        r(9,steam and 1 or 0,1,2,c.quiet)
        return
    end
    r(1,16,24,2,c.rose); r(4,15,18,1,c.plum)
    r(4,6,15,8,c.peach); r(6,14,11,2,c.peach)
    r(20,8,5,5,c.peach); r(20,9,3,2,c.canvas)
    r(4,6,15,2,c.cream); r(6,6,11,1,c.outline)
    r(7,9,2,2,c.rose); r(12,9,2,2,c.rose)
    r(8,10,5,2,c.rose); r(9,12,3,1,c.rose)
    r(8,steam and 1 or 2,1,3,c.quiet); r(12,steam and 0 or 1,1,3,c.quiet)
    r(15,steam and 2 or 3,1,2,c.quiet)
end

function Art.dish(v,x,y,id,steam)
    local c=Art.colors(v.p)
    local r=painter(v,x,y)
    if id<=2 then
        Art.cup(v,x,y,steam,true)
        r(4,3,7,1,id==1 and c.gold or c.outline)
        if id==2 then r(5,4,3,1,c.cream) end
        return
    end
    r(0,7,15,2,c.cream)
    if id==3 then
        r(3,2,9,5,c.peach); r(4,1,7,1,c.peach)
        r(5,3,2,1,c.outline); r(8,5,2,1,c.outline); r(9,2,1,1,c.outline)
    elseif id==4 then
        r(3,1,9,6,c.rose); r(3,2,9,2,c.peach)
        r(3,5,9,1,c.cream); r(7,0,2,2,c.gold)
    elseif id==5 then
        r(1,4,13,3,c.peach); r(3,2,9,3,c.gold); r(5,1,5,1,c.peach)
        r(5,4,1,3,c.outline); r(9,3,1,3,c.outline)
    elseif id==6 then
        r(3,1,9,6,c.peach); r(4,2,7,4,c.rose); r(6,3,3,2,c.outline)
        r(5,2,1,1,c.cream); r(10,4,1,1,c.gold)
    elseif id==7 then
        r(4,1,8,6,c.glass); r(5,3,6,4,c.peach); r(10,0,1,3,c.rose)
        r(6,5,1,1,c.outline); r(8,6,1,1,c.outline); r(10,5,1,1,c.outline)
    else
        r(4,1,8,4,c.rose); r(6,0,5,1,c.cream); r(6,5,5,1,c.gold); r(7,6,3,2,c.peach)
    end
end

local looks={
    {hair=1, eyes="outline", ears=true, skin=1, fringes=1, outfit=1},
    {hair=2, eyes="glass", ears=false, skin=2, fringes=2, outfit=2},
    {hair=3, eyes="outline", ears=true, skin=1, fringes=3, outfit=3},
    {hair=4, eyes="plum", ears=false, skin=1, fringes=2, outfit=4},
    {hair=2, eyes="outline", ears=true, skin=1, fringes=3, outfit=4},
}
local function clothes(c,outfit)
    return ({c.lilac,c.glass,c.rose,c.plum})[outfit] or c.lilac
end

local function compact(v,x,y,look,outfit,blink,walk,c)
    local r=painter(v,x,y)
    local deep,hair,skin,shirt=c.outline,c.hair[look.hair],c.skin[look.skin],clothes(c,outfit)
    r(4,24,12,2,c.shadow)
    r(6,22,3,4,deep); r(11,22,3,4,deep)
    r(6-(walk and 1 or 0),25,4,2,deep); r(11+(walk and 1 or 0),25,4,2,deep)
    r(6,21,3,2,c.quiet); r(11,21,3,2,c.quiet)
    r(5,15,10,7,deep); r(4,16,12,5,shirt)
    r(3,17,3,5,shirt); r(14,17,3,5,shirt)
    r(3,20,2,2,skin); r(15,20,2,2,skin)
    if outfit==2 then
        r(6,16,8,6,c.cream); r(7,17,6,4,c.glass)
        r(9,17,2,5,c.cream); r(7,21,6,1,c.plum)
        r(10,18,1,1,c.gold); r(10,20,1,1,c.gold)
    elseif outfit==4 then
        r(7,16,6,2,c.plum); r(7,19,6,3,c.lilac); r(9,19,2,1,c.cream)
    else
        r(6,17,1,5,c.cream); r(13,17,1,5,c.cream)
        r(7,18,6,4,c.cream); r(5,22,10,1,shirt)
        r(8,20,4,2,shirt); r(9,21,2,1,c.rose)
    end
    if look.ears then
        r(3,0,2,5,deep); r(5,1,2,4,deep); r(5,2,1,2,c.rose)
        r(15,0,2,5,deep); r(13,1,2,4,deep); r(14,2,1,2,c.rose)
    end
    r(4,3,12,2,deep); r(2,5,16,8,deep); r(4,13,12,2,deep)
    r(3,5,14,6,hair); r(4,4,12,2,hair)
    r(5,8,10,6,skin); r(6,14,8,1,skin); r(8,15,4,1,skin)
    if look.fringes==2 then
        r(5,7,6,2,hair); r(5,9,3,2,hair); r(12,7,4,2,hair)
    else
        r(4,7,12,1,hair); r(4,8,4,2,hair); r(11,8,2,2,hair); r(14,8,2,2,hair)
    end
    r(3,9,2,4,hair); r(15,9,2,4,hair)
    if look.fringes==3 then r(15,13,2,2,hair); r(5,5,5,1,c.quiet)
    else r(6,5,6,1,look.hair==1 and c.plum or c.quiet) end
    local eyes=c[look.eyes]
    r(6,10,2,blink and 1 or 2,eyes); r(12,10,2,blink and 1 or 2,eyes)
    if not blink then r(6,10,1,1,c.cream); r(12,10,1,1,c.cream) end
    r(5,12,2,1,c.rose); r(13,12,2,1,c.rose); r(9,13,2,1,c.plum)
    if outfit==3 then
        r(6,16,3,2,c.rose); r(11,16,3,2,c.rose); r(9,17,2,1,c.cream)
    else r(9,16,2,1,c.rose) end
end

-- This is a separate 30x39 drawing. It has its own face, hairline, hands, cuffs and stitching.
local function portrait(v,x,y,look,outfit,blink,walk,c)
    local r=painter(v,x,y)
    local deep,hair,skin,shirt=c.outline,c.hair[look.hair],c.skin[look.skin],clothes(c,outfit)
    r(5,36,20,3,c.shadow)
    r(9,31,5,6,deep); r(16,31,5,6,deep)
    r(9,32,5,2,c.quiet); r(16,32,5,2,c.quiet)
    r(8-(walk and 1 or 0),36,7,2,deep); r(16+(walk and 1 or 0),36,7,2,deep)
    r(9,36,3,1,c.plum); r(18,36,3,1,c.plum)
    r(8,22,14,11,deep); r(8,22,14,9,shirt); r(7,31,16,2,shirt)
    r(5,23,4,8,shirt); r(21,23,4,8,shirt)
    r(4,26,4,4,shirt); r(22,26,4,4,shirt)
    r(4,30,4,2,skin); r(22,30,4,2,skin)
    r(6,29,2,1,c.cream); r(22,29,2,1,c.cream)
    if outfit==2 then
        r(8,22,14,9,c.cream); r(11,24,8,6,c.glass)
        r(14,24,2,7,c.cream); r(9,31,12,2,c.plum)
        r(15,26,1,1,c.gold); r(15,28,1,1,c.gold)
    elseif outfit==4 then
        r(9,22,12,3,c.plum); r(11,26,1,4,c.cream); r(18,26,1,4,c.cream)
        r(12,29,6,3,c.lilac)
    else
        r(10,23,2,8,c.cream); r(18,23,2,8,c.cream)
        r(12,25,6,7,c.cream); r(9,29,12,2,c.cream)
        r(12,29,6,2,shirt); r(14,29,2,1,c.rose)
    end
    r(13,20,4,3,skin)
    if look.ears then
        r(4,0,3,7,deep); r(7,2,3,5,deep); r(6,2,2,4,c.rose)
        r(23,0,3,7,deep); r(20,2,3,5,deep); r(22,2,2,4,c.rose)
    end
    r(7,4,16,2,deep); r(4,6,22,3,deep); r(2,9,26,9,deep)
    r(4,18,22,3,deep); r(9,21,12,1,deep)
    r(6,6,18,3,hair); r(4,9,22,8,hair); r(3,12,4,7,hair); r(23,12,4,6,hair)
    r(8,7,12,1,c.quiet); r(11,8,12,1,c.plum)
    r(7,12,16,7,skin); r(9,19,12,2,skin); r(6,15,2,3,skin); r(22,15,2,3,skin)
    r(7,11,5,3,hair); r(17,11,6,3,hair)
    if look.fringes==2 then r(10,10,5,3,hair); r(6,13,4,2,hair)
    else r(14,10,3,4,hair); r(21,11,3,4,hair) end
    if look.fringes==3 then r(23,15,3,6,hair); r(24,18,1,2,c.quiet) end
    r(9,13,3,1,c.plum); r(18,13,3,1,c.plum)
    local eyes=c[look.eyes]
    r(9,15,4,blink and 1 or 3,eyes); r(17,15,4,blink and 1 or 3,eyes)
    if not blink then
        r(9,15,1,1,c.cream); r(17,15,1,1,c.cream)
        r(12,17,1,1,c.glass); r(20,17,1,1,c.glass)
    end
    r(7,18,4,1,c.rose); r(19,18,4,1,c.rose)
    r(14,17,2,1,c.peach); r(14,19,2,1,c.plum)
    if outfit==3 then
        r(9,22,4,3,c.rose); r(17,22,4,3,c.rose); r(13,23,4,2,c.cream)
    else
        r(12,23,6,2,c.rose); r(14,24,2,2,c.plum)
    end
end

function Art.person(v,x,y,variant,outfit,large,blink,step)
    local look=looks[variant] or looks[1]
    local draw=large and portrait or compact
    draw(v,x,y,look,outfit or look.outfit,blink,step,Art.colors(v.p))
end

function Art.portrait(v,top,bottom,outfit,blink,xcenter,look)
    local large=(bottom-top+1)*3>=39 and v.w*2>=30
    local h,w=large and 39 or 27,large and 30 or 20
    if (bottom-top+1)*3<h or v.w*2<w then return false end
    Art.person(v,(xcenter or v.w)-math.floor(w/2)+1,(top-1)*3+math.floor(((bottom-top+1)*3-h)/2)+1,
        look or 1,outfit,large,blink)
    return true
end

function Art.room(v,top,bottom,scene,selectObject)
    local w,h=2*v.w,(bottom-top+1)*3
    if w<44 or h<24 then return false end
    local c,y0=Art.colors(v.p),(top-1)*3+1
    local rect=painter(v,1,y0)
    local function hit(id,x,y,width,height,argument)
        local left,first=math.floor(x/2)+1,top+math.max(0,math.floor(y/3))
        local right,last=math.ceil((x+width)/2),math.min(bottom,top+math.ceil((y+height)/3)-1)
        v:hit(left,first,right-left+1,last-first+1,function() selectObject(id,argument) end)
    end
    local floor=math.floor(h*.64)
    rect(0,0,w,h,c.wall)
    rect(0,0,w,1,c.trim)
    rect(0,floor-5,w,5,c.board)
    rect(0,floor-5,w,1,c.trim)
    rect(0,floor,w,h-floor,c.shadow)
    for py=floor,h-1,4 do
        rect(0,py,w,1,c.trim)
        for px=(py%8)*2,w-1,13 do
            rect(px,py+1,math.min(12,w-px),math.min(3,h-py-1),c.board)
        end
    end
    local windowX,windowW,windowH=math.floor(w*.44),math.min(22,math.floor(w*.25)),math.max(7,math.min(13,floor-7))
    rect(windowX-1,2,windowW+2,windowH+2,c.trim)
    rect(windowX,3,windowW,windowH,c.plum)
    rect(windowX+1,4,windowW-2,windowH-2,c.glass)
    rect(windowX+3,5,2,2,c.cream)
    rect(windowX+1,windowH-1,windowW-2,2,c.plum)
    rect(windowX+math.floor(windowW/2),3,1,windowH,c.trim)
    rect(windowX,math.floor(windowH/2)+3,windowW,1,c.trim)
    rect(windowX-2,windowH+3,windowW+4,1,c.quiet)
    hit("window",windowX-1,2,windowW+2,windowH+2)

    local door= w-14
    rect(door,2,12,floor-1,c.trim); rect(door+1,3,10,floor-2,c.plum)
    rect(door+3,5,6,math.max(3,windowH-2),c.glass)
    rect(door+5,5,1,math.max(3,windowH-2),c.trim)
    rect(door+3,5+math.floor(windowH/2),6,1,c.trim)
    rect(door+8,floor-4,2,1,c.gold)
    rect(door-2,1,2,1,c.gold)
    hit("door",door,1,12,floor)

    local shelfW=math.min(22,math.floor(w*.27))
    rect(1,8,shelfW,2,c.trim); rect(3,10,shelfW-4,1,c.outline)
    for j=0,math.min(3,math.floor((shelfW-3)/5)) do
        rect(3+j*5,5,3,3,j%2==0 and c.cream or c.lilac)
        rect(6+j*5,6,1,1,c.rose)
    end
    hit("shelf",1,5,shelfW,6)

    local function plant(x,y)
        rect(x+1,y+4,5,4,c.peach); rect(x+2,y+7,3,1,c.rose)
        rect(x+3,y+1,1,4,c.green); rect(x+1,y+2,3,2,c.green); rect(x+4,y,2,3,c.green)
    end
    local plantX= math.max(24,windowX-9)
    plant(plantX,floor-5)
    hit("plant",plantX,floor-5,7,8)
    if scene.furniture>=3 then
        for px=windowX-2,door-3,4 do rect(px,1,2,2,c.rose) end
    end
    if scene.furniture>=4 then plant(door-7,floor-5) end

    local large=w>=116 and h>=42
    local pw,ph=large and 30 or 20,large and 39 or 27
    local staffY=math.max(0,h-ph-1)
    Art.person(v,math.max(2,math.floor(w*.14)-math.floor(pw/2)),y0+staffY,1,scene.outfit,large,scene.blink)
    if scene.staff>0 and w>=116 then
        Art.person(v,math.floor(w*.28),y0+staffY,2+(scene.staff-1),scene.staff+1,large,not scene.blink)
    end
    local counterW= math.floor(w*.42)
    local counterY=math.max(floor+2,h-9)
    rect(0,counterY,counterW,2,scene.furniture>=2 and c.peach or c.rose)
    rect(0,counterY+2,counterW-1,math.min(5,h-counterY-2),c.trim)
    rect(1,counterY+3,counterW-3,1,c.plum)
    for px=3,counterW-4,6 do rect(px,counterY+5,1,2,c.board) end
    hit("bar",0,counterY,counterW,7)

    local register=math.floor(counterW*.49)
    rect(register,counterY-5,7,5,c.outline)
    rect(register+1,counterY-5,5,2,c.glass)
    rect(register+2,counterY-4,2,1,c.green)
    rect(register+1,counterY-2,6,1,c.quiet)
    rect(register+2,counterY-2,1,1,c.cream); rect(register+5,counterY-2,1,1,c.cream)
    hit("register",register,counterY-5,7,5)

    rect(1,counterY-6,9,6,c.trim)
    rect(2,counterY-5,7,1,c.cream)
    rect(3,counterY-4,5,1,c.outline)
    rect(4,counterY-3,3,2,c.peach); rect(7,counterY-3,1,1,c.cream)
    rect(2,counterY-1,7,1,c.outline)
    if scene.steam then rect(5,counterY-7,1,3,c.quiet) end
    hit("machine",1,counterY-6,9,6)

    if counterW>=32 then
        local dx=counterW-10
        rect(dx,counterY-5,9,5,c.glass); rect(dx+1,counterY-4,7,3,c.outline)
        rect(dx+2,counterY-2,3,2,c.rose); rect(dx+6,counterY-3,2,3,c.peach)
        rect(dx,counterY-1,9,1,c.cream)
        hit("display",dx,counterY-5,9,5)
    end

    local seats=w>=112 and 2 or 1
    for i=1,seats do
        local center=math.floor(w*(i==1 and (seats==1 and .71 or .62) or .83))
        local order=scene.guests[i]
        local yy=h-6
        rect(center-10,yy-3,5,6,scene.furniture>0 and c.lilac or c.plum)
        rect(center+6,yy-3,4,6,scene.furniture>0 and c.lilac or c.plum)
        if order then
            local moving=scene.walk and scene.walk.id==order.id
            local progress=moving and scene.walk.progress or 1
            local x=math.floor((w-pw)*(1-progress)+(center-math.floor(pw/2)+1)*progress)
            local y=math.max(0,h-ph-1)+(moving and math.floor(7*progress)%2 or 0)
            Art.person(v,x+1,y0+y,order.guest+1,nil,large,scene.blink,moving and math.floor(7*progress)%2==1)
            if not moving then
                local bubbleY=math.max(1,y-2)
                rect(center+6,bubbleY,6,3,c.cream)
                rect(center+6,bubbleY+3,1,1,c.cream)
                rect(center+7,bubbleY+1,3,1,order.stage=="ready" and c.green or c.rose)
            end
        end
        rect(center-7,yy,14,2,c.peach)
        rect(center-6,yy+2,12,1,c.rose); rect(center-5,yy+3,2,3,c.trim); rect(center+3,yy+3,2,3,c.trim)
        if order and order.stage=="served" then
            rect(center-2,yy-2,5,2,c.cream); rect(center-1,yy-2,3,1,c.rose)
        end
        if scene.payment and i==1 then rect(center+5,yy-8,3,3,c.gold) end
        hit("table",center-10,math.max(0,h-ph),21,ph,order and order.id)
    end
    return true
end

return Art
