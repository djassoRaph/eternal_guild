# make_sheet.py - the parchment on the map table (2026-12-31, Raphael's pick "2", job B4_quest_map_top_parchment): the approved
# drawing itself, cut out for the model. The drawing was made on the table's own blueprint, from the hall camera's angle, so
# build_table.py lays it on the sheet, the stones and the seals from that camera and the hall shows it as it was drawn.
#   python tools/blender/map_table/make_sheet.py <the pick> <the same without seals and stones> <out folder>
# writes map_sheet.png (above: the map; below: the pick, for its stones and seals) and map_sheet.json (size, the parchment's outline).
import json, sys
import cv2, numpy as np
from PIL import Image
PICK, CLEAN, OUT = sys.argv[1], sys.argv[2], sys.argv[3].rstrip("/") + "/"
N, W0 = 1536, 1536                                    # the sheet's side; the drawing's width everything below is measured in
X0, Y0, X1, Y1 = 320, 168, 1228, 634                  # the table's top in it
rd = lambda p: np.asarray(Image.open(p).convert("RGB")); a, b = rd(PICK), rd(CLEAN); K = a.shape[1] / W0
cut = lambda im: im[round(Y0 * K):round(Y1 * K), round(X0 * K):round(X1 * K)].copy(); a, b = cut(a), cut(b); h, w = a.shape[:2]
px = lambda x, y: (round((x - X0) * K), round((y - Y0) * K))
cx, cy = px(1066, 355); ex, ey = px(1190, 480); m = b.copy(); m[cy:ey, cx:ex] = a[cy:ey, cx:ex]                      # its curled corner is the pick's
hole = np.zeros((h, w), np.uint8); p, q = p0, q0 = px(852, 552), px(896, 634); hole[p[1]:q[1], p[0]:q[0]] = 255; m = cv2.inpaint(m, hole, 5, cv2.INPAINT_TELEA); low = px(0, 590)[1]      # the front candle's flame is the table's own
p, q = px(936, 472), px(960, 490); hole[:] = 0; hole[p[1]:q[1], p[0]:q[0]] = ((m[p[1]:q[1], p[0]:q[0], 0].astype(int) > m[p[1]:q[1], p[0]:q[0], 2] + 6) * 255); m = cv2.inpaint(m, cv2.dilate(hole, np.ones((5, 5), np.uint8)), 3, cv2.INPAINT_TELEA)      # a stray fleck in the sea
lum = m.astype(float).mean(2); paper = ((lum > 118) & (m[..., 0].astype(int) > m[..., 2] - 25)).astype(np.uint8)
top = np.zeros((h, w), np.uint8); poly = np.array([px(*v) for v in ((663, 176), (1100, 392), (1122, 372), (1152, 385), (1150, 430), (1196, 446), (874, 606), (340, 338))]); cv2.fillPoly(top, [poly], 1)
paper = cv2.morphologyEx(paper * top, cv2.MORPH_CLOSE, np.ones((13, 13), np.uint8)); paper = cv2.morphologyEx(paper, cv2.MORPH_OPEN, np.ones((15, 15), np.uint8)); n, lab, st, _ = cv2.connectedComponentsWithStats(paper); paper = (lab == 1 + np.argmax(st[1:, 4])).astype(np.uint8)
cs, _ = cv2.findContours(paper, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE); full = np.zeros((h, w), np.uint8); cv2.drawContours(full, cs, -1, 1, -1); full = cv2.dilate(full, np.ones((7, 7), np.uint8))
c = max(cv2.findContours(full, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0], key=cv2.contourArea); c = cv2.approxPolyDP(c, 4.0, True)[:, 0]
sheet = np.zeros((N, N, 3), np.uint8); assert w <= N and 2 * h <= N, (w, h); cloth = np.median(m[(m[..., 1] > m[..., 0] + 14.0) & (full == 0)], 0); sheet[:] = cloth
flat = np.zeros((h, w), np.uint8); cv2.fillPoly(flat, [np.array([px(*v) for v in ((663, 183), (1212, 455), (874, 609), (326, 335))])], 1); m[(flat == 0) & (full == 0)] = cloth          # past the rim: cloth
m[low:, p0[0]:q0[0]] = cloth; sheet[:h, :w] = m; sheet[N // 2:N // 2 + h, :w] = a; Image.fromarray(sheet).save(OUT + "map_sheet.png")
json.dump({"size": N, "rects": {}, "k": K, "at": [X0, Y0], "outline": [[round(x / K + X0, 2), round(y / K + Y0, 2)] for x, y in c.tolist()]}, open(OUT + "map_sheet.json", "w"))
print("sheet", (w, h), "cloth", cloth, "outline points", len(c))
if len(sys.argv) > 4: v = m.copy(); cv2.polylines(v, [c.reshape(-1, 1, 2)], True, (255, 0, 255), 2); Image.fromarray(v).save(sys.argv[4])
