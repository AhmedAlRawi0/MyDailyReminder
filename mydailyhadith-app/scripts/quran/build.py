"""Build or check the two bundled Qur'an assets from the pinned sources."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import struct
import xml.etree.ElementTree as ET
import zlib
from mushaf_layout import import_index, layout_from_index
from mushaf_vectors import verify_pack

ROOT = Path(__file__).resolve().parents[2] / "data/quran"
SOURCES = {
    "quran-uthmani-v1.1.xml": "c5052534d63d3856ce25413ff464d0b609f90169a202a1615aa8707efec81244",
    "quran-data-v1.0.xml": "8867c1d88191472adec9db694b3cd9f135b1a2ef580574d32cf888dcb22c5c7a",
}
PAGE_COUNT = 604
VERSE_COUNT = 6236
PRINTED_SIZE = (1140, 1700)
READING_HEIGHT = 1672
READING_TOP = 14
BASE_HALF_WIDTH = 491
HEADING_END = 108
FOOTER_START = 1600
LAYOUT_HASH = "59efb5f850849e81d1f301ea804d966f80b1e5e3524fa8195fddeaf449ac41c6"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def make_reader(import_directory=None):
    text, metadata = ((ROOT / "source" / name).read_bytes() for name in SOURCES)
    for (name, checksum), data in zip(SOURCES.items(), (text, metadata)):
        require(hashlib.sha256(data).hexdigest() == checksum, f"Source changed: {name}")

    meta = ET.fromstring(metadata)
    suras = ET.fromstring(text).findall("sura")
    sura_metadata = meta.findall("suras/sura")
    require(len(suras) == len(sura_metadata) == 114, "Expected 114 surahs.")
    ayahs, chapters, positions = [], [], {}
    for number, (sura, details) in enumerate(zip(suras, sura_metadata), 1):
        rows = sura.findall("aya")
        require(int(sura.get("index")) == int(details.get("index")) == number, "Surahs are out of order.")
        require(int(details.get("start")) == len(ayahs) and len(rows) == int(details.get("ayas")),
                f"Incorrect surah offset or count for {number}.")
        chapters.append(dict(number=number, arabic=sura.get("name"), transliteration=details.get("tname"), start=len(ayahs)))
        for index, entry in enumerate(rows, 1):
            require(int(entry.get("index")) == index and entry.get("text"), f"Invalid ayah {number}:{index}.")
            positions[number, index] = len(ayahs)
            ayah = dict(chapter=number, number=index, text=entry.get("text"))
            if "bismillah" in entry.attrib:
                require(index == 1 and number not in (1, 9), "Unexpected Basmala.")
                ayah["bismillah"] = entry.get("bismillah")
            ayahs.append(ayah)
    require(len(ayahs) == VERSE_COUNT, "Expected 6,236 ayahs.")
    require(sum("bismillah" in ayah for ayah in ayahs) == 112, "A surah opening is missing.")

    def starts(path, total):
        items = meta.findall(path)
        require([int(item.get("index")) for item in items] == list(range(1, total + 1)), f"Invalid {path} numbering.")
        starts = [positions[int(item.get("sura")), int(item.get("aya"))] for item in items]
        require(starts[0] == 0 and starts == sorted(set(starts)), f"Invalid {path} boundaries.")
        return starts

    # Retain the source copyright and license notice in the distributed data itself.
    notice = text.split(b"<!--", 1)[1].split(b"-->", 1)[0].decode("utf-8")
    juzs = starts("juzs/juz", 30)
    hizbs = starts("hizbs/quarter", 240)[::4]
    require(hizbs[::2] == juzs, "Hizb and juz boundaries disagree.")
    starts("pages/page", PAGE_COUNT)
    source = ROOT / "madani-layout-source.json"
    if import_directory is None:
        coordinates = source.read_bytes()
    else:
        index = import_index(import_directory, ayahs)
        coordinates = (json.dumps(index, separators=(",", ":")) + "\n").encode("utf-8")
    require(hashlib.sha256(coordinates).hexdigest() == LAYOUT_HASH, "The pinned Madani line coordinates changed.")
    pages, layout = layout_from_index(json.loads(coordinates), ayahs)
    if import_directory is not None:
        source.write_bytes(coordinates)
    return dict(notice=notice, metadataLicense=meta.attrib, ayahs=ayahs, chapters=chapters,
                pages=pages, juzs=juzs, hizbs=hizbs, layout=layout)


def reading_window(png, page):
    width, height = PRINTED_SIZE
    length, kind = struct.unpack_from(">I4s", png, 93)
    require(kind == b"IDAT", f"Missing sheet pixels for page {page}.")
    rows = zlib.decompress(png[101:101 + length])
    stride = width // 2 + 1
    require(len(rows) == stride * height and not any(rows[::stride]), f"Invalid pixels for page {page}.")
    left, right = width, 0
    for y in range(height):
        row = rows[y * stride + 1:(y + 1) * stride]
        first = len(row) - len(row.lstrip(b"\x77"))
        if first == len(row):
            continue
        require(READING_TOP <= y < READING_TOP + READING_HEIGHT, f"Reading crop would cut page {page}.")
        left = min(left, 2 * first)
        right = max(right, 2 * len(row.rstrip(b"\x77")))
    # The opening panels are centered already. The other pages carry the
    # original mirrored binding margins, so fit around the text column.
    center = 570 if page <= 2 else (491 if page % 2 else 649)
    half = max(BASE_HALF_WIDTH, center - left + 8, right - center + 8)
    window = dict(x=center - half, y=READING_TOP, width=2 * half, height=READING_HEIGHT)
    window["headings"] = heading_positions(rows, stride, page, center) if page > 2 else []
    return window


def heading_positions(rows, stride, page, center):
    for cut in (HEADING_END, FOOTER_START):
        for row in (cut - 1, cut):
            require(not rows[row * stride + 1:(row + 1) * stride].strip(b"\x77"),
                    f"Full-screen band would split printed ink on page {page}.")
    occupied = set()
    body_left, body_right = PRINTED_SIZE[0], 0
    # Standalone margin notes sit outside this band and do not set the title alignment.
    start, end = (center - 467) // 2, (center + 467) // 2
    for y in range(READING_TOP, FOOTER_START):
        offset = y * stride + 1
        if y < HEADING_END:
            row = rows[offset:offset + stride - 1]
            occupied.update(i for i, pair in enumerate(row) if pair != 0x77)
        else:
            row = rows[offset + start:offset + end]
            first = len(row) - len(row.lstrip(b"\x77"))
            if first < len(row):
                body_left = min(body_left, 2 * (start + first))
                body_right = max(body_right, 2 * (start + len(row.rstrip(b"\x77"))))
    columns = sorted(occupied)
    left_edge, right_edge = columns[0], columns[-1] + 1
    # The rightmost wide break preceding a title separates the juz from
    # the surah names. The left section can contain several surah names.
    gaps = [(a, b) for a, b in zip(columns, columns[1:]) if b - a >= 14 and 40 <= right_edge - b <= 165]
    require(gaps, f"Could not separate the headings on page {page}.")
    last_left, first_right = gaps[-1]
    left_width = 2 * (last_left + 1 - left_edge)
    right_width = 2 * (right_edge - first_right)
    require(body_left + left_width < body_right - right_width, f"Headings would overlap on page {page}.")
    return [dict(source=2 * left_edge, width=left_width, destination=body_left),
            dict(source=2 * first_right, width=right_width, destination=body_right - right_width)]


def verify_pages():
    pack = ROOT / "madani.mushaf"
    palettes = json.loads((ROOT / "madani-palettes.json").read_text())
    tokens = json.loads((ROOT.parents[1] / "design/tokens.json").read_text())
    colors = {token["name"]: token["value"] for token in tokens["color"]["tokens"]}
    require(set(palettes) == {"day", "night"}, "Expected two Madani palettes.")
    for name, appearance in (("day", "light"), ("night", "dark")):
        palette = palettes[name]
        require(len(palette) == 16 and all(re.fullmatch("[0-9a-f]{6}", color) for color in palette),
                f"Invalid {name} Madani palette.")
        require(palette[0] == colors["ink"][appearance].lstrip("#")
                and palette[7] == colors["paper"][appearance].lstrip("#"),
                f"Madani {name} ink and paper differ from the design tokens.")
    windows = []
    with pack.open("rb") as packed:
        header_size = (PAGE_COUNT + 1) * 4
        offsets = struct.unpack(f">{PAGE_COUNT + 1}I", packed.read(header_size))
        require(offsets[0] == 0 and offsets[-1] == pack.stat().st_size - header_size,
                "Printed pack boundaries do not match its size.")
        for page, (start, end) in enumerate(zip(offsets, offsets[1:]), 1):
            require(end - start >= 93, f"Missing printed page {page}.")
            packed.seek(header_size + start)
            png = packed.read(end - start)
            header = png[:41]
            require(header[:16] == b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR", f"Invalid printed page {page}.")
            require(struct.unpack(">2I", header[16:24]) == PRINTED_SIZE, f"Printed page {page} has the wrong sheet size.")
            require(header[24:29] == bytes([4, 3, 0, 0, 0])
                    and header[33:41] == b"\x00\x00\x00\x30PLTE", f"Printed page {page} is not a 16-color sheet.")
            windows.append(reading_window(png, page))
    checksums = (ROOT / "madani.sha256").read_text().split()
    with pack.open("rb") as packed:
        digest = hashlib.sha256()
        for chunk in iter(lambda: packed.read(1024 * 1024), b""):
            digest.update(chunk)
    require(digest.hexdigest() == checksums[0], "Printed pack checksum changed.")
    return windows


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="Regenerate the text bundle after reviewing its sources.")
    parser.add_argument("--text-only", action="store_true", help="Skip legacy print checks during import.")
    parser.add_argument("--verify-print", action="store_true", help="Also verify the archived raster pack.")
    parser.add_argument("--import-layout", type=Path,
                        help="Validate the two pinned Quran.ws index files in this directory and extract their coordinates.")
    args = parser.parse_args()
    require(not args.import_layout or args.write, "--import-layout requires --write.")
    reader = ROOT / "quran.json"
    expected = (json.dumps(make_reader(args.import_layout), ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")
    if args.write:
        reader.write_bytes(expected)
    else:
        require(reader.read_bytes() == expected, "Bundled Quran text or mapping differs from the sources.")
    if not args.text_only:
        verify_pack()
    if args.verify_print and not args.text_only:
        windows = (json.dumps(verify_pages(), separators=(",", ":")) + "\n").encode("utf-8")
        layout = ROOT / "madani-windows.json"
        if args.write:
            layout.write_bytes(windows)
        else:
            require(layout.read_bytes() == windows, "Reading windows differ from the verified print pack.")
    print(f"Verified {VERSE_COUNT:,} ayahs, {PAGE_COUNT} Madani page references, and 60 hizbs.")


if __name__ == "__main__":
    main()
