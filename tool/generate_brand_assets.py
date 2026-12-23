"""Generates every Sapna Chat brand asset from code.

Run from the project root:  python3 tool/generate_brand_assets.py
Requires `rsvg-convert` (librsvg) for the PNG exports.
"""
import json
import math
import os
import subprocess

O1, O2, LIGHT, INK = '#FF7900', '#FF9A3D', '#FFF0E4', '#292929'
IMG = 'assets/images'


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(text)


def png(svg_path, out, size, height=None):
    os.makedirs(os.path.dirname(out), exist_ok=True)
    subprocess.run(['rsvg-convert', '-w', str(size), '-h', str(height or size),
                    svg_path, '-o', out], check=True)


def svg(w, h, body, defs=''):
    d = f'<defs>{defs}</defs>' if defs else ''
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}">'
            f'{d}{body}</svg>\n')


def star(cx, cy, r, fill, pinch=0.16):
    """Four-point dream star with concave sides."""
    k = r * pinch
    return (f'<path fill="{fill}" d="M{cx} {cy - r}Q{cx + k} {cy - k} {cx + r} {cy}'
            f'Q{cx + k} {cy + k} {cx} {cy + r}Q{cx - k} {cy + k} {cx - r} {cy}'
            f'Q{cx - k} {cy - k} {cx} {cy - r}Z"/>')


BUBBLE = ('M256 62C372 62 456 140 456 246C456 352 372 430 256 430C229 430 203 426 180 418'
          'L98 452C88 456 79 447 82 437L104 366C74 334 56 292 56 246C56 140 140 62 256 62Z')


def grad(i, a, b, x2=1, y2=1):
    return (f'<linearGradient id="{i}" x1="0" y1="0" x2="{x2}" y2="{y2}">'
            f'<stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/>'
            '</linearGradient>')


def mark(bubble, dots):
    return (f'<path fill="{bubble}" d="{BUBBLE}"/>'
            f'<circle cx="152" cy="250" r="25" fill="{dots}"/>'
            f'<circle cx="234" cy="250" r="25" fill="{dots}"/>'
            + star(342, 246, 70, dots))


