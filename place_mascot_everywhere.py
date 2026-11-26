import subprocess, struct, math

# 1. AUTH SCREEN: Replace green pin icon with mascot
print("1. Updating Auth Screen with Mascot...")
subprocess.run(['sips', '-s', 'format', 'bmp', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg', '--out', '/tmp/auth_m2.bmp'], check=True)
subprocess.run(['sips', '-z', '112', '112', '/Users/lawliet/lowlight_delivery/design_concepts/WhatsApp Image 2026-11-23 at 14.45.02.jpeg', '--out', '/tmp/mascot_112.bmp', '-s', 'format', 'bmp'], check=True)

with open('/tmp/auth_m2.bmp', 'rb') as f:
    hdr_a = f.read(54)
    data_a = bytearray(f.read())

with open('/tmp/mascot_112.bmp', 'rb') as f:
    hdr_m = f.read(54)
    data_m = bytearray(f.read())

w, h = 768, 1376
mw, mh = 112, 112
m_row_size = ((mw * 3 + 3) // 4) * 4

# Clear the old green icon area completely with background BGR (248, 246, 244)
for y in range(195, 330):
    for x in range(320, 450):
        idx = y * w * 3 + x * 3
        data_a[idx] = 248
        data_a[idx+1] = 246
        data_a[idx+2] = 244

x_start = 384 - mw // 2
y_start = 262 - mh // 2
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
                data_a[a_idx] = int(data_a[a_idx] * (1 - alpha) + mb * alpha)
                data_a[a_idx+1] = int(data_a[a_idx+1] * (1 - alpha) + mg * alpha)
                data_a[a_idx+2] = int(data_a[a_idx+2] * (1 - alpha) + mr * alpha)

with open('/tmp/auth_m2.bmp', 'wb') as f:
    f.write(hdr_a)
    f.write(data_a)

subprocess.run(['sips', '-s', 'format', 'jpeg', '/tmp/auth_m2.bmp', '--out', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg'], check=True)
subprocess.run(['cp', '/Users/lawliet/lowlight_delivery/design_concepts/01_auth_screen.jpg', '/Users/lawliet/.gemini/antigravity/brain/6e6e3dbe-5858-448e-8230-afaad64c7259/lowlight_auth_screen_no_kaspi.jpg'], check=True)

# 2. PROFILE SCREEN: Place mascot in active order tracking card
print("2. Updating Profile Screen with Mascot...")
subprocess.run(['sips', '-s', 'format', 'bmp', '/Users/lawliet/lowlight_delivery/design_concepts/05_profile_screen.jpg', '--out', '/tmp/prof_m.bmp'], check=True)
subprocess.run(['sips', '-z', '60', '60', '/Users/lawliet/lowlight_delivery/design_concepts/WhatsApp Image 2026-11-23 at 14.45.02.jpeg', '--out', '/tmp/mascot_60.bmp', '-s', 'format', 'bmp'], check=True)

with open('/tmp/prof_m.bmp', 'rb') as f:
    hdr_p = f.read(54)
    data_p = bytearray(f.read())

with open('/tmp/mascot_60.bmp', 'rb') as f:
    hdr_m60 = f.read(54)
    data_m60 = bytearray(f.read())

pw, ph = 60, 60
p_row_size = ((pw * 3 + 3) // 4) * 4

# In 05_profile_screen.jpg, active order card is at Y=340..460.
# The user avatar is at X=240..300, Y=220..280.
# Let's put mascot as the official Lowlight badge or courier icon at X=510, Y=360 (or top avatar!)
# Actually: putting mascot in the active order card at X=505, Y=355!
px_start = 505
py_start = 355
pr = 14.0

for my in range(ph):
    for mx in range(pw):
        dx = 0
        if mx < pr:
            dx = pr - mx
        elif mx >= pw - pr:
            dx = mx - (pw - pr)
        dy = 0
        if my < pr:
            dy = pr - my
        elif my >= ph - pr:
            dy = my - (ph - pr)
        
        dist = math.sqrt(dx * dx + dy * dy)
        alpha = 1.0
        if dist > pr:
            if dist > pr + 1.2:
                alpha = 0.0
            else:
                alpha = max(0.0, 1.0 - (dist - pr) / 1.2)
        
        if alpha > 0:
            dst_x = px_start + mx
            dst_y = py_start + my
            if 0 <= dst_x < w and 0 <= dst_y < h:
                m_idx = my * p_row_size + mx * 3
                mb, mg, mr = data_m60[m_idx], data_m60[m_idx+1], data_m60[m_idx+2]
                
                a_idx = dst_y * w * 3 + dst_x * 3
                data_p[a_idx] = int(data_p[a_idx] * (1 - alpha) + mb * alpha)
                data_p[a_idx+1] = int(data_p[a_idx+1] * (1 - alpha) + mg * alpha)
                data_p[a_idx+2] = int(data_p[a_idx+2] * (1 - alpha) + mr * alpha)

with open('/tmp/prof_m.bmp', 'wb') as f:
    f.write(hdr_p)
    f.write(data_p)

subprocess.run(['sips', '-s', 'format', 'jpeg', '/tmp/prof_m.bmp', '--out', '/Users/lawliet/lowlight_delivery/design_concepts/05_profile_screen.jpg'], check=True)
subprocess.run(['cp', '/Users/lawliet/lowlight_delivery/design_concepts/05_profile_screen.jpg', '/Users/lawliet/.gemini/antigravity/brain/6e6e3dbe-5858-448e-8230-afaad64c7259/lowlight_profile_mascot.jpg'], check=True)

print("Mascot integrated successfully!")
