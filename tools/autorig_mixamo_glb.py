"""Auto-rig raw A-/T-pose humanoid GLB meshes onto a Mixamo-named skeleton
and optimize embedded PBR textures (1024px JPEG) for Godot 4.8 (SCHWARZ).

Also optimizes sentry_turret (1).glb (no humanoid rig).
"""
import io
import json
import os
import struct
import numpy as np
from PIL import Image

DOWNLOADS = r"C:\Users\w3rti\Downloads"
OUT_DIR = r"E:\spiele\BlacklightNoir\assets\models\custom"
os.makedirs(OUT_DIR, exist_ok=True)


def read_glb(path):
    with open(path, "rb") as fp:
        magic, ver, total = struct.unpack("<III", fp.read(12))
        assert magic == 0x46546C67, f"Not a GLB: {path}"
        clen, ctype = struct.unpack("<II", fp.read(8))
        assert ctype == 0x4E4F534A
        g = json.loads(fp.read(clen).decode("utf-8"))
        blen, btype = struct.unpack("<II", fp.read(8))
        assert btype == 0x004E4942
        bin_data = fp.read(blen)
    return g, bytearray(bin_data)


def write_glb(path, g, bin_data):
    json_bytes = json.dumps(g, separators=(",", ":")).encode("utf-8")
    pad_j = (4 - (len(json_bytes) % 4)) % 4
    json_bytes += b" " * pad_j
    pad_b = (4 - (len(bin_data) % 4)) % 4
    bin_bytes = bytes(bin_data) + (b"\x00" * pad_b)
    total = 12 + 8 + len(json_bytes) + 8 + len(bin_bytes)
    with open(path, "wb") as fp:
        fp.write(struct.pack("<III", 0x46546C67, 2, total))
        fp.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
        fp.write(json_bytes)
        fp.write(struct.pack("<II", len(bin_bytes), 0x004E4942))
        fp.write(bin_bytes)


def append_bv(g, bin_data, raw_bytes, target=None):
    pad = (4 - (len(bin_data) % 4)) % 4
    if pad:
        bin_data.extend(b"\x00" * pad)
    offset = len(bin_data)
    bin_data.extend(raw_bytes)
    bv = {"buffer": 0, "byteOffset": offset, "byteLength": len(raw_bytes)}
    if target is not None:
        bv["target"] = target
    idx = len(g["bufferViews"])
    g["bufferViews"].append(bv)
    return idx


def compress_images(g, bin_data, max_size=1024, quality=86):
    """Replace huge embedded PNG textures with compact 1024px JPEG/PNG inside a fresh binary buffer."""
    new_bin = bytearray()
    # Map old bufferView indices used by images
    img_bvs = {}
    for i, im in enumerate(g.get("images", [])):
        bv_i = im.get("bufferView")
        if bv_i is not None:
            img_bvs[bv_i] = i

    new_bvs = []
    for bv_i, bv in enumerate(g["bufferViews"]):
        raw = bytes(bin_data[bv["byteOffset"] : bv["byteOffset"] + bv["byteLength"]])
        if bv_i in img_bvs:
            im_idx = img_bvs[bv_i]
            try:
                pil = Image.open(io.BytesIO(raw))
                if max(pil.size) > max_size:
                    pil.thumbnail((max_size, max_size), Image.Resampling.LANCZOS)
                buf = io.BytesIO()
                if pil.mode in ("RGBA", "LA") and pil.getextrema()[-1][0] < 250:
                    pil.save(buf, format="PNG", optimize=True)
                    g["images"][im_idx]["mimeType"] = "image/png"
                else:
                    pil = pil.convert("RGB")
                    pil.save(buf, format="JPEG", quality=quality, optimize=True)
                    g["images"][im_idx]["mimeType"] = "image/jpeg"
                raw = buf.getvalue()
            except Exception as e:
                print(f"    img[{im_idx}] compress skip: {e}")

        pad = (4 - (len(new_bin) % 4)) % 4
        if pad:
            new_bin.extend(b"\x00" * pad)
        off = len(new_bin)
        new_bin.extend(raw)
        nbv = dict(bv)
        nbv["byteOffset"] = off
        nbv["byteLength"] = len(raw)
        new_bvs.append(nbv)

    g["bufferViews"] = new_bvs
    return new_bin


