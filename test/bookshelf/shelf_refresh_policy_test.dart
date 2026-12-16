import 'package:flutter_test/flutter_test.dart';
import 'package:zephyr/page/bookshelf/method/shelf_refresh_policy.dart';

void main() {
  test('reloads when hideFolders changes', () {
    expect(
      shouldReloadShelfQuery(
        previousRefreshSignal: 0,
        refreshSignal: 0,
        previousHideFolders: false,
        hideFolders: true,
        previousHideFolderComics: false,
        hideFolderComics: false,
      ),
      isTrue,
    );
  });

  test('reloads when hideFolderComics changes', () {
    expect(
      shouldReloadShelfQuery(
        previousRefreshSignal: 0,
        refreshSignal: 0,
        previousHideFolders: false,
        hideFolders: false,
        previousHideFolderComics: false,
        hideFolderComics: true,
      ),
      isTrue,
    );
  });

  test('does not reload when query inputs are unchanged', () {
    expect(
      shouldReloadShelfQuery(
        previousRefreshSignal: 0,
        refreshSignal: 0,
        previousHideFolders: false,
        hideFolders: false,
        previousHideFolderComics: false,
        hideFolderComics: false,
      ),
      isFalse,
    );
  });
}
