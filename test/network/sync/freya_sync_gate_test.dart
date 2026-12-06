import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/network/sync/freya_sync_gate.dart';
import 'package:zephyr/src/rust/api/freya_sync.dart';
import 'package:zephyr/util/rust/rust_loader.dart';

void main() {
  test(
    'both entrances reuse one identity and one settings metadata file',
    () async {
      await initRustLib();
      final root = await Directory.systemTemp.createTemp('freya-cloud-bridge-');
      addTearDown(() => root.delete(recursive: true));
      expect(
        await resolveFreyaSyncDeviceId(root: root.path, candidate: 'rossi-id'),
        'rossi-id',
      );
      expect(
        await resolveFreyaSyncDeviceId(root: root.path, candidate: 'venire-id'),
        'rossi-id',
      );
      const metadata = '{"reader":{"updatedAt":123}}';
      final entered = Completer<void>();
      final release = Completer<void>();
      final first = runWithFreyaSyncLease(root.path, (lease) async {
        expect(await lease!.readSettingsMeta(), isNull);
        await lease.writeSettingsMeta(json: metadata);
        entered.complete();
        await release.future;
      });
      try {
        await Future.any([entered.future, first.then((_) {})]);
        final second = await runWithFreyaSyncLease(root.path, (_) async {
          fail('busy sync must not run the cloud operation');
        });
        expect(second, isFalse);
      } finally {
        release.complete();
        expect(await first, isTrue);
      }
      expect(
        await runWithFreyaSyncLease(root.path, (lease) async {
          expect(await lease!.readSettingsMeta(), metadata);
        }),
        isTrue,
      );
    },
  );

  test(
    'operation failure releases the lease and legacy mode takes no lock',
    () async {
      await initRustLib();
      final root = await Directory.systemTemp.createTemp('freya-cloud-error-');
      addTearDown(() => root.delete(recursive: true));
      final error = StateError('synthetic cloud failure');
      await expectLater(
        runWithFreyaSyncLease(root.path, (_) async => throw error),
        throwsA(same(error)),
      );
      expect(await runWithFreyaSyncLease(root.path, (_) async {}), isTrue);
      expect(
        await runWithFreyaSyncLease(null, (lease) async {
          expect(lease, isNull);
        }),
        isTrue,
      );
    },
  );
}
