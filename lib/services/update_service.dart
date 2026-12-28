import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:http/http.dart' as http;

import '../app_version.dart';

/// Ejecuta un programa del sistema y devuelve su resultado.
typedef CommandRunner = Future<ProcessResult> Function(
    String executable, List<String> arguments);

/// Error al descargar o preparar una actualización.
class UpdateException implements Exception {
  /// Descripción del error, apta para mostrarla al usuario.
  final String message;

  const UpdateException(this.message);

  @override
  String toString() => message;
}

/// Instalación actual: determina qué binario de la release le corresponde.
class UpdateTarget {
  /// Sistema operativo, como en [Platform.operatingSystem].
  final String platform;

  /// Arquitectura del equipo: `arm64` o `x64`.
  final String arch;

  /// Formato con el que se instaló en Linux: `appimage`, `deb` o `rpm`.
  final String linuxPackage;

  const UpdateTarget({
    required this.platform,
    this.arch = 'x64',
    this.linuxPackage = 'appimage',
  });
}

/// Versión publicada más reciente que la instalada.
class UpdateInfo {
  /// Versión publicada, sin la `v` inicial.
  final String version;

  /// Descarga para esta instalación, o null si la release no la incluye.
  final Uri? downloadUrl;

  const UpdateInfo({required this.version, this.downloadUrl});

  /// La actualización es un AppImage: se sustituye y se reinicia la app en
  /// lugar de abrir un instalador.
  bool get isAppImage =>
      downloadUrl?.path.toLowerCase().endsWith('.appimage') ?? false;
}

/// Busca, descarga y prepara las actualizaciones de la app de escritorio,
/// publicadas como releases de GitHub.
///
/// En móvil no se usa: allí las actualizaciones llegan por la tienda.
class UpdateService {
  static final _latestReleaseUrl = Uri.parse(
      'https://api.github.com/repos/FacturaScripts/fsprinter/releases/latest');

  /// Hosts desde los que se permite descargar una actualización.
  static const _allowedHosts = {
    'github.com',
    'objects.githubusercontent.com',
    'facturascripts.com',
  };

  final http.Client _client;
  final CommandRunner _run;
  final Map<String, String> _environment;

  UpdateService({
    http.Client? client,
    CommandRunner runner = Process.run,
    Map<String, String>? environment,
  })  : _client = client ?? http.Client(),
        _run = runner,
        _environment = environment ?? Platform.environment;

  /// La plataforma actual se actualiza desde la propia app.
  static bool get isSupported =>
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;

  /// Consulta la última release y devuelve sus datos si es más reciente que
  /// [currentVersion], o null si la app está al día.
  Future<UpdateInfo?> check({
    String currentVersion = appVersion,
    UpdateTarget? target,
  }) async {
    final response = await _client.get(_latestReleaseUrl);
    if (response.statusCode != 200) {
      throw UpdateException(
          'No se pudo consultar la última versión (${response.statusCode})');
    }

    final release = jsonDecode(response.body) as Map<String, dynamic>;
    final version = (release['tag_name'] as String? ?? '')
        .replaceFirst(RegExp('^v', caseSensitive: false), '');
    if (version.isEmpty || !isNewerVersion(version, currentVersion)) {
      return null;
    }

    final assets = release['assets'];
    return UpdateInfo(
      version: version,
      downloadUrl: findAsset(
        assets is List ? assets : const [],
        target ?? await detectTarget(),
      ),
    );
  }

  /// Busca entre los [assets] de una release el que corresponde a [target].
  /// Los nombres los fija `.github/workflows/build.yml`:
  /// - Windows: el instalador `FSPrinter-windows-Setup.exe`.
  /// - Mac: `FSPrinter-mac-arm64.dmg` o `FSPrinter-mac-intel-x64.dmg`.
  /// - Linux: `FSPrinter-linux.<ext>`, con el formato ya instalado.
  static Uri? findAsset(List<dynamic> assets, UpdateTarget target) {
    final (extension, mustInclude) = switch (target.platform) {
      'windows' => ('.exe', 'setup'),
      'macos' => ('.dmg', '-${target.arch}.'),
      _ => ('.${target.linuxPackage}', ''),
    };

    for (final asset in assets.whereType<Map<String, dynamic>>()) {
      final name = '${asset['name'] ?? ''}'.toLowerCase();
      if (name.endsWith(extension) && name.contains(mustInclude)) {
        return Uri.tryParse('${asset['browser_download_url'] ?? ''}');
      }
    }
    return null;
  }