def read_positions(g, bin_data, acc_idx):
    acc = g["accessors"][acc_idx]
    bv = g["bufferViews"][acc["bufferView"]]
    off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    count = acc["count"]
    stride = bv.get("byteStride", 12)
    if stride == 12:
        arr = np.frombuffer(bin_data, dtype=np.float32, count=count * 3, offset=off).reshape(count, 3).copy()
    else:
        arr = np.zeros((count, 3), dtype=np.float32)
        for i in range(count):
            arr[i] = np.frombuffer(bin_data, dtype=np.float32, count=3, offset=off + i * stride)
    return arr, off, stride


def write_positions(g, bin_data, acc_idx, arr):
    acc = g["accessors"][acc_idx]
    bv = g["bufferViews"][acc["bufferView"]]
    off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = bv.get("byteStride", 12)
    if stride == 12:
        bin_data[off : off + arr.nbytes] = arr.astype(np.float32).tobytes()
    else:
        for i in range(len(arr)):
            bin_data[off + i * stride : off + i * stride + 12] = arr[i].astype(np.float32).tobytes()
    acc["min"] = [float(v) for v in arr.min(axis=0)]
    acc["max"] = [float(v) for v in arr.max(axis=0)]


def point_to_segment_dist(pts, a, b):
    ab = b - a
    denom = float(np.dot(ab, ab)) + 1e-12
    t = np.clip(np.dot(pts - a, ab) / denom, 0.0, 1.0)
    proj = a + t[:, None] * ab[None, :]
    return np.linalg.norm(pts - proj, axis=1)