# ---------------------------------------------------------------- logo + icons
def logos():
    g = grad('g', O2, O1)
    write(f'{IMG}/logo_mark.svg', svg(512, 512, mark('url(#g)', '#FFFFFF'), g))
    write(f'{IMG}/logo_mark_white.svg', svg(512, 512, mark('#FFFFFF', O1)))
    inner = f'<g transform="translate(72 70) scale(.72)">{mark("#FFFFFF", O1)}</g>'
    write('assets/icons/app_icon.svg',
          svg(512, 512, f'<rect width="512" height="512" fill="url(#g)"/>{inner}', g))
    write('assets/icons/app_icon_rounded.svg',
          svg(512, 512, f'<rect width="512" height="512" rx="116" fill="url(#g)"/>{inner}', g))
    fg = f'<g transform="translate(108 107) scale(.58)">{mark("#FFFFFF", O1)}</g>'
    write('assets/icons/adaptive_foreground.svg', svg(512, 512, fg))
    # Monochrome layer (Android 13 themed icons): dots are punched out.
    mono = (f'<mask id="m"><path fill="#fff" d="{BUBBLE}"/><circle cx="152" cy="250" r="25"/>'
            f'<circle cx="234" cy="250" r="25"/>{star(342, 246, 70, "#000")}</mask>')
    write('assets/icons/adaptive_monochrome.svg', svg(
        512, 512, '<g transform="translate(108 107) scale(.58)">'
        '<rect width="512" height="512" fill="#fff" mask="url(#m)"/></g>', mono))

    res = 'android/app/src/main/res'
    for d, s in {'mdpi': 1, 'hdpi': 1.5, 'xhdpi': 2, 'xxhdpi': 3, 'xxxhdpi': 4}.items():
        png('assets/icons/app_icon_rounded.svg', f'{res}/mipmap-{d}/ic_launcher.png', int(48 * s))
        png('assets/icons/adaptive_foreground.svg',
            f'{res}/mipmap-{d}/ic_launcher_foreground.png', int(108 * s))
        png('assets/icons/adaptive_monochrome.svg',
            f'{res}/mipmap-{d}/ic_launcher_monochrome.png', int(108 * s))
        png(f'{IMG}/logo_mark.svg', f'{res}/drawable-{d}/splash_logo.png', int(112 * s))

    ios = 'ios/Runner/Assets.xcassets'
    images = []
    for idiom, pt, scales in [('iphone', 20, (2, 3)), ('iphone', 29, (1, 2, 3)),
                              ('iphone', 40, (2, 3)), ('iphone', 60, (2, 3)),
                              ('ipad', 20, (1, 2)), ('ipad', 29, (1, 2)), ('ipad', 40, (1, 2)),
                              ('ipad', 76, (1, 2)), ('ipad', 83.5, (2,)),
                              ('ios-marketing', 1024, (1,))]:
        for s in scales:
            name = f'Icon-App-{pt}x{pt}@{s}x.png'
            png('assets/icons/app_icon.svg', f'{ios}/AppIcon.appiconset/{name}', round(pt * s))
            images.append({'size': f'{pt}x{pt}', 'idiom': idiom, 'filename': name,
                           'scale': f'{s}x'})
    info = {'version': 1, 'author': 'xcode'}
    write(f'{ios}/AppIcon.appiconset/Contents.json',
          json.dumps({'images': images, 'info': info}, indent=2) + '\n')
    launch = []
    for s, suffix in ((1, ''), (2, '@2x'), (3, '@3x')):
        name = f'LaunchImage{suffix}.png'
        png(f'{IMG}/logo_mark.svg', f'{ios}/LaunchImage.imageset/{name}', 112 * s)
        launch.append({'idiom': 'universal', 'filename': name, 'scale': f'{s}x'})
    write(f'{ios}/LaunchImage.imageset/Contents.json',
          json.dumps({'images': launch, 'info': info}, indent=2) + '\n')

    write('web/icons/logo_mark.svg', svg(512, 512, mark('url(#g)', '#FFFFFF'), g))
    png('assets/icons/app_icon_rounded.svg', 'web/favicon.png', 64)
    for s in (192, 512):
        png('assets/icons/app_icon_rounded.svg', f'web/icons/Icon-{s}.png', s)
        png('assets/icons/app_icon.svg', f'web/icons/Icon-maskable-{s}.png', s)
    png('assets/icons/app_icon.svg', 'assets/icons/app_icon_1024.png', 1024)


# -------------------------------------------------------------- sample avatars
SKIN = ['#F2C6A0', '#E3A877', '#C98755', '#A9683C', '#8A5230']
HAIR = ['#2A1C17', '#3B2720', '#1E1A1A', '#5A3A28']


