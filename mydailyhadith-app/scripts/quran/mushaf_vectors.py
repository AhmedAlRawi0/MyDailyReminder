"""Pack the pinned 1441H Madani SVG outlines. Uses only the Python standard library."""
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re
import struct
import tarfile
import xml.etree.ElementTree as ET
import zlib

from mushaf_layout import ayah_key, letters, require, word_starts


PAGES = 604
WIDTH, HEIGHT = 345, 550
PRECISION = 1000
MAGIC = b"MDHVEC01"
HEADER = len(MAGIC) + (PAGES + 1) * 4
ARCHIVE_HASH = "afb6429981e41d843b4c3ab24f2074e95f9b658135e931488872ef6613c3c655"
ROOT = Path(__file__).resolve().parents[2] / "data/quran"
PACK = ROOT / "madani.vector"
NUMBER = r"[+-]?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?"
TOKEN = re.compile(r"[CcHhLlMmQqSsVvZz]|" + NUMBER)
SEPARATOR = re.compile(r"[\s,]*")
TRANSFORM = re.compile(r"(matrix|translate|scale)\(([^()]+)\)")
IDENTITY = (1, 0, 0, 1, 0, 0)
ARITY = dict(M=2, L=2, H=1, V=1, C=6, S=4, Q=4, Z=0)


def compose(left, right):
    a, b, c, d, e, f = left
    g, h, i, j, k, l = right
    return (a*g + c*h, b*g + d*h, a*i + c*j, b*i + d*j,
            a*k + c*l + e, b*k + d*l + f)


def transform(text):
    position = 0
    result = IDENTITY
    for match in TRANSFORM.finditer(text):
        require(not text[position:match.start()].strip(), f"Unsupported transform: {text}")
        values = tuple(float(s) for s in re.split(r"[\s,]+", match[2].strip()))
        if match[1] == "matrix" and len(values) == 6:
            matrix = values
        elif match[1] == "translate" and len(values) in (1, 2):
            matrix = (1, 0, 0, 1, values[0], values[1] if len(values) == 2 else 0)
        elif match[1] == "scale" and len(values) in (1, 2):
            matrix = (values[0], 0, 0, values[-1], 0, 0)
        else:
            raise ValueError(f"Unsupported transform: {text}")
        result = compose(result, matrix)
        position = match.end()
    require(not text[position:].strip(), f"Unsupported transform: {text}")
    return result


def commands(path, matrix):
    # Expand the SVG shorthand before applying the complete affine transform.
    tokens = []
    position = 0
    for match in TOKEN.finditer(path):
        require(SEPARATOR.fullmatch(path[position:match.start()]), "Unsupported SVG path data.")
        tokens.append(match[0])
        position = match.end()
    require(SEPARATOR.fullmatch(path[position:]), "Unsupported SVG path data.")
    require(tokens and tokens[0].upper() == "M", "Path has no initial move.")

    a, b, c, d, e, f = matrix
    x = y = start_x = start_y = 0
    control = None
    command = None
    index = 0
    while index < len(tokens):
        token = tokens[index]
        if token.isalpha():
            command = token
            index += 1
        require(command is not None, "Unexpected SVG path coordinates.")
        kind = command.upper()
        count = ARITY[kind]
        require(index + count <= len(tokens), "Truncated SVG path.")
        points = [float(n) for n in tokens[index:index + count]]
        index += count
        dx, dy = (x, y) if command.islower() else (0, 0)
        if kind == "Z":
            x, y = start_x, start_y
            control = None
            command = None
            yield 4, ()
            continue
        if kind == "H":
            kind, points = "L", [points[0] + dx, y]
        elif kind == "V":
            kind, points = "L", [x, points[0] + dy]
        else:
            points = [coordinate + (dy if n % 2 else dx) for n, coordinate in enumerate(points)]
        if kind == "S":
            first = [2*x - control[0], 2*y - control[1]] if control else [x, y]
            kind, points = "C", first + points
        control = points[-4:-2] if kind == "C" else None
        x, y = points[-2:]
        if kind == "M":
            start_x, start_y = x, y
            command = "l" if command == "m" else "L"
        xy = []
        for px, py in zip(points[::2], points[1::2]):
            xy.extend((round((a*px + c*py + e) * PRECISION), round((b*px + d*py + f) * PRECISION)))
        yield "MLQC".index(kind), xy


