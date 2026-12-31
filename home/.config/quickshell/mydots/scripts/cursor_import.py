#!/usr/bin/env python3
"""cursor_import.py — convert Windows .cur/.ani cursors to XCursor.

Pure standard library: decodes CUR/ICO images (PNG or DIB) and the first frame
of ANI animations, then writes a single-image XCursor file (premultiplied ARGB,
same pixel layout as libXcursor / xcursorgen).
"""
import struct
import zlib


# ── PNG ────────────────────────────────────────────────────────────────

def decode_png(data):
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise ValueError("not a PNG")
    pos = 8
    idat = bytearray()
    plte = None
    trns = None
    width = height = bit_depth = color_type = interlace = 0
    while pos + 8 <= len(data):
        length, ctype = struct.unpack_from(">I4s", data, pos)
        pos += 8
        chunk = data[pos:pos + length]
        pos += length + 4
        if ctype == b"IHDR":
            width, height, bit_depth, color_type, comp, filt, interlace = struct.unpack(
                ">IIBBBBB", chunk)
            if comp != 0 or filt != 0:
                raise ValueError("unsupported PNG compression")
            if interlace != 0:
                raise ValueError("interlaced PNG not supported")
        elif ctype == b"PLTE":
            plte = chunk
        elif ctype == b"tRNS":
            trns = chunk
        elif ctype == b"IDAT":
            idat += chunk
        elif ctype == b"IEND":
            break
    if not width or not height:
        raise ValueError("PNG missing IHDR")
    if bit_depth != 8:
        raise ValueError(f"unsupported PNG bit depth {bit_depth}")
    channels = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}.get(color_type)
    if channels is None:
        raise ValueError("unsupported PNG color type")
    raw = zlib.decompress(bytes(idat))
    stride = width * channels
    rows = []
    prev = bytearray(stride)
    off = 0
    for _ in range(height):
        if off + 1 + stride > len(raw):
            raise ValueError("PNG truncated")
        ftype = raw[off]
        off += 1
        line = bytearray(raw[off:off + stride])
        off += stride
        if ftype == 1:
            for i in range(channels, stride):
                line[i] = (line[i] + line[i - channels]) & 255
        elif ftype == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 255
        elif ftype == 3:
            for i in range(stride):
                a = line[i - channels] if i >= channels else 0
                line[i] = (line[i] + ((a + prev[i]) >> 1)) & 255
        elif ftype == 4:
            for i in range(stride):
                a = line[i - channels] if i >= channels else 0
                b = prev[i]
                c = prev[i - channels] if i >= channels else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[i] = (line[i] + pr) & 255
        elif ftype != 0:
            raise ValueError("bad PNG filter")
        rows.append(line)
        prev = line
    rgba = bytearray(width * height * 4)
    out = 0
    for line in rows:
        if color_type == 6:
            rgba[out:out + width * 4] = line
            out += width * 4
            continue
        for x in range(width):
            if color_type == 2:
                r, g, b = line[x * 3], line[x * 3 + 1], line[x * 3 + 2]
                a = 255
            elif color_type == 0:
                r = g = b = line[x]
                a = 255
            elif color_type == 4:
                g = line[x * 2]
                r = b = g
                a = line[x * 2 + 1]
            else:
                idx = line[x]
                i = idx * 3
                if plte is None or i + 2 >= len(plte):
                    r = g = b = 0
                else:
                    r, g, b = plte[i], plte[i + 1], plte[i + 2]
                a = trns[idx] if trns is not None and idx < len(trns) else 255
            rgba[out] = r
            rgba[out + 1] = g
            rgba[out + 2] = b
            rgba[out + 3] = a
            out += 4
    return width, height, bytes(rgba)


# ── DIB (BMP without file header, as embedded in CUR) ─────────────────

def _unpack_mask(value, mask):
    if not mask:
        return 0
    shift = (mask & -mask).bit_length() - 1
    bits = bin(mask >> shift).count("1")
    if bits <= 0:
        return 0
    v = (value & mask) >> shift
    return (v * 255) // ((1 << bits) - 1)


