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
    cw, ch = 500, 100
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
    
    min_x = min(p[0] for p in pts)
    max_x = max(p[0] for p in pts)
    min_y = min(p[1] for p in pts)
    max_y = max(p[1] for p in pts)
    
    w_box = max_x - min_x + 1
    h_box = max_y - min_y + 1
    
    # Extract alpha grid
    grid = [[buf[y*cw*4 + x*4 + 3] for x in range(min_x, max_x + 1)] for y in range(min_y, max_y + 1)]
    return grid, w_box, h_box

# Test render
grid, gw, gh = render_text_mask('Lowlight', 17, bold=True)
print(f'Rendered Lowlight: {gw}x{gh}')

# Check first row vs last row to see orientation
row_first = ''.join('#' if a > 80 else '.' for a in grid[0][:20])
row_last = ''.join('#' if a > 80 else '.' for a in grid[-1][:20])
print('Row 0:   ', row_first)
print('Row end: ', row_last)
