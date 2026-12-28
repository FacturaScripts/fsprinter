import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fsprinter/app_version.dart';

void main() {
  test('appVersion coincide con la versión de pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version =
        RegExp(r'^version:\s*([\d.]+)', multiLine: true).firstMatch(pubspec);
    expect(appVersion, version!.group(1));
  });

  test('isNewerVersion compara parte a parte', () {
    expect(isNewerVersion('1.10.0', '1.9.9'), isTrue);
    expect(isNewerVersion('2.0.1', '2.0'), isTrue);
    expect(isNewerVersion('2', '2.0.0'), isFalse);
    expect(isNewerVersion('1.5.3', '2.0.0'), isFalse);
    expect(isNewerVersion('2.1.0-beta', '2.0.9'), isTrue);
  });

  test('una versión vacía o no numérica no es más nueva', () {
    expect(isNewerVersion('', '1.0.0'), isFalse);
    expect(isNewerVersion('abc', '1.0.0'), isFalse);
  });
}