def person(skin, hair, top, style, extra=''):
    """A flat portrait drawn in a 160x160 box."""
    shade = '#00000018'
    back = {
        'long': f'<path fill="{hair}" d="M42 74C40 36 58 24 80 24S120 36 118 74C118 104 124 118 126 130H34C36 118 42 104 42 74Z"/>',
        'bun': f'<circle cx="80" cy="23" r="15" fill="{hair}"/><path fill="{hair}" d="M46 74C44 40 60 29 80 29S116 40 114 74V84H46Z"/>',
        'bob': f'<path fill="{hair}" d="M40 72C38 38 58 25 80 25S122 38 120 72C121 92 117 104 112 106H48C43 104 39 92 40 72Z"/>',
        'braid': f'<path fill="{hair}" d="M44 74C42 38 60 26 80 26S118 38 116 74V92H44Z"/><path fill="{hair}" d="M106 84C122 92 124 112 116 138L104 138C108 118 106 104 98 94Z"/>',
    }.get(style, '')
    front = {
        'long': f'<path fill="{hair}" d="M52 72C52 50 64 40 86 38C80 52 66 58 52 72ZM86 38C100 42 108 52 108 72C104 62 94 56 86 38Z"/>',
        'bun': f'<path fill="{hair}" d="M51 70C52 46 64 38 80 38S108 46 109 70C102 56 94 50 80 50S58 56 51 70Z"/>',
        'bob': f'<path fill="{hair}" d="M50 74C48 48 62 36 82 36S112 48 110 74C108 64 104 58 98 56H62C56 58 52 64 50 74Z"/>',
        'braid': f'<path fill="{hair}" d="M51 72C51 48 64 38 80 38S109 48 109 72C104 58 94 52 80 44C66 52 56 58 51 72Z"/>',
        'short': f'<path fill="{hair}" d="M49 72C44 44 56 28 82 28C106 28 116 46 111 72C108 62 106 56 100 52C88 56 70 56 60 52C54 56 52 62 49 72Z"/>',
        'quiff': f'<path fill="{hair}" d="M50 70C46 50 50 40 58 36C62 24 92 18 108 32C116 42 114 58 110 70C108 60 106 54 102 50C86 52 68 48 58 52C54 56 52 62 50 70Z"/>',
        'curly': ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{hair}"/>' for x, y, r in
                         [(54, 54, 12), (62, 40, 13), (78, 33, 14), (95, 37, 13), (106, 52, 12),
                          (70, 46, 10), (88, 46, 10)]),
        'beard': f'<path fill="{hair}" d="M49 72C44 44 58 29 82 29C106 29 116 46 111 72C108 60 104 54 98 52H62C55 56 52 62 49 72Z"/>'
                 f'<path fill="{hair}" d="M51 76C51 108 66 116 80 116S109 108 109 76C106 88 100 92 80 91C60 92 54 88 51 76Z"/>',
    }[style]
    mouth = '#FFFFFF' if style == 'beard' else '#7A3420'
    return (
        f'{back}<path fill="{top}" d="M22 168C22 134 46 120 80 120S138 134 138 168Z"/>'
        f'<path fill="{skin}" d="M67 98H93V120C93 128 88 133 80 133S67 128 67 120Z"/>'
        f'<path fill="{shade}" d="M67 108C74 114 86 114 93 108V114C86 120 74 120 67 114Z"/>'
        f'<circle cx="50" cy="77" r="6.5" fill="{skin}"/><circle cx="110" cy="77" r="6.5" fill="{skin}"/>'
        f'<path fill="{skin}" d="M51 66C51 46 64 40 80 40S109 46 109 66V78C109 98 96 110 80 110S51 98 51 78Z"/>'
        f'{front}<circle cx="68" cy="75" r="3.4" fill="#2A1C17"/><circle cx="92" cy="75" r="3.4" fill="#2A1C17"/>'
        f'<path d="M62 67Q68 63 74 66M86 66Q92 63 98 67" stroke="{hair}" stroke-width="2.6" fill="none" stroke-linecap="round"/>'
        f'<path d="M72 93Q80 100 88 93" stroke="{mouth}" stroke-width="3" fill="none" stroke-linecap="round"/>{extra}')


GLASSES = ('<g fill="none" stroke="#292929" stroke-width="2.6"><circle cx="68" cy="75" r="9.5"/>'
           '<circle cx="92" cy="75" r="9.5"/><path d="M77.500 74Q80 72 82.500 74"/></g>')
BINDI = '<circle cx="80" cy="59" r="2.300" fill="#D6342C"/>'
EAR = '<circle cx="50" cy="88" r="3" fill="#F5B93B"/><circle cx="110" cy="88" r="3" fill="#F5B93B"/>'

PEOPLE = {
    'me': ('#FFD9B8', person(SKIN[1], HAIR[0], '#FF7900', 'quiff')),
    'ananya': ('#FFE3A8', person(SKIN[0], HAIR[1], '#D9503F', 'long', EAR)),
    'kabir': ('#CFE7D6', person(SKIN[2], HAIR[2], '#2F6B4F', 'beard')),
    'meera': ('#FAD0C4', person(SKIN[1], HAIR[0], '#0F766E', 'bun', BINDI + EAR)),
    'arjun': ('#F6E1C3', person(SKIN[3], HAIR[2], '#F3F1EC', 'short', GLASSES)),
    'zoya': ('#D7EBE8', person(SKIN[0], HAIR[3], '#E08A1E', 'bob')),
    'dev': ('#FFE0CC', person(SKIN[2], HAIR[0], '#37474F', 'curly')),
    'ishita': ('#F9DDE2', person(SKIN[2], HAIR[0], '#B8324F', 'braid', BINDI)),
    'nikhil': ('#E4EBCB', person(SKIN[1], HAIR[1], '#8C5A2B', 'curly', GLASSES)),
    'sara': ('#FFEBC2', person(SKIN[3], HAIR[2], '#FFFFFF', 'long', EAR)),
    'vikram': ('#E9DFD3', person(SKIN[3], HAIR[2], '#A33B20', 'beard', GLASSES)),
    'tara': ('#DDEFD9', person(SKIN[4], HAIR[2], '#F2A93B', 'bun', EAR)),
    'farhan': ('#FBE0CF', person(SKIN[0], HAIR[3], '#3E7C59', 'quiff')),
}


