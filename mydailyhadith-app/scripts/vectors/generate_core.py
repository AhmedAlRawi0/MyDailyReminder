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
    grades = sorted({h[l]["grade"] for h in data for l in ("ar", "en") } | {h["fr"]["grade"] for h in data if h["fr"]})
    takhrijs = sorted({h["en"]["takhrij"] for h in data})
    hand_unwrap = ["[Authentic hadith]", "Authentic hadith", "[a] and [b]", "[[x]]", "[x", "x]", "[]", "[", "", "[a]b]"]
    vectors["unwrapped"] = [{"in": s, "out": unwrapped(s)} for s in hand_unwrap + grades[:12] + takhrijs[:6]]
    assert unwrapped("[a] and [b]") == "[a] and [b]" and unwrapped("[[x]]") == "[x]" and unwrapped("[]") == ""
    vectors["isLongGrade"] = [{"in": g, "out": is_long_grade(g)} for g in grades if is_long_grade(g)][:8] \
        + [{"in": g, "out": is_long_grade(g)} for g in grades if not is_long_grade(g)][:8]
    benefits = [h["en"]["benefits"] for h in data if h["en"]["benefits"]][:3] + [h["ar"]["benefits"] for h in data][:3]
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
    titles = [h["en"]["title"] for h in data]
    near = sorted(titles, key=lambda t: abs(len(t) - 110))[:6]
    vectors["reminderBody"] = [{"in": t, "out": reminder_body(t)} for t in near + ["", " ", titles[0]]]
    assert any(v["out"] is None for v in vectors["reminderBody"]) and any(v["out"] for v in vectors["reminderBody"])
    rng = SplitMix64(20270101)
    vectors["splitmix64"] = [{"seed": 20270101, "first": [str(rng.next()) for _ in range(5)]}]
    os.makedirs(os.path.join(APP, "tests", "vectors"), exist_ok=True)
    with open(os.path.join(APP, "tests", "vectors", "core.json"), "w", encoding="utf-8") as f:
        json.dump(vectors, f, ensure_ascii=False, indent=1)
    print({k: len(v) for k, v in vectors.items() if isinstance(v, list)})


if __name__ == "__main__":
    main()
