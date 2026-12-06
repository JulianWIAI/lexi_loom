# DATA_SOURCES.md — Data Sources, Licenses, and Attribution

Every data source used in the pipeline is recorded here before use.
Attribution text in the last column must appear in the app's About/Licenses screen.

---

## Sources

| Source | Local filename | URL | Version / Date fetched | License | Attribution text required |
|--------|---------------|-----|------------------------|---------|--------------------------|
| Kaikki.org / Wiktextract (all languages via EN Wiktionary) | `raw/kaikki_en.jsonl.gz` | https://kaikki.org/dictionary/raw-wiktextract-data.jsonl.gz | Fetched 2026-11-18 | CC BY-SA 4.0 | "Dictionary data from Wiktionary (en.wiktionary.org) via Kaikki.org, licensed under CC BY-SA 4.0." Note: Wikimedia Foundation relicensed all wikis from CC BY-SA 3.0 to CC BY-SA 4.0 in June 2024; data fetched after that date is 4.0. |
| Tatoeba sentences | `raw/tatoeba_sentences.csv` | https://downloads.tatoeba.org/exports/sentences.csv | Fetched 2026-11-18 | CC BY 2.0 FR | "Example sentences from Tatoeba (tatoeba.org), licensed under CC BY 2.0 FR." |
| Tatoeba translation links | `raw/tatoeba_links.csv` | https://downloads.tatoeba.org/exports/links.csv | Fetched 2026-11-18 | CC BY 2.0 FR | (covered by Tatoeba attribution above) |
| hermitdave/FrequencyWords (EN) | `raw/freq_en.txt` | https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/en/en_50k.txt | 2018 release | CC BY-SA 4.0 | "Word frequency data from hermitdave/FrequencyWords (OpenSubtitles), licensed under CC BY-SA 4.0." |
| hermitdave/FrequencyWords (DE) | `raw/freq_de.txt` | https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2016/de/de_50k.txt | 2016 release | CC BY-SA 4.0 | (covered by FrequencyWords attribution above) |
| hermitdave/FrequencyWords (ES) | `raw/freq_es.txt` | https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/es/es_50k.txt | 2018 release | CC BY-SA 4.0 | (covered by FrequencyWords attribution above) |
| hermitdave/FrequencyWords (FR) | `raw/freq_fr.txt` | https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/fr/fr_50k.txt | 2018 release | CC BY-SA 4.0 | (covered by FrequencyWords attribution above) |
| hermitdave/FrequencyWords (NL) | `raw/freq_nl.txt` | https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/nl/nl_50k.txt | 2018 release | CC BY-SA 4.0 | (covered by FrequencyWords attribution above) |
| hermitdave/FrequencyWords (IT) | `raw/freq_it.txt` | https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/it/it_50k.txt | 2018 release | CC BY-SA 4.0 | (covered by FrequencyWords attribution above) |
| Vosk small speech models (zh, vi, ru) | Downloaded at runtime to the app documents directory | https://alphacephei.com/vosk/models | Catalog checked 2026-11-24 | Apache 2.0 | "Vosk speech-recognition models; individual model licenses are listed in the official catalog." |
| hermitdave/FrequencyWords (ZH-CN) | `raw/freq_zh_cn.txt` | https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/zh_cn/zh_cn_50k.txt | 2018 release | License unverified in the repository | "Word frequency data from hermitdave/FrequencyWords (OpenSubtitles), subject to source-license verification before redistribution." |
| hermitdave/FrequencyWords (KO) | `raw/freq_ko.txt` | https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/ko/ko_50k.txt | 2018 release | License unverified in the repository | "Word frequency data from hermitdave/FrequencyWords (OpenSubtitles), subject to source-license verification before redistribution." |
| hermitdave/FrequencyWords (VI) | `raw/freq_vi.txt` | https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/vi/vi_50k.txt | 2018 release | License unverified in the repository | "Word frequency data from hermitdave/FrequencyWords (OpenSubtitles), subject to source-license verification before redistribution." |
| hermitdave/FrequencyWords (RU) | `raw/freq_ru.txt` | https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/ru/ru_50k.txt | 2018 release | License unverified in the repository | "Word frequency data from hermitdave/FrequencyWords (OpenSubtitles), subject to source-license verification before redistribution." |

---

## License obligations

### CC BY-SA 4.0 (Kaikki.org / Wiktextract, FrequencyWords)
- Must display attribution in the app.
- Derivative works must use the same or a compatible license.
- The app distributes the processed `.db` files, not the raw dumps, which are
  derivative works under CC BY-SA 4.0.

### CC BY 2.0 FR (Tatoeba)
- Must display attribution in the app.
- No share-alike obligation, but attribution is required.

### GFDL (Wiktionary)
- Wiktionary content is dual-licensed under CC BY-SA 3.0 and GFDL.
- Using it under CC BY-SA 4.0 (via Kaikki.org) is consistent with the
  CC BY-SA 3.0 → 4.0 upgrade path.

---

## Notes

- Chinese Pinyin and Korean Hangeul readings are taken from Wiktextract
  pronunciation data where available. Pinyin tones are preserved in `reading`
  and removed only in the ASCII lookup form. Vietnamese's lookup form is a
  normalized spelling of native Latin text, not a separately sourced
  pronunciation. Korean and Russian transliteration is deterministic
  orthographic conversion, not new dictionary content.
- Phase 2 will add JMdict / KANJIDIC (Japanese): licensed under the EDRDG
  licence, requires attribution and a note that the files are the property
  of the Electronic Dictionary Research and Development Group.
- Re-verify exact filenames and URLs before each major rebuild, as Kaikki.org
  may rename files when Wiktextract is updated.
- The Vosk small Chinese (`vosk-model-small-cn-0.22`), Vietnamese
  (`vosk-model-small-vn-0.4`), and Russian (`vosk-model-small-ru-0.22`) models
  are listed as Apache 2.0 in the official catalog. No Korean model was listed
  when checked; the app therefore displays Korean as unavailable rather than
  exposing an unverified download.
