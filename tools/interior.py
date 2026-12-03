# выполняется внутри build_ducato.py (exec): доступны w, parts, body_part, np и всё из vanlib
import io
from PIL import Image, ImageDraw, ImageFont

X = np.array([1.0, 0, 0]); Y = np.array([0, 1.0, 0]); Z = np.array([0, 0, 1.0])


def addbox(P, mat, c, s, rot=None):
    P.add(mat, box_tris(c, s, rot_matrix(*rot) if rot else None))


def addcyl(P, mat, p0, p1, r0, r1=None, seg=14, caps=True):
    P.add(mat, cyl_tris(p0, p1, r0, r0 if r1 is None else r1, seg, caps))


def prof(P, mat, poly_zy, x0, x1):
    """профиль в плоскости (z,y), выдавленный по X от x0 до x1"""
    P.add(mat, prism_tris(poly_zy, x1 - x0, np.array([(x0 + x1) * 0.5, 0, 0]), Z, Y, X))


def sweep(P, mat, pts_zy, x0, x1):
    """лента вдоль ломаной (z,y) от x0 до x1, нормаль — вверх/наружу"""
    for a, b2 in zip(pts_zy[:-1], pts_zy[1:]):
        dz, dy = b2[0] - a[0], b2[1] - a[1]
        n = _norm(np.array([0.0, dz, -dy]))     # перпендикуляр к отрезку в плоскости (y,z): (0, dz, -dy) смотрит вверх при dz>0
        if n[1] < 0:
            n = -n
        p00 = np.array([x0, a[1], a[0]]); p10 = np.array([x1, a[1], a[0]])
        p11 = np.array([x1, b2[1], b2[0]]); p01 = np.array([x0, b2[1], b2[0]])
        t = quad_tris(p00, p10, p11, p01, n)
        gn = np.cross(t[0][1, :3] - t[0][0, :3], t[0][2, :3] - t[0][0, :3])
        if np.dot(gn, n) < 0:
            t = t[:, [0, 2, 1], :]
        P.add(mat, t)


B = body_part      # неподвижная часть

# ============================================================ ПОЛ, АРКИ, ПЕРЕГОРОДКА
addbox(B, 'Int_Floor', (0, 0.54, -0.78), (1.88, 0.04, 1.40))
for sx in (-1, 1):
    addbox(B, 'Int_Trim', (sx * 0.79, 0.70, -1.25), (0.30, 0.36, 0.46))        # колёсные арки в кабине
addbox(B, 'Int_Floor', (0, 0.66, -0.62), (0.22, 0.24, 0.52))                    # тоннель между сиденьями
addbox(B, 'Int_Trim', (0, 1.21, -0.085), (1.86, 1.36, 0.03))                    # перегородка за сиденьями

# пороги и стойки проёмов (видны при открытых дверях)
for sx in (-1, 1):
    addbox(B, 'Int_Metal', (sx * 0.955, 0.535, -0.745), (0.11, 0.03, 1.02))
    addbox(B, 'Int_Trim', (sx * 0.935, 0.95, -1.265), (0.08, 0.80, 0.05))        # передняя стойка (А), низ
    addbox(B, 'Int_Trim', (sx * 0.935, 0.95, -0.225), (0.08, 0.80, 0.045))        # средняя стойка (В), низ
addbox(B, 'Int_Metal', (0.955, 0.605, 0.44), (0.11, 0.03, 1.30))               # порог сдвижной двери

# потолок
addbox(B, 'Int_Roof', (0, 1.862, -0.47), (1.58, 0.014, 0.84))
addbox(B, 'Int_Display', (0, 1.852, -0.30), (0.16, 0.012, 0.09))                 # плафон
# зеркало заднего вида
addcyl(B, 'Int_Black', (0.0, 1.86, -0.93), (0.0, 1.76, -0.99), 0.008, seg=8)
addbox(B, 'Int_Black', (0.0, 1.745, -0.99), (0.20, 0.055, 0.02))

# ============================================================ ТОРПЕДО (как на фото)
DX = 0.93
# основной корпус: профиль (z, y), тянется на всю ширину кабины
prof(B, 'Int_Dash', [(-1.44, 1.17), (-1.10, 1.17), (-1.10, 1.385), (-1.15, 1.41), (-1.30, 1.425), (-1.44, 1.27)], -DX, DX)
# тёмная верхняя накладка
sweep(B, 'Int_DashTop', [(-1.44, 1.272), (-1.30, 1.427), (-1.15, 1.412), (-1.099, 1.386)], -DX, DX)
# низ торпедо (колени): тёмный щиток
prof(B, 'Int_Floor', [(-1.46, 0.56), (-1.20, 0.56), (-1.20, 1.17), (-1.46, 1.17)], -DX, DX)
for sx in (-1, 1):
    addbox(B, 'Int_Dash', (sx * (DX + 0.02), 1.08, -1.28), (0.04, 1.0, 0.36))      # боковые торцы

