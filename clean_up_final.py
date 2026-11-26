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

# 1. Clean 01_auth_screen.jpg
subprocess.run(['sips', '-s', 'format', 'bmp', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg', '--out', '/tmp/auth_c.bmp'], check=True)
with open('/tmp/auth_c.bmp', 'rb') as f:
    hdr = f.read(54)
    data = bytearray(f.read())

w, h = 768, 1376
for y in range(444, 465):
    for x in range(350, 440):
        idx = y * w * 3 + x * 3
        data[idx] = 248
        data[idx+1] = 246
        data[idx+2] = 244

with open('/tmp/auth_c.bmp', 'wb') as f:
    f.write(hdr)
    f.write(data)

subprocess.run(['sips', '-s', 'format', 'jpeg', '/tmp/auth_c.bmp', '--out', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg'], check=True)
subprocess.run(['cp', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg', '/Users/lawliet/.gemini/antigravity/brain/6e6e3dbe-5858-448e-8230-afaad64c7259/fang_screen1_auth_1795425627807.jpg'], check=True)

# 2. Clean 06_establishment_page.jpg
subprocess.run(['sips', '-s', 'format', 'bmp', '/Users/lawliet/lowlight_delivery/design_concepts/06_establishment_page.jpg', '--out', '/tmp/est_c.bmp'], check=True)
with open('/tmp/est_c.bmp', 'rb') as f:
    hdr = f.read(54)
    data = bytearray(f.read())

# Card 1:
for y in range(482, 565):
    for x in range(212, 595):
        idx = y * w * 3 + x * 3
        data[idx] = 255
        data[idx+1] = 255
        data[idx+2] = 255

grid, gw, gh = render_text_mask('Томаты San Marzano, моцарелла fior di latte, базилик', 13, bold=False)
blend_grid(data, w, h, grid, gw, gh, 215, 488, (100, 116, 139))

grid, gw, gh = render_text_mask('2 800 ₸', 18, bold=True)
blend_grid(data, w, h, grid, gw, gh, 215, 532, (17, 24, 39))

# Card 2:
for y in range(605, 685):
    for x in range(212, 595):
        idx = y * w * 3 + x * 3
        data[idx] = 255
        data[idx+1] = 255
        data[idx+2] = 255

grid, gw, gh = render_text_mask('Спагетти, гуанчале, соус из желтков и пекорино', 13, bold=False)
blend_grid(data, w, h, grid, gw, gh, 215, 610, (100, 116, 139))

grid, gw, gh = render_text_mask('3 100 ₸', 18, bold=True)
blend_grid(data, w, h, grid, gw, gh, 215, 652, (17, 24, 39))

# Card 3:
for y in range(730, 808):
    for x in range(212, 595):
        idx = y * w * 3 + x * 3
        data[idx] = 255
        data[idx+1] = 255
        data[idx+2] = 255

grid, gw, gh = render_text_mask('Острая салями, моцарелла, орегано', 13, bold=False)
blend_grid(data, w, h, grid, gw, gh, 215, 735, (100, 116, 139))

grid, gw, gh = render_text_mask('3 400 ₸', 18, bold=True)
blend_grid(data, w, h, grid, gw, gh, 215, 775, (17, 24, 39))

# Fix category pill 'Популярное' at Y=395..430, X=270..360
# Pill active green is around X=190..350
for y in range(396, 428):
    for x in range(275, 360):
        idx = y * w * 3 + x * 3
        data[idx] = 74
        data[idx+1] = 163
        data[idx+2] = 22

grid, gw, gh = render_text_mask('Популярное', 14, bold=True)
blend_grid(data, w, h, grid, gw, gh, 206, 404, (255, 255, 255))

with open('/tmp/est_c.bmp', 'wb') as f:
    f.write(hdr)
    f.write(data)

subprocess.run(['sips', '-s', 'format', 'jpeg', '/tmp/est_c.bmp', '--out', '/Users/lawliet/lowlight_delivery/design_concepts/06_establishment_page.jpg'], check=True)
subprocess.run(['cp', '/Users/lawliet/lowlight_delivery/design_concepts/06_establishment_page.jpg', '/Users/lawliet/.gemini/antigravity/brain/6e6e3dbe-5858-448e-8230-afaad64c7259/lowlight_establishment_page_1795426289371.jpg'], check=True)
print('All updated cleanly!')
