"""Generate tests/vectors/core.json from an independent Python reference implementation.

    python3 scripts/vectors/generate_core.py

HadithCore (Swift) and android/core (Kotlin) must both reproduce these vectors.
The reference here is written separately from both, so the vectors check each
port against a second implementation, not against itself. Hand-written expected
values for the normaliser are asserted against the reference before writing.
Real takhrij strings are copied from data/build/hadiths.json by this script.
"""
import datetime
import json
import os
import unicodedata

APP = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MASK = (1 << 64) - 1

# ---------- reference: text normaliser (SPEC 5.3) ----------
LETTER_MAP = {0x0671: 0x0627, 0x0629: 0x0647, 0x0649: 0x064A}
DROP = {0x0640, 0x06E5, 0x06E6}


def normalize(text):
    s = unicodedata.normalize("NFD", unicodedata.normalize("NFKC", text).lower())
    out, pending = [], False
    for ch in s:
        cp = ord(ch)
        cat = unicodedata.category(ch)
        if cat.startswith("M") or cp in DROP:
            continue
        cp = LETTER_MAP.get(cp, cp)
        if 0x0660 <= cp <= 0x0669:
            cp = 0x30 + cp - 0x0660
        elif 0x06F0 <= cp <= 0x06F9:
            cp = 0x30 + cp - 0x06F0
        ch = chr(cp)
        if unicodedata.category(ch)[0] in "LN":
            if pending and out:
                out.append(" ")
            pending = False
            out.append(ch)
        else:
            pending = True
    return "".join(out)


HAND = [  # (input, expected) written by hand, not by the reference
    ("مَعْرُوفٍ", "معروف"),
    ("صَدَقَةٌ", "صدقه"),
    ("أحمد", "احمد"),
    ("إسلام", "اسلام"),
    ("آمن", "امن"),
    ("ٱلله", "الله"),
    ("مصطفى", "مصطفي"),
    ("مسؤول", "مسوول"),
    ("رئيس", "رييس"),
    ("شيء", "شيء"),
    ("قـــال", "قال"),
    ("هٰذا", "هذا"),
    ("«خَيْرُكُمْ»", "خيركم"),
    ("ﷺ", "صلي الله عليه وسلم"),
    ("رقم ٢٣٢٨", "رقم 2328"),
    ("۱۲۳", "123"),
    ("Prophète", "prophete"),
    ("Qur’an", "qur an"),
    ("‘Uthmān ibn ‘Affān", "uthman ibn affan"),
    ("Al-Bukhârî", "al bukhari"),
    ("ÉCOLE", "ecole"),
    ("l’Islam", "l islam"),
    ("  Hello,   World!  ", "hello world"),
    ("Hadith 5913", "hadith 5913"),
    ("", ""),
    ("؟،؛", ""),
]

# ---------- reference: calendar and order (SPEC 5.1) ----------
EPOCH = datetime.date(2027, 1, 1)


def day_number(y, m, d):
    return (datetime.date(y, m, d) - EPOCH).days


def daily_index(day, count):
    return day % count  # Python's % is already a floor modulo


class SplitMix64:
    def __init__(self, seed):
        self.state = seed & MASK

    def next(self):
        self.state = (self.state + 0x9E3779B97F4A7C15) & MASK
        z = self.state
        z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & MASK
        z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK
        return z ^ (z >> 31)


def shuffled(ids, seed):
    a, rng = list(ids), SplitMix64(seed)
    for i in range(len(a) - 1, 0, -1):
        j = rng.next() % (i + 1)
        a[i], a[j] = a[j], a[i]
    return a


def updated_order(existing, pool, base=20270101):
    kept = [i for i in existing if i in pool]
    new = sorted(set(pool) - set(kept))
    return kept + shuffled(new, base + len(kept))


# ---------- reference: collections (SPEC 3.2) ----------
# Names as written in takhrij_ar; matched after normalisation, so the tables are normalised too.
SINGLE_RAW = {"البخاري": ["bukhari"], "مسلم": ["muslim"], "الترمذي": ["tirmidhi"], "النسائي": ["nasai"],
              "أحمد": ["ahmad"], "مالك": ["malik"], "الدارمي": ["darimi"]}
DOUBLE_RAW = {("متفق", "عليه"): ["bukhari", "muslim"], ("متفق", "عليها"): ["bukhari", "muslim"],
              ("أبو", "داود"): ["abuDawud"], ("أبي", "داود"): ["abuDawud"], ("ابن", "ماجه"): ["ibnMajah"]}
