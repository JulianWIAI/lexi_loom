/// Unit tests for the kana→romaji Hepburn converter.
///
/// Covers: basic hiragana/katakana, digraphs, っ/ッ (double consonant),
/// ん/ン assimilation before b/m/p, long vowel mark ー, kanji passthrough,
/// and [containsKanji].
///
/// Architecture position: test layer — not part of the production build.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/core/kana_to_romaji.dart';
import 'package:lexi_loom/core/romaji_to_kana.dart';

void main() {
  group('kanaToRomaji — basic hiragana', () {
    test('single vowels', () {
      expect(kanaToRomaji('あいうえお'), 'aiueo');
    });

    test('ka-row', () {
      expect(kanaToRomaji('かきくけこ'), 'kakikukeko');
    });

    test('sa-row (shi special case)', () {
      expect(kanaToRomaji('さしすせそ'), 'sashisuseso');
    });

    test('ta-row (chi/tsu special cases)', () {
      expect(kanaToRomaji('たちつてと'), 'tachitsuteto');
    });

    test('na-row', () {
      expect(kanaToRomaji('なにぬねの'), 'naninuneno');
    });

    test('ha-row (fu special case)', () {
      expect(kanaToRomaji('はひふへほ'), 'hahifuheho');
    });
  });

  group('kanaToRomaji — basic katakana', () {
    test('single vowels', () {
      expect(kanaToRomaji('アイウエオ'), 'aiueo');
    });

    test('ka-row', () {
      expect(kanaToRomaji('カキクケコ'), 'kakikukeko');
    });
  });

  group('kanaToRomaji — digraphs', () {
    test('きゃ → kya', () => expect(kanaToRomaji('きゃ'), 'kya'));
    test('きゅ → kyu', () => expect(kanaToRomaji('きゅ'), 'kyu'));
    test('きょ → kyo', () => expect(kanaToRomaji('きょ'), 'kyo'));
    test('しゃ → sha', () => expect(kanaToRomaji('しゃ'), 'sha'));
    test('しゅ → shu', () => expect(kanaToRomaji('しゅ'), 'shu'));
    test('しょ → sho', () => expect(kanaToRomaji('しょ'), 'sho'));
    test('ちゃ → cha', () => expect(kanaToRomaji('ちゃ'), 'cha'));
    test('ちゅ → chu', () => expect(kanaToRomaji('ちゅ'), 'chu'));
    test('ちょ → cho', () => expect(kanaToRomaji('ちょ'), 'cho'));
    test('じゃ → ja', () => expect(kanaToRomaji('じゃ'), 'ja'));
    test('りょ → ryo', () => expect(kanaToRomaji('りょ'), 'ryo'));

    test('katakana digraph キャ → kya', () {
      expect(kanaToRomaji('キャ'), 'kya');
    });
  });

  group('kanaToRomaji — small っ/ッ double consonant', () {
    test('っか → kka', () => expect(kanaToRomaji('っか'), 'kka'));
    test('っと → tto', () => expect(kanaToRomaji('っと'), 'tto'));
    test('ッパ → ppa (katakana)', () => expect(kanaToRomaji('ッパ'), 'ppa'));
    test('phrase: きって → kitte', () => expect(kanaToRomaji('きって'), 'kitte'));
  });

  group('kanaToRomaji — ん/ン assimilation', () {
    test('ん before b → m: さんぽ → sanpo... wait, before p', () {
      // さんぽ: sa + n(before p→m) + po
      expect(kanaToRomaji('さんぽ'), 'sampo');
    });

    test('ん before m: さんまい → sammai', () {
      expect(kanaToRomaji('さんまい'), 'sammai');
    });

    test('ん before b: さんばん → samban', () {
      expect(kanaToRomaji('さんばん'), 'samban');
    });

    test('ん before k (no assimilation): さんか → sanka', () {
      expect(kanaToRomaji('さんか'), 'sanka');
    });

    test('ん at end: ほん → hon', () {
      expect(kanaToRomaji('ほん'), 'hon');
    });
  });

  group('kanaToRomaji — long vowel mark ー', () {
    test('コーヒー → ko-hi repeated vowel', () {
      // ko + ー(→o) + hi + ー(→i)
      expect(kanaToRomaji('コーヒー'), 'koohii');
    });

    test('ラーメン → raamen', () {
      expect(kanaToRomaji('ラーメン'), 'raamen');
    });
  });

  group('kanaToRomaji — passthrough of non-kana characters', () {
    test('ASCII unchanged', () {
      expect(kanaToRomaji('hello'), 'hello');
    });

    test('kanji passes through', () {
      // 東京 should be unchanged (no kana to convert).
      expect(kanaToRomaji('東京'), '東京');
    });

    test('mixed kana+kanji passes kanji through', () {
      // 東きょう: 東 passes through, きょう → kyou
      expect(kanaToRomaji('東きょう'), '東kyou');
    });
  });

  group('containsKanji', () {
    test('pure hiragana → false', () {
      expect(containsKanji('こんにちは'), isFalse);
    });

    test('contains kanji → true', () {
      expect(containsKanji('東京'), isTrue);
    });

    test('mixed kana+kanji → true', () {
      expect(containsKanji('東きょう'), isTrue);
    });

    test('ASCII → false', () {
      expect(containsKanji('hello'), isFalse);
    });

    test('katakana only → false', () {
      expect(containsKanji('コーヒー'), isFalse);
    });
  });

  group('romajiToKana', () {
    test('converts syllables, digraphs, gemination, and syllabic n', () {
      expect(romajiToKana('konnichiwa'), 'こんにちは');
      expect(romajiToKana('neko'), 'ねこ');
      expect(romajiToKana('gakkou'), 'がっこう');
    });

    test('preserves punctuation and passes Japanese scripts through', () {
      expect(romajiToKana("neko!"), 'ねこ!');
      expect(romajiToKana('猫'), '猫');
      expect(romajiToKana('ねこ'), 'ねこ');
    });
  });
}
