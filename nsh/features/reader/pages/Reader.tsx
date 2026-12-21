import { computed, host, keymap, mount, Scroll, signal, Text, View } from "nsh";
import {
  compatibleReader,
  protocolVersion,
  readerCapability,
  type Panel,
  type ReaderFit,
  type ReaderMode,
  type ReaderPreferences,
  type ReaderSession,
  type Theme,
} from "venire-contracts";
import { Action, Chip, EmptyState } from "venire-design";
import {
  ALL_READER_MODES,
  READER_MODE_LABELS,
  arrowStepDelta,
  clampPageIndex,
  stepPageIndex,
  visibleCanvasPages,
} from "../model";

const FIT_MODES: readonly ReaderFit[] = ["contain", "width", "height"];

type ReaderFaultKind =
  | "device_lost"
  | "first_frame_timeout"
  | "background_rebuild"
  | "black_frame";

type ReaderFaultEvent = {
  sessionId?: string;
  fault: ReaderFaultKind;
  generation?: number;
};

type ReaderStatePatch = {
  sessionId?: string;
  pageIndex?: number;
  preferences?: Partial<ReaderPreferences>;
  recoveredGeneration?: number;
};

export function Reader(props: {
  input: Panel;
  session: ReaderSession;
  theme: () => Theme;
  onPatchRef?: (handler: (patch: ReaderStatePatch) => void) => void;
  onFaultRef?: (handler: (event: ReaderFaultEvent) => void) => void;
}) {
  const { input, session, theme } = props;
  const totalPages = session.pages.length;
  const pageIndex = signal<number>(clampPageIndex(session.initialPage, totalPages));
  const prefs = signal<ReaderPreferences>(session.preferences);
  const chromeVisible = signal(true);
  const drawerOpen = signal(false);
  const prefsOpen = signal(false);
  const zoomPercent = signal(100);
  const recoveryNotice = signal<string | null>(null);
  let settled = false;
  let laidOut = false;
  let generation = 1;
  let rebuildAttempts = 0;

  const visiblePages = computed(() =>
    visibleCanvasPages(session.pages, pageIndex(), prefs()),
  );

  function post(kind: string, extra: Record<string, unknown> = {}) {
    host.post("panel.event", {
      kind,
      protocolVersion,
      capabilities: [readerCapability],
      ticket: input.ticket,
      sessionId: session.sessionId,
      ...extra,
    });
  }

  function updatePage(nextIndex: number) {
    if (settled) return;
    const clamped = clampPageIndex(nextIndex, totalPages);
    pageIndex.set(clamped);
    post("progress", { pageIndex: clamped, mode: prefs().mode });
  }

  function updatePreferences(patch: Partial<ReaderPreferences>) {
    if (settled) return;
    const next = { ...prefs(), ...patch };
    prefs.set(next);
    post("preference", { preferences: next });
  }

  function step(delta: 1 | -1) {
    if (settled) return;
    const current = pageIndex();
    const next = stepPageIndex(current, delta, totalPages, prefs());
    if (next !== current) {
      updatePage(next);
    }
  }

  function handleBack() {
    if (settled) return;
    if (prefsOpen()) {
      prefsOpen.set(false);
      return;
    }
    if (drawerOpen()) {
      drawerOpen.set(false);
      return;
    }
    settled = true;
    post("back", { pageIndex: pageIndex(), mode: prefs().mode });
  }

  props.onPatchRef?.((patch: ReaderStatePatch) => {
    if (!patch || settled) return;
    if (patch.sessionId && patch.sessionId !== session.sessionId) return;
    if (typeof patch.pageIndex === "number") {
      pageIndex.set(clampPageIndex(patch.pageIndex, totalPages));
    }
    if (patch.preferences) {
      prefs.set({ ...prefs(), ...patch.preferences });
    }
    if (patch.recoveredGeneration === generation) {
      recoveryNotice.set(null);
    }
  });

  props.onFaultRef?.((event: ReaderFaultEvent) => {
    if (!event || settled) return;
    if (event.sessionId && event.sessionId !== session.sessionId) return;
    if (event.generation !== undefined && event.generation !== generation) return;
    if (rebuildAttempts < 1) {
      rebuildAttempts += 1;
      const staleGeneration = generation;
      generation += 1;
      recoveryNotice.set(`Recovering canvas (${event.fault})`);
      post("recover", {
        fault: event.fault,
        staleGeneration,
        generation,
        pageIndex: pageIndex(),
        mode: prefs().mode,
        zoomPercent: zoomPercent(),
      });
      return;
    }
    settled = true;
    recoveryNotice.set(null);
    post("fallback", {
      fault: event.fault,
      staleGeneration: generation,
      pageIndex: pageIndex(),
      mode: prefs().mode,
      zoomPercent: zoomPercent(),
    });
  });

  keymap.bind("escape", () => handleBack(), { when: "always" });
  keymap.bind("left", () => step(arrowStepDelta("left", prefs().mode)), { when: "notEditing" });
  keymap.bind("right", () => step(arrowStepDelta("right", prefs().mode)), { when: "notEditing" });
  keymap.bind("up", () => step(arrowStepDelta("up", prefs().mode)), { when: "notEditing" });
  keymap.bind("down", () => step(arrowStepDelta("down", prefs().mode)), { when: "notEditing" });

  const t = theme;

  return (
    <View
      testID="reader-root"
      style={{
        flex: 1,
        flexDirection: "column",
        gap: 8,
        padding: 12,
        backgroundColor: t().surface,
      }}
      onLayout={({ bounds }) => {
        if (!laidOut && bounds.size.width > 0 && bounds.size.height > 0) {
          laidOut = true;
          post("frame", {
            pageIndex: pageIndex(),
            mode: prefs().mode,
            surface: "reader.canvas",
          });
        }
      }}>
      {() =>
        chromeVisible() ? (
          <View
            testID="reader-toolbar"
            style={{
              flexDirection: t().rtl ? "row-reverse" : "row",
              alignItems: "center",
              justifyContent: "space-between",
              gap: 8,
              padding: 8,
              backgroundColor: t().container,
              borderRadius: t().radius,
            }}>
            <Action
              testID="reader-back"
              theme={t}
              compact
              label={() => t().cancel || "Back"}
              press={handleBack}
            />
            <View style={{ flex: 1, flexDirection: "column", gap: 2 }}>
              <Text
                testID="reader-title"
                style={{
                  color: t().ink,
                  fontSize: 15 * t().scale,
                  numberOfLines: 1,
                }}>
                {session.title}
              </Text>
              <Text
                style={{
                  color: t().accent,
                  fontSize: 12 * t().scale,
                  numberOfLines: 1,
                }}>
                {`${session.sourceId} · ${READER_MODE_LABELS[prefs().mode]}`}
              </Text>
            </View>
            <View style={{ flexDirection: t().rtl ? "row-reverse" : "row", gap: 6 }}>
              <Chip
                testID="reader-drawer-btn"
                theme={t}
                label={() => "Pages"}
                selected={() => drawerOpen()}
                press={() => {
                  prefsOpen.set(false);
                  drawerOpen.update((v) => !v);
                }}
              />
              <Chip
                testID="reader-prefs-btn"
                theme={t}
                label={() => "Settings"}
                selected={() => prefsOpen()}
                press={() => {
                  drawerOpen.set(false);
                  prefsOpen.update((v) => !v);
                }}
              />
              <Chip
                testID="reader-chrome-toggle"
                theme={t}
                label={() => "Hide UI"}
                selected={() => !chromeVisible()}
                press={() => chromeVisible.update((v) => !v)}
              />
            </View>
          </View>
        ) : (
          <View style={{ flexDirection: "row", justifyContent: "flex-end" }}>
            <Chip
              testID="reader-chrome-toggle"
              theme={t}
              label={() => "Show UI"}
              selected={() => false}
              press={() => chromeVisible.set(true)}
            />
          </View>
        )
      }

      {() =>
        recoveryNotice() ? (
          <View
            testID="reader-recovery-banner"
            style={{
              padding: 8,
              backgroundColor: t().container,
              borderRadius: t().radius,
              borderWidth: 1,
              borderColor: t().accent,
            }}>
            <Text style={{ color: t().accent, fontSize: 12 * t().scale }}>
              {recoveryNotice()!}
            </Text>
          </View>
        ) : null
      }

      <View
        testID="reader-canvas"
        style={{
          flex: 1,
          flexDirection:
            prefs().mode === "webtoon" || prefs().mode === "vertical"
              ? "column"
              : "row",
          alignItems: "center",
          justifyContent: "center",
          gap: 8,
          padding: 12,
          backgroundColor: t().container,
          borderRadius: t().radius,
        }}>
        {() => {
          const pages = visiblePages();
          if (pages.length === 0) {
            return (
              <EmptyState
                theme={t}
                message={() => "No readable pages"}
              />
            );
          }
          return pages.map((page) => (
            <View
              testID={`canvas-page-${page.id}`}
              style={{
                flex: 1,
                alignItems: "center",
                justifyContent: "center",
                padding: 12,
                backgroundColor: t().surface,
                borderRadius: Math.max(4, t().radius - 4),
                gap: 4,
              }}>
              <Text
                style={{
                  color: t().ink,
                  fontSize: 14 * t().scale,
                  numberOfLines: 1,
                }}>
                {page.label}
              </Text>
              <Text style={{ color: t().accent, fontSize: 12 * t().scale }}>
                {`${prefs().fit.toUpperCase()} · ${zoomPercent()}%`}
              </Text>
            </View>
          ));
        }}
      </View>

      {() =>
        drawerOpen() ? (
          <View
            testID="reader-drawer"
            style={{
              padding: 10,
              gap: 6,
              backgroundColor: t().container,
              borderRadius: t().radius,
            }}>
            <Text style={{ color: t().ink, fontSize: 13 * t().scale }}>
              {`Pages (${totalPages})`}
            </Text>
            <Scroll
              horizontal
              scrollbar={false}
              style={{ flexGrow: 0 }}
              contentStyle={{ flexDirection: t().rtl ? "row-reverse" : "row", gap: 6 }}>
              {session.pages.map((p, idx) => (
                <Chip
                  testID={`drawer-page-${idx}`}
                  theme={t}
                  label={() => `${idx + 1}. ${p.label}`}
                  selected={() => idx === pageIndex()}
                  press={() => {
                    updatePage(idx);
                    drawerOpen.set(false);
                  }}
                />
              ))}
            </Scroll>
          </View>
        ) : null
      }

      {() =>
        prefsOpen() ? (
          <View
            testID="reader-prefs-sheet"
            style={{
              padding: 10,
              gap: 8,
              backgroundColor: t().container,
              borderRadius: t().radius,
            }}>
            <Text style={{ color: t().ink, fontSize: 13 * t().scale }}>
              Reading Mode
            </Text>
            <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 6 }}>
              {ALL_READER_MODES.map((m: ReaderMode) => (
                <Chip
                  testID={`mode-${m}`}
                  theme={t}
                  label={() => READER_MODE_LABELS[m]}
                  selected={() => prefs().mode === m}
                  press={() => updatePreferences({ mode: m })}
                />
              ))}
            </View>
            <View style={{ flexDirection: "row", flexWrap: "wrap", gap: 6, alignItems: "center" }}>
              {FIT_MODES.map((fit) => (
                <Chip
                  testID={`fit-${fit}`}
                  theme={t}
                  label={() => fit.toUpperCase()}
                  selected={() => prefs().fit === fit}
                  press={() => updatePreferences({ fit })}
                />
              ))}
              <Chip
                testID="pref-cover-single"
                theme={t}
                label={() => "Cover Solo"}
                selected={() => prefs().doublePageCoverSingle}
                press={() =>
                  updatePreferences({
                    doublePageCoverSingle: !prefs().doublePageCoverSingle,
                  })
                }
              />
              <Chip
                testID="pref-zoom-step"
                theme={t}
                label={() => `${zoomPercent()}%`}
                selected={() => zoomPercent() !== 100}
                press={() =>
                  zoomPercent.update((z) => (z >= 200 ? 100 : z + 50))
                }
              />
            </View>
          </View>
        ) : null
      }

      {() =>
        chromeVisible() ? (
          <View
            testID="reader-progress"
            style={{
              flexDirection: t().rtl ? "row-reverse" : "row",
              alignItems: "center",
              justifyContent: "space-between",
              gap: 8,
              padding: 8,
              backgroundColor: t().container,
              borderRadius: t().radius,
            }}>
            <Action
              testID="reader-prev"
              theme={t}
              compact
              label={() => "Prev"}
              press={() => step(-1)}
            />
            {() =>
              prefs().showPageNumber ? (
                <Text
                  testID="reader-page-indicator"
                  style={{ color: t().ink, fontSize: 13 * t().scale }}>
                  {`${pageIndex() + 1} / ${totalPages}`}
                </Text>
              ) : null
            }
            <Action
              testID="reader-next"
              theme={t}
              compact
              label={() => "Next"}
              press={() => step(1)}
            />
          </View>
        ) : null
      }
    </View>
  );
}

export function mountReader() {
  const input = host.params as unknown as Panel;
  if (!compatibleReader(input)) {
    host.post("panel.event", {
      kind: "failed",
      protocolVersion,
      capabilities: [readerCapability],
      ticket: input?.ticket,
    });
    return;
  }
  const theme = signal<Theme>(input.theme);
  let onPatch: (patch: ReaderStatePatch) => void = () => {};
  let onFault: (event: ReaderFaultEvent) => void = () => {};

  host.on("theme", (value) => {
    const next = value as Theme;
    if (next && next.revision > theme().revision) {
      theme.set(next);
    }
  });
  host.on("reader.state", (value) => {
    onPatch(value as ReaderStatePatch);
  });
  host.on("reader.fault", (value) => {
    onFault(value as ReaderFaultEvent);
  });

  mount(() => (
    <Reader
      input={input}
      session={input.reader!}
      theme={theme}
      onPatchRef={(handler) => {
        onPatch = handler;
      }}
      onFaultRef={(handler) => {
        onFault = handler;
      }}
    />
  ));
}