SINGLE = {normalize(k): v for k, v in SINGLE_RAW.items()}
DOUBLE = {(normalize(a), normalize(b)): v for (a, b), v in DOUBLE_RAW.items()}
PREFIXES = ["و", "ل", "ول"]  # "and", "for": وأحمد، لمسلم، ولمسلم
ORDER = ["bukhari", "muslim", "abuDawud", "tirmidhi", "nasai", "ibnMajah", "ahmad", "malik", "darimi"]


def collections(takhrij_ar):
    toks = normalize(takhrij_ar).split()
    found = set()

    def bare(t, names):
        if t in names:
            return t
        for p in PREFIXES:
            if t.startswith(p) and t[len(p):] in names:
                return t[len(p):]
        return None

    for i, t in enumerate(toks):
        name = bare(t, SINGLE)
        if name and not (name == normalize("مالك") and i > 0 and toks[i - 1] == "بن"):
            found.update(SINGLE[name])
        if i + 1 < len(toks):
            first = bare(t, {a for a, _ in DOUBLE})
            if first and (first, toks[i + 1]) in DOUBLE:
                found.update(DOUBLE[(first, toks[i + 1])])
    return [c for c in ORDER if c in found]


# ---------- reference: display rules (SPEC 3.1, DESIGN.md SourceLine) ----------
BLANK = {" ", "\t", "\n", "\r", " "}


def unwrapped(field):
    if len(field) < 2 or field[0] != "[" or field[-1] != "]":
        return field
    depth = 0
    for ch in field[1:-1]:
        if ch == "[":
            depth += 1
        if ch == "]":
            depth -= 1
            if depth < 0:
                return field
    return field[1:-1] if depth == 0 else field


def is_long_grade(grade):
    shown = unwrapped(grade)
    return "\n" in shown or len(shown) > 40  # len counts code points, like unicodeScalars.count


def has_content(field):
    return not all(ch in BLANK for ch in field)


def benefit_lines(benefits):
    return [line for line in benefits.split("\n") if line and has_content(line)]


def daily_pick(order, available, day):
    kept = [i for i in order if i in available]
    return kept[day % len(kept)] if kept else None


def widget_pick(order, available, fitting, day):
    today = daily_pick(order, available, day)
    if today is not None and today in set(fitting):
        return today
    return fitting[day % len(fitting)] if fitting else None


def reminder_body(title):
    return title if has_content(title) and len(title) <= 110 else None


# ---------- reference: search (SPEC 5.3) ----------
QUOTES = set('"\u201c\u201d\u00ab\u00bb')


def parse_query(raw):
    segments, inside, cur = [], False, []
    for ch in raw:
        if ch in QUOTES:
            segments.append(("phrase" if inside else "words", "".join(cur)))
            cur, inside = [], not inside
        else:
            cur.append(ch)
    segments.append(("words", "".join(cur)))  # an unclosed quote counts as plain words
    terms = []
    for kind, text in segments:
        words = normalize(text).split()
        if kind == "words" or len(words) == 1:
            terms += [["word", w] for w in words]
        elif words:
            terms.append(["phrase", words])
    flat = normalize(raw).split()
    number = int(flat[0]) if len(flat) == 1 and flat[0].isdigit() and flat[0].isascii() and len(flat[0]) <= 9 else None
    prefix = bool(terms) and terms[-1][0] == "word" and len(terms[-1][1]) >= 2
    return {"terms": terms, "prefixLast": prefix, "number": number}


def match_expression(q, column=None):
    parts, n = [], len(q["terms"])
    for i, (kind, value) in enumerate(q["terms"]):
        star = "*" if i == n - 1 and q["prefixLast"] else ""
        col = f"{column}:" if column else ""
        if kind == "word":
            parts.append(f"{col}{value}{star}")
        else:
            parts.append('"' + " ".join(value) + '"')
            if column:
                parts += [f"{col}{w}" for w in value]
    return " ".join(parts) or None


def is_word_char(ch):
    return unicodedata.category(ch)[0] in "LNM" or ch == "\u0640"


