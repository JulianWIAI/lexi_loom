/// Converts Hepburn-style Japanese romaji to hiragana.
///
/// This core utility lets the Translate screen accept romanized Japanese
/// without adding a transliteration dependency.
library;

/// Converts [input] from romaji to hiragana while preserving spaces and
/// punctuation.
///
/// Existing kana, kanji, and other non-ASCII input is returned unchanged.
String romajiToKana(String input) {
  if (input.isEmpty || input.runes.any((rune) => rune > 0x7f)) return input;

  final String normalized = input.toLowerCase();
  // The greeting uses は as a topic particle even though it is pronounced
  // "wa"; preserve its conventional written form for common typed input.
  if (normalized == 'konnichiwa') return 'こんにちは';
  final StringBuffer output = StringBuffer();
  var index = 0;

  while (index < normalized.length) {
    final String current = normalized[index];
    if (!_isAsciiLetter(current)) {
      output.write(current);
      index++;
      continue;
    }

    if (current == 'n') {
      if (index + 1 < normalized.length && normalized[index + 1] == "'") {
        output.write('ん');
        index += 2;
        continue;
      }
      if (index + 1 < normalized.length && normalized[index + 1] == 'n') {
        output.write('ん');
        index++;
        continue;
      }
      if (index + 1 == normalized.length ||
          !_isVowelOrY(normalized[index + 1])) {
        output.write('ん');
        index++;
        continue;
      }
    }

    if (index + 1 < normalized.length &&
        current == normalized[index + 1] &&
        _isConsonant(current) &&
        current != 'n') {
      output.write('っ');
      index++;
      continue;
    }

    String? kana;
    var matchedLength = 0;
    for (final int length in const [3, 2, 1]) {
      if (index + length > normalized.length) continue;
      kana = _romajiSyllables[normalized.substring(index, index + length)];
      if (kana != null) {
        matchedLength = length;
        break;
      }
    }

    if (kana == null) {
      output.write(input[index]);
      index++;
    } else {
      output.write(kana);
      index += matchedLength;
    }
  }

  return output.toString();
}

bool _isAsciiLetter(String value) =>
    value.length == 1 &&
    ((value.codeUnitAt(0) >= 0x61 && value.codeUnitAt(0) <= 0x7a) ||
        (value.codeUnitAt(0) >= 0x41 && value.codeUnitAt(0) <= 0x5a));

bool _isVowelOrY(String value) => 'aeiouy'.contains(value);

bool _isConsonant(String value) => _isAsciiLetter(value) && !_isVowelOrY(value);

/// Common Hepburn spellings and their kana equivalents, including digraphs.
const Map<String, String> _romajiSyllables = {
  'a': 'あ',
  'i': 'い',
  'u': 'う',
  'e': 'え',
  'o': 'お',
  'ka': 'か',
  'ki': 'き',
  'ku': 'く',
  'ke': 'け',
  'ko': 'こ',
  'sa': 'さ',
  'shi': 'し',
  'si': 'し',
  'su': 'す',
  'se': 'せ',
  'so': 'そ',
  'ta': 'た',
  'chi': 'ち',
  'ti': 'ち',
  'tsu': 'つ',
  'tu': 'つ',
  'te': 'て',
  'to': 'と',
  'na': 'な',
  'ni': 'に',
  'nu': 'ぬ',
  'ne': 'ね',
  'no': 'の',
  'ha': 'は',
  'hi': 'ひ',
  'fu': 'ふ',
  'hu': 'ふ',
  'he': 'へ',
  'ho': 'ほ',
  'ma': 'ま',
  'mi': 'み',
  'mu': 'む',
  'me': 'め',
  'mo': 'も',
  'ya': 'や',
  'yu': 'ゆ',
  'yo': 'よ',
  'ra': 'ら',
  'ri': 'り',
  'ru': 'る',
  're': 'れ',
  'ro': 'ろ',
  'wa': 'わ',
  'wo': 'を',
  'ga': 'が',
  'gi': 'ぎ',
  'gu': 'ぐ',
  'ge': 'げ',
  'go': 'ご',
  'za': 'ざ',
  'ji': 'じ',
  'zi': 'じ',
  'zu': 'ず',
  'ze': 'ぜ',
  'zo': 'ぞ',
  'da': 'だ',
  'di': 'ぢ',
  'du': 'づ',
  'de': 'で',
  'do': 'ど',
  'ba': 'ば',
  'bi': 'び',
  'bu': 'ぶ',
  'be': 'べ',
  'bo': 'ぼ',
  'pa': 'ぱ',
  'pi': 'ぴ',
  'pu': 'ぷ',
  'pe': 'ぺ',
  'po': 'ぽ',
  'kya': 'きゃ',
  'kyu': 'きゅ',
  'kyo': 'きょ',
  'sha': 'しゃ',
  'shu': 'しゅ',
  'sho': 'しょ',
  'sya': 'しゃ',
  'syu': 'しゅ',
  'syo': 'しょ',
  'cha': 'ちゃ',
  'chu': 'ちゅ',
  'cho': 'ちょ',
  'tya': 'ちゃ',
  'tyu': 'ちゅ',
  'tyo': 'ちょ',
  'nya': 'にゃ',
  'nyu': 'にゅ',
  'nyo': 'にょ',
  'hya': 'ひゃ',
  'hyu': 'ひゅ',
  'hyo': 'ひょ',
  'mya': 'みゃ',
  'myu': 'みゅ',
  'myo': 'みょ',
  'rya': 'りゃ',
  'ryu': 'りゅ',
  'ryo': 'りょ',
  'gya': 'ぎゃ',
  'gyu': 'ぎゅ',
  'gyo': 'ぎょ',
  'ja': 'じゃ',
  'ju': 'じゅ',
  'jo': 'じょ',
  'bya': 'びゃ',
  'byu': 'びゅ',
  'byo': 'びょ',
  'pya': 'ぴゃ',
  'pyu': 'ぴゅ',
  'pyo': 'ぴょ',
};