def avatars():
    for name, (bg, body) in PEOPLE.items():
        write(f'{IMG}/avatars/{name}.svg',
              svg(160, 160, f'<rect width="160" height="160" fill="{bg}"/>{body}'))
    for name, a, b, icon in [
        ('group_family', '#FF9A3D', '#FF7900',
         '<path fill="#fff" d="M80 36L128 76H116V122H92V94H68V122H44V76H32Z"/>'),
        ('group_college', '#3E9C74', '#24724F',
         '<path fill="#fff" d="M80 42L138 68L80 94L22 68ZM48 88L80 103L112 88V108C102 120 58 120 48 108Z"/>'),
        ('group_trek', '#F4B24A', '#D9772B',
         '<path fill="#fff" d="M18 122L64 48L88 86L100 70L142 122Z"/>'),
    ]:
        write(f'{IMG}/avatars/{name}.svg',
              svg(160, 160, f'<rect width="160" height="160" fill="url(#g)"/>{icon}', grad('g', a, b)))


# --------------------------------------------------------- sample story scenes
def scenes():
    def kite(x, y, s, a, b):
        return (f'<g transform="translate({x} {y}) scale({s})"><path fill="{a}" d="M0 -50L36 0L0 50Z"/>'
                f'<path fill="{b}" d="M0 -50L-36 0L0 50Z"/><path d="M0 50Q30 110 -10 190" stroke="#fff" '
                'stroke-opacity=".7" stroke-width="2.5" fill="none"/></g>')
    s = {}
    s['kites'] = (grad('g', '#FFD58A', '#FF7A3C', 0), '<rect width="600" height="900" fill="url(#g)"/>'
                  '<circle cx="420" cy="560" r="96" fill="#FFF3D6"/>'
                  + kite(170, 210, 1.5, '#E5484D', '#FFF0E4') + kite(410, 160, 1, '#20B26B', '#FFE08A')
                  + kite(330, 400, .7, '#FFFFFF', '#FF7900') +
                  '<path fill="#C4532A" d="M0 690H90V640H170V700H260V610H340V680H430V650H520V710H600V900H0Z"/>'
                  '<path fill="#7F2F1C" d="M0 780H70V740H150V800H240V730H330V790H450V750H540V800H600V900H0Z"/>')
    s['chai'] = (grad('g', '#FFF1DF', '#F7C895', 0) + grad('t', '#C9762F', '#8F4A17', 0),
                 '<rect width="600" height="900" fill="url(#g)"/><path fill="#8A5230" d="M0 640H600V900H0Z"/>'
                 '<path fill="#9C6239" d="M0 640H600V662H0Z"/><ellipse cx="300" cy="712" rx="170" ry="30" fill="#5F351D"/>'
                 '<path fill="#FFFFFF" fill-opacity=".75" d="M196 400H404L376 706H224Z"/>'
                 '<path fill="url(#t)" d="M203 470H397L376 700H224Z"/><ellipse cx="300" cy="470" rx="97" ry="16" fill="#DE9A55"/>'
                 '<g fill="none" stroke="#fff" stroke-width="12" stroke-linecap="round" stroke-opacity=".8">'
                 '<path d="M250 360Q220 310 250 260T250 170"/><path d="M320 350Q350 300 320 250T320 150"/></g>'
                 '<circle cx="478" cy="690" r="46" fill="#D99A4E"/><circle cx="478" cy="682" r="46" fill="#EDB76C"/>'
                 '<g fill="#B97832"><circle cx="462" cy="670" r="4"/><circle cx="486" cy="664" r="4"/><circle cx="494" cy="690" r="4"/><circle cx="468" cy="696" r="4"/></g>')
    s['mountains'] = (grad('g', '#FFE7CF', '#FFB37A', 0),
                      '<rect width="600" height="900" fill="url(#g)"/><circle cx="190" cy="250" r="64" fill="#FFF8EC"/>'
                      '<path fill="#E39A74" d="M0 520L150 330L270 470L400 290L600 540V900H0Z"/>'
                      '<path fill="#FFF8EC" d="M400 290L452 356L420 372L396 350L366 378L352 356ZM150 330L186 372L158 388L138 366L112 378Z"/>'
                      '<path fill="#B0634A" d="M0 640L180 480L330 640L470 510L600 640V900H0Z"/>'
                      '<path fill="#3E6B4F" d="M0 740Q150 660 320 730T600 700V900H0Z"/>'
                      '<path fill="#27503A" d="M0 830Q200 740 600 820V900H0Z"/>'
                      '<path fill="#FF7900" d="M250 800L310 700L370 800Z"/><path fill="#7A3A05" d="M310 740L330 800H290Z"/>')
    s['diyas'] = (grad('g', '#4A1E12', '#8E3A17', 0), '<rect width="600" height="900" fill="url(#g)"/>'
                  + ''.join(star(x, y, r, '#FFD58A') for x, y, r in
                            [(90, 130, 14), (240, 90, 9), (420, 160, 16), (530, 80, 9), (340, 260, 9), (120, 320, 8), (500, 330, 11)])
                  + ''.join(f'<g transform="translate({x} {y}) scale({k})"><circle cy="-70" r="96" fill="#FFB347" fill-opacity=".18"/>'
                            '<path fill="#FFD36B" d="M0 -140Q38 -80 0 -44Q-38 -80 0 -140Z"/><path fill="#FF7900" d="M0 -106Q18 -72 0 -48Q-18 -72 0 -106Z"/>'
                            '<path fill="#D9682B" d="M-100 -46Q0 -20 100 -46Q84 34 0 36Q-84 34 -100 -46Z"/>'
                            '<path fill="#F39A4C" d="M-100 -46Q0 -20 100 -46Q60 -60 0 -58Q-60 -60 -100 -46Z"/></g>'
                            for x, y, k in [(300, 560, 1), (150, 720, 1.2), (450, 720, 1.2), (300, 850, 1.4)]))
    s['beach'] = (grad('g', '#FFD9A0', '#FF9A62', 0), '<rect width="600" height="900" fill="url(#g)"/>'
                  '<circle cx="300" cy="430" r="110" fill="#FFF3D6"/><path fill="#2F8F83" d="M0 450H600V700H0Z"/>'
                  '<path fill="#FFF3D6" fill-opacity=".55" d="M210 480H390V492H210ZM240 520H360V530H240ZM180 560H420V570H180Z"/>'
                  '<path fill="#F7DDB0" d="M0 690Q150 640 320 690T600 670V900H0Z"/><path fill="#FFFFFF" fill-opacity=".7" d="M0 690Q150 640 320 690T600 670V688Q470 660 320 708T0 708Z"/>'
                  '<path d="M90 900Q120 640 60 420" stroke="#6B3E22" stroke-width="22" fill="none"/>'
                  '<g fill="#2C6A4A"><path d="M60 420Q160 330 250 420Q150 380 60 420Z"/><path d="M60 420Q100 300 220 300Q120 340 60 420Z"/><path d="M60 420Q-20 330 -90 400Q10 380 60 420Z"/><path d="M60 420Q30 310 -40 290Q50 300 60 420Z"/></g>')
    for name, (defs, body) in s.items():
        write(f'{IMG}/scenes/{name}.svg', svg(600, 900, body, defs))


