import type { ImageRef } from "venire-contracts";

export const ALL_LOCATION = "All";

export type PickerFilterState = {
  query: string;
  location: string;
  sortDesc: boolean;
};

/** Natural numeric comparison matching Skwir's filename ordering (`2.png` < `10.png`). */
export function naturalCompare(a: string, b: string): number {
  const ax = a.toLowerCase();
  const bx = b.toLowerCase();
  let ia = 0;
  let ib = 0;
  while (ia < ax.length && ib < bx.length) {
    const ca = ax.charCodeAt(ia);
    const cb = bx.charCodeAt(ib);
    const da = ca >= 48 && ca <= 57;
    const db = cb >= 48 && cb <= 57;
    if (da && db) {
      let ea = ia;
      while (ea < ax.length && ax.charCodeAt(ea) >= 48 && ax.charCodeAt(ea) <= 57) ea++;
      let eb = ib;
      while (eb < bx.length && bx.charCodeAt(eb) >= 48 && bx.charCodeAt(eb) <= 57) eb++;
      const na = parseInt(ax.slice(ia, ea), 10);
      const nb = parseInt(bx.slice(ib, eb), 10);
      if (na !== nb) return na - nb;
      ia = ea;
      ib = eb;
    } else {
      if (ca !== cb) return ca - cb;
      ia++;
      ib++;
    }
  }
  return ax.length - bx.length;
}

export function extensionOf(name: string): string {
  const slash = Math.max(name.lastIndexOf("/"), name.lastIndexOf("\\"));
  const base = slash >= 0 ? name.slice(slash + 1) : name;
  const dot = base.lastIndexOf(".");
  if (dot <= 0 || dot === base.length - 1) return "";
  return base.slice(dot + 1).toUpperCase();
}

export function locationOf(item: ImageRef): string {
  if (item.location && item.location.trim().length > 0) {
    return item.location.trim();
  }
  const slash = item.name.lastIndexOf("/");
  if (slash > 0) {
    return item.name.slice(0, slash);
  }
  return "";
}

/**
 * Derives narrow-screen location navigation pills:
 * - If items carry explicit `location` or folder prefixes (`vol1/01.png`), group by location.
 * - Otherwise, if multiple image formats exist, offer format quick-scopes (`PNG`, `JPG`, ...).
 */
export function deriveLocations(images: readonly ImageRef[]): {
  mode: "folder" | "ext" | "none";
  options: string[];
} {
  const folders = new Set<string>();
  for (const item of images) {
    const loc = locationOf(item);
    if (loc) folders.add(loc);
  }
  if (folders.size > 0) {
    return {
      mode: "folder",
      options: [ALL_LOCATION, ...Array.from(folders).sort(naturalCompare)],
    };
  }
  const exts = new Set<string>();
  for (const item of images) {
    const ext = extensionOf(item.name);
    if (ext) exts.add(ext);
  }
  if (exts.size > 1) {
    return {
      mode: "ext",
      options: [ALL_LOCATION, ...Array.from(exts).sort(naturalCompare)],
    };
  }
  return { mode: "none", options: [ALL_LOCATION] };
}

export function filterAndSort(
  images: readonly ImageRef[],
  state: PickerFilterState,
): ImageRef[] {
  const needle = state.query.trim().toLowerCase();
  const { mode } = deriveLocations(images);

  const filtered = images.filter((item) => {
    if (state.location !== ALL_LOCATION) {
      if (mode === "folder" && locationOf(item) !== state.location) return false;
      if (mode === "ext" && extensionOf(item.name) !== state.location) return false;
    }
    if (needle.length > 0) {
      const hay = `${item.location ?? ""} ${item.name}`.toLowerCase();
      if (!hay.includes(needle)) return false;
    }
    return true;
  });

  return filtered.sort((a, b) => {
    const cmp = naturalCompare(a.name, b.name);
    return state.sortDesc ? -cmp : cmp;
  });
}
