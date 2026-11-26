import subprocess, struct, math
from clean_up_final import render_text_mask, blend_grid

subprocess.run(['sips', '-s', 'format', 'bmp', '/Users/lawliet/lowlight_delivery/design_concepts/fang_screen1_auth_1795425627807.jpg', '--out', '/tmp/clean_auth_base.bmp'], check=True)

with open('/tmp/clean_auth_base.bmp', 'rb') as f:
    hdr = f.read(54)
    data = bytearray(f.read())

with open('/tmp/mascot_112.bmp', 'rb') as f:
    hdr_m = f.read(54)
    data_m = bytearray(f.read())

w, h = 768, 1376
mw, mh = 112, 112
m_row_size = ((mw * 3 + 3) // 4) * 4

# 1. Clear green icon area: Y=265..398, X=315..455 with background (244, 246, 248) -> BGR (248, 246, 244)
for y in range(265, 398):
    for x in range(315, 455):
        idx = y * w * 3 + x * 3
        data[idx] = 248
        data[idx+1] = 246
        data[idx+2] = 244

# 2. Place mascot: center at x=384, y=331
x_start = 384 - mw // 2
y_start = 331 - mh // 2
r = 26.0

for my in range(mh):
    for mx in range(mw):
        dx = 0
        if mx < r:
            dx = r - mx
        elif mx >= mw - r:
            dx = mx - (mw - r)
        dy = 0
        if my < r:
            dy = r - my
        elif my >= mh - r:
            dy = my - (mh - r)
        
        dist = math.sqrt(dx * dx + dy * dy)
        alpha = 1.0
        if dist > r:
            if dist > r + 1.2:
                alpha = 0.0
            else:
                alpha = max(0.0, 1.0 - (dist - r) / 1.2)
        
        if alpha > 0:
            dst_x = x_start + mx
            dst_y = y_start + my
            if 0 <= dst_x < w and 0 <= dst_y < h:
                m_idx = my * m_row_size + mx * 3
                mb, mg, mr = data_m[m_idx], data_m[m_idx+1], data_m[m_idx+2]
                
                a_idx = dst_y * w * 3 + dst_x * 3
                data[a_idx] = int(data[a_idx] * (1 - alpha) + mb * alpha)
                data[a_idx+1] = int(data[a_idx+1] * (1 - alpha) + mg * alpha)
                data[a_idx+2] = int(data[a_idx+2] * (1 - alpha) + mr * alpha)

# 3. Clear old 'Fang' under logo: Y=408..448, X=310..460
for y in range(408, 448):
    for x in range(310, 460):
        idx = y * w * 3 + x * 3
        data[idx] = 248
        data[idx+1] = 246
        data[idx+2] = 244

grid, gw, gh = render_text_mask('Lowlight', 38, bold=True)
blend_grid(data, w, h, grid, gw, gh, 384 - gw // 2, 410, (17, 24, 39))

# 4. Clear 'Добро пожаловать в Fang': Y=488..520, X=180..585
for y in range(488, 520):
    for x in range(180, 585):
        idx = y * w * 3 + x * 3
        data[idx] = 255
        data[idx+1] = 255
        data[idx+2] = 255

grid, gw, gh = render_text_mask('Добро пожаловать в Lowlight', 22, bold=True)
blend_grid(data, w, h, grid, gw, gh, 384 - gw // 2, 494, (17, 24, 39))

# 5. Shift bottom up to remove Kaspi button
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

with open('/tmp/clean_auth_base.bmp', 'wb') as f:
    f.write(hdr)
    f.write(data)

subprocess.run(['sips', '-s', 'format', 'jpeg', '/tmp/clean_auth_base.bmp', '--out', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg'], check=True)
subprocess.run(['cp', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg', '/Users/lawliet/.gemini/antigravity/brain/6e6e3dbe-5858-448e-8230-afaad64c7259/lowlight_auth_screen_no_kaspi.jpg'], check=True)
print('Auth Screen with Mascot Finished Perfectly!')