def decode_dib(data):
    if len(data) < 40:
        raise ValueError("short DIB")
    (hs, w, h2, planes, bpp, comp, sizeimg, xppm, yppm,
     clrused, clrimportant) = struct.unpack_from("<IiiHHIIiiII", data, 0)
    if hs < 40 or w <= 0 or h2 == 0 or w > 1024 or abs(h2) > 2048:
        raise ValueError("bad DIB header")
    top_down = h2 < 0
    ah = abs(h2)
    # Cursor DIBs contain XOR image + AND mask, so height is doubled.
    h = ah // 2 if ah >= 2 and ah % 2 == 0 else ah
    if bpp not in (1, 4, 8, 16, 24, 32):
        raise ValueError(f"unsupported DIB depth {bpp}")
    off = hs
    masks = None
    if comp == 3:
        if hs >= 52:
            masks = struct.unpack_from("<III", data, 40)
            off = hs
        else:
            masks = struct.unpack_from("<III", data, off)
            off += 12
    elif comp != 0:
        raise ValueError(f"unsupported DIB compression {comp}")
    palette = []
    if bpp <= 8:
        n = clrused or (1 << bpp)
        pal_off = off
        for i in range(n):
            if pal_off + i * 4 + 3 > len(data):
                break
            b, g, r, _ = data[pal_off + i * 4:pal_off + i * 4 + 4]
            palette.append((r, g, b))
        off = pal_off + n * 4
    xor_row = ((w * bpp + 31) // 32) * 4
    and_row = ((w + 31) // 32) * 4
    and_off = off + xor_row * h
    has_and = and_off + and_row * h <= len(data)
    rgba = bytearray(w * h * 4)
    any_alpha = False
    for y in range(h):
        sy = y if top_down else (h - 1 - y)
        row_off = off + sy * xor_row
        if row_off + xor_row > len(data):
            raise ValueError("DIB truncated")
        row = data[row_off:row_off + xor_row]
        for x in range(w):
            a = 255
            if bpp == 32:
                i = x * 4
                b, g, r, alpha = row[i], row[i + 1], row[i + 2], row[i + 3]
                a = alpha
                if alpha:
                    any_alpha = True
            elif bpp == 24:
                i = x * 3
                b, g, r = row[i], row[i + 1], row[i + 2]
            elif bpp == 16:
                v = row[x * 2] | (row[x * 2 + 1] << 8)
                if masks:
                    r = _unpack_mask(v, masks[0])
                    g = _unpack_mask(v, masks[1])
                    b = _unpack_mask(v, masks[2])
                else:
                    r = ((v >> 10) & 31) * 255 // 31
                    g = ((v >> 5) & 31) * 255 // 31
                    b = (v & 31) * 255 // 31
            elif bpp == 8:
                idx = row[x]
                r, g, b = palette[idx] if idx < len(palette) else (0, 0, 0)
            elif bpp == 4:
                idx = (row[x // 2] >> (4 if x % 2 == 0 else 0)) & 0xF
                r, g, b = palette[idx] if idx < len(palette) else (0, 0, 0)
            else:  # 1
                idx = (row[x // 8] >> (7 - (x % 8))) & 1
                r, g, b = palette[idx] if idx < len(palette) else (0, 0, 0)
            o = (y * w + x) * 4
            rgba[o] = r
            rgba[o + 1] = g
            rgba[o + 2] = b
            rgba[o + 3] = a
    if bpp < 32 or not any_alpha:
        if has_and:
            for y in range(h):
                sy = y if top_down else (h - 1 - y)
                ai = and_off + sy * and_row
                mrow = data[ai:ai + and_row]
                for x in range(w):
                    bit = (mrow[x // 8] >> (7 - (x % 8))) & 1
                    rgba[(y * w + x) * 4 + 3] = 0 if bit else 255
    return w, h, bytes(rgba)


# ── CUR / ICO / ANI ────────────────────────────────────────────────────

def parse_cur_bytes(data):
    if len(data) < 6:
        raise ValueError("short cursor file")
    reserved, typ, count = struct.unpack_from("<HHH", data, 0)
    if reserved != 0 or typ not in (1, 2) or count <= 0:
        raise ValueError("not a CUR/ICO file")
    best = None
    for i in range(count):
        off = 6 + i * 16
        if off + 16 > len(data):
            break
        w, h, colors, res, xh, yh, size, offset = struct.unpack_from(
            "<BBBBHHII", data, off)
        ww = w or 256
        hh = h or 256
        if size <= 0 or offset + size > len(data):
            continue
        blob = data[offset:offset + size]
        score = ww * hh
        if best is None or score > best[0]:
            best = (score, ww, hh, xh, yh, blob)
    if best is None:
        raise ValueError("no usable cursor image")
    _, _, _, xh, yh, blob = best
    if blob.startswith(b"\x89PNG\r\n\x1a\n"):
        w, h, rgba = decode_png(blob)
    else:
        w, h, rgba = decode_dib(blob)
    if typ != 2:
        xh = yh = 0
    xh = max(0, min(w - 1, int(xh)))
    yh = max(0, min(h - 1, int(yh)))
    return w, h, xh, yh, rgba


def _iter_chunks(buf, start, end):
    p = start
    while p + 8 <= end:
        cid = buf[p:p + 4]
        size = struct.unpack_from("<I", buf, p + 4)[0]
        body_start = p + 8
        body_end = min(end, body_start + size)
        yield cid, body_start, body_end
        p = body_start + size + (size & 1)


def parse_ani_first_frame(data):
    icons = []
    for cid, s, e in _iter_chunks(data, 12, len(data)):
        if cid == b"icon":
            icons.append(data[s:e])
        elif cid == b"LIST":
            for cid2, s2, e2 in _iter_chunks(data, s + 4, e):
                if cid2 == b"icon":
                    icons.append(data[s2:e2])
    last_err = "no frames in ANI"
    for icon in icons:
        try:
            return parse_cur_bytes(icon)
        except Exception as exc:
            last_err = str(exc)
    raise ValueError(last_err)


def load_windows_cursor(path):
    """Return (width, height, hot_x, hot_y, rgba_bytes) from a .cur/.ani."""
    with open(path, "rb") as fh:
        data = fh.read()
    if data[:4] == b"RIFF" and data[8:12] == b"ACON":
        return parse_ani_first_frame(data)
    return parse_cur_bytes(data)


# ── XCursor writer ─────────────────────────────────────────────────────

XCURSOR_IMAGE = 0xFFFD0002


def build_xcursor(width, height, xhot, yhot, rgba, delay=40):
    nominal = max(1, max(width, height))
    pixels = bytearray(width * height * 4)
    off = 0
    for i in range(0, len(rgba), 4):
        r, g, b, a = rgba[i], rgba[i + 1], rgba[i + 2], rgba[i + 3]
        if a == 0:
            px = 0
        else:
            pr = (r * a + 127) // 255
            pg = (g * a + 127) // 255
            pb = (b * a + 127) // 255
            px = (a << 24) | (pr << 16) | (pg << 8) | pb
        struct.pack_into("<I", pixels, off, px)
        off += 4
    header = struct.pack("<4sIII", b"Xcur", 16, 0x00010000, 1)
    toc = struct.pack("<III", XCURSOR_IMAGE, nominal, 28)
    chunk = struct.pack(
        "<IIIIIIIII", 36, XCURSOR_IMAGE, nominal, 1,
        width, height, xhot, yhot, delay,
    ) + bytes(pixels)
    return header + toc + chunk


def convert_to_file(src_path, dst_path):
    w, h, xh, yh, rgba = load_windows_cursor(src_path)
    blob = build_xcursor(w, h, xh, yh, rgba)
    with open(dst_path, "wb") as fh:
        fh.write(blob)
    return w, h, xh, yh


if __name__ == "__main__":
    import sys
    if len(sys.argv) != 3:
        print("usage: cursor_import.py <in.cur|ani> <out.cursor>")
        sys.exit(2)
    w, h, xh, yh = convert_to_file(sys.argv[1], sys.argv[2])
    print(f"wrote {sys.argv[2]} ({w}x{h}, hotspot {xh},{yh})")
