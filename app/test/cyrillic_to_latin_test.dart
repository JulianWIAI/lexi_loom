/// Unit tests for the runtime Russian Cyrillic-to-Latin transliteration.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:lexi_loom/core/cyrillic_to_latin.dart';

void main() {
  test('romanizes words in the pack style', () {
    expect(cyrillicToLatin('привет'), 'privet');
    expect(cyrillicToLatin('Привет'), 'Privet');
    expect(cyrillicToLatin('безнравственный'), 'beznravstvennyy');
    expect(cyrillicToLatin('щи'), 'shchi');
  });

  test('romanizes a full sentence and drops soft signs and stress marks', () {
    expect(
      cyrillicToLatin('Я очень сильно по тебе скучаю.'),
      'Ya ochen silno po tebe skuchayu.',
    );
    expect(cyrillicToLatin('ПРИВЕ\u0301Т'), 'PRIVET');
  });

  test('writes ye at word start and after vowels', () {
    expect(cyrillicToLatin('есть'), 'yest');
    expect(cyrillicToLatin('моё'), 'moyo');
    expect(cyrillicToLatin('поехал'), 'poyekhal');
  });

  test('fallbackLatinReading only applies to Cyrillic Russian text', () {
    expect(fallbackLatinReading('Привет', 'ru'), 'Privet');
    expect(fallbackLatinReading('Hello', 'ru'), isNull);
    expect(fallbackLatinReading('Привет', 'de'), isNull);
  });
}
