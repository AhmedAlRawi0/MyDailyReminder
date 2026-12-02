# Fonts

All three families are under the SIL Open Font License 1.1 (licence files beside them) and are credited in About.

| File | Source | Notes |
|---|---|---|
| `Amiri-Regular.ttf`, `Amiri-Bold.ttf` | github.com/google/fonts `ofl/amiri` | Unmodified |
| `Literata-12pt-Regular.ttf`, `Literata-12pt-Medium.ttf` | github.com/google/fonts `ofl/literata`, `Literata[opsz,wght].ttf` | Static instances at opsz 12, wght 400 and 500 |
| `ReadexPro-Regular.ttf`, `ReadexPro-Medium.ttf`, `ReadexPro-SemiBold.ttf` | github.com/google/fonts `ofl/readexpro`, `ReadexPro[HEXP,wght].ttf` | Static instances at HEXP 0, wght 400, 500 and 600 |

The static instances were cut with fontTools 4.55.3 on 1 December 2026:
`fonttools varLib.instancer <font> opsz=12 wght=400 --update-name-table` (and likewise for each weight).
Only Readex Pro declares a Reserved Font Name ("RevReading Lexend"), which these files do not use.
