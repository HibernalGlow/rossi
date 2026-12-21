(() => {
  const rewrite = globalThis.__urlsp_rewrite;
  const URLSearchParamsCtor = globalThis.__web && globalThis.__web.URLSearchParams;
  if (typeof rewrite !== "function" || typeof URLSearchParamsCtor !== "function") return;

  const proto = URLSearchParamsCtor.prototype;
  if (!proto || proto.__rustBacked === true) return;

  const origAppend = proto.append;
  const origSet = proto.set;
  const origDelete = proto.delete;
  const origSort = proto.sort;
  const origKeys = proto.keys;
  const origEntries = proto.entries;

  function replaceAll(target, nextQuery) {
    const keys = Array.from(origKeys.call(target));
    for (const k of keys) {
      origDelete.call(target, k);
    }
    const next = new URLSearchParamsCtor(nextQuery);
    for (const [k, v] of origEntries.call(next)) {
      origAppend.call(target, k, v);
    }
  }

  proto.append = function append(name, value) {
    const nextQuery = rewrite("append", String(this.toString()), String(name), String(value));
    replaceAll(this, String(nextQuery || ""));
  };

  proto.set = function set(name, value) {
    const nextQuery = rewrite("set", String(this.toString()), String(name), String(value));
    replaceAll(this, String(nextQuery || ""));
  };

  proto.delete = function del(name, value) {
    const hasValue = arguments.length >= 2;
    const nextQuery = rewrite(
      "delete",
      String(this.toString()),
      String(name),
      hasValue ? String(value) : null,
    );
    replaceAll(this, String(nextQuery || ""));
  };

  proto.sort = function sort() {
    const nextQuery = rewrite("sort", String(this.toString()), null, null);
    replaceAll(this, String(nextQuery || ""));
  };

  Object.defineProperty(proto, "__rustBacked", {
    configurable: false,
    enumerable: false,
    writable: false,
    value: true,
  });
})();

(() => {
  const queryFn = globalThis.__urlsp_query;
  const URLSearchParamsCtor = globalThis.__web && globalThis.__web.URLSearchParams;
  if (typeof queryFn !== "function" || typeof URLSearchParamsCtor !== "function") return;

  const proto = URLSearchParamsCtor.prototype;
  if (!proto || proto.__rustQueryBacked === true) return;

  const origGet = proto.get;
  const origGetAll = proto.getAll;
  const origHas = proto.has;
  const origToString = proto.toString;

  function callQuery(op, query, key, value) {
    const raw = queryFn(op, query, key, value);
    const parsed = JSON.parse(String(raw || "{}"));
    if (!parsed || parsed.ok !== true) throw new TypeError(parsed && parsed.error ? String(parsed.error) : "urlsp query failed");
    return parsed.data;
  }

  proto.get = function get(name) {
    try {
      const data = callQuery("get", String(origToString.call(this)), String(name), null);
      return data === null || data === undefined ? null : String(data);
    } catch (_err) {
      return origGet.call(this, name);
    }
  };

  proto.getAll = function getAll(name) {
    try {
      const data = callQuery("getAll", String(origToString.call(this)), String(name), null);
      return Array.isArray(data) ? data.map((v) => String(v)) : [];
    } catch (_err) {
      return origGetAll.call(this, name);
    }
  };

  proto.has = function has(name, value) {
    const hasValue = arguments.length >= 2;
    try {
      const data = callQuery(
        "has",
        String(origToString.call(this)),
        String(name),
        hasValue ? String(value) : null,
      );
      return data === true;
    } catch (_err) {
      return hasValue ? origHas.call(this, name, value) : origHas.call(this, name);
    }
  };

  proto.toString = function toString() {
    try {
      const data = callQuery("toString", String(origToString.call(this)), null, null);
      return String(data || "");
    } catch (_err) {
      return origToString.call(this);
    }
  };

  Object.defineProperty(proto, "__rustQueryBacked", {
    configurable: false,
    enumerable: false,
    writable: false,
    value: true,
  });
})();
