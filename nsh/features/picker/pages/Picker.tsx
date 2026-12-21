import { computed, keymap, List, Scroll, signal, Text, View, windowSize } from "nsh";
import { Action, Chip, EmptyState, NoticeBanner, SearchField } from "venire-design";
import { mountPanel } from "venire-shell";
import type { ImageRef } from "venire-contracts";
import { ALL_LOCATION, deriveLocations, extensionOf, filterAndSort } from "../model";

// Recycled rows resolve their current identity at press time.
export function mountPicker() {
  mountPanel((_initialImages, theme, send, live) => {
    const query = signal("");
    const location = signal(ALL_LOCATION);
    const sortDesc = signal(false);
    const viewMode = signal<"list" | "grid">("list");
    const previewMode = signal(false);
    const previewItem = signal<ImageRef | null>(null);
    const focusedIndex = signal(0);

    const locations = computed(() => deriveLocations(live.images()));
    const visible = computed(() =>
      filterAndSort(live.images(), {
        query: query(),
        location: location(),
        sortDesc: sortDesc(),
      }),
    );

    const isNarrow = computed(() => windowSize().width < 520);
    const gridColumns = computed(() => (isNarrow() ? 2 : 3));

    function setPreview(item: ImageRef | null) {
      live.invalidateChoice();
      previewItem.set(item);
    }

    // Drop the preview on any snapshot change, including a reused numeric id.
    live.onReset(() => {
      setPreview(null);
      focusedIndex.set(0);
    });
    live.onEscape(() => {
      if (!previewItem()) return false;
      setPreview(null);
      return true;
    });

    function resetFilters() {
      setPreview(null);
      query.set("");
      location.set(ALL_LOCATION);
      focusedIndex.set(0);
    }

    function onItemPress(item: ImageRef) {
      if (live.permission()?.denied || !visible().includes(item)) return;
      if (previewMode()) {
        focusedIndex.set(visible().indexOf(item));
        setPreview(item);
        return;
      }
      send("select", item.id);
    }

    function moveFocus(delta: number) {
      const items = visible();
      if (live.permission()?.denied || items.length === 0) return;
      const next = Math.max(0, Math.min(items.length - 1, focusedIndex() + delta));
      focusedIndex.set(next);
      if (previewMode()) {
        setPreview(items[next]);
      }
    }

    keymap.bind("down", () => moveFocus(1), { when: "notEditing" });
    keymap.bind("up", () => moveFocus(-1), { when: "notEditing" });
    keymap.bind(
      "enter",
      () => {
        if (live.permission()?.denied) return;
        const currentPreview = previewItem();
        if (previewMode() && currentPreview) {
          send("select", currentPreview.id);
          return;
        }
        const items = visible();
        const item = items[focusedIndex()];
        if (item) onItemPress(item);
      },
      { when: "notEditing" },
    );

    const t = theme;

    return (
      <View style={{ flex: 1, gap: 8 }}>
        <SearchField
          theme={t}
          value={query}
          placeholder="Filter images"
          testID="picker-filter"
          clearTestID="picker-filter-clear"
          onChange={(v) => {
            setPreview(null);
            query.set(v);
            focusedIndex.set(0);
          }}
          onClear={() => {
            setPreview(null);
            query.set("");
            focusedIndex.set(0);
          }}
        />

        {() => {
          const loc = locations();
          if (loc.mode === "none") return null;
          return (
            <Scroll
              horizontal
              scrollbar={false}
              style={{ flexGrow: 0 }}
              contentStyle={{
                flexDirection: t().rtl ? "row-reverse" : "row",
                gap: 6,
                paddingVertical: 2,
              }}>
              {loc.options.map((opt) => (
                <Chip
                  theme={t}
                  testID={`loc-${opt}`}
                  label={() => opt}
                  selected={() => location() === opt}
                  press={() => {
                    setPreview(null);
                    location.set(opt);
                    focusedIndex.set(0);
                  }}
                />
              ))}
            </Scroll>
          );
        }}

        <View
          style={{
            flexDirection: t().rtl ? "row-reverse" : "row",
            alignItems: "center",
            justifyContent: "space-between",
            gap: 6,
            flexWrap: "wrap",
          }}>
          <View style={{ flexDirection: t().rtl ? "row-reverse" : "row", flexWrap: "wrap", maxWidth: "100%", gap: 6 }}>
            <Chip
              theme={t}
              testID="mode-list"
              label={() => "List"}
              selected={() => viewMode() === "list"}
              press={() => viewMode.set("list")}
            />
            <Chip
              theme={t}
              testID="mode-grid"
              label={() => "Grid"}
              selected={() => viewMode() === "grid"}
              press={() => viewMode.set("grid")}
            />
            <Chip
              theme={t}
              testID="sort-toggle"
              label={() => (sortDesc() ? "Z-A" : "A-Z")}
              selected={() => sortDesc()}
              press={() => sortDesc.update((d) => !d)}
            />
            <Chip
              theme={t}
              testID="preview-toggle"
              label={() => "Preview"}
              selected={() => previewMode()}
              press={() => {
                const next = !previewMode();
                previewMode.set(next);
                setPreview(null);
              }}
            />
          </View>
          <Text
            testID="picker-count"
            style={{ color: t().ink, fontSize: 12 * t().scale }}>
            {`${visible().length}/${live.images().length}`}
          </Text>
        </View>

        {() => {
          const perm = live.permission();
          if (perm?.denied) {
            return (
              <NoticeBanner
                theme={t}
                title={() => "Storage access required"}
                detail={() => perm.reason ?? "Permission was revoked. Grant access again to continue."}
                actionLabel={() => "Retry access"}
                actionTestID="permission-retry"
                onAction={() => live.retryPermission()}
              />
            );
          }

          if (visible().length === 0) {
            return (
              <EmptyState
                theme={t}
                message={() => "No matching images"}
                actionLabel={() => "Clear filter"}
                actionTestID="empty-clear-filter"
                onAction={resetFilters}
              />
            );
          }

          if (viewMode() === "grid") {
            return (
              <List
                testID="picker-grid"
                each={visible()}
                numColumns={gridColumns()}
                estimatedItemSize={88}
                keyExtractor={(item) => item.id}
                contentStyle={{ gap: 6 }}
                style={{ flex: 1 }}>
                {(item, index) => (
                  <View style={{ flex: 1, paddingHorizontal: 3 }}>
                    <Action
                      theme={t}
                      compact
                      probe={live.probe && (() => "grid-" + item().id)}
                      label={() => item().name}
                      subtitle={() => {
                        const ext = extensionOf(item().name);
                        return item().sizeLabel ?? (ext ? `${ext} · #${item().id}` : `#${item().id}`);
                      }}
                      selected={() =>
                        previewItem()?.id === item().id || index() === focusedIndex()
                      }
                      press={() => onItemPress(item())}
                    />
                  </View>
                )}
              </List>
            );
          }

          return (
            <List
              testID="picker-list"
              each={visible()}
              estimatedItemSize={54}
              keyExtractor={(item) => item.id}
              style={{ flex: 1 }}>
              {(item, index) => (
                <Action
                  theme={t}
                  probe={live.probe && (() => "list-" + item().id)}
                  label={() => item().name}
                  subtitle={() => item().sizeLabel ?? (item().location || undefined)}
                  selected={() =>
                    previewItem()?.id === item().id || (previewMode() && index() === focusedIndex())
                  }
                  press={() => onItemPress(item())}
                />
              )}
            </List>
          );
        }}

        {() => {
          const selected = previewItem();
          if (live.permission()?.denied || !previewMode() || !selected) return null;
          const ext = extensionOf(selected.name) || "IMG";
          return (
            <View
              testID="picker-preview-bar"
              style={{
                backgroundColor: t().container,
                borderRadius: t().radius,
                borderWidth: 1,
                borderColor: t().accent,
                padding: 12,
                gap: 8,
              }}>
              <View
                style={{
                  flexDirection: t().rtl ? "row-reverse" : "row",
                  alignItems: "center",
                  justifyContent: "space-between",
                  gap: 8,
                }}>
                <Text
                  style={{ flex: 1, color: t().ink, fontSize: 14 * t().scale, numberOfLines: 1 }}>
                  {selected.name}
                </Text>
                <Text style={{ color: t().accent, fontSize: 12 * t().scale }}>
                  {`${ext} #${selected.id}`}
                </Text>
              </View>
              <Action
                theme={t}
                compact
                testID="confirm-selection"
                label={() => "Open selected"}
                press={() => {
                  if (previewItem() === selected && visible().includes(selected)) {
                    send("select", selected.id);
                  }
                }}
              />
            </View>
          );
        }}
      </View>
    );
  });
}
