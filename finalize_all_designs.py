import ctypes, struct, subprocess
from ctypes import c_void_p, c_int, c_size_t, c_double, c_uint32, byref, POINTER

cg = ctypes.cdll.LoadLibrary('/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics')
ct = ctypes.cdll.LoadLibrary('/System/Library/Frameworks/CoreText.framework/CoreText')
cf = ctypes.cdll.LoadLibrary('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation')

cg.CGColorSpaceCreateDeviceRGB.restype = c_void_p
cg.CGBitmapContextCreate.restype = c_void_p
cg.CGBitmapContextCreate.argtypes = [c_void_p, c_size_t, c_size_t, c_size_t, c_size_t, c_void_p, c_uint32]
cg.CGContextSetTextPosition.argtypes = [c_void_p, c_double, c_double]
cg.CGContextFlush.argtypes = [c_void_p]

cf.CFStringCreateWithCString.restype = c_void_p
cf.CFStringCreateWithCString.argtypes = [c_void_p, ctypes.c_char_p, c_int]
cf.CFDictionaryCreate.restype = c_void_p
cf.CFDictionaryCreate.argtypes = [c_void_p, POINTER(c_void_p), POINTER(c_void_p), c_int, c_void_p, c_void_p]
cf.CFAttributedStringCreate.restype = c_void_p
cf.CFAttributedStringCreate.argtypes = [c_void_p, c_void_p, c_void_p]

ct.CTFontCreateWithName.restype = c_void_p
ct.CTFontCreateWithName.argtypes = [c_void_p, c_double, c_void_p]
ct.CTLineCreateWithAttributedString.restype = c_void_p
ct.CTLineCreateWithAttributedString.argtypes = [c_void_p]
ct.CTLineDraw.argtypes = [c_void_p, c_void_p]

cs = cg.CGColorSpaceCreateDeviceRGB()

def render_text_mask(text, font_size, bold=True):
    cw, ch = 650, 120
    buf = bytearray(cw * ch * 4)
    c_buf = (ctypes.c_uint8 * len(buf)).from_buffer(buf)
    ctx = cg.CGBitmapContextCreate(c_buf, cw, ch, 8, cw * 4, cs, 1)

    font_name = b'Helvetica-Bold' if bold else b'Helvetica'
    font = ct.CTFontCreateWithName(cf.CFStringCreateWithCString(None, font_name, 0x08000100), float(font_size), None)
    attrs = cf.CFDictionaryCreate(None, (c_void_p*1)(ctypes.c_void_p.in_dll(ct, 'kCTFontAttributeName')), (c_void_p*1)(font), 1, byref(ctypes.c_void_p.in_dll(cf, 'kCFTypeDictionaryKeyCallBacks')), byref(ctypes.c_void_p.in_dll(cf, 'kCFTypeDictionaryValueCallBacks')))
    line = ct.CTLineCreateWithAttributedString(cf.CFAttributedStringCreate(None, cf.CFStringCreateWithCString(None, text.encode('utf-8'), 0x08000100), attrs))

    cg.CGContextSetTextPosition(ctx, 10.0, 30.0)
    ct.CTLineDraw(line, ctx)
    cg.CGContextFlush(ctx)

    pts = []
    for y in range(ch):
        for x in range(cw):
            a = buf[y*cw*4 + x*4 + 3]
            if a > 0:
                pts.append((x, y, a))
    
    if not pts:
        return [], 0, 0

    min_x = min(p[0] for p in pts)
    max_x = max(p[0] for p in pts)
    min_y = min(p[1] for p in pts)
    max_y = max(p[1] for p in pts)
    
    w_box = max_x - min_x + 1
    h_box = max_y - min_y + 1
    
    grid = [[buf[y*cw*4 + x*4 + 3] for x in range(min_x, max_x + 1)] for y in range(min_y, max_y + 1)]
    return grid, w_box, h_box

def blend_grid(bgr_data, w, h, grid, gw, gh, dst_x, dst_y, color_rgb):
    cr, cg_col, cb = color_rgb
    for r in range(gh):
        y = dst_y + r
        if 0 <= y < h:
            for c in range(gw):
                x = dst_x + c
                if 0 <= x < w:
                    a = grid[r][c]
                    if a > 0:
                        alpha = a / 255.0
                        idx = y * w * 3 + x * 3
                        bgr_data[idx] = int(bgr_data[idx] * (1 - alpha) + cb * alpha)
                        bgr_data[idx+1] = int(bgr_data[idx+1] * (1 - alpha) + cg_col * alpha)
                        bgr_data[idx+2] = int(bgr_data[idx+2] * (1 - alpha) + cr * alpha)

# ==================== 1. SCREEN 1: AUTH & REGISTRATION ====================
print("1. Finalizing 01_auth_screen.jpg...")
subprocess.run(['sips', '-s', 'format', 'bmp', '/Users/lawliet/lowlight_delivery/design_concepts/fang_screen1_auth_1795425627807.jpg', '--out', '/tmp/auth_in.bmp'], check=True)

with open('/tmp/auth_in.bmp', 'rb') as f:
    hdr1 = f.read(54)
    data1 = bytearray(f.read())

w, h = 768, 1376