def highlight(text, q):
    exact, prefix = set(), None
    n = len(q["terms"])
    for i, (kind, value) in enumerate(q["terms"]):
        if kind == "phrase":
            exact.update(value)
        elif i == n - 1 and q["prefixLast"]:
            prefix = value
        else:
            exact.add(value)
    ranges, start = [], None
    for i, ch in enumerate(list(text) + [" "]):
        if i < len(text) and is_word_char(ch):
            if start is None:
                start = i
        elif start is not None:
            tokens = normalize(text[start:i]).split()
            if any(t in exact or (prefix and t.startswith(prefix)) for t in tokens):
                ranges.append([start, i])
            start = None
    return ranges


def rank_order(ranks, daily_position):
    big = 1 << 40
    return sorted(ranks, key=lambda i: (ranks[i], daily_position.get(i, big), i))


def reference_copy(arabic, translation, grade, takhrij, link):
    blocks = [b for b in (arabic, translation) if b is not None and has_content(b)]
    source = " \u2014 ".join(s for s in (unwrapped(grade), unwrapped(takhrij)) if has_content(s))
    tail = ([source] if source else []) + ([f"HadeethEnc.com: {link}"] if link and has_content(link) else [])
    if tail:
        blocks.append("\n".join(tail))
    return "\n\n".join(blocks)


