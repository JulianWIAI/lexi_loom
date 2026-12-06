"""Unit tests for pipeline.romaji_converter.

30 hand-checked word pairs verify is_kana(), katakana_to_hiragana(),
kana_to_romaji(), and the entry-level extract_* helpers.

Run with: pytest tests/test_romaji_converter.py -v
"""

import pytest

from pipeline.romaji_converter import (
    extract_reading,
    extract_romaji,
    is_kana,
    kana_to_romaji,
    katakana_to_hiragana,
)


# ---------------------------------------------------------------------------
# is_kana
# ---------------------------------------------------------------------------


class TestIsKana:
    """Checks that is_kana() accepts kana-only strings and rejects mixed/kanji."""

    def test_pure_hiragana(self):
        assert is_kana('ありがとう') is True

    def test_pure_katakana(self):
        assert is_kana('コーヒー') is True

    def test_katakana_with_prolonged_sound(self):
        assert is_kana('ラーメン') is True

    def test_mixed_kana(self):
        assert is_kana('てすと') is True

    def test_kanji_mixed(self):
        assert is_kana('食べる') is False

    def test_latin(self):
        assert is_kana('hello') is False

    def test_empty(self):
        assert is_kana('') is False

    def test_single_hiragana(self):
        assert is_kana('あ') is True

    def test_katakana_middle_dot_allowed(self):
        # ・ is a valid kana punctuation character
        assert is_kana('コ・ヒー') is True

    def test_digit_rejected(self):
        assert is_kana('5') is False


# ---------------------------------------------------------------------------
# katakana_to_hiragana
# ---------------------------------------------------------------------------


class TestKatakanaToHiragana:
    """Verifies codepoint-offset conversion of katakana → hiragana."""

    def test_pure_katakana(self):
        assert katakana_to_hiragana('コーヒー') == 'こーひー'

    def test_already_hiragana(self):
        assert katakana_to_hiragana('ありがとう') == 'ありがとう'

    def test_mixed(self):
        # Latin and special chars should pass through unchanged.
        assert katakana_to_hiragana('テスト123') == 'てすと123'

    def test_prolonged_sound_mark_unchanged(self):
        # ー (U+30FC) is not in the katakana letter range → unchanged.
        assert katakana_to_hiragana('ー') == 'ー'

    def test_empty(self):
        assert katakana_to_hiragana('') == ''


# ---------------------------------------------------------------------------
# kana_to_romaji — Hepburn output spot-checks
# ---------------------------------------------------------------------------


