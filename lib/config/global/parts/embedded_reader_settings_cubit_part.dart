part of '../global_setting.dart';

/// A separate persisted reader profile using Rossi's existing settings model.
/// Non-reader state follows the app; editing this Cubit never writes Rossi's
/// global database, sync clock or process-wide UI flags.
final class EmbeddedReaderSettingsCubit extends GlobalSettingCubit {
  EmbeddedReaderSettingsCubit._(
    this.rossi,
    this._preferences,
    GlobalSettingState initial,
  ) : super._withState(initial) {
    _rossiChanges = rossi.stream.listen((state) {
      if (!isClosed) {
        emit(GlobalSettingCubit._withReaderSettings(state, this.state));
      }
    });
  }

  static const _preferenceKey = 'ptilo_rossi_reader_profile_v1';
  final GlobalSettingCubit rossi;
  final SharedPreferences _preferences;
  late final StreamSubscription<GlobalSettingState> _rossiChanges;

  static Future<EmbeddedReaderSettingsCubit> openForPtilo(
    GlobalSettingCubit rossi,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_preferenceKey);
    var initial = rossi.state;
    if (raw != null) {
      try {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        initial = initial.copyWith(
          readSetting: ReadSettingState.fromJson(
            json['readSetting'] as Map<String, dynamic>,
          ),
          operationBindingSetting: migrateOperationBindingSetting(
            OperationBindingSettingState.fromJson(
              json['operationBindingSetting'] as Map<String, dynamic>,
            ),
          ),
        );
      } catch (error, stack) {
        // A corrupt profile must not prevent the reader from opening. Retain
        // the raw value until the next explicit edit or import.
        logger.e(
          'Load Ptilo reader settings failed',
          error: error,
          stackTrace: stack,
        );
      }
    }
    final cubit = EmbeddedReaderSettingsCubit._(rossi, prefs, initial);
    if (raw == null) cubit._enqueueSettingsWrite(initial);
    return cubit;
  }

  @override
  Future<void> _persistAndEmit(
    GlobalSettingState newState, {
    bool forceWrite = false,
  }) {
    var next = GlobalSettingCubit._withReaderSettings(state, newState);
    if (next.operationBindingSetting.bindingsJson !=
        state.operationBindingSetting.bindingsJson) {
      next = migrateOperationBindingsInSettings(next, fallback: state);
    }
    if (next == state && !forceWrite) return Future<void>.value();
    final write = _enqueueSettingsWrite(next);
    emit(next);
    return write;
  }

  @override
  Future<void> _persistGlobalSetting(GlobalSettingState state) async {
    final saved = await _preferences.setString(
      _preferenceKey,
      jsonEncode({
        'readSetting': state.readSetting.toJson(),
        'operationBindingSetting': state.operationBindingSetting.toJson(),
      }),
    );
    if (!saved) throw StateError('Could not save the Ptilo reader profile');
  }

  @override
  Future<void> close() async {
    await _rossiChanges.cancel();
    await super.close();
    await waitForSettingsWrites();
  }
}