def detect_joint_positions(pos):
    """Estimate Mixamo humanoid joint world positions from an upright A-/T-pose mesh scaled to 1.80m."""
    H = 1.80
    # Standard humanoid vertical proportions
    y_hips = 0.525 * H
    y_spine = 0.595 * H
    y_spine1 = 0.665 * H
    y_spine2 = 0.740 * H
    y_neck = 0.835 * H
    y_head = 0.895 * H
    y_sh = 0.805 * H
    y_up_leg = 0.500 * H
    y_knee = 0.275 * H
    y_ankle = 0.065 * H

    # Auto-detect hand positions from outer X extremes in upper half
    upper = pos[(pos[:, 1] > 0.35 * H) & (pos[:, 1] < 0.84 * H)]
    if len(upper) > 20:
        l_pts = upper[upper[:, 0] > np.percentile(upper[:, 0], 96)]
        r_pts = upper[upper[:, 0] < np.percentile(upper[:, 0], 4)]
        l_hand = np.array([float(np.median(l_pts[:, 0])) * 0.96, float(np.median(l_pts[:, 1])), float(np.median(l_pts[:, 2]))], dtype=np.float32)
        r_hand = np.array([float(np.median(r_pts[:, 0])) * 0.96, float(np.median(r_pts[:, 1])), float(np.median(r_pts[:, 2]))], dtype=np.float32)
    else:
        l_hand = np.array([0.48, 0.98, 0.0], dtype=np.float32)
        r_hand = np.array([-0.48, 0.98, 0.0], dtype=np.float32)

    # Shoulder X slightly inset from widest chest band
    sh_x = min(0.20, max(0.14, abs(l_hand[0]) * 0.36))
    l_sh = np.array([sh_x * 0.55, y_sh, 0.0], dtype=np.float32)
    r_sh = np.array([-sh_x * 0.55, y_sh, 0.0], dtype=np.float32)
    l_arm = np.array([sh_x, y_sh - 0.015, 0.0], dtype=np.float32)
    r_arm = np.array([-sh_x, y_sh - 0.015, 0.0], dtype=np.float32)
    l_fore = l_arm * 0.52 + l_hand * 0.48
    r_fore = r_arm * 0.52 + r_hand * 0.48

    # Leg X from ankle band
    ank_band = pos[(pos[:, 1] > 0.03 * H) & (pos[:, 1] < 0.14 * H)]
    if len(ank_band) > 20:
        l_ank_x = float(np.median(ank_band[ank_band[:, 0] > 0, 0])) if np.any(ank_band[:, 0] > 0) else 0.11
        r_ank_x = float(np.median(ank_band[ank_band[:, 0] < 0, 0])) if np.any(ank_band[:, 0] < 0) else -0.11
        leg_x = max(0.08, min(0.16, 0.5 * (abs(l_ank_x) + abs(r_ank_x))))
    else:
        leg_x = 0.11

    hip_x = max(0.09, leg_x * 0.92)

    joints = [
        # (name, parent_idx, world_pos)
        ("mixamorig:Hips",          -1, np.array([0.0, y_hips, 0.0], dtype=np.float32)),
        ("mixamorig:Spine",          0, np.array([0.0, y_spine, 0.0], dtype=np.float32)),
        ("mixamorig:Spine1",         1, np.array([0.0, y_spine1, 0.0], dtype=np.float32)),
        ("mixamorig:Spine2",         2, np.array([0.0, y_spine2, 0.0], dtype=np.float32)),
        ("mixamorig:Neck",           3, np.array([0.0, y_neck, 0.0], dtype=np.float32)),
        ("mixamorig:Head",           4, np.array([0.0, y_head, 0.01], dtype=np.float32)),
        ("mixamorig:LeftShoulder",   3, l_sh),
        ("mixamorig:LeftArm",        6, l_arm),
        ("mixamorig:LeftForeArm",    7, l_fore),
        ("mixamorig:LeftHand",       8, l_hand),
        ("mixamorig:RightShoulder",  3, r_sh),
        ("mixamorig:RightArm",      10, r_arm),
        ("mixamorig:RightForeArm",  11, r_fore),
        ("mixamorig:RightHand",     12, r_hand),
        ("mixamorig:LeftUpLeg",      0, np.array([hip_x, y_up_leg, 0.0], dtype=np.float32)),
        ("mixamorig:LeftLeg",       14, np.array([leg_x, y_knee, 0.01], dtype=np.float32)),
        ("mixamorig:LeftFoot",      15, np.array([leg_x, y_ankle, -0.02], dtype=np.float32)),
        ("mixamorig:LeftToeBase",   16, np.array([leg_x, 0.02, 0.11], dtype=np.float32)),
        ("mixamorig:RightUpLeg",     0, np.array([-hip_x, y_up_leg, 0.0], dtype=np.float32)),
        ("mixamorig:RightLeg",      18, np.array([-leg_x, y_knee, 0.01], dtype=np.float32)),
        ("mixamorig:RightFoot",     19, np.array([-leg_x, y_ankle, -0.02], dtype=np.float32)),
        ("mixamorig:RightToeBase",  20, np.array([-leg_x, 0.02, 0.11], dtype=np.float32)),
    ]
    return joints


