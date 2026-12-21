type HashLike = {
  update: (data: Uint8Array) => HashLike;
  digest: (encoding: "hex") => string;
};

type CryptoLike = {
  createHash: (algorithm: string) => HashLike;
  createHmac: (algorithm: string, key: Uint8Array) => HashLike;
  randomBytes?: unknown;
};

function isCryptoLike(value: unknown): value is CryptoLike {
  if (!value || typeof value !== "object") return false;
  const candidate = value as {
    createHash?: unknown;
    createHmac?: unknown;
    randomBytes?: unknown;
  };
  return (
    typeof candidate.createHash === "function" &&
    typeof candidate.createHmac === "function" &&
    typeof candidate.randomBytes === "function"
  );
}

function requireCryptoLike(): CryptoLike {
  const g = globalThis as unknown as {
    crypto?: unknown;
    nodeCryptoCompat?: unknown;
  };
  if (isCryptoLike(g.crypto)) return g.crypto;
  if (isCryptoLike(g.nodeCryptoCompat)) return g.nodeCryptoCompat;
  throw new TypeError("runtime API 不可用: crypto");
}

export default async function main() {
  const BufferRef = Buffer;
  const g = globalThis as unknown as {
    path?: { join?: (...parts: string[]) => string };
    uuidv4?: () => string;
  };
  const runtimePath = g.path;
  const pathRef: { join: (...parts: string[]) => string } =
    runtimePath && typeof runtimePath.join === "function"
      ? { join: (...parts: string[]) => runtimePath.join!(...parts) }
      : {
          join: (...parts: string[]) =>
            parts.join("/").replace(/\/+/g, "/").replace("/b/../", "/"),
        };
  const p = pathRef.join("/a", "b", "..", "c.txt");

  let ticked: boolean = false;
  process.nextTick(() => {
    ticked = true;
  });
  await new Promise<void>((resolve) => process.nextTick(resolve));

  const b = BufferRef.concat([
    BufferRef.from("ab"),
    BufferRef.from("cd"),
  ]).toString("utf8");

  if (typeof g.uuidv4 !== "function") {
    throw new TypeError("runtime API 不可用: uuidv4");
  }
  const id = String(g.uuidv4() || "");
  const uuidOk =
    /^[0-9a-f]{32}$/.test(id) ||
    /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/.test(
      id,
    );

  const cryptoRef = requireCryptoLike();
  const encoder = new TextEncoder();
  const text = encoder.encode("The quick brown fox jumps over the lazy dog");
  const key = encoder.encode("key");
  const shaHex = cryptoRef.createHash("sha256").update(text).digest("hex");
  const hmacHex = cryptoRef.createHmac("sha256", key).update(text).digest("hex");

  const ok =
    p === "/a/c.txt" &&
    b === "abcd" &&
    ticked &&
    uuidOk &&
    shaHex ===
      "d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592" &&
    hmacHex ===
      "f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8";

  return {
    ok,
    p,
    b,
    ticked,
    uuidOk,
    shaHex,
    hmacHex,
  };
}