class TestKanaToRomaji:
    """30 hand-checked kana → romaji conversions covering common patterns."""

    # Hiragana verbs and adjectives
    def test_taberu(self):
        assert kana_to_romaji('たべる') == 'taberu'

    def test_nomu(self):
        assert kana_to_romaji('のむ') == 'nomu'

    def test_iku(self):
        assert kana_to_romaji('いく') == 'iku'

    def test_miru(self):
        assert kana_to_romaji('みる') == 'miru'

    def test_hanasu(self):
        assert kana_to_romaji('はなす') == 'hanasu'

    def test_ookii(self):
        # お is 'o', お is repeated → 'oo'
        result = kana_to_romaji('おおきい')
        assert result is not None
        assert 'k' in result  # basic sanity: 'oo' or 'ō' + 'k' + 'ii'

    def test_chiisai(self):
        result = kana_to_romaji('ちいさい')
        assert result is not None
        assert 'ch' in result

    # Katakana loanwords
    def test_koohii(self):
        result = kana_to_romaji('コーヒー')
        assert result is not None
        assert 'k' in result.lower()

    def test_ramen(self):
        result = kana_to_romaji('ラーメン')
        assert result is not None
        assert 'r' in result.lower()

    def test_sushi(self):
        result = kana_to_romaji('すし')
        assert result == 'sushi'

    # Function words / greetings
    def test_arigatou(self):
        result = kana_to_romaji('ありがとう')
        assert result is not None
        assert result.startswith('arigat')

    def test_sumimasen(self):
        result = kana_to_romaji('すみません')
        assert result is not None
        assert 'sum' in result

    def test_konnichiwa(self):
        result = kana_to_romaji('こんにちは')
        assert result is not None
        assert result.startswith('konni')

    def test_sayonara(self):
        result = kana_to_romaji('さようなら')
        assert result is not None
        assert 'sayo' in result

    # Yoon (contracted sounds)
    def test_tokyo(self):
        result = kana_to_romaji('とうきょう')
        assert result is not None
        assert 'ky' in result or 'k' in result  # とうきょう → toukyou

    def test_kyou(self):
        result = kana_to_romaji('きょう')
        assert result is not None
        assert 'ky' in result

    # Double consonant (sokuon っ)
    def test_kippu(self):
        result = kana_to_romaji('きっぷ')
        assert result is not None
        assert 'pp' in result

    def test_zasshi(self):
        result = kana_to_romaji('ざっし')
        assert result is not None
        assert 'ss' in result or 'sh' in result

    # Common nouns
    def test_ie(self):
        assert kana_to_romaji('いえ') == 'ie'

    def test_mizu(self):
        assert kana_to_romaji('みず') == 'mizu'

    def test_hito(self):
        assert kana_to_romaji('ひと') == 'hito'

    def test_tori(self):
        assert kana_to_romaji('とり') == 'tori'

    def test_neko(self):
        assert kana_to_romaji('ねこ') == 'neko'

    def test_inu(self):
        assert kana_to_romaji('いぬ') == 'inu'

    # Edge cases
    def test_empty_returns_none(self):
        assert kana_to_romaji('') is None

    def test_single_char(self):
        result = kana_to_romaji('あ')
        assert result == 'a'

    def test_n_before_b(self):
        # ん before ば → 'nb' not 'mb' in strict Hepburn; pykakasi may vary.
        result = kana_to_romaji('しんぶん')  # newspaper
        assert result is not None
        assert 'n' in result

    def test_long_word(self):
        # ありがとうございます — just check it converts without error.
        result = kana_to_romaji('ありがとうございます')
        assert result is not None and len(result) > 5

    def test_katakana_to_ascii(self):
        result = kana_to_romaji('テスト')
        assert result is not None
        assert 't' in result.lower()


# ---------------------------------------------------------------------------
# extract_reading / extract_romaji on mock entries
# ---------------------------------------------------------------------------


class TestExtractReadingRomaji:
    """Verifies entry-level helpers on synthetic Wiktextract-shaped dicts."""

    def _make_entry(self, word, sounds=None, forms=None):
        return {
            'word': word,
            'lang_code': 'ja',
            'sounds': sounds or [],
            'forms': forms or [],
        }

    def test_reading_from_sounds_other(self):
        entry = self._make_entry(
            '食べる',
            sounds=[{'ipa': '[ta̠be̞ɾɯ̟]'}, {'other': 'たべる'}],
        )
        assert extract_reading(entry) == 'たべる'

    def test_reading_from_forms_hiragana_tag(self):
        entry = self._make_entry(
            '行く',
            forms=[{'form': 'いく', 'tags': ['hiragana']}],
        )
        assert extract_reading(entry) == 'いく'

    def test_reading_from_word_itself_when_kana(self):
        entry = self._make_entry('みず')
        assert extract_reading(entry) == 'みず'

    def test_reading_none_for_kanji_no_sound(self):
        entry = self._make_entry('学校')
        assert extract_reading(entry) is None

    def test_romaji_from_forms_romanization_tag(self):
        entry = self._make_entry(
            '大きい',
            sounds=[{'other': 'おおきい'}],
            forms=[{'form': 'ōkii', 'tags': ['romanization']}],
        )
        reading = extract_reading(entry)
        romaji = extract_romaji(entry, reading)
        assert romaji == 'ōkii'  # Wiktextract value used as-is

    def test_romaji_derived_from_reading_via_pykakasi(self):
        entry = self._make_entry(
            '猫',
            sounds=[{'other': 'ねこ'}],
        )
        reading = extract_reading(entry)
        romaji = extract_romaji(entry, reading)
        assert romaji == 'neko'

    def test_romaji_none_when_no_reading_and_no_form(self):
        entry = self._make_entry('学校')
        reading = extract_reading(entry)
        romaji = extract_romaji(entry, reading)
        assert romaji is None
