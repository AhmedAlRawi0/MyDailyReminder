"""Build or check the two bundled Qur'an assets from the pinned sources."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2] / "data/quran"
SOURCES = {
    "quran-uthmani-v1.1.xml": "c5052534d63d3856ce25413ff464d0b609f90169a202a1615aa8707efec81244",
    "quran-data-v1.0.xml": "8867c1d88191472adec9db694b3cd9f135b1a2ef580574d32cf888dcb22c5c7a",
}
PAGE_COUNT = 604
VERSE_COUNT = 6236
PRINTED_SIZE = (1300, 1859)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def make_reader():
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
    return dict(notice=notice, metadataLicense=meta.attrib, ayahs=ayahs, chapters=chapters,
                pages=starts("pages/page", PAGE_COUNT), juzs=starts("juzs/juz", 30))


def verify_pages():
    pack = ROOT / "madani.mushaf"
    with pack.open("rb") as packed:
        header_size = (PAGE_COUNT + 1) * 4
        offsets = struct.unpack(f">{PAGE_COUNT + 1}I", packed.read(header_size))
        require(offsets[0] == 0 and offsets[-1] == pack.stat().st_size - header_size,
                "Printed pack boundaries do not match its size.")
        for page, (start, end) in enumerate(zip(offsets, offsets[1:]), 1):
            require(end - start >= 24, f"Missing printed page {page}.")
            packed.seek(header_size + start)
            header = packed.read(24)
            require(header[:16] == b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR", f"Invalid printed page {page}.")
            require(struct.unpack(">2I", header[16:]) == PRINTED_SIZE, f"Printed page {page} has the wrong sheet size.")
    checksums = (ROOT / "madani.sha256").read_text().split()
    with pack.open("rb") as packed:
        digest = hashlib.sha256()
        for chunk in iter(lambda: packed.read(1024 * 1024), b""):
            digest.update(chunk)
    require(digest.hexdigest() == checksums[0], "Printed pack checksum changed.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="Regenerate the text bundle after reviewing its sources.")
    parser.add_argument("--text-only", action="store_true", help="Skip checking the printed pack during import.")
    args = parser.parse_args()
    reader = ROOT / "quran.json"
    expected = (json.dumps(make_reader(), ensure_ascii=False, separators=(",", ":")) + "\n").encode("utf-8")
    if args.write:
        reader.write_bytes(expected)
    else:
        require(reader.read_bytes() == expected, "Bundled Quran text or mapping differs from the sources.")
    if not args.text_only:
        verify_pages()
    print(f"Verified {VERSE_COUNT:,} ayahs and {PAGE_COUNT} page boundaries.")


if __name__ == "__main__":
    main()