FZ = -1.10     # лицевая плоскость торпедо
# приборная панель: выступающий козырёк
addbox(B, 'Int_Dash', (-0.43, 1.295, FZ + 0.030), (0.40, 0.205, 0.060))
addbox(B, 'Int_DashTop', (-0.43, 1.405, FZ + 0.055), (0.42, 0.018, 0.115))     # козырёк-«бровь»
CZ = FZ + 0.0605
for (cx, cy, sx, sy) in [(-0.43, 1.383, 0.36, 0.012), (-0.43, 1.207, 0.36, 0.012), (-0.608, 1.295, 0.012, 0.18), (-0.252, 1.295, 0.012, 0.18)]:
    addbox(B, 'Int_Black', (cx, cy, CZ), (sx, sy, 0.004))                         # рамка приборки
# стекло приборки с текстурой — добавляется ниже (Int_Cluster)

# левая панель выключателей и дефлектор
addbox(B, 'Int_Black', (-0.795, 1.255, FZ + 0.008), (0.20, 0.11, 0.016))
for i in range(3):
    addbox(B, 'Int_Metal', (-0.86 + i * 0.065, 1.255, FZ + 0.022), (0.022, 0.03, 0.012))
addbox(B, 'Int_Black', (-0.83, 1.345, FZ + 0.006), (0.14, 0.055, 0.012))
for i in range(4):
    addbox(B, 'Int_Dash', (-0.83, 1.325 + i * 0.015, FZ + 0.013), (0.13, 0.004, 0.006))
# радио / отсек
addbox(B, 'Int_Black', (-0.12, 1.375, FZ + 0.006), (0.19, 0.075, 0.012))
addbox(B, 'Int_Display', (-0.15, 1.395, FZ + 0.0135), (0.075, 0.018, 0.003))
for kx in (-0.195, -0.045):
    addcyl(B, 'Int_Metal', (kx, 1.36, FZ + 0.012), (kx, 1.36, FZ + 0.035), 0.012, seg=12)
for i in range(5):
    addbox(B, 'Int_Metal', (-0.15 + i * 0.026, 1.352, FZ + 0.0135), (0.016, 0.01, 0.003))
# квадратная панелька справа от радио
addbox(B, 'Int_DashTop', (0.05, 1.375, FZ + 0.005), (0.095, 0.075, 0.010))
addbox(B, 'Int_Display', (0.05, 1.39, FZ + 0.011), (0.04, 0.016, 0.003))
# два дефлектора по центру
for vx in (0.055, 0.165):
    addbox(B, 'Int_Black', (vx, 1.275, FZ + 0.008), (0.095, 0.085, 0.016))
    for i in range(6):
        addbox(B, 'Int_Dash', (vx, 1.24 + i * 0.014, FZ + 0.0175), (0.085, 0.006, 0.006))
# блок под дефлекторами: три круглых переключателя, прикуриватель и пепельница (как на фото)
addbox(B, 'Int_Black', (0.115, 1.205, FZ + 0.006), (0.215, 0.052, 0.012))
for kx in (0.035, 0.085):
    addcyl(B, 'Int_Metal', (kx, 1.205, FZ + 0.012), (kx, 1.205, FZ + 0.032), 0.012, seg=12)
addcyl(B, 'Int_Metal', (0.138, 1.205, FZ + 0.012), (0.138, 1.205, FZ + 0.02), 0.014, seg=14)
addbox(B, 'Int_Dash', (0.187, 1.205, FZ + 0.012), (0.036, 0.034, 0.008))
# щели обогрева лобового на верхней накладке
for sx, rz in ((0.30, 18), (0.51, 18), (-0.62, 18), (-0.80, 18)):
    addbox(B, 'Int_Black', (sx, 1.418, -1.215), (0.10, 0.003, 0.012), rot=(0, rz, 0))
