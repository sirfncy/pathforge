"""Draws the logo concepts: one SVG each, and sheet.html to compare them."""
import math, os
D = os.path.dirname(os.path.abspath(__file__))
R, S, E, G, K = "#D12620", "#DDE3EA", "#FF8A2B", "#FFC35A", "#15100E"

def hexpts(r, cx=100, cy=100):
    return [(cx + r * math.sin(math.radians(60 * i)), cy - r * math.cos(math.radians(60 * i))) for i in range(6)]

def pl(pts):
    return " ".join("%.1f,%.1f" % p for p in pts)

def mix(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)

def cog(cx, cy, r, teeth, depth, w):
    pts = []
    for i in range(teeth):
        a = 2 * math.pi * i / teeth
        s = 2 * math.pi / teeth
        for t, rr in ((-.30, r), (-.20, r + depth), (.20, r + depth), (.30, r)):
            pts.append((cx + rr * math.sin(a + t * s), cy - rr * math.cos(a + t * s)))
    return pl(pts)

o, m = hexpts(84), hexpts(52)
maze = (
    # outer wall: open at the bottom left; inner wall: open at the top right
    # cut along the hexagon, so the turned-up corner at the bottom stays inside it
    f'<clipPath id="h"><polygon points="{pl(hexpts(84 + 7.5 / math.cos(math.pi / 6)))}"/></clipPath>'
    f'<g clip-path="url(#h)" fill="none" stroke="{S}" stroke-width="15" stroke-linejoin="miter" stroke-linecap="butt">'
    f'<polyline points="{pl([mix(o[4], o[3], .62), o[4], o[5], o[0], o[1], o[2], o[3], m[3]])}"/>'
    f'<polyline points="{pl([mix(m[0], m[1], .80), m[1], m[2], m[3], m[4], m[5], m[0], mix(m[0], m[1], .20)])}"/>'
    f'</g>'
    f'<polygon points="{pl(hexpts(24))}" fill="{E}"/><polygon points="{pl(hexpts(11))}" fill="{G}"/>')

FLAME = "M100 12 C110 50 162 70 162 124 C162 162 134 188 100 188 C66 188 38 162 38 126 C38 98 56 84 60 58 C74 68 80 80 80 92 C94 74 102 46 100 12Z"
ICONS = {
 "1-vagen": ("Vägen", "Ett P som är en väg, med glöden i mitten", f'''
  <path d="M58 184 V42 H112 A39 39 0 0 1 112 120 H58" fill="none" stroke="{S}" stroke-width="34"/>
  <path d="M58 180 V42 H112 A39 39 0 0 1 112 120 H82" fill="none" stroke="{R}" stroke-width="6" stroke-dasharray="13 9"/>
  <path d="M106 62 C108 71 121 75 121 87 C121 96 114 101 106 101 C98 101 91 96 91 87 C91 80 97 78 98 71 C102 74 103 76 103 79 C106 75 107 69 106 62Z" fill="{E}"/>'''),
 "2-stadet": ("Städet", "Ett städ med banan smidd rakt igenom", f'''
  <path d="M14 70 H184 V98 H160 C140 100 130 110 130 124 C130 138 142 146 162 150 V176 H46 V150 C66 146 78 138 78 124 C78 108 60 102 42 95 C26 89 17 80 14 70Z" fill="{S}"/>
  <path d="M126 64 C126 90 92 88 92 108 C92 128 116 126 116 144 C116 160 100 162 100 182" fill="none" stroke="{R}" stroke-width="15"/>
  <path d="M126 20 l9 14 -9 14 -9 -14Z" fill="{E}"/><path d="M96 34 l6 9 -6 9 -6 -9Z" fill="{G}"/><path d="M154 30 l6 9 -6 9 -6 -9Z" fill="{G}"/>'''),
 "3-hammartornet": ("Hammartornet", "Tornet är hammarhuvudet, vägen är skaftet", f'''
  <path d="M26 18 H54 V34 H74 V18 H126 V34 H146 V18 H174 V88 L158 104 H42 L26 88Z" fill="{S}"/>
  <path d="M78 104 V78 A22 22 0 0 1 122 78 V104Z" fill="{K}"/>
  <path d="M87 104 V79 A13 13 0 0 1 113 79 V104 L128 188 H72Z" fill="{R}"/>
  <path d="M100 90 V182" stroke="{G}" stroke-width="6" stroke-dasharray="12 9" fill="none"/>'''),
 "4-labyrinten": ("Labyrinten", "En sexkantig labyrint runt smedjans glöd", maze),
 "5-lagan": ("Lågan", "En låga där vägen slingrar sig upp", f'''
  <clipPath id="f"><path d="{FLAME}"/></clipPath><path d="{FLAME}" fill="{R}"/>
  <path clip-path="url(#f)" d="M66 190 C64 160 122 160 120 140 C118 124 80 128 82 108 C83 97 98 92 101 76 C106 92 100 100 104 106 C112 116 146 114 146 140 C146 166 112 164 116 190Z" fill="{S}"/>'''),
}
COG = (f'<polygon points="{cog(100,100,76,10,18,0)}" fill="{R}"/><circle cx="100" cy="100" r="50" fill="var(--bg,{K})"/>'
       f'<path d="M102 60 C106 80 132 90 132 114 C132 130 118 140 101 140 C84 140 70 130 70 113 C70 100 81 96 83 82 C90 87 93 93 93 99 C100 90 103 76 102 60Z" fill="{E}"/>')

