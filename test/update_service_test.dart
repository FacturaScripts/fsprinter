import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fsprinter/services/update_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _base =
    'https://github.com/FacturaScripts/fsprinter/releases/download/v9.0.0';

/// Nombres de los binarios de una release real, en el orden de GitHub.
const _names = [
  'FSPrinter-linux.AppImage',
  'FSPrinter-linux.deb',
  'FSPrinter-linux.rpm',
  'FSPrinter-mac-arm64.dmg',
  'FSPrinter-mac-arm64.zip',
  'FSPrinter-mac-intel-x64.dmg',
  'FSPrinter-mac-intel-x64.zip',
  'FSPrinter-windows-Portable.zip',
  'FSPrinter-windows-Setup.exe',
];

final _assets = [
  for (final name in _names)
    {'name': name, 'browser_download_url': '$_base/$name'},
];

http.Client _releaseClient(String tag) => MockClient((request) async =>
    http.Response(jsonEncode({'tag_name': tag, 'assets': _assets}), 200));

void main() {
  late Directory dir;

  setUp(() => dir = Directory.systemTemp.createTempSync('fsprinter_test_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('findAsset elige el binario de cada instalación', () {
    String? name(UpdateTarget target) =>
        UpdateService.findAsset(_assets, target)?.pathSegments.last;

    expect(name(const UpdateTarget(platform: 'windows')),
        'FSPrinter-windows-Setup.exe');
    expect(name(const UpdateTarget(platform: 'macos', arch: 'arm64')),
        'FSPrinter-mac-arm64.dmg');
    expect(name(const UpdateTarget(platform: 'macos', arch: 'x64')),
        'FSPrinter-mac-intel-x64.dmg');
    for (final (format, expected) in [
      ('appimage', 'FSPrinter-linux.AppImage'),
      ('deb', 'FSPrinter-linux.deb'),
      ('rpm', 'FSPrinter-linux.rpm'),
    ]) {
      expect(name(UpdateTarget(platform: 'linux', linuxPackage: format)),
          expected);
    }
    expect(
        UpdateService.findAsset(
            const [], const UpdateTarget(platform: 'windows')),
        isNull);
  });

  test('check solo avisa si la release es más reciente', () async {
    const target = UpdateTarget(platform: 'linux', linuxPackage: 'appimage');

    final newer = await UpdateService(client: _releaseClient('v2.1.0'))
        .check(currentVersion: '2.0.0', target: target);
    expect(newer!.version, '2.1.0');
    expect(newer.isAppImage, isTrue);

    // La última versión de Electron no debe ofrecerse a la app Flutter.
    final older = await UpdateService(client: _releaseClient('v1.5.3'))
        .check(currentVersion: '2.0.0', target: target);
    expect(older, isNull);
  });

  test('check lanza un error si GitHub no responde bien', () {
    final service = UpdateService(
        client: MockClient((_) async => http.Response('', 403)));
    expect(service.check(), throwsA(isA<UpdateException>()));
  });

  group('detectLinuxPackage', () {
    UpdateService service(Map<String, ProcessResult> results,
            {Map<String, String> environment = const {}}) =>
        UpdateService(
          environment: environment,
          runner: (command, _) async =>
              results[command] ??
              (throw ProcessException(command, const [], 'no existe')),
        );

    test('AppImage, deb, rpm y desconocido', () async {
      expect(
          await service({}, environment: {'APPIMAGE': '/x.AppImage'})
              .detectLinuxPackage(),
          'appimage');
      expect(
          await service({
            'dpkg-query': ProcessResult(0, 0, 'install ok installed', ''),
          }).detectLinuxPackage(),
          'deb');
      expect(
          await service({
            'dpkg-query': ProcessResult(0, 1, '', ''),
            'rpm': ProcessResult(0, 0, 'fsprinter-2.0.0', ''),
          }).detectLinuxPackage(),
          'rpm');
      expect(await service({}).detectLinuxPackage(), 'appimage');
    });
  });

  group('download', () {
    test('guarda el archivo, informa del progreso y no deja el .part',
        () async {
      final service = UpdateService(
          client: MockClient(
              (_) async => http.Response.bytes(List.filled(100, 7), 200)));
      final progress = <int>[];

      final file = await service.download(
          Uri.parse('$_base/FSPrinter-windows-Setup.exe'), dir,
          onProgress: progress.add);

      expect(file.path, endsWith('FSPrinter-windows-Setup.exe'));
      expect(file.lengthSync(), 100);
      expect(progress.last, 100);
      expect(dir.listSync(), hasLength(1));
    });

    test('rechaza hosts no permitidos y http', () {
      final service = UpdateService(
          client: MockClient((_) async => fail('no debe descargar')));
      for (final url in [
        'https://example.com/FSPrinter-windows-Setup.exe',
        'http://github.com/FSPrinter-windows-Setup.exe',
      ]) {
        expect(service.download(Uri.parse(url), dir),
            throwsA(isA<UpdateException>()));
      }
    });

    test('una descarga cortada no deja restos', () async {
      final service = UpdateService(
        client: MockClient.streaming((_, _) async => http.StreamedResponse(
            Stream.fromIterable([
              [1, 2, 3]
            ]).followedByError(),
            200)),
      );
      await expectLater(
          service.download(Uri.parse('$_base/FSPrinter-windows-Setup.exe'), dir),
          throwsA(isA<SocketException>()));
      expect(dir.listSync(), isEmpty);
    });
  });

  group('installAppImage', () {
    test('sustituye el AppImage en uso y borra la descarga', () async {
      final current = File('${dir.path}/actual.AppImage')
        ..writeAsStringSync('vieja');
      final downloaded = File('${dir.path}/FSPrinter-linux.AppImage')
        ..writeAsStringSync('nueva');

      final path = await UpdateService(environment: {'APPIMAGE': current.path})
          .installAppImage(downloaded);

      expect(path, current.path);
      expect(current.readAsStringSync(), 'nueva');
      expect(current.statSync().modeString(), 'rwxr-xr-x');
      expect(downloaded.existsSync(), isFalse);
      expect(dir.listSync(), hasLength(1));
    });

    test('si no puede sustituirlo arranca el descargado', () async {
      final downloaded = File('${dir.path}/FSPrinter-linux.AppImage')
        ..writeAsStringSync('nueva');

      final path = await UpdateService(
              environment: {'APPIMAGE': '${dir.path}/no-existe/a.AppImage'})
          .installAppImage(downloaded);

      expect(path, downloaded.path);
      expect(downloaded.existsSync(), isTrue);
    });
  }, skip: Platform.isWindows ? 'AppImage solo existe en Linux' : null);
}

extension on Stream<List<int>> {
  /// Emite los datos y después corta la conexión.
  Stream<List<int>> followedByError() async* {
    yield* this;
    throw const SocketException('conexión perdida');
  }
}
