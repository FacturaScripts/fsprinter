import 'dart:async';
import 'dart:io';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:flutter_test/flutter_test.dart';
import 'package:fsprinter/services/isolate_lock.dart';

const _name = 'prueba';

/// Coge el bloqueo en otro isolate, avisa y lo mantiene 300 ms.
Future<void> _holdLock(SendPort events) async {
  await const IsolateLock(_name).run(() async {
    events.send('dentro');
    await Future<void>.delayed(const Duration(milliseconds: 300));
    events.send('fuera');
  });
}

void main() {
  tearDown(() => IsolateNameServer.removePortNameMapping(_name));

  test('dos isolates no entran a la vez', () async {
    final port = ReceivePort();
    final events = <String>[];
    final inside = Completer<void>();
    port.listen((message) {
      events.add(message as String);
      if (!inside.isCompleted) {
        inside.complete();
      }
    });

    await Isolate.spawn(_holdLock, port.sendPort);
    await inside.future;
    await const IsolateLock(_name).run(() async {
      // Deja llegar los mensajes que el otro isolate ya hubiera enviado.
      await pumpEventQueue();
      events.add('segundo');
    });

    expect(events, ['dentro', 'fuera', 'segundo']);
    port.close();
  });

  test('recupera el bloqueo de un isolate que murió sin soltarlo', () async {
    final dead = ReceivePort();
    IsolateNameServer.registerPortWithName(dead.sendPort, _name);
    dead.close();

    var ran = false;
    final done = await const IsolateLock(_name,
            aliveTimeout: Duration(milliseconds: 50))
        .run(() async => ran = true);

    expect(done, isTrue);
    expect(ran, isTrue);
    expect(IsolateNameServer.lookupPortByName(_name), isNull);
  });

  test('con maxWait desiste si sigue ocupado', () async {
    final release = Completer<void>();
    final first = const IsolateLock(_name).run(() => release.future);

    final done = await const IsolateLock(_name).run(
        () async => fail('no debe ejecutarse'),
        maxWait: const Duration(milliseconds: 150));

    expect(done, isFalse);
    release.complete();
    expect(await first, isTrue);
  });

  test('se suelta aunque la acción falle', () async {
    await expectLater(
        const IsolateLock(_name)
            .run(() async => throw const SocketException('fallo')),
        throwsA(isA<SocketException>()));
    expect(IsolateNameServer.lookupPortByName(_name), isNull);
  });
}