# бардачок
addbox(B, 'Int_Dash', (0.485, 1.25, FZ + 0.007), (0.48, 0.15, 0.014))
addbox(B, 'Int_Black', (0.485, 1.325, FZ + 0.012), (0.48, 0.004, 0.004))
addbox(B, 'Int_Black', (0.485, 1.175, FZ + 0.012), (0.48, 0.004, 0.004))
addbox(B, 'Int_Black', (0.46, 1.275, FZ + 0.016), (0.075, 0.022, 0.012))         # ручка
# правый дефлектор
addbox(B, 'Int_Black', (0.83, 1.28, FZ + 0.008), (0.14, 0.085, 0.016))
for i in range(6):
    addbox(B, 'Int_Dash', (0.83, 1.245 + i * 0.014, FZ + 0.0175), (0.13, 0.006, 0.006))
# рычаг КПП на торпедо (как у Ducato первого поколения)
addcyl(B, 'Int_Black', (-0.085, 1.075, -1.215), (-0.085, 1.115, -1.17), 0.045, 0.022, seg=12)
addcyl(B, 'Int_Metal', (-0.085, 1.10, -1.19), (-0.085, 1.17, -0.93), 0.0085, seg=8)
addcyl(B, 'Int_Black', (-0.085, 1.17, -0.93), (-0.085, 1.185, -0.865), 0.021, 0.019, seg=12)
# педали
for px, w_, nm in ((-0.66, 0.065, 'c'), (-0.53, 0.095, 'b'), (-0.30, 0.075, 'g')):
    addcyl(B, 'Int_Metal', (px, 1.05, -1.22), (px, 0.78, -1.17), 0.008, seg=6)
    addbox(B, 'Int_Black', (px, 0.77, -1.165), (w_, 0.10, 0.018), rot=(-14, 0, 0))
addbox(B, 'Int_Black', (-0.86, 0.60, -1.12), (0.18, 0.04, 0.22), rot=(-12, 0, 0))   # подставка для левой ноги

# ============================================================ РУЛЕВАЯ КОЛОНКА
STEER_POS = np.array(j['nodes'][5]['translation'], dtype=float)
NAX = np.array([0.00552788, 0.24536731, 0.96941443]); NAX /= np.linalg.norm(NAX)
E1 = _norm(X - np.dot(X, NAX) * NAX)
E2 = np.cross(NAX, E1)
addcyl(B, 'Int_Black', STEER_POS - NAX * 0.03, STEER_POS - NAX * 0.30, 0.040, 0.046, seg=16)
addbox(B, 'Int_Black', STEER_POS - NAX * 0.30 + np.array([0, -0.06, 0.01]), (0.22, 0.09, 0.09))
COL = STEER_POS - NAX * 0.13 + E2 * (-0.02)
for sg in (-1, 1):
    addcyl(B, 'Int_Black', COL, COL + E1 * sg * 0.085 + NAX * 0.015, 0.011, seg=10)
    addcyl(B, 'Int_Black', COL + E1 * sg * 0.085 + NAX * 0.015, COL + E1 * sg * 0.17 + NAX * 0.045 + E2 * 0.012, 0.0075, 0.0095, seg=10)
    addcyl(B, 'Int_Metal', COL + E1 * sg * 0.17 + NAX * 0.045 + E2 * 0.012, COL + E1 * sg * 0.172 + NAX * 0.046 + E2 * 0.012, 0.012, seg=10)
addbox(B, 'Int_Black', COL + NAX * -0.01, (0.20, 0.085, 0.09), rot=(14, 0, 0))                 # кожух колонки

# ============================================================ РУЛЬ (V-образный, двухспицевый)
steer_part = Part()
SP = steer_part
RIM_R = 0.222
SP.add('Int_Wheel', torus_tris(np.zeros(3), E1, E2, RIM_R, 0.0125, 48, 10))
HUB = 0.022          # смещение ступицы к водителю


def sp_origin(a, b, n):
    return E1 * a + E2 * b + NAX * n


for sgn in (-1, 1):
    ang = np.radians(36.0)
    d = np.array([sgn * np.cos(ang), -np.sin(ang)])
    p = np.array([-d[1], d[0]])
    s0, s1 = 0.06, RIM_R - 0.006
    h0, h1 = 0.040, 0.030
    poly = [d * s0 + p * h0, d * s1 + p * h1, d * s1 - p * h1, d * s0 - p * h0]
    u_, v_ = poly[1] - poly[0], poly[2] - poly[1]
    if u_[0] * v_[1] - u_[1] * v_[0] < 0:
        poly = poly[::-1]
    # спица: прямая пластина, слегка вынесенная к водителю у ступицы
    SP.add('Int_Wheel', prism_tris(poly, 0.017, NAX * 0.012, E1, E2, NAX))
    # утолщение у обода
    SP.add('Int_Wheel', box_tris(sp_origin(d[0] * (RIM_R - 0.03), d[1] * (RIM_R - 0.03), 0.004), (0.05, 0.05, 0.022),
                                 basis_from(E1, E2, NAX)))
