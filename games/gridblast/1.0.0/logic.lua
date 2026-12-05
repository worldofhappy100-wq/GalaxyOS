local B={}
B.shapes={
    {{0,0}},{{0,0},{1,0}},{{0,0},{0,1}},{{0,0},{1,0},{2,0}},
    {{0,0},{0,1},{1,1}},{{0,0},{1,0},{0,1},{1,1}},{{0,0},{1,0},{2,0},{1,1}},
    {{0,0},{1,0},{1,1},{2,1}},{{0,0},{1,0},{2,0},{2,1},{2,2}},
    {{1,0},{0,1},{1,1},{2,1},{1,2}},
}
function B.deal(s,rng)
    rng=rng or math.random
    for i=1,3 do s.hand[i]=rng(#B.shapes) end
end
function B.new(rng)
    local s={board={},hand={},score=0,streak=0}
    for y=1,8 do s.board[y]={0,0,0,0,0,0,0,0} end
    B.deal(s,rng)
    return s
end
function B.fits(s,id,x,y)
    local shape=B.shapes[id]
    if not shape then return false end
    for _,cell in ipairs(shape) do
        local px,py=x+cell[1],y+cell[2]
        if px<1 or px>8 or py<1 or py>8 or s.board[py][px]~=0 then return false end
    end
    return true
end
function B.place(s,slot,x,y,rng)
    local id=s.hand[slot]
    if s.over or not B.fits(s,id,x,y) then return end
    for _,cell in ipairs(B.shapes[id]) do s.board[y+cell[2]][x+cell[1]]=id end
    s.hand[slot]=0
    local rows,cols,cleared={}, {},0
    for i=1,8 do
        local row,col=true,true
        for j=1,8 do row=row and s.board[i][j]~=0; col=col and s.board[j][i]~=0 end
        rows[i],cols[i]=row,col
        cleared=cleared+(row and 1 or 0)+(col and 1 or 0)
    end
    for y=1,8 do for x=1,8 do if rows[y] or cols[x] then s.board[y][x]=0 end end end
    s.streak=cleared>0 and s.streak+1 or 0
    s.score=s.score+#B.shapes[id]+12*cleared*cleared+5*math.max(0,s.streak-1)
    if s.hand[1]+s.hand[2]+s.hand[3]==0 then B.deal(s,rng) end
    for _,nextId in ipairs(s.hand) do
        for y=1,8 do for x=1,8 do if B.fits(s,nextId,x,y) then return cleared end end end
    end
    s.over=true
    return cleared
end
return B