# ----------------------------------------------------- onboarding illustrations
def onboarding():
    def face(name, cx, cy, r, i):
        bg, body = PEOPLE[name]
        k = r / 80
        return (f'<clipPath id="c{i}"><circle cx="{cx}" cy="{cy}" r="{r}"/></clipPath>',
                f'<circle cx="{cx}" cy="{cy}" r="{r + 7}" fill="#FFFFFF"/><g clip-path="url(#c{i})">'
                f'<g transform="translate({cx - r} {cy - r}) scale({k})"><rect width="160" height="160" fill="{bg}"/>{body}</g></g>')

    def lines(x, y, ws, c):
        return ''.join(f'<rect x="{x}" y="{y + i * 20}" width="{w}" height="9" rx="4.500" fill="{c}"/>' for i, w in enumerate(ws))
    base = f'<circle cx="250" cy="240" r="200" fill="{LIGHT}"/>'
    g = grad('g', O2, O1)

    f = [face('ananya', 122, 168, 52, 1), face('kabir', 384, 226, 46, 2), face('meera', 170, 356, 42, 3)]
    a = (base + '<path d="M122 168Q260 90 384 226Q330 380 170 356Q90 280 122 168Z" fill="none" stroke="#FFC591" stroke-width="3" stroke-dasharray="2 11" stroke-linecap="round"/>'
         '<path fill="url(#g)" d="M208 92H376A26 26 0 0 1 402 118V154A26 26 0 0 1 376 180H232L200 198L206 172Q182 166 182 146V118A26 26 0 0 1 208 92Z"/>'
         + lines(212, 122, (150, 96), '#FFFFFF')
         + '<path fill="#FFFFFF" d="M226 286H386A26 26 0 0 1 412 312V340A26 26 0 0 1 392 365L402 388L368 366H226A26 26 0 0 1 200 340V312A26 26 0 0 1 226 286Z"/>'
         + f'<circle cx="250" cy="326" r="10" fill="{O2}"/><circle cx="284" cy="326" r="10" fill="{O2}"/>' + star(330, 324, 26, O1)
         + ''.join(x[1] for x in f) + star(444, 116, 20, O2) + star(66, 280, 14, O1) + star(300, 436, 12, O2))
    write(f'{IMG}/onboarding/connect.svg', svg(500, 480, a, g + ''.join(x[0] for x in f)))

    def card(x, y, rot, i, sky, inner):
        return (f'<clipPath id="k{i}"><rect width="170" height="260" rx="24"/></clipPath>',
                f'<g transform="translate({x} {y}) rotate({rot} 85 130)"><rect x="-7" y="-7" width="184" height="274" rx="30" fill="#FFFFFF"/>'
                f'<g clip-path="url(#k{i})"><rect width="170" height="260" fill="{sky}"/>{inner}</g></g>')
    sun = '<circle cx="118" cy="96" r="30" fill="#FFF3D6"/><path fill="#C4532A" d="M0 190L60 120L110 180L140 150L170 190V260H0Z"/><path fill="#7F2F1C" d="M0 226Q80 190 170 224V260H0Z"/>'
    sea = '<circle cx="85" cy="120" r="34" fill="#FFF3D6"/><path fill="#2F8F83" d="M0 130H170V210H0Z"/><path fill="#F7DDB0" d="M0 204Q80 186 170 206V260H0Z"/>'
    tea = '<path fill="#8A5230" d="M0 200H170V260H0Z"/><path fill="#fff" fill-opacity=".8" d="M50 104H120L110 216H60Z"/><path fill="#C9762F" d="M53 132H117L110 213H60Z"/><path d="M76 92Q66 76 76 60M96 92Q106 76 96 56" stroke="#fff" stroke-width="6" fill="none" stroke-linecap="round"/>'
    c = [card(60, 118, -13, 1, '#FFC48A', sea), card(272, 118, 13, 2, '#FBE0C0', tea), card(165, 92, 0, 3, '#FFB066', sun)]
    f = [face('zoya', 250, 372, 44, 4)]
    b = (base + ''.join(x[1] for x in c)
         + '<rect x="180" y="106" width="42" height="5" rx="2.500" fill="#fff"/><rect x="229" y="106" width="42" height="5" rx="2.500" fill="#fff"/><rect x="278" y="106" width="42" height="5" rx="2.500" fill="#fff" fill-opacity=".5"/>'
         + f'<circle cx="250" cy="372" r="58" fill="#FFFFFF"/><circle cx="250" cy="372" r="54" fill="none" stroke="url(#g)" stroke-width="7" stroke-dasharray="104 9" stroke-linecap="round" transform="rotate(-88 250 372)"/>'
         + f[0][1] + f'<circle cx="290" cy="408" r="19" fill="#fff"/><circle cx="290" cy="408" r="15" fill="{O1}"/><path d="M290 401V415M283 408H297" stroke="#fff" stroke-width="3.500" stroke-linecap="round"/>'
         + star(438, 82, 18, O1) + star(70, 94, 13, O2) + star(420, 420, 12, O2))
    write(f'{IMG}/onboarding/stories.svg', svg(500, 480, b, g + ''.join(x[0] for x in c + f)))

    f = [face('arjun', 214, 176, 58, 5), face('ishita', 382, 142, 40, 6)]
    waves = ''.join(f'<circle cx="214" cy="176" r="{r}" fill="none" stroke="{O2}" stroke-width="3" stroke-opacity="{o}"/>' for r, o in ((82, .7), (102, .4), (122, .2)))
    phone = 'M-13 -11C-13 3 -2 14 12 14C14 14 15 13 15 11V6C15 4.500 14 3.500 12.500 3L7 1.500C6 1.200 5 1.500 4 2.500L2.500 4C-1 2 -3 0 -5 -3.500L-3.500 -5C-2.500 -6 -2.200 -7 -2.500 -8L-4 -13.500C-4.500 -15 -5.500 -16 -7 -16H-12C-14 -16 -13 -13 -13 -11Z'
    c = (base + '<rect x="108" y="40" width="212" height="400" rx="38" fill="#292929"/><rect x="118" y="50" width="192" height="380" rx="30" fill="#FFF8F2"/>'
         + '<clipPath id="ph"><rect x="118" y="50" width="192" height="380" rx="30"/></clipPath><g clip-path="url(#ph)">' + waves + '</g>'
         + '<rect x="186" y="62" width="56" height="12" rx="6" fill="#292929"/>'
         + f[0][1] + '<rect x="166" y="262" width="96" height="12" rx="6" fill="#292929"/><rect x="184" y="284" width="60" height="9" rx="4.500" fill="#FFC591"/>'
         + ''.join(f'<rect x="{150 + i * 11}" y="{326 - h / 2}" width="5" height="{h}" rx="2.500" fill="{O2}"/>' for i, h in enumerate([10, 20, 32, 18, 40, 26, 14, 34, 22, 42, 28, 12]))
         + f'<circle cx="172" cy="384" r="23" fill="#20B26B"/><g transform="translate(171 385) scale(.9)"><path fill="#fff" d="{phone}"/></g>'
         + f'<circle cx="256" cy="384" r="23" fill="#E54848"/><g transform="translate(256 388) rotate(135) scale(.9)"><path fill="#fff" d="{phone}"/></g>'
         + '<rect x="308" y="78" width="148" height="188" rx="26" fill="#FFFFFF"/><rect x="316" y="86" width="132" height="172" rx="20" fill="url(#g)"/>'
         + f[1][1] + '<rect x="346" y="204" width="72" height="34" rx="17" fill="#FFFFFF"/><rect x="362" y="213" width="24" height="16" rx="4" fill="#FF7900"/><path fill="#FF7900" d="M389 219L402 212V230L389 223Z"/>'
         + star(76, 130, 16, O1) + star(440, 330, 20, O2) + star(82, 360, 11, O2))
    write(f'{IMG}/onboarding/calls.svg', svg(500, 480, c, g + ''.join(x[0] for x in f)))