# ступица: широкая ромбовидная накладка, из неё выходят спицы (как на фото)
hubR = basis_from(E1, E2, NAX)
diamond = [np.array(p) for p in [(-0.105, 0.012), (0.0, 0.066), (0.105, 0.012), (0.045, -0.052), (-0.045, -0.052)]]
SP.add('Int_Wheel', prism_tris(diamond, 0.030, NAX * HUB, E1, E2, NAX))
SP.add('Int_Hub', prism_tris([np.array(p) for p in [(-0.085, 0.012), (0.0, 0.052), (0.085, 0.012), (0.036, -0.040), (-0.036, -0.040)]], 0.006, NAX * (HUB + 0.017), E1, E2, NAX))
SP.add('Int_Metal', box_tris(sp_origin(0, 0.006, HUB + 0.0215), (0.05, 0.022, 0.002), hubR))      # логотип

# ============================================================ ПРИБОРНАЯ ПАНЕЛЬ: текстура и стрелка
TW, TH = 680, 320
img = Image.new('RGB', (TW, TH), (10, 10, 12))
dr = ImageDraw.Draw(img)
try:
    fB = ImageFont.truetype('' + HERE + '/../fonts/PTSans-Bold.ttf', 22)
    fS = ImageFont.truetype('' + HERE + '/../fonts/PTSans-Bold.ttf', 15)
    fM = ImageFont.truetype('' + HERE + '/../fonts/PTSans-Bold.ttf', 18)
except Exception:
    fB = fS = fM = ImageFont.load_default()
WARM = (255, 214, 150)
cx0, cy0, Rr = 150, 160, 132
dr.ellipse([cx0 - Rr, cy0 - Rr, cx0 + Rr, cy0 + Rr], fill=(14, 14, 16), outline=(70, 70, 74), width=4)
for kmh in range(0, 161, 10):
    th = np.radians(-120 + 240 * kmh / 160.0)
    s, c = np.sin(th), -np.cos(th)
    major = kmh % 20 == 0
    r_out, r_in = Rr - 10, Rr - (30 if major else 20)
    dr.line([cx0 + s * r_in, cy0 + c * r_in, cx0 + s * r_out, cy0 + c * r_out], fill=WARM if major else (170, 150, 110), width=4 if major else 2)
    if major:
        txt = str(kmh)
        tb = dr.textbbox((0, 0), txt, font=fB)
        rr = Rr - 52
        dr.text((cx0 + s * rr - (tb[2] - tb[0]) / 2, cy0 + c * rr - (tb[3] - tb[1]) / 2 - 3), txt, font=fB, fill=WARM)
dr.text((cx0 - 24, cy0 + 40), 'км/ч', font=fM, fill=(200, 180, 140))
dr.rectangle([cx0 - 44, cy0 + 70, cx0 + 44, cy0 + 96], fill=(4, 4, 4), outline=(80, 80, 84), width=2)
dr.text((cx0 - 38, cy0 + 72), '084 213', font=fM, fill=(235, 235, 225))
# малые шкалы: топливо и температура
def small_dial(cx, cy, label, lo, hi, red_hi):
    r = 56
    dr.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(14, 14, 16), outline=(70, 70, 74), width=3)
    for i in range(0, 6):
        th = np.radians(-70 + 140 * i / 5.0)
        s, c = np.sin(th), -np.cos(th)
        col = (230, 60, 50) if (red_hi and i == 5) or ((not red_hi) and i == 0) else WARM
        dr.line([cx + s * (r - 17), cy + c * (r - 17), cx + s * (r - 7), cy + c * (r - 7)], fill=col, width=3)
    dr.text((cx - 18 if len(label) > 2 else cx - 14, cy + 6), label, font=fS, fill=(200, 180, 140))
    dr.text((cx - 36, cy - 8), lo, font=fS, fill=WARM)
    dr.text((cx + 22, cy - 8), hi, font=fS, fill=WARM)
    th = np.radians(-70 + 140 * 0.62)
    dr.line([cx, cy, cx + np.sin(th) * (r - 12), cy - np.cos(th) * (r - 12)], fill=(255, 120, 40), width=3)
    dr.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=(40, 40, 44))
