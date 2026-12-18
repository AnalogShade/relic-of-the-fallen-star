"""Sculpt the three tide pool outcrops. Called by build_nacre.py in Blender."""
from math import cos, sin, sqrt, pi, tau
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

UP = V((0, 0, 1))


def radial(a):
    return V((cos(a), sin(a), 0))


def occlude(art):
    # Bake broad crevice shadows into the pigment. No SSAO or runtime rays.
    tree = BVHTree.FromPolygons(art.verts, art.faces)
    rays = []
    for i in range(32):
        h = (i+.5)/16-1
        rays.append(radial(i*2.399963)*sqrt(1-h*h)+UP*h)
    for i, p in enumerate(art.verts):
        if p.z < -.09:
            continue
        occlusion = 0
        for ray in rays:
            hit = tree.ray_cast(p+ray*.003, ray, .27)[3]
            if hit is not None:
                occlusion += 1-hit/.27
        # Closed shapes already block part of their own hemisphere.
        gain = 1.07 - .57*max(0, min(1, (occlusion-7)/17))
        art.colors[i] = (*[c*gain for c in art.colors[i][:3]], 1)


def build(art, variant):
    art.reset()
    rand = art.rng
    rand.seed(7853 + variant * 37)
    uniform = rand.uniform
    mix, rgb, point, join = art.mix, art.rgb, art.point, art.join

    def stone(pos, size, detail=20):
        # Fluted, salt-worn shoulders. Continue below the sand on slopes.
        twist, shift = uniform(0, tau), uniform(0, tau)
        base = mix('334458', '4b767d', rand.random())
        rings = []
        for h, width in [(-2.0,.78),(-.3,1),(.03,1.02),(.25,1),(.42,.93),
                         (.52,.895),(.56,.915),(.71,.85),(.85,.72),(.96,.49),(1,.19)]:
            row = []
            for j in range(detail):
                a = tau*j/detail
                r = width*(1 + .092*sin(3*a+twist) + .074*cos(5*a+shift+h) + .04*sin(8*a-h*2))
                z = h + width*(.08*cos(a+shift)+.063*sin(3*a+twist)+.034*sin(7*a+shift))
                loc = V((r*cos(a)+.13*h*sin(twist), r*sin(a), z))*V(size)
                fade = max(0, min(1, h))
                c = mix(base, '769a96', fade**3*.58)
                c *= (.54+.61*fade)*uniform(.85,1.12)*(.62 if h == .52 else 1)
                row.append(point(V(pos)+loc, c, None))
            rings.append(row)
        join(rings)

    stone((0,0,-.08),(.86,.74,[.68,.61,.72][variant]),28)
    for i in range(7):
        a = tau*i/7 + variant*.6
        reach = radial(a) * .68
        stone((reach.x,reach.y*.91,-.12),
              (uniform(.41,.58),uniform(.36,.5),uniform(.39,.62)),18)
    for i in range(11):
        a = tau*i/11+.35
        p = radial(a)*uniform(.985,1.13)
        s = uniform(.12,.25)
        stone((p.x,p.y*.89,-.046),(s,s*.91,s*.87),10)
    rock = BVHTree.FromPolygons(art.verts, art.faces)

    def anchor(x, y, inset=.035):
        p = rock.ray_cast(V((x,y,2)), -UP, 4)[0]
        if p is None:
            raise ValueError((x,y))
        return p - UP*inset

    def fan(origin, yaw, scale, tone):
        # Rounded antlers. Secondary branches grow from actual rings of the
        # parent, so the forks remain joined even when the rock shape changes.
        lateral, normal = radial(yaw), radial(yaw+pi/2)
        root = origin-UP*.056
        def limb(start, vec, width, depth):
            v = vec.normalized()
            side = v.cross(normal).normalized()
            phase = uniform(-pi,pi)
            path, curve, radii, colours = [], [], [], []
            for j,t in enumerate([0,.17,.35,.54,.72,.88,.95,.985,1.0]):
                bend = (sin(t*pi*1.58+phase)-sin(phase)) * .085
                q = start+vec*t+vec.length*(side*bend + normal*.062*sin(pi*t))
                path.append(q.copy())
                # Sweep outer branches up before they pierce the plate colonies.
                distance = sqrt(q.x*q.x + q.y*q.y)
                if distance > .54:
                    over = distance-.54
                    radius = .54 + over / (1+over*9)
                    q.x *= radius/distance
                    q.y *= radius/distance
                    q.z += (distance-radius)*.85
                curve.append(q)
                radii.append(width*[1,.9,.83,.72,.62,.55,.51,.38,.14][j])
                height = (q.z-root.z)/scale
                c = mix('7b2449', tone, height*1.85+.12)
                if depth == 0:
                    c = mix(c, 'ffb16c', t*t*.78)
                elif depth == 1:
                    c = mix(c,'ff9661',.42*t)
                colours.append(mix(c,'fff0b5',max(0,(t-.85)*6)))
            art.tube(None,curve,radii,colours,n=9 if depth else 8,ref=normal)
            if not depth:
                return
            sign = rand.choice([-1,1])
            for i,j in enumerate([2,3,4] if depth==2 else [2,4]):
                s = (-1)**i*sign
                direction = v*.43 + UP*.54 + side*uniform(.52,.97)*s + normal*uniform(-.32,.32)
                length = vec.length*(.69-j*.042)*uniform(.88,1.12)
                limb(path[j], direction.normalized()*length, width*(.62 if j==2 else .5), depth-1)

        limb(root, (UP*.87 + lateral*.09)*scale, .078*scale, 2)
        for sign in (-1,1):
            limb(root+UP*.041*scale, (UP*uniform(.34,.57)+lateral*.43*sign+normal*.08)*scale, .055*scale, 1)

    def cup(p, axis, radius, height, hue, lip, flutes=11):
        # Hollow sponges with a rolled lip, ribbed walls and a shaded throat.
        axis = axis.normalized()
        u = axis.cross(V((0,1,0))).normalized()
        v = axis.cross(u)
        rings = []
        for h,r,c in [(0,.73,rgb(hue)*.31),(.34,.91,rgb(hue)*.74),(.72,1,rgb(hue)),
                      (.92,1.06,mix(hue,lip,.35)),(.99,.99,rgb(lip)),(1,.83,rgb(lip)),
                      (.94,.72,mix(hue,lip,.3)),(.71,.67,rgb(hue)*.32),(.38,.32,rgb('261630'))]:
            row = []
            for j in range(flutes*2):
                a = j*pi/flutes
                w = radius*r*(1+.039*cos(a*flutes)+.041*sin(3*a))
                pos = p+(u*cos(a)+v*sin(a))*w+axis*(height*h+radius*h*.125*sin(3*a+.7))
                row.append(point(pos,c*(.76 if j%2 and h<.95 else 1),None))
            rings.append(row)
        join(rings)

    def scroll(origin, yaw, size, col, rim):
        # Whorls of overlapping, scalloped plate corals. The peripheral
        # ridges carry the same pearl colour as the dial.
        side = radial(yaw)
        across = radial(yaw+pi/2)
        art.tube(None, [origin-UP*.15, origin+side*size*.31, origin+side*size*.16+UP*size*.56],
                 [size*.21,size*.18,size*.085],['1b2942',col,col],n=9)
        for k in range(3):
            radius = size*(1-k*.208)
            loc = origin + UP*(size*k*.257) + side*(size*(.34-k*.09))
            phase = yaw+1.5*k
            rings = []
            for r,h,tint in [(.085,-.22,'1b2942'),(.7,0,col),(.97,.14,col),(1,.21,rim),
                             (.946,.235,rim),(.871,.222,col),(.74,.157,col),(.52,.095,col),(.30,.043,col),(.09,.02,col)]:
                row = []
                for j in range(48):
                    a = j*tau/48
                    ripple = .065*sin(a*7+phase)+.08*cos(a*4+phase)+.027*cos(a*13)
                    dr = radius*r*(1+ripple)
                    z = radius*(h+r*(.19*sin(a*3+phase)+.114*sin(a*7+.45*phase)-.16*cos(a)))
                    q = loc+(cos(a)*side+sin(a)*across)*dr+UP*z
                    c = rgb(tint)*(.32+.77*r)*(.89+.115*cos(24*a))
                    if r==.871 or r==.52: c *= .72
                    row.append(point(q,c,None))
                rings.append(row)
            join(rings)

    def tuft(p, yaw, size):
        # The short leaves bend away from the stones and fold along a midrib.
        for j in range(7):
            a = yaw + uniform(-1.13,1.13)
            out, side = radial(a), radial(a+pi/2)
            length = size*uniform(.67,1.27)
            pull = uniform(.28,.85)
            offset = side*uniform(-.081,.081)
            rows = []
            for i,t in enumerate([0,.23,.52,.77,.94,1]):
                w = length*[.047,.096,.112,.088,.052,.005][i]
                mid = p + offset*t + length*(out*(pull*t*t) + UP*(t-.34*pull*t**3))
                shade = mix('103c52','40caba',t**1.7)
                rows.append([point(mid+side*w,shade*.83,None),
                             point(mid+UP*w*.52,mix(shade,'b9f8c7',t*.5),None),
                             point(mid-side*w,shade,None),
                             point(mid-UP*w*.25,shade*.62,None)])
            join(rows)

    colours = [('f34943','fe8053'), ('ff7846','d63162'), ('e73760','ff6c43')][variant]
    if variant == 1:
        # Two staggered crowns instead of a single apex.
        fan(anchor(-.24,.06), .58, .84, colours[0])
        fan(anchor(.28,-.11), -.51, .63, colours[1])
    else:
        fan(anchor(-.09,.08), .08 if variant == 0 else -.39, .92, colours[0])
    for i in range(4):
        a = i*pi/2 + [.26,-.37,.69][variant]
        p = radial(a)*uniform(.45,.62)
        fan(anchor(p.x,p.y),a+pi/2,uniform(.49,.73),colours[i%2])
    for i in range(12):
        a = (i+variant*.58)*tau/12
        x,y,_ = radial(a)*(.79 if i%3==0 else .71)
        base = anchor(x,y,.051)
        if i%3 == 0:
            c, edge = [('1ba5aa','99ffdf'), ('5977b8','abd9ef'), ('2999a9','c0f9d6')][(i//3+variant)%3]
            scroll(base+UP*.035,a,uniform(.285,.396)*[.95,1.18,.88][variant],c,edge)
        elif i%3 == 1:
            c, edge = [('bd536f','ffc687'),('e97b36','ffdc91'),('9454a4','ffbab7')][(i//3+variant)%3]
            for j in range(4):
                off = radial(j*2.39)*.095 if j else V((0,0,0))
                scale = [1,.66,.78,.52][j]
                axis = UP+off*4.65+radial(a)*.28
                length = [.36,.28,.55][variant]
                cup(base+off*.75-UP*.074,axis,.087*scale,.16+length*scale*uniform(.74,1.18),c,edge,8)
        else:
            tuft(base-UP*.057,a,uniform(.34,.5))
    # A few clusters of pearl-white barnacles and smaller leaves on the skirt.
    for i in range(12):
        a = tau*(i+.44)/12
        centre = radial(a)*uniform(.873,.964)
        x,y = centre.x, centre.y*.885
        if i%2:
            tuft(anchor(x,y,.061),a,.246)
        for k in range(4):
            d = radial(k*2.38)*(.009+.034*k)
            q = anchor(x+d.x,y+d.y,.019)
            scale = uniform(.025,.057)
            cup(q,UP+radial(a)*.48,scale,scale*1.55,'ac8374','fff4ce',6)
    occlude(art)
    art.finish(['Recif','Recif_Rosace','Recif_Pourpre'][variant])

