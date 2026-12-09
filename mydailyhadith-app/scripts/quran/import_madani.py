"""Render the official King Fahd Complex Hafs Illustrator ZIP to an offline PNG pack.

Usage: python3 scripts/quran/import_madani.py ARCHIVE RENDERER
The archive can be '-' for stdin. Compile the renderer with swiftc on macOS.
"""
import argparse
from collections import deque
import hashlib
from pathlib import Path
import re
import struct
import subprocess
import sys
import tempfile
import zlib

ROOT = Path(__file__).resolve().parents[2]
# The publisher's SHA-256, as listed beside the Hafs download.
ARCHIVE_SHA256 = "c2fa8d93a7c4f689b58eb32756e1ae56cd1b7ce4826f63e09723be8b092224fb"
PAGE = re.compile(r"1441-mushaf-hafs-ai/(\d{3})___Hafs39__DM\.ai")
PAGE_COUNT = 604
HEADER_BYTES = (PAGE_COUNT + 1) * 4
HIZB_MARKER_COUNT = 239
# Fixed outer cartouche dimensions in the verified 1441H edition. Taller
# cartouches combine a hizb with a juz or a sajdah. The in-line signs stay intact.
HIZB_MARKER_HEIGHTS = {241, 242, 376, 377, 403, 404}
GREEN_INDICES = bytes(bool(pixel & 0x88) for pixel in range(256))
HIGH_INDEX = bytes(pixel >> 4 for pixel in range(256))
LOW_INDEX = bytes(pixel & 15 for pixel in range(256))
GREEN_RUN = re.compile(rb"[\x08-\x0f]+")
# The same inset for each leaf keeps all actual ink and the remaining margin signs.
CROP = (80, 70, 1220, 1770)


def read_exact(handle, size):
    data = handle.read(size)
    if len(data) != size:
        raise ValueError("Unexpected end of input.")
    return data


def read_sheet(png, page):
    width, height = struct.unpack_from(">2I", png, 16)
    palette_end = 93
    length, kind = struct.unpack_from(">I4s", png, palette_end)
    if (width, height) != (1300, 1859) or png[24:29] != bytes([4, 3, 0, 0, 0]) or kind != b"IDAT":
        raise ValueError(f"Unexpected indexed sheet: {page}.")
    start, end = palette_end + 8, palette_end + 8 + length
    stride = width // 2 + 1
    rows = zlib.decompress(png[start:end])
    if len(rows) != height * stride or any(rows[::stride]) or png[end + 8:end + 12] != b"IEND":
        raise ValueError(f"Unexpected scanline format: {page}.")
    return bytearray(rows)


def erase_hizb_marker(rows, page, stride, height):
    outer_column = 548 if page % 2 else 43
    blank = bytes(59)
    runs = []
    for row in range(height):
        offset = row * stride + 1 + outer_column
        if rows[offset:offset + len(blank)].translate(GREEN_INDICES) != blank:
            if runs and row - runs[-1][1] <= 3:
                runs[-1][1] = row
            else:
                runs.append([row, row])
    marker = [(top, bottom) for top, bottom in runs if bottom - top + 1 in HIZB_MARKER_HEIGHTS]
    if not marker:
        return False
    [(top, bottom)] = marker
    paper = bytes([0x77]) * (len(blank) + 2)
    for row in range(top - 2, bottom + 3):
        offset = row * stride + outer_column
        rows[offset:offset + len(paper)] = paper
    return True


def erase_contour(pixels, page):
    # Follow the green frame from its top band. Verse medallions, surah
    # headings and other details are separate components inside the frame.
    runs = [[match.span() for match in GREEN_RUN.finditer(row)] for row in pixels]
    band = range(420, 500) if page <= 2 else range(160, 235)
    width, row, first, last = max(
        (last - first, row, first, last)
        for row in band for first, last in runs[row]
    )
    if width < (700 if page <= 2 else 850):
        raise ValueError(f"Missing contour seed: {page}.")
    pending = deque([(row, first, last)])
    seen = {(row, first, last)}
    while pending:
        row, first, last = pending.popleft()
        pixels[row][first:last] = b"\x07" * (last - first)
        for neighbor in (row - 1, row + 1):
            if not 0 <= neighbor < len(pixels):
                continue
            for start, end in runs[neighbor]:
                entry = (neighbor, start, end)
                if start >= last:
                    break
                if end > first and entry not in seen:
                    seen.add(entry)
                    pending.append(entry)


def png_chunk(kind, data):
    payload = kind + data
    return struct.pack(">I", len(data)) + payload + struct.pack(">I", zlib.crc32(payload))


