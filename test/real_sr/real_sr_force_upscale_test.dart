import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zephyr/page/setting/real_sr/model/super_resolution_condition.dart';
import 'package:zephyr/page/setting/real_sr/service/online_image_processing.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_force_upscale.dart';
import 'package:zephyr/page/setting/real_sr/service/real_sr_settings.dart';
import 'package:zephyr/reader/super_resolution_status.dart';
import 'package:zephyr/type/enum.dart';
import 'package:zephyr/page/comic_read/model/normal_comic_ep_info.dart';
import 'package:zephyr/service/reader/reader_session_coordinator.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    RealSrForceUpscale.instance.reset();
  });

  tearDown(() {
    RealSrForceUpscale.instance.reset();
  });

  group('RealSrForceUpscale', () {
    test(
      'defaults to false, notifies on change, resets, and stays in memory',
      () async {
        final force = RealSrForceUpscale.instance;
        var events = 0;
        void listener() => events++;
        force.addListener(listener);
        addTearDown(() => force.removeListener(listener));

        expect(force.enabled, isFalse);

        force.setEnabled(false);
        expect(events, 0);

        force.setEnabled(true);
        expect(force.enabled, isTrue);
        expect(events, 1);

        force.setEnabled(true);
        expect(events, 1);

        force.toggle();
        expect(force.enabled, isFalse);
        expect(events, 2);

        force.setEnabled(true);
        expect(force.enabled, isTrue);
        force.reset();
        expect(force.enabled, isFalse);

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getKeys(), isEmpty);
      },
    );

    test(
      'force follows the active reader and resets on replacement or exit',
      () {
        final sessions = ReaderSessionCoordinator.instance;
        void attach(String id) => sessions.attachSession(
          comicId: id,
          from: 'test',
          title: id,
          epInfo: NormalComicEpInfo(epName: '1', docs: []),
          currentSlot: 0,
          totalSlots: 1,
          jumpToSlot: (_) async {},
        );
        attach('a');
        final force = RealSrForceUpscale.instance..setEnabled(true);
        attach('a');
        expect(force.enabled, isTrue);
        attach('b');
        expect(force.enabled, isFalse);
        force.setEnabled(true);
        sessions.detachSession('a');
        expect(force.enabled, isTrue);
        sessions.detachSession('b');
        expect(force.enabled, isFalse);
      },
    );

    test('saveResolutionThreshold notifies thresholdChanges', () async {
      var fired = 0;
      void listener() => fired++;
      RealSrSettings.thresholdChanges.addListener(listener);
      addTearDown(
        () => RealSrSettings.thresholdChanges.removeListener(listener),
      );

      await RealSrSettings.saveResolutionThreshold(
        RealSrResolutionThreshold.p1080,
      );
      expect(fired, 1);
      expect(
        await RealSrSettings.loadResolutionThreshold(),
        RealSrResolutionThreshold.p1080,
      );
    });
  });

  group('OnlineImageProcessing force upscale', () {
    late Directory tempDir;
    late File largePng;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('rossi_force_online_');
      // 1600x1600 exceeds 720p threshold so auto-upscale skips it by default.
      final image = img.Image(width: 1600, height: 1600);
      largePng = File('${tempDir.path}/large_page.png');
      await largePng.writeAsBytes(img.encodePng(image));
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'normal mode skips image above threshold, force mode does not skip',
      () async {
        SharedPreferences.setMockInitialValues({
          'realsr_auto_upscale': true,
          'realsr_resolution_threshold': RealSrResolutionThreshold.p720.name,
        });

        final normalResult = await OnlineImageProcessing.process(
          largePng.path,
          bookKey: 'online:force_test',
        );
        expect(normalResult, isNull);
        final skippedSnapshot = OnlineImageProcessing.statusFor(
          largePng.path,
          bookKey: 'online:force_test',
        );
        expect(skippedSnapshot?.phase, SuperResolutionPagePhase.skipped);

        RealSrForceUpscale.instance.setEnabled(true);
        // Background downloads retain their own automatic policy.
        await OnlineImageProcessing.process(
          largePng.path,
          bookKey: 'background',
        );
        expect(
          OnlineImageProcessing.statusFor(
            largePng.path,
            bookKey: 'background',
          )?.phase,
          SuperResolutionPagePhase.skipped,
        );
        try {
          await OnlineImageProcessing.process(
            largePng.path,
            forceUpscale: RealSrForceUpscale.instance.enabled,
            bookKey: 'online:force_test',
          );
        } catch (_) {
          // Model files are absent in headless tests; we assert the skip gate was bypassed.
        }
        final forcedSnapshot = OnlineImageProcessing.statusFor(
          largePng.path,
          bookKey: 'online:force_test',
        );
        expect(forcedSnapshot?.phase, isNot(SuperResolutionPagePhase.skipped));
        expect(forcedSnapshot?.upscaleEnabled, isTrue);
      },
    );

    test(
      'force mode bypasses conditional skip rule and disabled book setting',
      () async {
        final skipCondition = SuperResolutionCondition.createDefault().copyWith(
          enabled: true,
          priority: 0,
          action: const ConditionAction(skip: true),
        );
        SharedPreferences.setMockInitialValues({
          'realsr_auto_upscale': false,
          'realsr_conditional_enabled': true,
          'realsr_conditions_json': SuperResolutionCondition.encodeList([
            skipCondition,
          ]),
        });

        final disabledResult = await OnlineImageProcessing.process(
          largePng.path,
          bookKey: 'online:force_cond',
        );
        expect(disabledResult, isNull);
        expect(
          OnlineImageProcessing.statusFor(
            largePng.path,
            bookKey: 'online:force_cond',
          )?.phase,
          SuperResolutionPagePhase.disabled,
        );

        RealSrForceUpscale.instance.setEnabled(true);
        try {
          await OnlineImageProcessing.process(
            largePng.path,
            forceUpscale: RealSrForceUpscale.instance.enabled,
            bookKey: 'online:force_cond',
          );
        } catch (_) {
          // Model files are absent in headless tests; we assert the skip gate was bypassed.
        }
        final forcedSnapshot = OnlineImageProcessing.statusFor(
          largePng.path,
          bookKey: 'online:force_cond',
        );
        expect(forcedSnapshot?.phase, isNot(SuperResolutionPagePhase.skipped));
        expect(forcedSnapshot?.phase, isNot(SuperResolutionPagePhase.disabled));
        expect(forcedSnapshot?.upscaleEnabled, isTrue);
      },
    );
  });
}
