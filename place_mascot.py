import subprocess, struct, math

# 1. Place mascot on 01_auth_screen.jpg
subprocess.run(['sips', '-s', 'format', 'bmp', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg', '--out', '/tmp/auth_m.bmp'], check=True)
subprocess.run(['sips', '-z', '110', '110', '/Users/lawliet/lowlight_delivery/design_concepts/WhatsApp Image 2026-11-23 at 14.45.02.jpeg', '--out', '/tmp/mascot_110.bmp', '-s', 'format', 'bmp'], check=True)

with open('/tmp/auth_m.bmp', 'rb') as f:
    hdr_a = f.read(54)
    data_a = bytearray(f.read())

with open('/tmp/mascot_110.bmp', 'rb') as f:
    hdr_m = f.read(54)
    data_m = bytearray(f.read())

w, h = 768, 1376
mw, mh = 110, 110
m_row_size = ((mw * 3 + 3) // 4) * 4

# Check whether mascot BMP is top-down (h < 0) or bottom-up (h > 0)
h_val = struct.unpack_from('<i', hdr_m, 22)[0]
is_top_down = (h_val < 0)
print(f'Mascot BMP height: {h_val}, top_down: {is_top_down}')

# Icon target center on auth screen: x=384, y=250
x_start = 384 - mw // 2
y_start = 250 - mh // 2

# Rounded squircle corner mask (radius 24)
r = 24.0
for my in range(mh):
    src_y = my if is_top_down else (mh - 1 - my)
    for mx in range(mw):
        # Calculate distance to corner if in corner region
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
                m_idx = src_y * m_row_size + mx * 3
                mb, mg, mr = data_m[m_idx], data_m[m_idx+1], data_m[m_idx+2]
                
                a_idx = dst_y * w * 3 + dst_x * 3
                data_a[a_idx] = int(data_a[a_idx] * (1 - alpha) + mb * alpha)
                data_a[a_idx+1] = int(data_a[a_idx+1] * (1 - alpha) + mg * alpha)
                data_a[a_idx+2] = int(data_a[a_idx+2] * (1 - alpha) + mr * alpha)

with open('/tmp/auth_mascot.bmp', 'wb') as f:
    f.write(hdr_a)
    f.write(data_a)

subprocess.run(['sips', '-s', 'format', 'jpeg', '/tmp/auth_mascot.bmp', '--out', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg'], check=True)
subprocess.run(['cp', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg', '/Users/lawliet/.gemini/antigravity/brain/6e6e3dbe-5858-448e-8230-afaad64c7259/lowlight_auth_screen_no_kaspi.jpg'], check=True)

print('Mascot placed on 01_auth_screen.jpg successfully!')
