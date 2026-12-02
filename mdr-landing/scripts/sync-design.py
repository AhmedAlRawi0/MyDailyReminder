"""Sync the mobile design tokens and shared reader between the web apps."""
import argparse
import json
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--check", action="store_true", help="Fail when a generated file is out of date.")
args = parser.parse_args()

root = Path(__file__).resolve().parents[2]
tokens = json.loads((root / "mydailyhadith-app/design/tokens.json").read_text())
apps = ("mdr-landing", "mydailyhadith-frontend", "mydailyverse-frontend")
fonts = (
    ("Readex Pro", 400, "readex-regular"),
    ("Readex Pro", 500, "readex-medium"),
    ("Readex Pro", 600, "readex-semibold"),
    ("Amiri", 400, "amiri-regular"),
    ("Literata", 400, "literata-regular"),
    ("Literata", 500, "literata-medium"),
)


def palette(theme):
    return [
        f'  --{token["name"]}: {token["value"][theme]};'
        for token in tokens["color"]["tokens"]
    ]


def rem(value):
    return f"{int(value.removesuffix('px')) / 16:g}rem"


lines = ["/* Generated from mydailyhadith-app/design/tokens.json. */"]
for family, weight, filename in fonts:
    lines.extend([
        "@font-face {",
        f'  font-family: "{family}";',
        f'  src: url("{filename}.woff2") format("woff2");',
        f"  font-weight: {weight};",
        "  font-style: normal;",
        "  font-display: swap;",
        "}",
        "",
    ])
lines.extend([":root {", "  color-scheme: light dark;", *palette("light")])
for group in ("spacing", "radius", "size"):
    for token in tokens[group]["tokens"]:
        lines.append(f'  --{token["name"]}: {rem(token["value"])};')
for name, family in tokens["type"]["families"].items():
    lines.append(f"  --font-{name}: {family};")
for group in tokens["type"]["groups"]:
    for style in group["styles"]:
        name = style["name"]
        size = rem(style["fontSize"])
        leading = rem(style["lineHeight"])
        family = style.get("family", group["family"])
        lines.append(
            f'  --type-{name}: {style["fontWeight"]} {size}/{leading} var(--font-{family});'
        )
lines.extend(["}", "", "@media (prefers-color-scheme: dark) {", "  :root {"])
lines.extend("  " + line for line in palette("dark"))
lines.extend(["  }", "}", ""])

outputs = {
    root / app / "public/design/tokens.css": "\n".join(lines)
    for app in apps
}
hadith = root / "mydailyhadith-frontend/src"
verse = root / "mydailyverse-frontend/src"
for source, destination in (
    ("styling/App.css", "App.css"),
    ("components/Reader.jsx", "components/Reader.jsx"),
    ("hooks/useAutoRefresh.js", "hooks/useAutoRefresh.js"),
):
    outputs[verse / destination] = (
        "/* Synced from mydailyhadith-frontend by mdr-landing/scripts/sync-design.py. */\n"
        + (hadith / source).read_text()
    )

for output, content in outputs.items():
    if args.check:
        if not output.is_file() or output.read_text() != content:
            parser.exit(1, f"Out of date: {output.relative_to(root)}\n")
    else:
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(content)
