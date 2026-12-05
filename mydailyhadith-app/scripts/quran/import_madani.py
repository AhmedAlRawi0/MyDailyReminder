"""Render the official King Fahd Complex Hafs Illustrator ZIP to an offline PNG pack.

Usage: python3 scripts/quran/import_madani.py ARCHIVE RENDERER
The archive can be '-' for stdin. Compile the renderer with swiftc on macOS.
"""
import argparse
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


def read_exact(handle, size):
    data = handle.read(size)
    if len(data) != size:
        raise ValueError("Unexpected end of input.")
    return data


def import_pages(archive, renderer, output):
    source_hash = hashlib.sha256()
    offsets = [0]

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
        output.write(png)
        offsets.append(output.tell() - HEADER_BYTES)

    for chunk in iter(lambda: archive.read(1024 * 1024), b""):
        source_hash.update(chunk)
    if source_hash.hexdigest() != ARCHIVE_SHA256 or len(offsets) != PAGE_COUNT + 1:
        raise ValueError("Official archive checksum or page count differs.")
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