# --------------------------------------------- Lottie animation for empty states
def lottie():
    def kf(*frames):
        out = []
        for i, (t, s) in enumerate(frames):
            k = {'t': t, 's': s}
            if i < len(frames) - 1:
                n = len(s)
                k['i'] = {'x': [.5] * n, 'y': [1] * n}
                k['o'] = {'x': [.5] * n, 'y': [0] * n}
            out.append(k)
        return {'a': 1, 'k': out}

    def still(v):
        return {'a': 0, 'k': v}

    def rgb(h):
        return [round(int(h[i:i + 2], 16) / 255, 4) for i in (1, 3, 5)] + [1]

    def layer(i, name, shapes, pos, scale=None, rot=None, anchor=(0, 0, 0)):
        return {'ddd': 0, 'ind': i, 'ty': 4, 'nm': name, 'sr': 1, 'ip': 0, 'op': 150, 'st': 0, 'bm': 0,
                'ks': {'o': still(100), 'r': rot or still(0), 'p': pos, 'a': still(list(anchor)),
                       's': scale or still([100, 100, 100])}, 'ao': 0, 'shapes': shapes}

    def group(shape, color):
        return [{'ty': 'gr', 'nm': 'g', 'it': [
            shape, {'ty': 'fl', 'c': still(rgb(color)), 'o': still(100), 'r': 1, 'nm': 'f'},
            {'ty': 'tr', 'p': still([0, 0]), 'a': still([0, 0]), 's': still([100, 100]),
             'r': still(0), 'o': still(100)}]}]

    def ellipse(d):
        return {'ty': 'el', 'nm': 'e', 'p': still([0, 0]), 's': still([d, d])}

    def path(v, i, o):
        return {'ty': 'sh', 'nm': 'p', 'ks': still({'c': True, 'v': v, 'i': i, 'o': o})}

    def dream(r):
        c = r * .75
        v = [[0, -r], [r, 0], [0, r], [-r, 0]]
        return path(v, [[-0.0, c], [-c, 0], [0, -c], [c, 0]], [[0, c], [-c, 0], [0, -c], [c, 0]])

    bubble = path([[0, -92], [100, 0], [0, 92], [-38, 86], [-79, 103], [-76, 60], [-100, 0]],
                  [[-58, 0], [0, -53], [58, 0], [12, 4], [5, 2], [-9, 3], [0, 23]],
                  [[58, 0], [0, 53], [-14, 0], [0, 0], [-5, 2], [-15, -16], [0, -53]])

    def bob(x, y, t):
        return kf((0, [x, y, 0]), (t, [x, y, 0]), (t + 14, [x, y - 14, 0]), (t + 28, [x, y, 0]), (150, [x, y, 0]))
    twinkle = kf((0, [0, 0, 100]), (40, [100, 100, 100]), (95, [100, 100, 100]), (130, [0, 0, 100]), (150, [0, 0, 100]))
    layers = [
        layer(1, 'star', group(dream(30), '#FFFFFF'), bob(194, 150, 46),
              rot=kf((0, [0]), (46, [0]), (90, [90]), (150, [90]))),
        layer(2, 'dot2', group(ellipse(24), '#FFFFFF'), bob(146, 152, 34)),
        layer(3, 'dot1', group(ellipse(24), '#FFFFFF'), bob(108, 152, 22)),
        layer(4, 'bubble', group(bubble, O1), still([150, 150, 0]),
              kf((0, [96, 96, 100]), (75, [100, 100, 100]), (150, [96, 96, 100]))),
        layer(5, 'spark1', group(dream(16), O2), still([262, 58, 0]), twinkle),
        layer(6, 'spark2', group(dream(11), O2), still([34, 84, 0]),
              kf((0, [100, 100, 100]), (50, [0, 0, 100]), (110, [100, 100, 100]), (150, [100, 100, 100]))),
        layer(7, 'halo', group(ellipse(280), LIGHT), still([150, 150, 0]),
              kf((0, [92, 92, 100]), (75, [100, 100, 100]), (150, [92, 92, 100]))),
    ]
    write('assets/animations/empty_state.json', json.dumps(
        {'v': '5.7.4', 'fr': 60, 'ip': 0, 'op': 150, 'w': 300, 'h': 300, 'nm': 'Sapna empty state',
         'ddd': 0, 'assets': [], 'layers': layers}, separators=(',', ':')))


if __name__ == '__main__':
    logos()
    avatars()
    scenes()
    onboarding()
    lottie()
    print('Brand assets generated.')