def svg(body, size=200, extra=""):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" width="{size}" height="{size}" {extra}>{body}</svg>'

cards = ""
for i, (key, (name, idea, body)) in enumerate(ICONS.items(), 1):
    open(f"{D}/{key}.svg", "w").write(svg(body))
    light = body.replace(S, "#2A2F36")
    cards += f'''<div class="c"><div class="big">{svg(body,150)}<b>PATHFORGE</b></div>
<div class="row">{svg(body,56)}{svg(body,28)}<span class="l">{svg(light,56)}</span><p><em>{i}. {name}</em>{idea}</p></div></div>'''
open(f"{D}/6-ordbilden.svg", "w").write(svg(COG))
def word(cls):
    return f'<b class="w {cls}">PATHF{svg(COG,200,"class=o")}RGE</b>'
cards += f'''<div class="c"><div class="big">{word("")}</div>
<div class="row">{svg(COG,56)}{svg(COG,28)}<span class="l" style="--bg:#EDE8E0">{svg(COG,56)}</span><p><em>6. Ordbilden</em>Namnet är logotypen, med kugghjul och låga som O</p></div></div>'''
open(f"{D}/sheet.html", "w").write(f'''<!doctype html><meta charset="utf-8"><title>Pathforge – logotyper</title><style>
body{{margin:0;padding:36px;background:#0c0908;color:{S};font:17px -apple-system,sans-serif;display:grid;grid-template-columns:1fr 1fr;gap:24px;width:1528px}}
.c{{background:{K};border:1px solid #3a2c22;border-radius:10px;overflow:hidden}}
.big{{height:250px;display:flex;align-items:center;justify-content:center;gap:30px}}
b{{font:400 122px/1 "DIN Condensed";letter-spacing:6px;padding-top:18px}}
.w{{font-size:156px;display:flex;align-items:center}} .o{{width:112px;height:112px;margin:-46px 5px 0 0}}
.row{{display:flex;align-items:center;gap:20px;padding:12px 24px;background:#1e1713}}
.l{{background:#EDE8E0;border-radius:8px;padding:8px;line-height:0}} p{{margin:0;color:#b9aca0}} em{{display:block;font-style:normal;font-weight:600;color:{S}}}
</style>{cards}''')

# The chosen one, Labyrinten: the mark for the title screen and the app icon.
ROOT = os.path.join(D, "..", "..")
open(f"{ROOT}/assets/ui/logo_mark.svg", "w").write(
    f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="12 6 176 188" width="528" height="564">{maze}</svg>\n')
open(f"{ROOT}/icon.svg", "w").write(
    f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">'
    f'<defs><radialGradient id="g"><stop offset="0" stop-color="{E}" stop-opacity=".45"/><stop offset="1" stop-color="{E}" stop-opacity="0"/></radialGradient></defs>'
    f'<rect x="111" y="111" width="802" height="802" rx="180" fill="#1B1512" stroke="#B8864A" stroke-width="22"/>'
    f'<circle cx="512" cy="512" r="300" fill="url(#g)"/>'
    f'<g transform="translate(512 512) scale(3.2) translate(-100 -100)">{maze}</g></svg>\n')
