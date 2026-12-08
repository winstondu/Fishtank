#!/usr/bin/env python3
"""
Deterministically generates TimerMask-Regular.ttf — a minimal TrueType blinking
mask font for iOS WidgetKit animations (matching the Text(..., style: .timer) +
.mask(...) technique).

Glyph metrics (unitsPerEm = 1000, ascent = 1000, descent = 0):
- Even digits ('0','2','4','6','8'): solid 1000x1000 square, advanceWidth = 1000 (opaque)
- Odd digits  ('1','3','5','7','9'): empty glyph, advanceWidth = 1000 (transparent)
- Punctuation (':', '.', ',', ' ', '-'): empty glyph, advanceWidth = 1000

Every character shares advanceWidth = 1000 (1 em) so right-aligned timer text in
a 9*side frame offset by -8*side pins the seconds ones-digit into [0, side] with
zero jitter across minute/hour rollovers.
"""

from __future__ import annotations

import struct
from pathlib import Path

UNITS_PER_EM = 1000
POSTSCRIPT_NAME = "TimerMask-Regular"
FAMILY_NAME = "TimerMask"
SUBFAMILY_NAME = "Regular"


def u16(v: int) -> bytes:
    return struct.pack(">H", v & 0xFFFF)


def i16(v: int) -> bytes:
    return struct.pack(">h", v)


def u32(v: int) -> bytes:
    return struct.pack(">I", v & 0xFFFFFFFF)


def i32(v: int) -> bytes:
    return struct.pack(">i", v)


def calc_checksum(data: bytes) -> int:
    pad = (4 - (len(data) % 4)) % 4
    padded = data + (b"\x00" * pad)
    total = 0
    for i in range(0, len(padded), 4):
        (val,) = struct.unpack(">I", padded[i : i + 4])
        total = (total + val) & 0xFFFFFFFF
    return total


def build_solid_square_glyph() -> bytes:
    """Clockwise 1000x1000 square in TrueType simple glyph format."""
    header = i16(1) + i16(0) + i16(0) + i16(UNITS_PER_EM) + i16(UNITS_PER_EM)
    end_pts = u16(3)
    instr_len = u16(0)
    flags = bytes([0x01, 0x01, 0x01, 0x01])
    x_coords = i16(0) + i16(0) + i16(UNITS_PER_EM) + i16(0)
    y_coords = i16(0) + i16(UNITS_PER_EM) + i16(0) + i16(-UNITS_PER_EM)
    glyph = header + end_pts + instr_len + flags + x_coords + y_coords
    pad = (4 - (len(glyph) % 4)) % 4
    return glyph + (b"\x00" * pad)


def build_cmap_format4(char_to_gid: dict[int, int]) -> bytes:
    codes = sorted(char_to_gid.keys())
    segments: list[tuple[int, int, int]] = []
    for cp in codes:
        gid = char_to_gid[cp]
        delta = (gid - cp) & 0xFFFF
        if segments and segments[-1][1] + 1 == cp and segments[-1][2] == delta:
            s, _, d = segments[-1]
            segments[-1] = (s, cp, d)
        else:
            segments.append((cp, cp, delta))
    segments.append((0xFFFF, 0xFFFF, 1))

    seg_count = len(segments)
    seg_count_x2 = seg_count * 2
    search_range = 2
    entry_selector = 0
    while search_range * 2 <= seg_count_x2:
        search_range *= 2
        entry_selector += 1
    range_shift = seg_count_x2 - search_range

    body = (
        u16(seg_count_x2)
        + u16(search_range)
        + u16(entry_selector)
        + u16(range_shift)
        + b"".join(u16(s[1]) for s in segments)
        + u16(0)
        + b"".join(u16(s[0]) for s in segments)
        + b"".join(u16(s[2]) for s in segments)
        + b"".join(u16(0) for _ in segments)
    )
    subtable = u16(4) + u16(6 + len(body)) + u16(0) + body
    offset = 4 + 2 * 8
    header = (
        u16(0)
        + u16(2)
        + u16(0) + u16(3) + u32(offset)
        + u16(3) + u16(1) + u32(offset)
    )
    return header + subtable


def build_name_table() -> bytes:
    records_spec = [
        (1, FAMILY_NAME),
        (2, SUBFAMILY_NAME),
        (3, f"Current.{POSTSCRIPT_NAME}.1.0"),
        (4, POSTSCRIPT_NAME),
        (5, "Version 1.0"),
        (6, POSTSCRIPT_NAME),
    ]
    entries: list[tuple[int, int, int, int, bytes]] = []
    for name_id, text in records_spec:
        entries.append((1, 0, 0, name_id, text.encode("ascii")))
    for name_id, text in records_spec:
        entries.append((3, 1, 0x0409, name_id, text.encode("utf-16-be")))

    entries.sort(key=lambda e: (e[0], e[1], e[2], e[3]))
    string_data = bytearray()
    record_bytes = bytearray()
    for plat, enc, lang, nid, raw in entries:
        off = len(string_data)
        string_data.extend(raw)
        record_bytes.extend(u16(plat) + u16(enc) + u16(lang) + u16(nid) + u16(len(raw)) + u16(off))

    string_offset = 6 + len(record_bytes)
    return u16(0) + u16(len(entries)) + u16(string_offset) + bytes(record_bytes) + bytes(string_data)