def contours(node, page, matrix=IDENTITY):
    classes = node.get("class", "").split()
    tag = node.tag.removeprefix("{http://www.w3.org/2000/svg}")
    if tag == "path" and node.get("data-kind") in {"running_head", "page_number"}:
        # The reader supplies the running heads and folio in its own chrome.
        return
    if tag == "g" and "division-mark" in classes and node.get("data-mark") == "hizb":
        # The marginal rosette is outside the reading column. Keep the inline signs.
        return
    matrix = compose(matrix, transform(node.get("transform", "")))
    if tag in {"svg", "g"}:
        require(not (node.attrib.keys() & {"clip-path", "mask", "style", "opacity"}), f"Page {page} has styled artwork.")
        for child in node:
            yield from contours(child, page, matrix)
    else:
        require(tag == "path" and node.get("fill-rule") == "evenodd" and node.get("fill") == "#231f20"
                and not (node.attrib.keys() & {"clip-path", "mask", "style", "opacity", "stroke"}),
                f"Page {page} has unsupported artwork: {tag} {list(node.attrib)}.")
        yield list(commands(node.attrib["d"], matrix))


def path_batches(paths):
    # Nearby shapes get separate even-odd fills. Combining only disjoint bounds
    # reduces draw calls without cancelling intersecting ink or counters.
    bins = defaultdict(list)
    batches = []
    cell = 16 * PRECISION
    for path in paths:
        coordinates = [coordinate for _, points in path for coordinate in points]
        xs, ys = coordinates[::2], coordinates[1::2]
        x0, y0, x1, y1 = min(xs), min(ys), max(xs), max(ys)
        cells = [(x, y) for x in range(x0 // cell, x1 // cell + 1)
                 for y in range(y0 // cell, y1 // cell + 1)]
        occupied = {group for key in cells for a, b, c, d, group in bins[key]
                    if x0 <= c and a <= x1 and y0 <= d and b <= y1}
        group = next((g for g in range(len(batches)) if g not in occupied), len(batches))
        if group == len(batches):
            batches.append([])
        batches[group].extend(path)
        for key in cells:
            bins[key].append((x0, y0, x1, y1, group))
    return batches


def write_signed(output, value):
    value = 2 * value if value >= 0 else -2 * value - 1
    while value >= 128:
        output.append((value & 127) | 128)
        value >>= 7
    output.append(value)


def word_regions(xml, index, page, ayahs, start, end, lines):
    require(index["page"] == page and index["view_box"] == f"0 0 {WIDTH} {HEIGHT}", f"Bad word index: {page}.")
    words = index["words"]
    svg_words = {g.get("data-word-key"): g for g in xml.iter() if g.get("data-word-key") is not None}
    require(all(len(word_starts(ayahs[i])) == len(lines[i]) for i in range(start, end)), f"Line coverage differs on page {page}.")
    expected = [(f"{ayah_key(ayahs[i])}:{j}", spelling, row, i)
                for i in range(start, end)
                for j, ((_, spelling), row) in enumerate(zip(word_starts(ayahs[i]), lines[i]), 1)]
    require(len(svg_words) == len(words) == len(expected), f"Word coverage differs on page {page}.")
    regions = {}
    for word, (key, spelling, row, i) in zip(words, expected):
        svg_word = svg_words[key]
        require(word["word_key"] == key and word["line"] == row and svg_word.get("data-w") == str(word["w"])
                and letters(svg_word.attrib["data-rasm-uthmani"]) == letters(word["rasm_uthmani"]) == spelling,
                f"Artwork does not match the pinned text at {key}.")
        x0, y0, x1, y1 = word["box"]
        require(0 <= x0 < x1 <= WIDTH and 0 <= y0 < y1 <= HEIGHT, f"Invalid word box at {key}: {word['box']}.")
        if (i, row) in regions:
            a, b, c, d = regions[i, row]
            x0, y0, x1, y1 = min(a, x0), min(b, y0), max(c, x1), max(d, y1)
        regions[i, row] = [x0, y0, x1, y1]
    markers = {g.get("data-ayah-key") for g in xml.iter() if "ayah-mark" in g.get("class", "").split()}
    require(markers == {ayah_key(a) for a in ayahs[start:end]}, f"Verse seals differ on page {page}.")
    return regions


def encode_page(svg, index, page, edition, lines):
    xml = ET.fromstring(svg)
    require(xml.get("data-page") == str(page) and xml.get("data-edition") == "kfgqpc-1441"
            and xml.get("viewBox") == f"0 0 {WIDTH} {HEIGHT}", f"Unexpected SVG edition/frame on page {page}.")
    start = edition["pages"][page - 1]
    end = (edition["pages"] + [len(edition["ayahs"])])[page]
    regions = word_regions(xml, index, page, edition["ayahs"], start, end, lines)
    paths = list(contours(xml, page))
    require(paths and regions, f"No vectors or text regions on page {page}.")
    batches = path_batches(paths)
    body = bytearray(struct.pack(">HH", len(regions), len(batches)))
    for (verse, _), box in regions.items():
        body.extend(struct.pack(">H4H", verse, *(round(n * 100) for n in box)))
    for batch in batches:
        body.extend(struct.pack(">I", len(batch)))
        x = y = 0
        for opcode, points in batch:
            body.append(opcode)
            for next_x, next_y in zip(points[::2], points[1::2]):
                write_signed(body, next_x - x)
                write_signed(body, next_y - y)
                x, y = next_x, next_y
    return struct.pack(">I", len(body)) + zlib.compress(body, level=9)


def digest(file):
    sha = hashlib.sha256()
    with file.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            sha.update(chunk)
    return sha.hexdigest()


def import_archive(archive):
    require(digest(archive) == ARCHIVE_HASH, "The publisher outline archive does not match v2.0.0.")
    # Use the same independently verified edition and line coordinates as build.py.
    from build import make_reader
    edition = make_reader()
    lines = json.loads((ROOT / "madani-layout-source.json").read_bytes())["lines"]
    pending = {}
    offsets = [0]
    checksums = {}
    temporary = PACK.with_suffix(".tmp")
    try:
        with tarfile.open(archive, "r|gz") as members, temporary.open("wb") as output:
            output.write(bytes(HEADER))
            for member in members:
                name = member.name.split("/", 1)[-1]
                if name == "CHECKSUMS.txt":
                    checksums = {name: sha for sha, name in (line.split() for line in
                                 members.extractfile(member).read().decode().splitlines())}
                elif re.fullmatch(r"index/by-page/\d{3}\.json|pages/\d{3}\.svg", name):
                    data = members.extractfile(member).read()
                    require(hashlib.sha256(data).hexdigest() == checksums.get(name), f"Damaged publisher file: {name}.")
                    number = int(Path(name).stem)
                    if name.startswith("index/"):
                        pending[number] = json.loads(data)
                    else:
                        require(number == len(offsets), "Expected continuous page order.")
                        encoded = encode_page(data, pending.pop(number), number, edition, lines)
                        output.write(encoded)
                        offsets.append(offsets[-1] + len(encoded))
            require(len(offsets) == PAGES + 1 and not pending, "Publisher pack does not cover all pages.")
            output.seek(0)
            output.write(MAGIC + struct.pack(f">{PAGES + 1}I", *offsets))
        temporary.replace(PACK)
        print(f"{digest(PACK)}  {PACK.name} ({PACK.stat().st_size:,} bytes)")
    finally:
        temporary.unlink(missing_ok=True)


def verify_pack():
    expected = (ROOT / "madani-vector.sha256").read_text().split()[0]
    require(digest(PACK) == expected, "The bundled Madani artwork checksum changed.")
    with PACK.open("rb") as file:
        require(file.read(len(MAGIC)) == MAGIC, "Unknown Madani vector format.")
        offsets = struct.unpack(f">{PAGES + 1}I", file.read(HEADER - len(MAGIC)))
        require(offsets[0] == 0 and offsets[-1] + HEADER == PACK.stat().st_size
                and all(b - a > 4 for a, b in zip(offsets, offsets[1:])), "Incomplete Madani vector pages.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path, help="Unmodified Quran.ws Hafs KFGQPC words v2.0.0 tar.gz")
    import_archive(parser.parse_args().archive)