def compute_skin_weights(pos, joints):
    """Compute smooth, anatomically gated 4-bone skinning weights per vertex."""
    n = len(pos)
    jpos = [j[2] for j in joints]
    # Segment definitions: (bone_idx, start_pos, end_pos)
    segs = [
        (0,  jpos[0],  jpos[1]),   # Hips
        (1,  jpos[1],  jpos[2]),   # Spine
        (2,  jpos[2],  jpos[3]),   # Spine1
        (3,  jpos[3],  jpos[4]),   # Spine2
        (4,  jpos[4],  jpos[5]),   # Neck
        (5,  jpos[5],  jpos[5] + np.array([0.0, 0.22, 0.0], dtype=np.float32)),  # Head
        (6,  jpos[6],  jpos[7]),   # LShoulder
        (7,  jpos[7],  jpos[8]),   # LArm
        (8,  jpos[8],  jpos[9]),   # LForeArm
        (9,  jpos[9],  jpos[9] + (jpos[9] - jpos[8]) * 0.35),  # LHand
        (10, jpos[10], jpos[11]),  # RShoulder
        (11, jpos[11], jpos[12]),  # RArm
        (12, jpos[12], jpos[13]),  # RForeArm
        (13, jpos[13], jpos[13] + (jpos[13] - jpos[12]) * 0.35),  # RHand
        (14, jpos[14], jpos[15]),  # LUpLeg
        (15, jpos[15], jpos[16]),  # LLeg
        (16, jpos[16], jpos[17]),  # LFoot
        (17, jpos[17], jpos[17] + np.array([0.0, 0.0, 0.08], dtype=np.float32)),  # LToe
        (18, jpos[18], jpos[19]),  # RUpLeg
        (19, jpos[19], jpos[20]),  # RLeg
        (20, jpos[20], jpos[21]),  # RFoot
        (21, jpos[21], jpos[21] + np.array([0.0, 0.0, 0.08], dtype=np.float32)),  # RToe
    ]

    num_bones = len(joints)
    scores = np.zeros((n, num_bones), dtype=np.float32)

    xs = pos[:, 0]
    ys = pos[:, 1]
    sh_x = abs(jpos[7][0])

    for b_idx, a, b in segs:
        d = point_to_segment_dist(pos, a, b)
        # Soft radial falloff (sharper on arms/legs, softer on torso)
        sigma = 0.085 if b_idx in (7, 8, 9, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21) else 0.14
        w = np.exp(-(d * d) / (2.0 * sigma * sigma))

        # Anatomical gating so limbs never bleed across the body midline or into torso
        if b_idx in (7, 8, 9):       # Left arm
            w *= (xs > sh_x * 0.55)
        elif b_idx in (11, 12, 13):  # Right arm
            w *= (xs < -sh_x * 0.55)
        elif b_idx in (14, 15, 16, 17):  # Left leg
            w *= (xs > -0.015) & (ys < jpos[0][1] + 0.05)
        elif b_idx in (18, 19, 20, 21):  # Right leg
            w *= (xs < 0.015) & (ys < jpos[0][1] + 0.05)
        elif b_idx == 5:  # Head: clean helmet/head lock
            w = np.where(ys > jpos[4][1] + 0.03, w * 3.0 + 0.25, w * 0.2)

        scores[:, b_idx] = w

    # Fallback: ensure every vertex has at least a small hips weight
    row_sum = scores.sum(axis=1)
    scores[row_sum < 1e-6, 0] = 1.0

    # Pick top 4 bones per vertex and normalize
    top_idx = np.argpartition(-scores, 4, axis=1)[:, :4]
    top_w = np.take_along_axis(scores, top_idx, axis=1)
    w_sum = top_w.sum(axis=1, keepdims=True)
    w_sum = np.where(w_sum < 1e-8, 1.0, w_sum)
    top_w = top_w / w_sum

    return top_idx.astype(np.uint16), top_w.astype(np.float32)


