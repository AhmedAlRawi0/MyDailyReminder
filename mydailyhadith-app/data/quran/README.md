# Offline Hafs Mushaf

## Bundled editions

- `source/quran-uthmani-v1.1.xml` is [Tanzil Uthmani v1.1](https://tanzil.net/docs/download), downloaded with pause, sajdah and rubʿ marks and the standard Unicode encoding. It retains the publisher’s copyright notice. The [Tanzil text terms](https://tanzil.net/docs/Text_License) allow verbatim app distribution with attribution and a link.
- `source/quran-data-v1.0.xml` is the [Tanzil metadata](https://tanzil.net/docs/quran_metadata). It provides surah names, juz and hizb starts. The XML carries its CC BY notice.
- `madani-layout-source.json` contains only the page and line coordinates derived from the [Quran.ws Hafs index v2.0.0](https://github.com/quran-ws/quran-svg-elements/releases/tag/v2.0.0) under CC BY 4.0. See [MadaniLayout-NOTICE.txt](MadaniLayout-NOTICE.txt) for attribution and changes.
- `quran.json` contains all 6,236 ayahs, the Basmala strings, and 604 pages of source ranges. Each line uses UTF-16 offsets into the original Tanzil text. The reader uses that text for copy, Arabic text and ayah-reference search, and screen readers.

The Quran.ws index follows a 1441H Hafs print edition. It differs from the earlier Tanzil page map at 25 boundaries. The saved ayah, surah starts, juz starts and hizb starts remain stable. The importer cross-checks all 77,432 word positions and IDs against Tanzil. The exact Tanzil string includes both words and the space at 15:7 where the print index joins them.

Run `python3 scripts/quran/build.py` to verify the source and font hashes and the generated data. To regenerate the data from the pinned coordinates, add `--write`. To recreate the coordinates, extract the release’s `words.json` and `pages.json` to a directory and run:

```sh
python3 scripts/quran/build.py --import-layout /path/to/extracted-index --write
```

## Publisher artwork

`madani.vector` contains 604 pages of the [King Fahd Complex’s 1441H Hafs Madani Mushaf](https://qurancomplex.gov.sa/mushaf-printing) derived from the [Quran.ws Hafs KFGQPC SVG words v2.0.0 release](https://github.com/quran-ws/quran-svg-elements/releases/tag/v2.0.0). The importer checks SHA-256 hashes for the archive and each page and word index and matches the printed word spellings, ayah labels, line assignments and verse seals against the pinned text and layout.

Both apps draw the same 345 × 550 coordinate system with a uniform scale. The pack preserves the SVG contour transforms and fill rule. It stores geometry at one thousandth of a source unit. Verse seals, inline recitation marks, surah headings and Basmala use the supplied artwork. The separate ink and paper tokens support Day and Night. The app provides running headings and folios and keeps hizb available under Contents. The marginal hizb rosettes are omitted.

Each page is independently compressed so the reader can load neighboring leaves without decoding the full 81,954,790-byte asset. Long-pressing the verse text resolves the printed word regions to the original ayah. The copy action writes the complete Tanzil ayah. Saved position is still a zero-based ayah index.

To regenerate after obtaining the pinned archive:

```sh
python3 scripts/quran/mushaf_vectors.py /path/to/quran-svg-elements-hafs-kfgqpc-words.tar.gz
python3 scripts/quran/build.py
```

The importer reports the resulting hash. `madani-vector.sha256` records the reviewed binary. Xcode and Gradle verify it offline. The earlier raster pack can still be checked with `--verify-print` and stays outside the app bundles.
