/// Whether a shelf query must be repeated after its widget inputs change.
bool shouldReloadShelfQuery({
  required int previousRefreshSignal,
  required int refreshSignal,
  required bool previousHideFolders,
  required bool hideFolders,
  required bool previousHideFolderComics,
  required bool hideFolderComics,
}) =>
    previousRefreshSignal != refreshSignal ||
    previousHideFolders != hideFolders ||
    previousHideFolderComics != hideFolderComics;
