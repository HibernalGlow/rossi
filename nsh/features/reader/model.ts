import type {
  ReaderMode,
  ReaderPageRef,
  ReaderPreferences,
} from "venire-contracts";

export const ALL_READER_MODES: readonly ReaderMode[] = [
  "webtoon",
  "ltr",
  "rtl",
  "vertical",
  "double_ltr",
  "double_rtl",
];

export const READER_MODE_LABELS: Record<ReaderMode, string> = {
  webtoon: "Webtoon",
  ltr: "LTR",
  rtl: "RTL",
  vertical: "Vertical",
  double_ltr: "Double LTR",
  double_rtl: "Double RTL",
};

export function clampPageIndex(index: number, total: number): number {
  if (total <= 0) return 0;
  if (!Number.isFinite(index)) return 0;
  return Math.max(0, Math.min(total - 1, Math.trunc(index)));
}

export function isDoublePageMode(mode: ReaderMode): boolean {
  return mode === "double_ltr" || mode === "double_rtl";
}

export function isRtlMode(mode: ReaderMode): boolean {
  return mode === "rtl" || mode === "double_rtl";
}

/**
 * Compute visible page indices for the current canvas frame.
 * - Single / webtoon / vertical modes display `[currentIndex]`.
 * - Double-page modes pair adjacent pages (keeping page 0 solo when `doublePageCoverSingle` is true)
 *   and return visual left-to-right order (`[second, first]` for `double_rtl`).
 */
export function visibleCanvasPages(
  pages: readonly ReaderPageRef[],
  currentIndex: number,
  prefs: ReaderPreferences,
): ReaderPageRef[] {
  if (pages.length === 0) return [];
  const idx = clampPageIndex(currentIndex, pages.length);
  if (!isDoublePageMode(prefs.mode)) {
    return [pages[idx]];
  }
  if (prefs.doublePageCoverSingle && idx === 0) {
    return [pages[0]];
  }
  const offset = prefs.doublePageCoverSingle ? 1 : 0;
  const spreadStart = idx - ((idx - offset) % 2);
  const first = pages[spreadStart];
  const second = spreadStart + 1 < pages.length ? pages[spreadStart + 1] : undefined;
  if (!second) return [first];
  return prefs.mode === "double_rtl" ? [second, first] : [first, second];
}

/**
 * Advance or rewind by one logical reading step (+1 = forward, -1 = backward).
 */
export function stepPageIndex(
  currentIndex: number,
  delta: 1 | -1,
  total: number,
  prefs: ReaderPreferences,
): number {
  if (total <= 0) return 0;
  const cur = clampPageIndex(currentIndex, total);
  if (!isDoublePageMode(prefs.mode)) {
    return clampPageIndex(cur + delta, total);
  }
  if (delta === 1) {
    if (prefs.doublePageCoverSingle && cur === 0) {
      return clampPageIndex(1, total);
    }
    const offset = prefs.doublePageCoverSingle ? 1 : 0;
    const spreadStart = cur - ((cur - offset) % 2);
    return clampPageIndex(spreadStart + 2, total);
  }
  // delta === -1
  if (cur === 0) return 0;
  if (prefs.doublePageCoverSingle && cur <= 2) {
    return 0;
  }
  const offset = prefs.doublePageCoverSingle ? 1 : 0;
  const spreadStart = cur - ((cur - offset) % 2);
  return clampPageIndex(spreadStart - 2, total);
}

/**
 * Translate a horizontal arrow key (`left` / `right`) into logical step respecting LTR vs RTL.
 */
export function arrowStepDelta(
  key: "left" | "right" | "up" | "down",
  mode: ReaderMode,
): 1 | -1 {
  if (key === "up") return -1;
  if (key === "down") return 1;
  if (isRtlMode(mode)) {
    return key === "left" ? 1 : -1;
  }
  return key === "right" ? 1 : -1;
}