def process_enemy(src_name, dst_name):
    src = os.path.join(DOWNLOADS, src_name)
    dst = os.path.join(OUT_DIR, dst_name)
    g, bin_data = read_glb(src)
    bin_data = compress_images(g, bin_data, max_size=1024, quality=86)

    prim = g["meshes"][0]["primitives"][0]
    pos_acc = prim["attributes"]["POSITION"]
    pos, _, _ = read_positions(g, bin_data, pos_acc)

    # Scale to 1.80m height, center X/Z, feet at y = 0
    mn = pos.min(axis=0)
    mx = pos.max(axis=0)
    h = max(1e-4, float(mx[1] - mn[1]))
    scale = 1.80 / h
    center_xz = 0.5 * (mn[[0, 2]] + mx[[0, 2]])
    pos[:, 0] = (pos[:, 0] - center_xz[0]) * scale
    pos[:, 1] = (pos[:, 1] - mn[1]) * scale
    pos[:, 2] = (pos[:, 2] - center_xz[1]) * scale
    write_positions(g, bin_data, pos_acc, pos)

    # Build Mixamo skeleton + skin weights
    joints = detect_joint_positions(pos)
    j_idx, j_w = compute_skin_weights(pos, joints)

    bv_j = append_bv(g, bin_data, j_idx.tobytes(), target=34962)
    bv_w = append_bv(g, bin_data, j_w.tobytes(), target=34962)

    acc_j = len(g["accessors"])
    g["accessors"].append({
        "bufferView": bv_j, "componentType": 5123, "count": len(pos), "type": "VEC4"
    })
    acc_w = len(g["accessors"])
    g["accessors"].append({
        "bufferView": bv_w, "componentType": 5126, "count": len(pos), "type": "VEC4"
    })
    prim["attributes"]["JOINTS_0"] = acc_j
    prim["attributes"]["WEIGHTS_0"] = acc_w

    # Create joint nodes with relative local translations
    mesh_node_idx = 0
    base_node = len(g["nodes"])
    joint_node_indices = []
    for i, (name, parent_i, wpos) in enumerate(joints):
        if parent_i < 0:
            t = wpos
        else:
            t = wpos - joints[parent_i][2]
        node = {"name": name, "translation": [float(t[0]), float(t[1]), float(t[2])]}
        g["nodes"].append(node)
        joint_node_indices.append(base_node + i)

    for i, (_, parent_i, _) in enumerate(joints):
        if parent_i >= 0:
            pnode = g["nodes"][base_node + parent_i]
            pnode.setdefault("children", []).append(base_node + i)

    # Inverse bind matrices (column-major 4x4 translation(-wpos))
    ibms = np.zeros((len(joints), 16), dtype=np.float32)
    for i, (_, _, wpos) in enumerate(joints):
        m = np.eye(4, dtype=np.float32)
        m[3, 0] = -wpos[0]
        m[3, 1] = -wpos[1]
        m[3, 2] = -wpos[2]
        ibms[i] = m.reshape(16)
    bv_ibm = append_bv(g, bin_data, ibms.tobytes())
    acc_ibm = len(g["accessors"])
    g["accessors"].append({
        "bufferView": bv_ibm, "componentType": 5126, "count": len(joints), "type": "MAT4"
    })

    g["skins"] = [{
        "inverseBindMatrices": acc_ibm,
        "skeleton": joint_node_indices[0],
        "joints": joint_node_indices,
    }]
    g["nodes"][mesh_node_idx]["skin"] = 0
    g["nodes"][mesh_node_idx]["name"] = dst_name.replace(".glb", "_mesh")
    # Ensure scene root includes both mesh and Hips skeleton root
    g["scenes"][0]["nodes"] = [mesh_node_idx, joint_node_indices[0]]
    g["buffers"][0]["byteLength"] = len(bin_data)

    write_glb(dst, g, bin_data)
    mb = os.path.getsize(dst) / (1024 * 1024)
    print(f"RIGGED  {dst_name:22s} | {mb:4.1f} MB | verts={len(pos):6d} | bones={len(joints)}")


def process_turret(src_name, dst_name):
    src = os.path.join(DOWNLOADS, src_name)
    dst = os.path.join(OUT_DIR, dst_name)
    g, bin_data = read_glb(src)
    bin_data = compress_images(g, bin_data, max_size=1024, quality=86)
    prim = g["meshes"][0]["primitives"][0]
    pos_acc = prim["attributes"]["POSITION"]
    pos, _, _ = read_positions(g, bin_data, pos_acc)
    mn = pos.min(axis=0)
    mx = pos.max(axis=0)
    scale = 1.25 / max(1e-4, float(mx[1] - mn[1]))
    cxz = 0.5 * (mn[[0, 2]] + mx[[0, 2]])
    pos[:, 0] = (pos[:, 0] - cxz[0]) * scale
    pos[:, 1] = (pos[:, 1] - mn[1]) * scale
    pos[:, 2] = (pos[:, 2] - cxz[1]) * scale
    write_positions(g, bin_data, pos_acc, pos)
    g["buffers"][0]["byteLength"] = len(bin_data)
    write_glb(dst, g, bin_data)
    mb = os.path.getsize(dst) / (1024 * 1024)
    print(f"TURRET  {dst_name:22s} | {mb:4.1f} MB | verts={len(pos):6d}")


if __name__ == "__main__":
    process_turret("sentry_turret (1).glb", "sentry_turret.glb")
    for stem in [
        "blackops1", "blackops2", "blackops3",
        "skeleton1", "skeleton2", "skeleton3",
        "tan1", "tan2", "tan3",
        "zombie1", "zombie2", "zombie3",
    ]:
        process_enemy(f"{stem} (1).glb", f"{stem}.glb")
    print("DONE ALL 13 MODELS!")
