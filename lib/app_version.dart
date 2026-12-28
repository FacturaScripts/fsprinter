/// Versión de la app y comparación de versiones.
library;

/// Versión de fsprinter, sin número de compilación.
///
/// Debe coincidir con `version` de `pubspec.yaml` (lo comprueba
/// `test/app_version_test.dart`). Es una constante, y no una consulta a
/// package_info, para que esté disponible también en los isolates de segundo
/// plano (push y servicio de Android).
const String appVersion = '2.0.0';

/// Página de descargas de fsprinter, que se abre cuando la app no puede
/// descargar por sí misma la actualización.
const String downloadPageUrl = 'https://facturascripts.com/fsprinter';

/// Devuelve true si la versión [a] es más nueva que la [b], comparando
/// "x.y.z" parte a parte. Las partes ausentes o no numéricas cuentan como 0.
bool isNewerVersion(String a, String b) {
  final partsA = _parts(a);
  final partsB = _parts(b);
  final length = partsA.length > partsB.length ? partsA.length : partsB.length;
  for (var i = 0; i < length; i++) {
    final numA = i < partsA.length ? partsA[i] : 0;
    final numB = i < partsB.length ? partsB[i] : 0;
    if (numA != numB) {
      return numA > numB;
    }
  }
  return false;
}

/// Convierte "1.5.3" en [1, 5, 3], quedándose con los dígitos iniciales de
/// cada parte.
List<int> _parts(String version) {
  return version
      .split('.')
      .map((part) =>
          int.tryParse(RegExp(r'^\s*\d+').stringMatch(part)?.trim() ?? '') ?? 0)
      .toList();
}