def build_ttf() -> bytes:
    # Glyph 0: .notdef (empty, 1000)
    # Glyph 1: solid 1000x1000 square (opaque mask -> even digits)
    # Glyph 2: empty 1000-advance (transparent mask -> odd digits & punctuation)
    glyph_blobs = [b"", build_solid_square_glyph(), b""]
    advances = [UNITS_PER_EM, UNITS_PER_EM, UNITS_PER_EM]
    num_glyphs = len(glyph_blobs)

    glyf = bytearray()
    loca = bytearray()
    for blob in glyph_blobs:
        loca.extend(u32(len(glyf)))
        glyf.extend(blob)
    loca.extend(u32(len(glyf)))

    char_to_gid: dict[int, int] = {}
    for ch in "02468":
        char_to_gid[ord(ch)] = 1
    for ch in "13579:. ,-\u00A0\u2009\u202F":
        char_to_gid[ord(ch)] = 2

    cmap = build_cmap_format4(char_to_gid)
    name = build_name_table()
    hmtx = b"".join(u16(adv) + i16(0) for adv in advances)

    hhea = (
        u32(0x00010000)
        + i16(UNITS_PER_EM)
        + i16(0)
        + i16(0)
        + u16(UNITS_PER_EM)
        + i16(0)
        + i16(0)
        + i16(UNITS_PER_EM)
        + i16(1)
        + i16(0)
        + i16(0)
        + i16(0) * 4
        + i16(0)
        + u16(num_glyphs)
    )

    maxp = (
        u32(0x00010000)
        + u16(num_glyphs)
        + u16(4)
        + u16(1)
        + u16(0) * 2
        + u16(2)
        + u16(0) * 8
    )

    os2 = (
        u16(4)
        + i16(UNITS_PER_EM)
        + u16(400)
        + u16(5)
        + u16(0)
        + i16(650) + i16(600) + i16(0) + i16(75)
        + i16(650) + i16(600) + i16(0) + i16(350)
        + i16(50) + i16(300)
        + i16(0)
        + bytes(10)
        + u32(1) + u32(0) + u32(0) + u32(0)
        + b"CURR"
        + u16(0x0040)
        + u16(0x0020)
        + u16(0x202F)
        + i16(UNITS_PER_EM)
        + i16(0)
        + i16(0)
        + u16(UNITS_PER_EM)
        + u16(0)
        + u32(1) + u32(0)
        + i16(UNITS_PER_EM)
        + i16(UNITS_PER_EM)
        + u16(0)
        + u16(0x0020)
        + u16(1)
    )

    post = (
        u32(0x00030000)
        + i32(0)
        + i16(-100) + i16(50)
        + u32(0) * 5
    )

    def make_head(checksum_adj: int) -> bytes:
        return (
            u32(0x00010000)
            + u32(0x00010000)
            + u32(checksum_adj)
            + u32(0x5F0F3CF5)
            + u16(0x000B)
            + u16(UNITS_PER_EM)
            + struct.pack(">q", 0)
            + struct.pack(">q", 0)
            + i16(0) + i16(0) + i16(UNITS_PER_EM) + i16(UNITS_PER_EM)
            + u16(0)
            + u16(8)
            + i16(2)
            + i16(1)
            + i16(0)
        )

    tables: dict[str, bytes] = {
        "OS/2": os2,
        "cmap": cmap,
        "glyf": bytes(glyf),
        "head": make_head(0),
        "hhea": hhea,
        "hmtx": hmtx,
        "loca": bytes(loca),
        "maxp": maxp,
        "name": name,
        "post": post,
    }

    sorted_tags = sorted(tables.keys())
    num_tables = len(sorted_tags)
    search_range = 16
    entry_selector = 0
    while search_range * 2 <= num_tables * 16:
        search_range *= 2
        entry_selector += 1
    range_shift = num_tables * 16 - search_range

    def pack_all(head_bytes: bytes) -> bytes:
        tables["head"] = head_bytes
        header = u32(0x00010000) + u16(num_tables) + u16(search_range) + u16(entry_selector) + u16(range_shift)
        dir_entries = bytearray()
        body = bytearray()
        offset = 12 + num_tables * 16
        for tag in sorted_tags:
            raw = tables[tag]
            csum = calc_checksum(raw)
            dir_entries.extend(tag.encode("ascii") + u32(csum) + u32(offset) + u32(len(raw)))
            body.extend(raw)
            pad = (4 - (len(raw) % 4)) % 4
            body.extend(b"\x00" * pad)
            offset += len(raw) + pad
        return header + bytes(dir_entries) + bytes(body)

    first_pass = pack_all(make_head(0))
    adj = (0xB1B0AFBA - calc_checksum(first_pass)) & 0xFFFFFFFF
    return pack_all(make_head(adj))


def main() -> int:
    out_path = Path(__file__).resolve().parent.parent / "Fonts" / f"{POSTSCRIPT_NAME}.ttf"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    ttf_bytes = build_ttf()
    out_path.write_bytes(ttf_bytes)
    print(f"Generated {out_path} ({len(ttf_bytes)} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
