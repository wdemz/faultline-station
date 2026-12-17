"""Draw the gatekeeper's joint atlas in native pixels. Run at project root with Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path("assets/descent/journey/warden.png")
atlas = Image.new("RGBA", (4*160, 2*160))
draw = ImageDraw.Draw(atlas)
ink, void, iron, edge, steel, silver = "#100b1b", "#19132a", "#302540", "#554660", "#827891", "#bfb6bb"
rust, bronze, brass, gold, sun = "#4d2330", "#90422c", "#cc7236", "#ffbd5e", "#ffe4a3"
plum, red, silk, fire = "#410e2c", "#821633", "#ba2536", "#f75738"
teal, blue, mint, white = "#0b4759", "#0f94a1", "#5cf5e0", "#ecfff1"

def cell(n):
    global cx, cy
    cx, cy = (n%4)*160+80, (n//4)*160+80

def points(xy):
    return [(cx+x,cy+y) for x,y in zip(xy[::2],xy[1::2])]

def p(color,*xy):
    draw.polygon(points(xy),color)

def l(color,*xy,w=1):
    draw.line(points(xy),color,w)

def oval(x,y,rx,ry,color):
    draw.ellipse((cx+x-rx,cy+y-ry,cx+x+rx,cy+y+ry),color)

def gem(x,y,r,color,light):
    p(ink,x-r-1,y,x,y-r-2,x+r+1,y,x,y+r+2)
    p(color,x-r,y,x,y-r-1,x+r,y,x,y+r+1)
    l(light,x-r+1,y,x,y-r,x,y)

def stud(x,y):
    oval(x,y,2,2,ink)
    oval(x,y,1,1,brass)
    l(sun,x-1,y,x,y-1)

# Frayed velvet train with split lining and gold brocade.
cell(0)
p(ink,-37,-45,35,-49,50,-3,67,44,75,53,56,48,59,63,38,55,40,65,1,56,-18,64,-20,53,-56,61,-50,45,-67,50,-50,17)
for x,b,y in [(-28,-48,56),(-15,-25,51),(1,-6,58),(12,14,54),(25,33,61),(33,53,57),(36,64,46)]:
    p(plum,x-7,-41,b-14,y,b+2,y-5,b+9,y+2,x+1,-31)
    p(red,x,-39,b-7,y-11,b+3,y-3,b-1,y-17)
    p(silk,x,-31,b-3,y-19,b+8,y-4,b+4,y-7)
    l(brass,b-8,y-8,b+4,y-4)
    l(bronze,b-8,y-6,b,y-3)

# Sabaton and thigh. The ankle pivot is 28 pixels above the floor.
cell(1)
p(ink,-11,-34,11,-33,14,-6,9,12,12,27,-20,27,-19,21,-10,15,-12,-5)
for y in [-28,-21,-14,-7,0,7]:
    p(iron,-10,y,10,y-2,8,y+6,-6,y+9,-10,y+5)
    l(edge,-10,y,-5,y+3,6,y)
    l(steel,-9,y,-6,y+2)
p(iron,-7,14,5,13,9,24,-18,24,-16,21)
l(steel,-16,21,-9,19,-6,15,-1,18)
l(brass,-18,24,7,24)
for x in [-12,-7,-2]:
    l(ink,x,19,x+3,23)
p(ink,-16,-8,-5,-17,11,-10,7,3,-6,12,-15,4)
p(bronze,-14,-8,-6,-15,9,-9,5,2,-6,9,-13,3)
p(edge,-12,-8,-5,-13,7,-8,3,0,-6,7,-12,2)
p(iron,-5,-11,6,-7,2,0,-5,6)
l(gold,-14,-8,-6,-15,3,-11)
gem(-6,-4,4,brass,sun)

# Cuirass. The same iron grille appears on the chest and the falling gate.
cell(2)
p(ink,-44,-19,-28,-36,22,-41,45,-20,31,27,39,52,22,61,5,45,-7,65,-20,47,-38,54,-31,21)
for x in [-25,-10,9,23]:
    for i in range(3):
        y = 17+9*i
        u = x+i*(2 if x>0 else -2)
        p(iron,u-9,y,u+8,y-2,u+10,y+8,u+1,y+15,u-10,y+9)
        l(steel,u-9,y+7,u-1,y+12,u+8,y+6)
        l(bronze,u-8,y+9,u,y+14,u+8,y+8)
        l(edge,u-6,y+2,u-2,y+8)
p(plum,-17,14,6,15,4,49,-7,63,-17,51)
p(red,-12,20,3,17,-3,51,-8,59)
l(gold,-15,33,-15,49,-7,60,1,49,4,33)
gem(-7,46,3,brass,sun)
p(iron,-37,-20,-17,-32,28,-32,34,-8,24,20,-7,29,-29,16)
for d in [-1,1]:
    for y in [-14,-6,2,10]:
        l(edge,32*d,y,16*d,y+12,w=4)
        l(silver,32*d,y-1,16*d,y+10)
        l(ink,31*d,y+3,16*d,y+14,w=2)
p(ink,-27,-8,-15,-21,8,-21,18,-9,14,17,-5,24,-23,16)
for i,c in enumerate([bronze,gold,rust,void,teal,blue,mint,white]):
    oval(-5,0,20-2*i,21-2*i,c)
for x in [-19,-12,-5,2,9]:
    l(ink,x,-14,x,15,w=4)
    l(steel,x-1,-13,x-1,10)
    l(brass,x-1,11,x-1,15)
for y in [-12,14]:
    l(rust,-21,y,11,y,w=3)
    l(gold,-21,y-1,11,y-1)
    for x in [-19,-5,9]:
        stud(x,y)
for y in [20,27]:
    l(ink,-28,y-6,-5,y+2,26,y-6,w=6)
    l(bronze,-28,y-7,-5,y+1,26,y-7,w=4)
    l(gold,-28,y-8,-5,y,26,y-8)
gem(-5,24,7,brass,sun)
oval(-5,23,2,2,ink)
l(ink,-5,23,-5,28,w=2)
# Heavy fur collar.
for i in range(14):
    x = -36+5*i
    y = -23-abs(i-6)
    p(ink,x-4,y,x+1,y-10,x+12,y-4,x+9,y+5,x+4,y+10)
    p(edge,x-3,y,x+1,y-8,x+10,y-3,x+6,y+4,x+4,y)
    l(steel,x-2,y-1,x+2,y-7,x+8,y-4)
    l(silver,x+1,y-6,x+3,y-7)

# Lamellar shoulder cap, with a broken sun insignia.
cell(3)
for y in [7,0,-7]:
    p(ink,-18,y,16,y-2,26,y+17,11,y+15,6,y+19,-15,y+12)
    p(iron,-16,y,14,y,22,y+14,12,y+12,6,y+16,-12,y+10)
    l(bronze,-12,y+9,6,y+15,12,y+11,23,y+14)
    l(gold,7,y+14,12,y+11,18,y+12)
p(ink,-23,0,-19,-15,-7,-23,9,-22,19,-15,25,6,12,3,5,11,-13,6)
p(bronze,-21,0,-17,-14,-6,-21,9,-20,17,-14,22,3,11,1,5,8,-13,4)
p(iron,-18,-3,-15,-13,-6,-18,8,-18,15,-13,18,-1,12,-3,4,5,-11,1)
p(edge,-16,-7,-13,-13,-5,-17,7,-16,12,-12,0,-12,-10,-4)
l(sun,-19,-9,-17,-14,-6,-21,7,-20)
l(gold,-21,0,-14,3,5,7,12,1,21,3)
for x in [-12,13]:
    stud(x,-5)
for x,y in [(-6,-6),(-4,-10),(0,-13),(4,-10),(6,-6)]:
    l(brass,x,y,x,y-2)
gem(0,-4,5,bronze,gold)
l(sun,0,-7,0,2)

# Ivory ox mask, asymmetric snout and bronze nose ring.
cell(4)
bone, ivory, pale = "#b78b6d", "#e7bd88", "#fff0b8"
for d,x in [(-1,-12),(1,9)]:
    def horn(c,*xy):
        p(c,*[v*d+x if i%2==0 else v for i,v in enumerate(xy)])
    horn(ink,0,-5,13,-14,20,-25,22,-44,28,-33,29,-20,24,-9,11,3,1,4)
    horn(bone,2,-5,14,-13,21,-24,23,-38,27,-29,27,-19,21,-9,9,1)
    horn(ivory,3,-6,14,-13,21,-24,23,-38,24,-23,19,-12,10,-5)
    l(pale,x+7*d,-8,x+15*d,-14,x+21*d,-25,x+23*d,-37)
    for k in [0,4,8]:
        l(rust,x+(6+k)*d,-9-k//2,x+(12+k)*d,-2-k)
        l(gold,x+(7+k)*d,-9-k//2,x+(12+k)*d,-4-k)
p(ink,-20,-7,-11,-20,8,-19,19,-9,16,10,5,14,-1,25,-18,25,-20,13,-23,6)
p(bone,-18,-7,-10,-18,6,-17,17,-8,13,8,2,11,-3,22,-17,22,-16,13,-21,6)
p(ivory,-17,-6,-10,-17,-5,-15,3,-17,9,-12,0,-3,-9,5,-13,15,-17,17,-16,8)
p(pale,-18,-6,-12,-15,-9,-12,-14,-3,-15,6,-17,4)
p(rust,14,-6,12,8,3,12,-1,18,-5,12,4,5)
p(ink,-19,-4,-12,1,-16,8,-20,4)
p(ink,-8,2,7,-5,13,-4,6,5,-5,9)
l(blue,-6,4,8,-2,w=4)
l(mint,-5,4,8,-2,w=2)
l(white,-4,4,2,1)
l(mint,-18,0,-15,3)
l(pale,-10,2,6,-7,11,-7)
p(iron,-12,-17,-5,-25,4,-19,0,-10,-7,-4)
gem(-6,-16,5,brass,sun)
l(bronze,-7,-10,-10,3,-15,11)
p(pale,-16,12,-11,6,-5,11,-6,15,-16,16)
p(ink,-17,13,-15,15,-15,18,-18,16)
p(ink,-12,15,-7,12,-8,16,-12,18)
for x in [-16,-12,-8,-4]:
    l(rust,x,19,x,23)
for r,c in [(6,ink),(5,brass),(4,sun)]:
    draw.arc((cx-12-r,cy+20-r,cx-12+r,cy+20+r),-35,205,c,width=1)
# Votive ribbon on one horn.
l(rust,29,-12,31,6,27,11,w=3)
l(gold,29,-12,30,4,26,10)
gem(27,12,3,red,sun)
p(silk,27,16,23,30,29,27,30,19)
l(fire,27,17,24,27)

# Fist and fetter, chain socket at (0, -18).
cell(5)
p(ink,-12,-19,14,-18,17,10,9,21,-11,21,-20,10,-15,-2)
for x,y in [(-12,-1),(-5,2),(2,3),(9,1)]:
    p(ink,x-4,y,x+5,y-2,x+6,y+13,x+1,y+18,x-4,y+14)
    p(edge,x-3,y,x+3,y-1,x+4,y+11,x,y+16,x-3,y+13)
    p(iron,x+1,y,x+3,y,x+3,y+11,x,y+14)
    l(silver,x-3,y+6,x-3,y+12,x,y+14)
    l(ink,x-3,y+7,x+4,y+5)
    l(brass,x-3,y+8,x+3,y+7)
p(ink,-16,-3,-21,5,-16,14,-10,14,-8,8,-13,5,-10,0)
p(steel,-15,-2,-19,5,-15,12,-11,11,-15,6,-12,2)
for y in [-10,-19]:
    p(ink,-18,y,16,y-2,20,y+9,3,y+14,-18,y+10)
    p(bronze,-16,y+1,15,y,17,y+8,3,y+12,-16,y+9)
    p(iron,-15,y+3,14,y+2,15,y+7,3,y+10,-15,y+7)
    l(gold,-16,y+1,3,y+4,14,y)
    for x in [-11,12]:
        stud(x,y+6)
gem(1,-7,8,brass,sun)
gem(1,-7,5,teal,mint)
l(white,0,-9,0,-6)
# Portcullis, ground contact at (0, 76).
cell(6)
for x in range(-48,49,12):
    p(ink,x-4,-78,x+4,-78,x+3,57,x+6,55,x,76,x-6,55,x-3,57)
    l(iron,x,-78,x,66,w=5)
    l(steel,x-2,-78,x-2,62)
    l("#ce97ff",x-1,24,x-1,66,x,73)
    l("#fff2ff",x-3,58,x,72)
for y in [-60,-22,12,47]:
    l(ink,-54,y,54,y,w=10)
    l(bronze,-53,y,53,y,w=7)
    l(iron,-52,y,52,y,w=5)
    l(gold,-52,y+3,52,y+3)
    for x in range(-48,49,12):
        stud(x,y)
gem(0,12,15,bronze,sun)
gem(0,12,11,iron,gold)
oval(0,9,4,4,"#f9d6ff")
p("#f9d6ff",0,9,-3,19,3,19)

# Caged and released spirit.
cell(7)
p(teal,-6,5,-8,-2,-4,-9,0,-11,-1,-17,5,-10,8,-1,5,6,0,8)
p(blue,-5,4,-6,-2,1,-12,1,-7,5,-8,6,1,3,6,-1,7)
oval(0,0,4,5,mint)
oval(0,1,2,3,white)
atlas.save(OUT)