  /// Detecta el sistema, la arquitectura y el formato instalado.
  Future<UpdateTarget> detectTarget() async {
    return UpdateTarget(
      platform: Platform.operatingSystem,
      arch: await _detectArch(),
      linuxPackage: Platform.isLinux ? await detectLinuxPackage() : 'appimage',
    );
  }

  Future<String> _detectArch() async {
    if (Platform.isMacOS) {
      // Vale 1 en un Apple Silicon aunque la app corra bajo Rosetta.
      final result = await _tryRun('sysctl', ['-n', 'hw.optional.arm64']);
      return result?.trim() == '1' ? 'arm64' : 'x64';
    }
    return Abi.current().toString().endsWith('arm64') ? 'arm64' : 'x64';
  }

  /// Detecta cómo se instaló la app en Linux. Si no se puede determinar se usa
  /// el AppImage, que funciona en cualquier distribución.
  Future<String> detectLinuxPackage() async {
    if (_environment['APPIMAGE']?.isNotEmpty ?? false) {
      return 'appimage';
    }
    final dpkg =
        await _tryRun('dpkg-query', ['-W', r'-f=${Status}', 'fsprinter']);
    if (dpkg != null && dpkg.contains('install ok installed')) {
      return 'deb';
    }
    if (await _tryRun('rpm', ['-q', 'fsprinter']) != null) {
      return 'rpm';
    }
    return 'appimage';
  }

  /// Salida del comando, o null si falla o no existe.
  Future<String?> _tryRun(String executable, List<String> arguments) async {
    try {
      final result = await _run(executable, arguments);
      return result.exitCode == 0 ? '${result.stdout}' : null;
    } on ProcessException {
      return null;
    }
  }

  /// Descarga [url] en [directory] avisando del porcentaje con [onProgress].
  ///
  /// Se escribe en un `.part` que se renombra al terminar, para no abrir nunca
  /// una descarga a medias ni pisar el archivo en uso: los nombres son fijos y
  /// el AppImage en marcha puede estar en esa misma carpeta.
  Future<File> download(
    Uri url,
    Directory directory, {
    void Function(int percent)? onProgress,
  }) async {
    if (url.scheme != 'https' || !_allowedHosts.contains(url.host)) {
      throw UpdateException('Host de descarga no permitido: ${url.host}');
    }

    final response = await _client.send(http.Request('GET', url));
    if (response.statusCode != 200) {
      throw UpdateException(
          'No se pudo descargar el archivo (${response.statusCode})');
    }

    final destination = '${directory.path}${Platform.pathSeparator}'
        '${url.path.split('/').last}';
    final part = File('$destination.part');
    final sink = part.openWrite();
    try {
      final total = response.contentLength ?? 0;
      var received = 0;
      var lastPercent = -1;
      await sink.addStream(response.stream.map((chunk) {
        received += chunk.length;
        final percent = total > 0 ? received * 100 ~/ total : 0;
        if (percent != lastPercent) {
          lastPercent = percent;
          onProgress?.call(percent);
        }
        return chunk;
      }));
      await sink.close();
    } catch (_) {
      await sink.close().catchError((_) {});
      if (part.existsSync()) {
        part.deleteSync();
      }
      rethrow;
    }

    return part.rename(destination);
  }

  /// Da permisos de ejecución al AppImage [downloaded] y, si la app corre desde
  /// otro AppImage, lo sustituye para que los accesos directos existentes abran
  /// la versión nueva. Devuelve la ruta que hay que arrancar.
  Future<String> installAppImage(File downloaded) async {
    await _makeExecutable(downloaded.path);

    final current = _environment['APPIMAGE'];
    if (current == null ||
        current.isEmpty ||
        File(current).absolute.path == downloaded.absolute.path) {
      return downloaded.path;
    }

    // Copia y renombrado atómico: es seguro aunque el antiguo siga en uso.
    final temporary = File('$current.new');
    try {
      await downloaded.copy(temporary.path);
      await _makeExecutable(temporary.path);
      await temporary.rename(current);
      await downloaded.delete();
      return current;
    } on FileSystemException {
      // Sin permisos en la carpeta del AppImage: se arranca el descargado.
      if (temporary.existsSync()) {
        temporary.deleteSync();
      }
      return downloaded.path;
    }
  }

  Future<void> _makeExecutable(String path) async {
    final result = await _run('chmod', ['755', path]);
    if (result.exitCode != 0) {
      throw UpdateException('No se pudo dar permiso de ejecución a $path');
    }
  }

  /// Libera el cliente HTTP.
  void dispose() => _client.close();
}
