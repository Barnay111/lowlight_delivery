import ctypes, struct, subprocess
from ctypes import c_void_p, c_int, c_size_t, c_double, c_uint32, byref, POINTER

cg = ctypes.cdll.LoadLibrary('/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics')
ct = ctypes.cdll.LoadLibrary('/System/Library/Frameworks/CoreText.framework/CoreText')
cf = ctypes.cdll.LoadLibrary('/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation')

cg.CGColorSpaceCreateDeviceRGB.restype = c_void_p
cg.CGBitmapContextCreate.restype = c_void_p
cg.CGBitmapContextCreate.argtypes = [c_void_p, c_size_t, c_size_t, c_size_t, c_size_t, c_void_p, c_uint32]
cg.CGColorCreateGenericRGB.restype = c_void_p
cg.CGColorCreateGenericRGB.argtypes = [c_double, c_double, c_double, c_double]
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
ct.CTLineGetTypographicBounds.restype = c_double
ct.CTLineGetTypographicBounds.argtypes = [c_void_p, POINTER(c_double), POINTER(c_double), POINTER(c_double)]
ct.CTLineDraw.argtypes = [c_void_p, c_void_p]

cs = cg.CGColorSpaceCreateDeviceRGB()
kCFStringEncodingUTF8 = 0x08000100

def draw_text_to_bgr(bgr_data, w, h, text, font_size, x_center, y_center, color_rgb, bold=True):
    cw, ch = 650, int(font_size * 2.5)
    buf = bytearray(cw * ch * 4)
    c_buf = (ctypes.c_uint8 * len(buf)).from_buffer(buf)
    ctx = cg.CGBitmapContextCreate(c_buf, cw, ch, 8, cw * 4, cs, 1)

    font_name = b'Helvetica-Bold' if bold else b'Helvetica'
    fn_cf = cf.CFStringCreateWithCString(None, font_name, kCFStringEncodingUTF8)
    font = ct.CTFontCreateWithName(fn_cf, float(font_size), None)

    txt_cf = cf.CFStringCreateWithCString(None, text.encode('utf-8'), kCFStringEncodingUTF8)
    kCTFontAttributeName = ctypes.c_void_p.in_dll(ct, 'kCTFontAttributeName')
    kCTForegroundColorAttributeName = ctypes.c_void_p.in_dll(ct, 'kCTForegroundColorAttributeName')

    cr, cg_col, cb = color_rgb
    cg_color = cg.CGColorCreateGenericRGB(cr / 255.0, cg_col / 255.0, cb / 255.0, 1.0)

    keys = (c_void_p * 2)(kCTFontAttributeName, kCTForegroundColorAttributeName)
    values = (c_void_p * 2)(font, cg_color)
    attrs = cf.CFDictionaryCreate(None, keys, values, 2, byref(ctypes.c_void_p.in_dll(cf, 'kCFTypeDictionaryKeyCallBacks')), byref(ctypes.c_void_p.in_dll(cf, 'kCFTypeDictionaryValueCallBacks')))

    attr_str = cf.CFAttributedStringCreate(None, txt_cf, attrs)
    line = ct.CTLineCreateWithAttributedString(attr_str)

    ascent = c_double()
    descent = c_double()
    leading = c_double()
    text_width = ct.CTLineGetTypographicBounds(line, byref(ascent), byref(descent), byref(leading))

    baseline_y = descent.value + 4.0
    cg.CGContextSetTextPosition(ctx, 4.0, baseline_y)
    ct.CTLineDraw(line, ctx)
    cg.CGContextFlush(ctx)

    top_y_in_buf = int(baseline_y + ascent.value)
    total_text_h = int(ascent.value + descent.value + 8.0)

    dst_x_start = int(x_center - (text_width / 2.0))
    dst_y_start = int(y_center - (ascent.value / 2.0))

    for cy in range(total_text_h):
        src_y = top_y_in_buf - cy
        dst_y = dst_y_start + cy
        if 0 <= dst_y < h and 0 <= src_y < ch:
            for cx in range(int(text_width) + 8):
                dst_x = dst_x_start + cx
                if 0 <= dst_x < w and cx < cw:
                    a = buf[src_y * cw * 4 + cx * 4 + 3]
                    if a > 0:
                        alpha = a / 255.0
                        idx = dst_y * w * 3 + dst_x * 3
                        bgr_data[idx] = int(bgr_data[idx] * (1 - alpha) + cb * alpha)
                        bgr_data[idx+1] = int(bgr_data[idx+1] * (1 - alpha) + cg_col * alpha)
                        bgr_data[idx+2] = int(bgr_data[idx+2] * (1 - alpha) + cr * alpha)

# Patch auth screen from the clean backup
subprocess.run(['sips', '-s', 'format', 'bmp', '/Users/lawliet/lowlight_delivery/design_concepts/fang_screen1_auth_1795425627807.jpg', '--out', '/tmp/orig_auth.bmp'], check=True)

with open('/tmp/orig_auth.bmp', 'rb') as f:
    header = f.read(54)
    data = bytearray(f.read())

w, h = 768, 1376

# 1. Clear 'Fang' text under logo: Y=408..450, X=310..460 with background (244, 246, 248) -> BGR (248, 246, 244)
for y in range(408, 450):
    for x in range(310, 460):
        idx = y * w * 3 + x * 3
        data[idx] = 248
        data[idx+1] = 246
        data[idx+2] = 244

draw_text_to_bgr(data, w, h, 'Lowlight', 38, 384, 427, (17, 24, 39), bold=True)

# 2. Clear 'Добро пожаловать в Fang': Y=488..520, X=180..585 with white (255, 255, 255)
for y in range(488, 520):
    for x in range(180, 585):
        idx = y * w * 3 + x * 3
        data[idx] = 255
        data[idx+1] = 255
        data[idx+2] = 255

draw_text_to_bgr(data, w, h, 'Добро пожаловать в Lowlight', 23, 384, 504, (17, 24, 39), bold=True)

# 3. Remove Kaspi button: shift container bottom and terms up by 64px
shift = 64
for y in range(976, 1075):
    src_y = y + shift
    if src_y < h:
        for x in range(160, 610):
            idx_dst = y * w * 3 + x * 3
            idx_src = src_y * w * 3 + x * 3
            data[idx_dst] = data[idx_src]
            data[idx_dst+1] = data[idx_src+1]
            data[idx_dst+2] = data[idx_src+2]

for y in range(1075, 1145):
    for x in range(160, 610):
        idx = y * w * 3 + x * 3
        data[idx] = 248
        data[idx+1] = 246
        data[idx+2] = 244

with open('/tmp/auth_fixed.bmp', 'wb') as f:
    f.write(header)
    f.write(data)

subprocess.run(['sips', '-s', 'format', 'jpeg', '/tmp/auth_fixed.bmp', '--out', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg'], check=True)
subprocess.run(['cp', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg', '/Users/lawliet/.gemini/antigravity/brain/6e6e3dbe-5858-448e-8230-afaad64c7259/fang_screen1_auth_1795425627807.jpg'], check=True)

print("Fixed auth screen successfully!")