small_dial(332, 84, 'E  F', 'E', 'F', False)
small_dial(332, 236, '°C', 'C', 'H', True)
# контрольные лампы 4x2
icons = [((230, 40, 30), 'bat'), ((230, 40, 30), 'oil'), ((230, 40, 30), 'brk'), ((60, 130, 255), 'beam'),
         ((60, 220, 80), 'tl'), ((60, 220, 80), 'tr'), ((255, 170, 30), 'glow'), ((255, 170, 30), 'fuel')]
gx0, gy0, cell, gap = 428, 74, 52, 6
for k, (col, kind) in enumerate(icons):
    ci, ri = k % 4, k // 4
    x0 = gx0 + ci * (cell + gap)
    y0 = gy0 + ri * (cell + gap + 22) + 10
    dr.rounded_rectangle([x0, y0, x0 + cell, y0 + cell], 6, fill=(22, 22, 26), outline=(60, 60, 64), width=2)
    mx, my = x0 + cell / 2, y0 + cell / 2
    dim = tuple(int(c * 0.85) for c in col)
    if kind == 'bat':
        dr.rectangle([mx - 14, my - 8, mx + 14, my + 10], outline=dim, width=3); dr.rectangle([mx - 9, my - 13, mx - 4, my - 8], fill=dim); dr.rectangle([mx + 4, my - 13, mx + 9, my - 8], fill=dim)
    elif kind == 'oil':
        dr.ellipse([mx - 13, my - 3, mx + 7, my + 11], outline=dim, width=3); dr.line([mx - 14, my - 6, mx + 14, my - 12], fill=dim, width=3); dr.ellipse([mx + 9, my + 4, mx + 15, my + 12], fill=dim)
    elif kind == 'brk':
        dr.ellipse([mx - 15, my - 15, mx + 15, my + 15], outline=dim, width=3); dr.rectangle([mx - 2, my - 8, mx + 2, my + 3], fill=dim); dr.rectangle([mx - 2, my + 6, mx + 2, my + 10], fill=dim)
    elif kind == 'beam':
        for t in range(4):
            dr.line([mx - 6, my - 12 + t * 8, mx + 16, my - 14 + t * 9], fill=dim, width=3)
        dr.pieslice([mx - 18, my - 14, mx - 2, my + 14], 90, 270, fill=dim)
    elif kind == 'tl':
        dr.polygon([(mx - 16, my), (mx, my - 14), (mx, my - 6), (mx + 14, my - 6), (mx + 14, my + 6), (mx, my + 6), (mx, my + 14)], fill=dim)
    elif kind == 'tr':
        dr.polygon([(mx + 16, my), (mx, my - 14), (mx, my - 6), (mx - 14, my - 6), (mx - 14, my + 6), (mx, my + 6), (mx, my + 14)], fill=dim)
    elif kind == 'glow':
        for t in range(4):
            dr.arc([mx - 16 + t * 2, my - 14, mx - 8 + t * 8, my + 14], 0, 360, fill=dim, width=3)
    elif kind == 'fuel':
        dr.rectangle([mx - 10, my - 14, mx + 6, my + 14], outline=dim, width=3); dr.rectangle([mx - 6, my - 10, mx + 2, my - 3], fill=dim); dr.line([mx + 6, my - 8, mx + 14, my - 2, mx + 14, my + 10], fill=dim, width=3)
dr.text((gx0, gy0 - 14), 'FIAT DUCATO', font=fS, fill=(150, 140, 120))
buf = io.BytesIO(); img.save(buf, 'PNG')
tex_i = w.add_image(buf.getvalue(), 'cluster')
w.j['materials'].append(pbr('Int_Cluster', (1, 1, 1), 0.3, tex=tex_i, etex=tex_i))
w.matidx['Int_Cluster'] = len(w.j['materials']) - 1
cl_x0, cl_x1, cl_y0, cl_y1 = -0.60, -0.26, 1.215, 1.375
B.add('Int_Cluster', quad_tris(np.array([cl_x0, cl_y0, CZ + 0.0015]), np.array([cl_x1, cl_y0, CZ + 0.0015]),
                               np.array([cl_x1, cl_y1, CZ + 0.0015]), np.array([cl_x0, cl_y1, CZ + 0.0015]), Z))