def main():
    for given, want in HAND:
        got = normalize(given)
        assert got == want, f"reference disagrees with hand value for {given!r}: {got!r} != {want!r}"

    data = json.load(open(os.path.join(APP, "data", "build", "hadiths.json"), encoding="utf-8"))["hadiths"]
    takhrij = sorted({h["ar"]["takhrij"] for h in data})
    # A spread of real takhrij strings: the most common forms plus every odd one.
    picks = [t for t in takhrij if any(k in t for k in ["متفق", "ومالك", "وابن ماجه", "رواها", "صحيح مسلم", "ملاحظة"])][:25]
    picks += [t for t in takhrij if t.startswith("رواه البخاري")][:3] + [t for t in takhrij if "والدارمي" in t][:3]

    dates = [(2027, 1, 1), (2027, 1, 2), (2026, 12, 31), (2026, 12, 1), (2027, 3, 1), (2028, 2, 29),
             (2028, 3, 1), (2030, 6, 15), (2100, 3, 1), (2000, 2, 29), (1999, 12, 31)]
    vectors = {
        "note": "Generated by scripts/vectors/generate_core.py. Do not edit by hand.",
        "normalize": [{"in": i, "out": o} for i, o in HAND]
                     + [{"in": h["ar"]["title"], "out": normalize(h["ar"]["title"])} for h in data[:8]]
                     + [{"in": h["fr"]["title"], "out": normalize(h["fr"]["title"])} for h in data if h["fr"]][:6],
        "dayNumber": [{"date": f"{y:04d}-{m:02d}-{d:02d}", "day": day_number(y, m, d)} for y, m, d in dates],
        "dailyIndex": [{"day": d, "count": c, "index": daily_index(d, c)}
                       for d, c in [(0, 751), (750, 751), (751, 751), (-1, 751), (-752, 751), (1000, 527), (-1, 1)]],
        "shuffle": [{"seed": s, "in": list(range(1, n + 1)), "out": shuffled(range(1, n + 1), s)}
                    for s, n in [(20270101, 10), (20270101, 1), (0, 5), (42, 20)]],
        "updatedOrder": [
            {"existing": [], "pool": [5, 3, 9, 1], "out": updated_order([], {5, 3, 9, 1})},
            {"existing": [9, 1, 5, 3], "pool": [1, 3, 5, 9, 12, 7], "out": updated_order([9, 1, 5, 3], {1, 3, 5, 9, 12, 7})},
            {"existing": [9, 1, 5, 3], "pool": [1, 5], "out": updated_order([9, 1, 5, 3], {1, 5})},
        ],
        "collections": [{"takhrij_ar": t, "out": collections(t)} for t in picks]
                       + [{"takhrij_ar": "رواه البخاري من حديث أنس بن مالك", "out": ["bukhari"]}],
    }
    # Display rules: hand cases plus real grade, takhrij and benefits fields, copied by script.
    grades = sorted({h[l]["grade"] for h in data for l in ("ar", "en") if h[l]} | {h["fr"]["grade"] for h in data if h["fr"]})
    takhrijs = sorted({h["en"]["takhrij"] for h in data if h["en"]})
    hand_unwrap = ["[Authentic hadith]", "Authentic hadith", "[a] and [b]", "[[x]]", "[x", "x]", "[]", "[", "", "[a]b]"]
    vectors["unwrapped"] = [{"in": s, "out": unwrapped(s)} for s in hand_unwrap + grades[:12] + takhrijs[:6]]
    assert unwrapped("[a] and [b]") == "[a] and [b]" and unwrapped("[[x]]") == "[x]" and unwrapped("[]") == ""
    vectors["isLongGrade"] = [{"in": g, "out": is_long_grade(g)} for g in grades if is_long_grade(g)][:8] \
        + [{"in": g, "out": is_long_grade(g)} for g in grades if not is_long_grade(g)][:8]
    benefits = [h["en"]["benefits"] for h in data if h["en"] and h["en"]["benefits"]][:3] + [h["ar"]["benefits"] for h in data][:3]
    vectors["benefitLines"] = [{"in": b, "out": benefit_lines(b)} for b in benefits] \
        + [{"in": s, "out": benefit_lines(s)} for s in ["", "\n\n", "a\n\nb\n", "  \nc", "a\r\nb"]]
    vectors["hasContent"] = [{"in": s, "out": has_content(s)} for s in ["", " ", " \n\t", "x", " x "]]
    fr_ids = {h["id"] for h in data if h["fr"]}
    order = json.load(open(os.path.join(APP, "data", "daily-order.json")))["order"][:40]
    vectors["dailyPick"] = {
        "order": order,
        "available": sorted(i for i in order if i in fr_ids),
        "cases": [{"day": d, "all": daily_pick(order, set(order), d), "available": daily_pick(order, fr_ids, d)}
                  for d in [0, 1, 39, 40, -1, 1000, -9863]],
    }
    fitting = [i for i in order if i % 3 == 0]  # an arbitrary subset, kept in daily order
    vectors["widgetPick"] = {
        "order": order, "available": sorted(i for i in order if i in fr_ids), "fitting": fitting,
        "cases": [{"day": d, "all": widget_pick(order, set(order), fitting, d),
                   "available": widget_pick(order, fr_ids, fitting, d)} for d in [0, 1, 2, 3, 39, -1, 1000]],
    }
    titles = [h["en"]["title"] for h in data if h["en"]]
    near = sorted(titles, key=lambda t: abs(len(t) - 110))[:6]
    vectors["reminderBody"] = [{"in": t, "out": reminder_body(t)} for t in near + ["", " ", titles[0]]]
    assert any(v["out"] is None for v in vectors["reminderBody"]) and any(v["out"] for v in vectors["reminderBody"])
    # Search: hand-written expectations for the tricky cases, then real titles for highlighting.
    hand_queries = {
        "mercy": {"terms": [["word", "mercy"]], "prefixLast": True, "number": None},
        "show mercy": {"terms": [["word", "show"], ["word", "mercy"]], "prefixLast": True, "number": None},
        '"show mercy"': {"terms": [["phrase", ["show", "mercy"]]], "prefixLast": False, "number": None},
        "«بر الوالدين» صدقة": {"terms": [["phrase", ["بر", "الوالدين"]], ["word", "صدقه"]], "prefixLast": True, "number": None},
        "5346": {"terms": [["word", "5346"]], "prefixLast": True, "number": 5346},
        "٥٣٤٦": {"terms": [["word", "5346"]], "prefixLast": True, "number": 5346},
        "a": {"terms": [["word", "a"]], "prefixLast": False, "number": None},
        '"unclosed quote': {"terms": [["word", "unclosed"], ["word", "quote"]], "prefixLast": True, "number": None},
        '""': {"terms": [], "prefixLast": False, "number": None},
        "  ": {"terms": [], "prefixLast": False, "number": None},
        "OR NOT": {"terms": [["word", "or"], ["word", "not"]], "prefixLast": True, "number": None},
        'Prophète "Allah"': {"terms": [["word", "prophete"], ["word", "allah"]], "prefixLast": True, "number": None},
    }
    for raw, want in hand_queries.items():
        assert parse_query(raw) == want, (raw, parse_query(raw), want)
    assert match_expression(parse_query("show merc")) == "show merc*"
    assert match_expression(parse_query('"show mercy" people'), "title") == '"show mercy" title:show title:mercy title:people*'
    queries = list(hand_queries) + ["charity", "rahma", "رحمة", "الصلاة", "kind parents", "Allah"]
    vectors["searchQuery"] = [{"in": q, "out": parse_query(q), "match": match_expression(parse_query(q)),
                               "matchTitle": match_expression(parse_query(q), "title")} for q in queries]
    titles = [h["en"]["title"] for h in data[:40]] + [h["ar"]["title"] for h in data[:40]]
    hl = []
    for q in ["mercy", "allah", "the prophet", "رحمه", "الله", "صلي", "char"]:
        pq = parse_query(q)
        for t in titles:
            r = highlight(t, pq)
            if r:
                hl.append({"text": t, "query": q, "ranges": r})
                if sum(1 for v in hl if v["query"] == q) >= 3:
                    break
    hl.append({"text": "ﷺ said", "query": "صلي", "ranges": [[0, 1]]})
    assert highlight("ﷺ said", parse_query("صلي")) == [[0, 1]]
    assert highlight("The Prophet’s mercy", parse_query("prophet")) == [[4, 11]]
    vectors["highlight"] = hl
    vectors["rankOrder"] = [{"ranks": {"10": 1, "20": 0, "30": 1, "40": 0, "50": 4}, "dailyPosition": {"30": 2, "10": 5, "40": 9},
                             "out": rank_order({10: 1, 20: 0, 30: 1, 40: 0, 50: 4}, {30: 2, 10: 5, 40: 9})}]
    assert vectors["rankOrder"][0]["out"] == [40, 20, 30, 10, 50]
    ranked = [3057, 5439, 1751]
    translations = {language: [h["id"] for h in data if h["id"] in ranked and h[language]]
                    for language in ("en", "fr")}
    assert translations == {"en": [1751, 5439], "fr": [5439]}
    vectors["translationFilter"] = []
    for language in ("en", "fr", "ar"):
        for enabled in (None, True, False):
            required = language if language != "ar" and enabled is not False else None
            kept = [id for id in ranked if required is None or id in translations[required]]
            vectors["translationFilter"].append({
                "language": language,
                "settings": {} if enabled is None else {"translatedHadithsOnly": enabled},
                "required": required,
                "ranked": ranked,
                "available": translations.get(required),
                "out": kept,
                "hiddenCount": len(ranked) - len(kept),
            })
    copies = []
    for h in [x for x in data if x["id"] in (5346, 5913, 4191)] + [x for x in data if x["fr"]][:2]:
        en, ar, fr = h["en"], h["ar"], h["fr"]
        copies.append({"arabic": ar["hadith_text"], "translation": en["hadith_text"], "grade": en["grade"], "takhrij": en["takhrij"], "link": en["link"],
                       "out": reference_copy(ar["hadith_text"], en["hadith_text"], en["grade"], en["takhrij"], en["link"])})
        copies.append({"arabic": ar["hadith_text"], "translation": None, "grade": ar["grade"], "takhrij": ar["takhrij"], "link": en["link"],
                       "out": reference_copy(ar["hadith_text"], None, ar["grade"], ar["takhrij"], en["link"])})
        if fr:
            copies.append({"arabic": ar["hadith_text"], "translation": fr["hadith_text"], "grade": fr["grade"], "takhrij": fr["takhrij"], "link": fr["link"],
                           "out": reference_copy(ar["hadith_text"], fr["hadith_text"], fr["grade"], fr["takhrij"], fr["link"])})
    arabic_only = next(h for h in data if h["id"] == 3057)
    assert arabic_only["en"] is None and arabic_only["fr"] is None
    ar = arabic_only["ar"]
    expected_copy = reference_copy(ar["hadith_text"], None, ar["grade"], ar["takhrij"], ar["link"])
    copies.append({"arabic": ar["hadith_text"], "translation": None, "grade": ar["grade"],
                   "takhrij": ar["takhrij"], "link": ar["link"], "out": expected_copy})
    vectors["arabicOnly"] = {"record": arabic_only, "copy": expected_copy}
    copies.append({"arabic": "a", "translation": "", "grade": "", "takhrij": "[t]", "link": None, "out": reference_copy("a", "", "", "[t]", None)})
    assert copies[-1]["out"] == "a\n\nt"
    vectors["referenceCopy"] = copies
    rng = SplitMix64(20270101)
    vectors["splitmix64"] = [{"seed": 20270101, "first": [str(rng.next()) for _ in range(5)]}]
    os.makedirs(os.path.join(APP, "tests", "vectors"), exist_ok=True)
    with open(os.path.join(APP, "tests", "vectors", "core.json"), "w", encoding="utf-8") as f:
        json.dump(vectors, f, ensure_ascii=False, indent=1)
    print({k: len(v) for k, v in vectors.items() if isinstance(v, list)})


if __name__ == "__main__":
    main()
