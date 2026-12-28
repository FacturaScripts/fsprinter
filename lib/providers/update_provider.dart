import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_version.dart';
import '../platform/tray_service.dart';
import '../services/update_service.dart';

/// Fase en la que está la actualización de la app.
enum UpdatePhase {
  /// No hay versión nueva o no se ha podido comprobar.
  none,

  /// Hay una versión nueva por descargar.
  available,

  /// Se está descargando.
  downloading,

  /// Descargada: la app se cierra para instalarla o reiniciarse.
  ready,

  /// La descarga o la instalación han fallado.
  failed,
}

/// Estado del aviso de actualización.
class UpdateState {
  /// Fase actual.
  final UpdatePhase phase;

  /// Versión nueva encontrada, si la hay.
  final UpdateInfo? info;

  /// Porcentaje descargado.
  final int percent;

  /// Motivo del fallo en [UpdatePhase.failed].
  final String error;

  const UpdateState({
    this.phase = UpdatePhase.none,
    this.info,
    this.percent = 0,
    this.error = '',
  });
}

/// Servicio de actualizaciones; los tests lo sobrescriben.
final updateServiceProvider = Provider<UpdateService>((ref) {
  final service = UpdateService();
  ref.onDispose(service.dispose);
  return service;
});

/// Comprueba al abrir la app si hay una versión más reciente y gestiona su
/// descarga e instalación.
class UpdateNotifier extends Notifier<UpdateState> {
  /// Margen para que se lea el aviso y arranque el instalador antes de salir.
  static const _quitDelay = Duration(seconds: 2);

  @override
  UpdateState build() {
    if (UpdateService.isSupported) {
      unawaited(_check(ref.watch(updateServiceProvider)));
    }
    return const UpdateState();
  }

  Future<void> _check(UpdateService service) async {
    try {
      final info = await service.check();
      if (info != null && ref.mounted) {
        state = UpdateState(phase: UpdatePhase.available, info: info);
      }
    } catch (error) {
      // Sin red o con GitHub caído no se avisa: no impide imprimir.
      debugPrint('No se pudo comprobar la última versión: $error');
    }
  }

  /// Descarga la versión nueva y la instala. Si la release no tiene un binario
  /// para esta instalación abre la página de descargas.
  Future<void> install() async {
    final info = state.info;
    if (info == null ||
        state.phase == UpdatePhase.downloading ||
        state.phase == UpdatePhase.ready) {
      return;
    }

    final url = info.downloadUrl;
    if (url == null) {
      await openDownloadPage();
      return;
    }

    state = UpdateState(phase: UpdatePhase.downloading, info: info);
    try {
      final service = ref.read(updateServiceProvider);
      final directory =
          await getDownloadsDirectory() ?? await getTemporaryDirectory();
      final file = await service.download(url, directory, onProgress: (value) {
        if (ref.mounted) {
          state = UpdateState(
              phase: UpdatePhase.downloading, info: info, percent: value);
        }
      });

      if (info.isAppImage) {
        final path = await service.installAppImage(file);
        state = UpdateState(phase: UpdatePhase.ready, info: info, percent: 100);
        await Future<void>.delayed(_quitDelay);
        await Process.start(path, const [], mode: ProcessStartMode.detached);
      } else {
        if (!await launchUrl(Uri.file(file.path))) {
          throw UpdateException('No se pudo abrir ${file.path}');
        }
        state = UpdateState(phase: UpdatePhase.ready, info: info, percent: 100);
        // El instalador tiene que sobrescribir los archivos de la app.
        await Future<void>.delayed(_quitDelay);
      }
      await TrayService.instance.quit();
    } catch (error) {
      if (ref.mounted) {
        state = UpdateState(
            phase: UpdatePhase.failed, info: info, error: '$error');
      }
    }
  }
}

/// Estado del aviso de actualización.
final updateProvider =
    NotifierProvider<UpdateNotifier, UpdateState>(UpdateNotifier.new);

/// Abre en el navegador la página de descargas de fsprinter.
Future<void> openDownloadPage() async {
  await launchUrl(Uri.parse(downloadPageUrl),
      mode: LaunchMode.externalApplication);
}