NEEDLE_POS = np.array([cl_x0 + cx0 / 2000.0, cl_y1 - cy0 / 2000.0, CZ + 0.004])
needle_part = Part()
addbox(needle_part, 'Int_Needle', (0, 0.027, 0), (0.0055, 0.058, 0.002))
addbox(needle_part, 'Int_Needle', (0, -0.009, 0), (0.0055, 0.018, 0.002))
addcyl(needle_part, 'Int_Black', (0, 0, -0.001), (0, 0, 0.004), 0.0085, seg=12)


def make_needle(wr):
    mi = wr.add_mesh('Needle_speed_mesh', needle_part.soup())
    wr.add_node({'name': 'Needle_speed', 'mesh': mi, 'translation': NEEDLE_POS.tolist()})


extra_nodes = [make_needle]

# ============================================================ МАГНИТОЛА (1 DIN, синий дисплей, ручка слева)
RW, RH = 760, 200
rimg = Image.new('RGB', (RW, RH), (8, 8, 10))
rem = Image.new('RGB', (RW, RH), (0, 0, 0))
rd, re_ = ImageDraw.Draw(rimg), ImageDraw.Draw(rem)
try:
    fL = ImageFont.truetype(HERE + '/../fonts/PTSans-Bold.ttf', 78)
    fs = ImageFont.truetype(HERE + '/../fonts/PTSans-Bold.ttf', 17)
    fb = ImageFont.truetype(HERE + '/../fonts/PTSans-Bold.ttf', 22)
except Exception:
    fL = fs = fb = ImageFont.load_default()
rd.rounded_rectangle([2, 2, RW - 3, RH - 3], 14, outline=(40, 40, 46), width=3)
BLUE, BLUE_D = (70, 205, 255), (10, 70, 110)
rd.rounded_rectangle([175, 38, 480, 150], 8, fill=(8, 60, 100), outline=(30, 30, 36), width=4)
re_.rounded_rectangle([175, 38, 480, 150], 8, fill=(8, 70, 115))
for D, col in ((rd, BLUE), (re_, BLUE)):
    D.text((190, 40), 'FM 98.0', font=fL, fill=col)
    D.text((190, 124), 'MP3  ST  CH 1', font=fs, fill=col)
