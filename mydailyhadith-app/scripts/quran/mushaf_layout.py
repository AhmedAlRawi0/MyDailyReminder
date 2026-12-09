"""Validate word coordinates and lay out the verbatim Tanzil source."""
from collections import defaultdict
import hashlib
import json
import re
import unicodedata


INDEX_HASHES = {
    "words.json": "12219c425666a5f9ee129297cc10f501a36a8f676b20bb1b960d2ffd127b85aa",
    "pages.json": "43d1d7ebaf009340d943a4d43bcbddfedd2c649a8410a37ee276cb7f7520d60c",
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def letters(text):
    # Compare spelling across the two encodings. The emitted text never uses this form.
    return "".join(c for c in unicodedata.normalize("NFKD", text)
                   if unicodedata.category(c) == "Lo").translate(str.maketrans("ٱى", "اي"))


def word_starts(ayah):
    matches = [m for m in re.finditer(r"\S+", ayah["text"]) if letters(m.group())]
    pairs = [(m.start(), letters(m.group())) for m in matches]
    if (ayah["chapter"], ayah["number"]) == (15, 7):
        # The print index treats لَوْ مَا as one word. Keep the source space.
        require([text for _, text in pairs[:2]] == ["لو", "ما"], "Unexpected word alignment in 15:7.")
        pairs[:2] = [(pairs[0][0], pairs[0][1] + pairs[1][1])]
    require(pairs, "Ayah has no source words.")
    pairs[0] = (0, pairs[0][1])
    return pairs


def ayah_key(ayah):
    return f'{ayah["chapter"]}:{ayah["number"]}'


def import_index(directory, ayahs):
    indexes = {}
    for name, sha in INDEX_HASHES.items():
        data = (directory / name).read_bytes()
        require(hashlib.sha256(data).hexdigest() == sha, f"Unexpected Quran.ws {name} release.")
        indexes[name] = json.loads(data)

    words = indexes["words.json"]
    pages = indexes["pages.json"]["pages"]
    require(words["fields"] == ["word_key", "w", "page", "line", "rasm_uthmani", "search"],
            "Unexpected word index fields.")
    require([p["page"] for p in pages] == list(range(1, 605)), "Incomplete print page index.")
    ayah_positions = {ayah_key(a): i for i, a in enumerate(ayahs)}
    grouped = defaultdict(list)
    for key, _, page, line, spelling, _ in words["rows"]:
        ayah, number = key.rsplit(":", 1)
        grouped[ayah].append((int(number), page, line, spelling))
    require(set(grouped) == set(ayah_positions), "The print and Tanzil ayah identifiers differ.")
    first_by_page = {
        p["page"]: ayah_positions[p["first_ayah"]]
        for p in pages
    }
    lines = []
    page_index = 1
    for i, a in enumerate(ayahs):
        key = ayah_key(a)
        if i == first_by_page.get(page_index + 1):
            page_index += 1
        source = word_starts(a)
        entries = grouped[key]
        require(len(entries) == len(source), f"Word count disagrees at {key}.")
        for number, ((_, source_word), (rank, page, line, printed_word)) in enumerate(zip(source, entries), 1):
            require(rank == number and page == page_index and 1 <= line <= pages[page - 1]["lines"],
                    f"Invalid printed position for word {key}:{number}.")
            require(source_word == letters(printed_word), f"Word spelling disagrees at {key}:{number}.")
        lines.append([line for _, _, line, _ in entries])
    for p in pages:
        entries = [key for key, rows in grouped.items() if rows[0][1] == p["page"]]
        require(len(entries) == p["ayahs"] and entries[-1] == p["last_ayah"],
                f"End of page {p['page']} disagrees with the index.")
    return {
        "edition": "quran-ws/hafs-kfgqpc/v2.0.0",
        "pages": [[first_by_page[p["page"]], p["lines"], p["banners"]] for p in pages],
        "lines": lines,
    }


def layout_from_index(index, ayahs):
    """Only word coordinates enter this function. All text comes from Tanzil."""
    pages = index["pages"]
    require(len(pages) == 604 and len(index["lines"]) == len(ayahs), "Incomplete print layout.")
    starts = [p[0] for p in pages]
    require(starts[0] == 0 and starts == sorted(set(starts)), "Invalid print page starts.")
    layout = []
    for page, (first, count, banners) in enumerate(pages):
        end = starts[page + 1] if page + 1 < len(starts) else len(ayahs)
        require(count == (8 if page < 2 else 15), f"Unexpected row count on page {page + 1}.")
        rows = [None] * count
        seen_banners = []
        previous = 0
        for offset in range(first, end):
            ayah = ayahs[offset]
            source = ayah["text"]
            starts_in_ayah = [start for start, _ in word_starts(ayah)]
            line_numbers = index["lines"][offset]
            require(len(starts_in_ayah) == len(line_numbers), f'Word count disagrees at {ayah_key(ayah)}.')
            if ayah["number"] == 1:
                first_line = line_numbers[0] - 1
                bismillah = "bismillah" in ayah
                banner = first_line - (2 if bismillah else 1)
                require(banner >= 0 and rows[banner] is None, f'Invalid surah heading at {ayah_key(ayah)}.')
                rows[banner] = dict(kind="surah", value=ayah["chapter"])
                if bismillah:
                    require(rows[banner + 1] is None, f'Invalid Basmala at {ayah_key(ayah)}.')
                    rows[banner + 1] = dict(kind="bismillah", value=offset)
                seen_banners.append(ayah["chapter"])
            for word, (start, line) in enumerate(zip(starts_in_ayah, line_numbers)):
                require(max(previous, 1) <= line <= count, f'Invalid reading order at {ayah_key(ayah)}.')
                previous = line
                last = word == len(starts_in_ayah) - 1
                end_at = len(source) if last else starts_in_ayah[word + 1]
                row = rows[line - 1]
                if row is None:
                    row = rows[line - 1] = dict(kind="text", runs=[])
                require(row["kind"] == "text", f'Text overlaps a heading at {ayah_key(ayah)}.')
                if row["runs"] and row["runs"][-1]["ayah"] == offset:
                    run = row["runs"][-1]
                    run["end"] = len(source[:end_at].encode("utf-16-le")) // 2
                    run["endsAyah"] = last
                else:
                    row["runs"].append(dict(ayah=offset,
                                            start=len(source[:start].encode("utf-16-le")) // 2,
                                            end=len(source[:end_at].encode("utf-16-le")) // 2,
                                            endsAyah=last))
        require(all(rows) and seen_banners == banners, f"Incomplete lines on page {page + 1}.")
        for i, row in enumerate(rows):
            if row["kind"] == "text":
                row["centered"] = page < 2 or (i + 1 < len(rows) and rows[i + 1]["kind"] == "surah")
        layout.append(rows)
    return starts, layout