def reading_sheet(png, page):
    width, height = struct.unpack_from(">2I", png, 16)
    rows = read_sheet(png, page)
    stride = width // 2 + 1
    removed = erase_hizb_marker(rows, page, stride, height)
    pixels = []
    for row in range(height):
        indexed = rows[row * stride + 1:(row + 1) * stride]
        expanded = bytearray(width)
        expanded[::2] = indexed.translate(HIGH_INDEX)
        expanded[1::2] = indexed.translate(LOW_INDEX)
        pixels.append(expanded)
    erase_contour(pixels, page)
    left, top, right, bottom = CROP
    scanlines = bytearray()
    for y, row in enumerate(pixels):
        discarded = row[:left] + row[right:] if top <= y < bottom else row
        if discarded.count(7) != len(discarded):
            raise ValueError(f"Crop would remove printed ink: {page}, row {y}.")
        if top <= y < bottom:
            scanlines.append(0)
            scanlines.extend(a << 4 | b for a, b in zip(row[left:right:2], row[left + 1:right:2]))
    header = struct.pack(">2I", right - left, bottom - top) + png[24:29]
    return (png[:8] + png_chunk(b"IHDR", header) + png[33:93]
            + png_chunk(b"IDAT", zlib.compress(scanlines, level=9))
            + png_chunk(b"IEND", b"")), removed


def import_pages(archive, renderer, output):
    source_hash = hashlib.sha256()
    offsets = [0]
    removed = 0

    def read(size):
        data = read_exact(archive, size)
        source_hash.update(data)
        return data

    output.write(bytes(HEADER_BYTES))
    while True:
        signature = read(4)
        if signature == b"PK\x01\x02":
            break
        if signature != b"PK\x03\x04":
            raise ValueError("Expected a ZIP file entry.")
        _, flags, method, _, _, crc, length, size, name_length, extra_length = struct.unpack("<5H3I2H", read(26))
        name = read(name_length).decode("utf-8")
        read(extra_length)
        if flags & 9 or method not in (0, 8):
            raise ValueError(f"Unexpected ZIP encoding for {name}.")
        if max(length, size) > 10_000_000:
            raise ValueError(f"Unexpected ZIP entry size for {name}.")
        data = read(length)
        if name.endswith("/") and not size:
            continue
        match = PAGE.fullmatch(name)
        if not match or int(match[1]) != len(offsets):
            raise ValueError(f"Unexpected page entry: {name}.")
        pdf = zlib.decompress(data, -15) if method == 8 else data
        if len(pdf) != size or zlib.crc32(pdf) != crc:
            raise ValueError(f"Damaged page: {name}.")
        renderer.stdin.write(struct.pack(">I", len(pdf)) + pdf)
        renderer.stdin.flush()
        png = read_exact(renderer.stdout, struct.unpack(">I", read_exact(renderer.stdout, 4))[0])
        if not png.startswith(b"\x89PNG\r\n\x1a\n"):
            raise ValueError(f"Page did not render: {name}.")
        png, hid_marker = reading_sheet(png, len(offsets))
        removed += hid_marker
        output.write(png)
        offsets.append(output.tell() - HEADER_BYTES)

    for chunk in iter(lambda: archive.read(1024 * 1024), b""):
        source_hash.update(chunk)
    if source_hash.hexdigest() != ARCHIVE_SHA256 or len(offsets) != PAGE_COUNT + 1 or removed != HIZB_MARKER_COUNT:
        raise ValueError("Official archive checksum, page count, or hizb marker count differs.")
    output.seek(0)
    output.write(struct.pack(f">{len(offsets)}I", *offsets))
    renderer.stdin.close()
    if renderer.wait() != 0:
        raise ValueError("Renderer failed.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive")
    parser.add_argument("renderer")
    arguments = parser.parse_args()
    destination = ROOT / "data/quran/madani.mushaf"
    archive = sys.stdin.buffer if arguments.archive == "-" else open(arguments.archive, "rb")
    with archive, tempfile.TemporaryDirectory(dir=destination.parent) as work:
        converted = Path(work) / destination.name
        with converted.open("w+b") as output:
            with subprocess.Popen([arguments.renderer], stdin=subprocess.PIPE, stdout=subprocess.PIPE) as renderer:
                try:
                    import_pages(archive, renderer, output)
                except BaseException:
                    renderer.terminate()
                    raise
        # Publish only after verifying the full source archive.
        converted.replace(destination)
    print(f"Verified and bundled {PAGE_COUNT} Madani pages ({destination.stat().st_size:,} bytes).")


if __name__ == "__main__":
    main()