rd.text((190, 12), 'MP3/CD/USB/AUX PLAYBACK', font=fs, fill=(170, 170, 175))
rd.text((395, 12), 'BOSS', font=fb, fill=(190, 190, 195))
rd.text((60, 160), '637UA', font=fb, fill=(200, 200, 205))
for k in range(6):
    cx, cy = 505 + (k % 3) * 70, 55 + (k // 3) * 52
    rd.rounded_rectangle([cx, cy, cx + 60, cy + 40], 8, fill=(26, 26, 32), outline=(70, 70, 78), width=2)
    rd.text((cx + 22, cy + 8), str(k + 1), font=fb, fill=(215, 215, 220))
    re_.text((cx + 22, cy + 8), str(k + 1), font=fb, fill=(30, 110, 160))
rd.rounded_rectangle([515, 160, 590, 184], 4, fill=(2, 2, 3), outline=(90, 90, 96), width=2)    # USB
rd.ellipse([620, 160, 644, 184], fill=(2, 2, 3), outline=(90, 90, 96), width=2)                  # AUX
rd.rounded_rectangle([660, 60, 730, 100], 8, fill=(26, 26, 32), outline=(70, 70, 78), width=2)
rd.text((675, 68), 'BAND', font=fs, fill=(215, 215, 220))
rd.rounded_rectangle([660, 110, 730, 150], 8, fill=(26, 26, 32), outline=(70, 70, 78), width=2)
rd.text((678, 118), 'MODE', font=fs, fill=(215, 215, 220))
rb, rb2 = io.BytesIO(), io.BytesIO()
rimg.save(rb, 'PNG'); rem.save(rb2, 'PNG')
t_base = w.add_image(rb.getvalue(), 'radio')
t_em = w.add_image(rb2.getvalue(), 'radio_em')
w.j['materials'].append(pbr('Int_Radio', (1, 1, 1), 0.35, tex=t_base, etex=t_em))
w.matidx['Int_Radio'] = len(w.j['materials']) - 1
RX0, RX1, RY0, RY1, RZ = -0.215, -0.025, 1.262, 1.312, FZ + 0.036
addbox(B, 'Int_Black', ((RX0 + RX1) / 2, (RY0 + RY1) / 2, FZ + 0.018), (RX1 - RX0, RY1 - RY0, 0.036))
B.add('Int_Radio', quad_tris(np.array([RX0, RY0, RZ + 0.0008]), np.array([RX1, RY0, RZ + 0.0008]),
                             np.array([RX1, RY1, RZ + 0.0008]), np.array([RX0, RY1, RZ + 0.0008]), Z))
addcyl(B, 'Int_Metal', (RX0 + 0.019, (RY0 + RY1) / 2 - 0.002, RZ), (RX0 + 0.019, (RY0 + RY1) / 2 - 0.002, RZ + 0.020), 0.0135, 0.0125, seg=24)
addcyl(B, 'Int_Black', (RX0 + 0.019, (RY0 + RY1) / 2 - 0.002, RZ + 0.020), (RX0 + 0.019, (RY0 + RY1) / 2 - 0.002, RZ + 0.0215), 0.0095, seg=20)
addbox(B, 'Int_Metal', (RX0 + 0.019, (RY0 + RY1) / 2 + 0.008, RZ + 0.0222), (0.0025, 0.007, 0.001))

# ============================================================ СИДЕНЬЯ
def seat(cx):
    addbox(B, 'Int_SeatDark', (cx, 0.64, -0.60), (0.32, 0.20, 0.36))
    addbox(B, 'Int_Seat', (cx, 0.86, -0.62), (0.46, 0.12, 0.50))
    for s in (-1, 1):
        addbox(B, 'Int_SeatDark', (cx + s * 0.235, 0.89, -0.62), (0.05, 0.16, 0.52))
    base = np.array([cx, 0.93, -0.40])
    up = np.array([0, np.cos(np.radians(12)), np.sin(np.radians(12))])
    addbox(B, 'Int_Seat', base + up * 0.32, (0.46, 0.64, 0.09), rot=(12, 0, 0))
    for s in (-1, 1):
        addbox(B, 'Int_SeatDark', base + up * 0.32 + np.array([s * 0.235, 0, -0.012]), (0.05, 0.62, 0.115), rot=(12, 0, 0))
    addbox(B, 'Int_SeatDark', base + up * 0.73, (0.26, 0.17, 0.075), rot=(12, 0, 0))
    addcyl(B, 'Int_Metal', base + up * 0.64 + np.array([-0.07, 0, 0]), base + up * 0.66 + np.array([-0.07, 0, 0.0]), 0.008, seg=6)


seat(-0.45)
seat(0.45)
# ручник между сиденьями
addcyl(B, 'Int_Black', (0.0, 0.76, -0.48), (0.0, 0.93, -0.80), 0.012, seg=8)
addbox(B, 'Int_Black', (0.0, 0.935, -0.805), (0.035, 0.035, 0.07))

# ============================================================ ДВЕРНЫЕ КАРТЫ
def cab_card_left():
    P = Part()
    addbox(P, 'Int_Trim', (-0.925, 0.89, -0.745), (0.04, 0.66, 0.98))              # основная карта
    addbox(P, 'Int_Black', (-0.925, 1.235, -0.745), (0.05, 0.05, 0.98))            # подоконник
    addbox(P, 'Int_Dash', (-0.865, 0.985, -0.62), (0.09, 0.05, 0.42))              # подлокотник
    addbox(P, 'Int_Black', (-0.885, 0.70, -0.85), (0.07, 0.17, 0.52))              # карман
    addbox(P, 'Int_Black', (-0.90, 1.12, -0.40), (0.05, 0.035, 0.13))              # ручка открывания
    addbox(P, 'Int_Metal', (-0.875, 1.12, -0.40), (0.012, 0.015, 0.10))
    addcyl(P, 'Int_Metal', (-0.905, 1.06, -0.92), (-0.865, 1.06, -0.92), 0.011, seg=10)   # стеклоподъёмник
    addcyl(P, 'Int_Black', (-0.865, 1.06, -0.92), (-0.865, 1.06, -0.86), 0.007, seg=8)
    addbox(P, 'Int_Black', (-0.905, 0.84, -0.38), (0.03, 0.05, 0.06))              # кнопка замка
    for i in range(4):
        addbox(P, 'Int_Metal', (-0.904, 0.78 + i * 0.022, -1.05), (0.012, 0.008, 0.10))   # динамик
    return P.soup()


def mirror_dict(sd):
    return {k: mirror_x(v) for k, v in sd.items()}


cl = cab_card_left()
parts['door_fl'].merge_soup(cl)
parts['door_fr'].merge_soup(mirror_dict(cl))
# сдвижная дверь: простая обшивка
addbox(parts['slide'], 'Int_Trim', (0.925, 0.92, 0.44), (0.04, 0.62, 1.22))
addbox(parts['slide'], 'Int_Black', (0.9, 1.15, 0.05), (0.05, 0.035, 0.13))
addbox(parts['slide'], 'Int_Metal', (0.875, 1.15, 0.05), (0.012, 0.015, 0.10))
# задние двери: обшивка и запоры
for k, sx in (('rear_l', -1), ('rear_r', 1)):
    addbox(parts[k], 'Cargo_Ply', (sx * 0.42, 0.95, 2.545), (0.80, 0.62, 0.03))
    addbox(parts[k], 'Int_Metal', (sx * 0.05, 1.0, 2.53), (0.03, 0.30, 0.03))

# ============================================================ ГРУЗОВОЙ ОТСЕК
addbox(B, 'Cargo_Ply', (0, 0.60, 1.275), (1.88, 0.04, 2.56))
for sx in (-1, 1):
    addbox(B, 'Cargo_Metal', (sx * 0.80, 0.74, 1.40), (0.30, 0.26, 1.05))
    addbox(B, 'Cargo_Metal', (sx * 0.80, 0.875, 1.40), (0.30, 0.012, 1.05))
for zc in (0.35, 0.95, 1.55, 2.15):
    addbox(B, 'Cargo_Metal', (0, 1.88, zc), (1.70, 0.03, 0.05))
addbox(B, 'Cargo_Ply', (-0.945, 0.92, 1.28), (0.02, 0.60, 2.5))                       # обшивка левой стены
addbox(B, 'Cargo_Ply', (0.945, 0.92, 1.82), (0.02, 0.60, 1.45))                       # правая — за сдвижной дверью
addbox(B, 'Cargo_Ply', (0.945, 0.92, -0.075), (0.02, 0.60, 0.12))
for yy in (0.74, 1.10):
    addbox(B, 'Cargo_Metal', (-0.935, yy, 1.28), (0.02, 0.025, 2.5))                  # рейки для крепления груза
    addbox(B, 'Cargo_Metal', (0.935, yy, 1.82), (0.02, 0.025, 1.45))

# ============================================================ МОТОРНЫЙ ОТСЕК
addbox(B, 'Eng_Plastic', (0, 0.585, -1.78), (1.72, 0.03, 0.74))                        # нижний щиток
addbox(B, 'Eng_Plastic', (0, 1.03, -1.465), (1.72, 0.30, 0.03))                        # щиток моторного отсека (у лобового)
for sx in (-1, 1):
    addbox(B, 'Eng_Plastic', (sx * 0.84, 0.88, -1.78), (0.04, 0.55, 0.70))              # брызговики
addbox(B, 'Eng_Plastic', (0, 0.80, -2.02), (0.96, 0.46, 0.05))                          # радиатор
for i in range(8):
    addbox(B, 'Cargo_Metal', (0, 0.60 + i * 0.05, -1.995), (0.94, 0.012, 0.012))
addbox(B, 'Eng_Block', (0.02, 0.78, -1.75), (0.58, 0.40, 0.40))                          # блок
addbox(B, 'Eng_Paint', (0.02, 1.0, -1.75), (0.52, 0.06, 0.30))                           # клапанная крышка
addbox(B, 'Eng_Block', (0.02, 0.97, -1.57), (0.50, 0.07, 0.10))                          # впускной коллектор
addcyl(B, 'Eng_Plastic', (-0.50, 0.62, -1.90), (-0.50, 0.98, -1.90), 0.115, seg=18)     # воздушный фильтр
addcyl(B, 'Eng_Plastic', (-0.40, 0.88, -1.84), (-0.12, 0.92, -1.68), 0.04, seg=10)      # патрубок
addbox(B, 'Eng_Plastic', (0.58, 0.72, -1.60), (0.24, 0.20, 0.18))                        # аккумулятор
addbox(B, 'Eng_Yellow', (0.58, 0.835, -1.60), (0.20, 0.03, 0.14))
addbox(B, 'Eng_Plastic', (0.60, 0.80, -1.90), (0.20, 0.22, 0.16))                        # расширительный бачок
addbox(B, 'Eng_Yellow', (0.60, 0.925, -1.90), (0.07, 0.03, 0.07))
addcyl(B, 'Eng_Plastic', (0.30, 0.70, -2.00), (0.30, 0.95, -1.80), 0.03, seg=10)         # шланг
addcyl(B, 'Eng_Plastic', (-0.15, 0.70, -2.00), (-0.20, 0.95, -1.78), 0.03, seg=10)

print('interior ok; body tris:', sum(len(v) for v in body_part.soup().values()))
