import 'package:flutter_test/flutter_test.dart';
import 'package:one_pixel/core/utils/app_utils.dart';

void main() {
  group('InputValidator Tests', () {
    test('validateMessage - rejects empty', () {
      final result = InputValidator.validateMessage('');
      expect(result.isValid, false);
      expect(result.errorMessage, contains('فارغة'));
    });

    test('validateMessage - rejects too long', () {
      final longText = 'a' * 5001;
      final result = InputValidator.validateMessage(longText);
      expect(result.isValid, false);
      expect(result.errorMessage, contains('طويلة'));
    });

    test('validateMessage - rejects dangerous content', () {
      final result = InputValidator.validateMessage('<script>alert("xss")</script>');
      expect(result.isValid, false);
      expect(result.errorMessage, contains('آمن'));
    });

    test('validateEmail - valid', () {
      final result = InputValidator.validateEmail('test@example.com');
      expect(result.isValid, true);
    });

    test('validateEmail - invalid', () {
      final result = InputValidator.validateEmail('invalid-email');
      expect(result.isValid, false);
      expect(result.errorMessage, contains('غير صحيح'));
    });
  });

  group('InputSanitizer Tests', () {
    test('sanitize HTML tags', () {
      const input = '<script>alert("xss")</script>Hello';
      final result = InputSanitizer.sanitize(input);
      expect(result, equals('Hello'));
    });

    test('extract URLs', () {
      const input = 'Check this https://example.com';
      final urls = InputSanitizer.extractUrls(input);
      expect(urls.length, equals(1));
      expect(urls[0], contains('example.com'));
    });
  });

  group('String Extensions Tests', () {
    test('truncate', () {
      const text = 'This is a long text';
      expect(text.truncate(10), equals('This is...'));
    });

    test('wordCount', () {
      expect('Hello World Test'.wordCount, equals(3));
    });
  });

  group('CacheManager Tests', () {
    test('set and get', () {
      final cache = CacheManager<String>();
      cache.set('key1', 'value1');
      expect(cache.get('key1'), equals('value1'));
    });

    test('expiration', () async {
      final cache = CacheManager<String>();
      cache.set('key1', 'value1', ttl: const Duration(milliseconds: 10));
      expect(cache.get('key1'), equals('value1'));
      await Future.delayed(const Duration(milliseconds: 20));
      expect(cache.get('key1'), null);
    });
  });

  group('PaginationManager Tests', () {
    test('initial state', () {
      final manager = PaginationManager();
      expect(manager.currentPage, equals(0));
      expect(manager.isFirstPage, true);
    });

    test('nextPage', () {
      final manager = PaginationManager();
      manager.nextPage();
      expect(manager.currentPage, equals(1));
    });
  });
}
