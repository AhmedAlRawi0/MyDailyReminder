"""Strict reader for HadeethEnc's xlsx exports, Python standard library only.

It returns every cell's text exactly as stored. It refuses anything it does
not fully understand (several sheets, rich text, inline strings, Excel's
_xHHHH_ escapes) rather than guess, so a change in HadeethEnc's export format
stops the build instead of altering text.
"""
import re
import zipfile
import xml.etree.ElementTree as ET

NS = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"
FIELDS = ["id", "title_ar", "title", "hadith_text_ar", "hadith_text", "explanation_ar",
          "explanation", "benefits_ar", "benefits", "grade_ar", "takhrij_ar", "grade",
          "takhrij", "lang", "link"]
# The Arabic export has its own layout: Arabic only, plus word meanings, which the
# English and French exports do not carry.
AR_FIELDS = ["id", "title", "hadith_text", "explanation", "word_meanings", "benefits", "grade",
             "takhrij", "link"]


def fields_for(lang):
    return AR_FIELDS if lang == "ar" else FIELDS


class ExportError(Exception):
    pass


def _shared_strings(z):
    out = []
    for si in ET.fromstring(z.read("xl/sharedStrings.xml")).findall(NS + "si"):
        children = list(si)
        if len(children) != 1 or children[0].tag != NS + "t":
            raise ExportError("shared string is not a single plain <t> (rich text or phonetic runs)")
        text = children[0].text or ""
        if re.search(r"_x[0-9A-Fa-f]{4}_", text):
            raise ExportError("shared string contains an _xHHHH_ escape; decoding is not implemented")
        out.append(text)
    return out


def read_export(path):
    """Return (header_block, rows): the comment block in A1 and a list of dicts.

    Rows are keyed by FIELDS for the English and French exports and by AR_FIELDS
    for the Arabic export, chosen from the language in the header."""
    with zipfile.ZipFile(path) as z:
        sheets = [n for n in z.namelist() if re.fullmatch(r"xl/worksheets/sheet\d+\.xml", n)]
        if sheets != ["xl/worksheets/sheet1.xml"]:
            raise ExportError(f"expected exactly one sheet, found {sheets}")
        strings = _shared_strings(z)
        sheet = ET.fromstring(z.read("xl/worksheets/sheet1.xml"))
    rows = []
    for row in sheet.iter(NS + "row"):
        cells = {}
        for c in row.findall(NS + "c"):
            col = re.match(r"[A-Z]+", c.get("r")).group()
            v = c.find(NS + "v")
            if v is None:
                continue
            t = c.get("t")
            if t == "s":
                cells[col] = strings[int(v.text)]
            elif t is None:
                cells[col] = v.text
            else:
                raise ExportError(f"unsupported cell type {t!r} at {c.get('r')}")
        rows.append(cells)
    if len(rows) < 3:
        raise ExportError("too few rows")
    header_block = rows[0].get("A", "")
    fields = fields_for(language_of(header_block))
    columns = rows[1]
    names = [columns.get(col) for col in sorted(columns, key=lambda s: (len(s), s))]
    if names != fields:
        raise ExportError(f"unexpected columns: {names}")
    col_of = {name: col for col, name in columns.items()}
    records = []
    for r in rows[2:]:
        if not r:
            continue
        rec = {name: r.get(col_of[name], "") for name in fields}
        if not re.fullmatch(r"\d+", rec["id"]):
            raise ExportError(f"non-integer id {rec['id']!r}")
        records.append(rec)
    ids = [r["id"] for r in records]
    if len(set(ids)) != len(ids):
        raise ExportError("duplicate ids")
    return header_block, records


def version_of(header_block):
    m = re.search(r"Last update: (\S+ \S+) \((v[\d.]+)\)", header_block)
    if not m:
        raise ExportError("no version line in the export header")
    return m.group(2), m.group(1)


def language_of(header_block):
    m = re.search(r"Source: https://hadeethenc\.com/(\w+)", header_block)
    if not m:
        raise ExportError("no source line in the export header")
    return m.group(1)
