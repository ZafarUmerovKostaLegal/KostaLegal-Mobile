import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _directive = RegExp(r'^\s*(?:import|export)\s+([^;]+);', multiLine: true);
final _uriLiteral = RegExp(r'''['"]([^'"]+)['"]''');
final _domainPackages = {'dartz', 'equatable', 'intl'};

void main() {
  test('domain is independent of UI, persistence and transport', () {
    _checkImports(
      select: (source) =>
          source.startsWith('lib/features/') && source.contains('/domain/'),
      disallowed: (target) {
        if (target.startsWith('package:')) {
          return !_domainPackages.contains(
            target.split('/').first.substring(8),
          );
        }
        return {
              'dart:io',
              'dart:ui',
              'dart:html',
              'dart:js_interop',
            }.contains(target) ||
            target.contains('/data/') ||
            target.contains('/presentation/') ||
            target.startsWith('lib/app/') ||
            (target.startsWith('lib/core/') &&
                !RegExp(
                  r'^lib/core/(auth|error|text|usecase)/',
                ).hasMatch(target));
      },
    );
  });

  test('data adapters do not depend on presentation', () {
    _checkImports(
      select: (source) =>
          source.startsWith('lib/features/') && source.contains('/data/'),
      disallowed: (target) =>
          target.contains('/presentation/') ||
          target.startsWith('lib/app/') ||
          target.startsWith('lib/core/di/') ||
          target.startsWith('lib/core/router/'),
    );
  });

  test(
    'feature UI does not import network clients or persistence adapters',
    () {
      _checkImports(
        select: (source) =>
            source.startsWith('lib/features/') &&
            source.contains('/presentation/'),
        disallowed: (target) =>
            target.contains('/data/') ||
            target.startsWith('lib/core/network/') ||
            target.startsWith('package:http/'),
      );
    },
  );

  test('shared HTTP transport does not depend on feature implementations', () {
    _checkImports(
      select: (source) => source.startsWith('lib/core/network/'),
      disallowed: (target) => target.startsWith('lib/features/'),
    );
  });

  test('features receive dependencies from the composition root', () {
    _checkImports(
      select: (source) => source.startsWith('lib/features/'),
      disallowed: (target) =>
          target.startsWith('lib/core/di/') ||
          target.startsWith('package:get_it/'),
    );
  });
}

void _checkImports({
  required bool Function(String source) select,
  required bool Function(String target) disallowed,
}) {
  const projectPackage = 'package:kosta_legal/';
  final violations = <String>[];
  final root = Directory.current.uri;
  var scanned = 0;

  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final source = root.resolveUri(entity.uri).path.substring(root.path.length);
    if (!select(source)) continue;
    scanned++;

    for (final directive in _directive.allMatches(entity.readAsStringSync())) {
      for (final literal in _uriLiteral.allMatches(directive.group(1)!)) {
        final value = literal.group(1)!;
        final target = value.startsWith(projectPackage)
            ? 'lib/${value.substring(projectPackage.length)}'
            : Uri.parse(source).resolve(value).toString();
        if (disallowed(target)) violations.add('$source -> $target');
      }
    }
  }

  expect(scanned, greaterThan(0), reason: 'No matching project files scanned');
  expect(violations, isEmpty, reason: violations.join('\n'));
}