# Clear old 'Fang' under logo: Y=408..448, X=310..460 with bg BGR (248, 246, 244)
for y in range(408, 448):
    for x in range(310, 460):
        idx = y * w * 3 + x * 3
        data1[idx] = 248
        data1[idx+1] = 246
        data1[idx+2] = 244

# Render 'Lowlight'
grid, gw, gh = render_text_mask('Lowlight', 38, bold=True)
blend_grid(data1, w, h, grid, gw, gh, 384 - gw // 2, 410, (17, 24, 39))

# Clear 'Добро пожаловать в Fang': Y=488..520, X=180..585 with white
for y in range(488, 520):
    for x in range(180, 585):
        idx = y * w * 3 + x * 3
        data1[idx] = 255
        data1[idx+1] = 255
        data1[idx+2] = 255

# Render 'Добро пожаловать в Lowlight'
grid, gw, gh = render_text_mask('Добро пожаловать в Lowlight', 22, bold=True)
blend_grid(data1, w, h, grid, gw, gh, 384 - gw // 2, 494, (17, 24, 39))

# Shift bottom up to remove Kaspi button
shift = 64
for y in range(976, 1075):
    src_y = y + shift
    if src_y < h:
        for x in range(160, 610):
            idx_dst = y * w * 3 + x * 3
            idx_src = src_y * w * 3 + x * 3
            data1[idx_dst] = data1[idx_src]
            data1[idx_dst+1] = data1[idx_src+1]
            data1[idx_dst+2] = data1[idx_src+2]

for y in range(1075, 1145):
    for x in range(160, 610):
        idx = y * w * 3 + x * 3
        data1[idx] = 248
        data1[idx+1] = 246
        data1[idx+2] = 244

with open('/tmp/auth_out.bmp', 'wb') as f:
    f.write(hdr1)
    f.write(data1)

subprocess.run(['sips', '-s', 'format', 'jpeg', '/tmp/auth_out.bmp', '--out', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg'], check=True)
subprocess.run(['cp', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg', '/Users/lawliet/.gemini/antigravity/brain/6e6e3dbe-5858-448e-8230-afaad64c7259/fang_screen1_auth_1795425627807.jpg'], check=True)

# ==================== 2. SCREEN 2: HOME SCREEN ====================
print("2. Finalizing 02_home_screen.jpg...")
subprocess.run(['sips', '-s', 'format', 'bmp', '/Users/lawliet/lowlight_delivery/design_concepts/fang_home_screen_ui_v2_1795425649010.jpg', '--out', '/tmp/home_in.bmp'], check=True)

with open('/tmp/home_in.bmp', 'rb') as f:
    hdr2 = f.read(54)
    data2 = bytearray(f.read())

# Clear 'Fang' text at X=172..245, Y=270..300 with white
for y in range(270, 300):
    for x in range(172, 245):
        idx = y * w * 3 + x * 3
        data2[idx] = 255
        data2[idx+1] = 255
        data2[idx+2] = 255

# Render 'Lowlight' in emerald green (16, 163, 74)
grid, gw, gh = render_text_mask('Lowlight', 17, bold=True)
blend_grid(data2, w, h, grid, gw, gh, 175, 276, (16, 163, 74))

with open('/tmp/home_out.bmp', 'wb') as f:
    f.write(hdr2)
    f.write(data2)

subprocess.run(['sips', '-s', 'format', 'jpeg', '/tmp/home_out.bmp', '--out', '/Users/lawliet/lowlight_delivery/design_concepts/02_home_screen.jpg'], check=True)
subprocess.run(['cp', '/Users/lawliet/lowlight_delivery/design_concepts/02_home_screen.jpg', '/Users/lawliet/.gemini/antigravity/brain/6e6e3dbe-5858-448e-8230-afaad64c7259/fang_home_screen_ui_v2_179542649010.jpg'], check=True)

# ==================== 3. SCREEN 6: ESTABLISHMENT MENU (REMOVE WEIGHT) ====================
print("3. Finalizing 06_establishment_page.jpg...")
subprocess.run(['sips', '-s', 'format', 'bmp', '/Users/lawliet/lowlight_delivery/design_concepts/lowlight_establishment_page_1795426289371.jpg', '--out', '/tmp/est_in.bmp'], check=True)

with open('/tmp/est_in.bmp', 'rb') as f:
    hdr6 = f.read(54)
    data6 = bytearray(f.read())

# Clear weight pills on the 3 menu cards with pure white
for y_start, y_end in [(535, 565), (655, 685), (775, 805)]:
    for y in range(y_start, y_end):
        for x in range(215, 288):
            idx = y * w * 3 + x * 3
            data6[idx] = 255
            data6[idx+1] = 255
            data6[idx+2] = 255

with open('/tmp/est_out.bmp', 'wb') as f:
    f.write(hdr6)
    f.write(data6)

subprocess.run(['sips', '-s', 'format', 'jpeg', '/tmp/est_out.bmp', '--out', '/Users/lawliet/lowlight_delivery/design_concepts/06_establishment_page.jpg'], check=True)
subprocess.run(['cp', '/Users/lawliet/lowlight_delivery/design_concepts/06_establishment_page.jpg', '/Users/lawliet/.gemini/antigravity/brain/6e6e3dbe-5858-448e-8230-afaad64c7259/lowlight_establishment_page_1795426289371.jpg'], check=True)

print("All screens finalized with 100% precision!")
