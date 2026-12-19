// Adaptateur JSON. L'appelant injecte la liste des URL validées au déploiement.
// Pas de destination fournie par le téléphone, de redirection ou de clé envoyée à la source.
type Claim = {
  ticket: string;
  endpoint: string;
  cursor: string | null;
  fields: string[];
};
type Batch =
  | { items: Record<string, unknown>[]; cursor: string | null }
  | { error: string };
type Settings = {
  endpoints: readonly string[];
  claim: () => Promise<Claim | null>;
  finish: (ticket: string, batch: Batch) => Promise<string>;
  request?: (url: URL, init: RequestInit) => Promise<Response>;
};

function allowed(value: string, endpoints: readonly string[]): URL | null {
  if (!endpoints.includes(value)) return null;
  const url = new URL(value);
  if (
    url.protocol !== "https:" ||
    url.username ||
    url.password ||
    url.port ||
    url.search ||
    url.hash ||
    url.href !== value ||
    !/^[a-z0-9][a-z0-9.-]*[.][a-z]{2,}$/.test(url.hostname) ||
    /[.](?:localhost|internal|local|home|lan)$/.test(url.hostname)
  )
    return null;
  return url;
}

async function readJson(response: Response): Promise<unknown> {
  const max = 1024 * 1024;
  if (
    !response.body ||
    Number(response.headers.get("content-length")) > max ||
    !/^application\/json\s*(?:;|$)/i.test(
      response.headers.get("content-type") ?? "",
    )
  ) {
    await response.body?.cancel();
    throw new Error("invalid");
  }
  const reader = response.body.getReader();
  const bytes = new Uint8Array(max);
  let size = 0;
  try {
    while (true) {
      const { value, done } = await reader.read();
      if (done) break;
      if (size + value.length > max) throw new Error("invalid");
      bytes.set(value, size);
      size += value.length;
    }
  } finally {
    await reader.cancel();
  }
  return JSON.parse(
    new TextDecoder("utf-8", { fatal: true }).decode(bytes.subarray(0, size)),
  );
}

async function collect(job: Claim, settings: Settings): Promise<Batch> {
  const url = allowed(job.endpoint, settings.endpoints);
  if (!url) return { error: "forbidden" };
  if (job.cursor) url.searchParams.set("cursor", job.cursor);
  const response = await (settings.request ?? fetch)(url, {
    method: "GET",
    redirect: "error",
    credentials: "omit",
    signal: AbortSignal.timeout(12000),
    headers: { Accept: "application/json" },
  });
  if (!response.ok) {
    await response.body?.cancel();
    return { error: "unavailable" };
  }
  const data = (await readJson(response)) as {
    items: unknown[];
    cursor?: unknown;
  };
  if (
    !Array.isArray(data?.items) ||
    data.items.length > 50 ||
    (data.cursor != null &&
      (typeof data.cursor !== "string" || data.cursor.length > 512))
  ) {
    return { error: "invalid" };
  }
  const items = data.items.map((item) => {
    if (!item || typeof item !== "object" || Array.isArray(item))
      throw new Error("invalid");
    return Object.fromEntries(
      Object.entries(item).filter(
        ([key, v]) => job.fields.includes(key) && v != null,
      ),
    );
  });
  return { items, cursor: data.cursor ?? null };
}

export async function runOnce(settings: Settings): Promise<string> {
  if (!settings.endpoints.length) return "disabled";
  const job = await settings.claim();
  if (!job) return "idle";
  let batch: Batch;
  try {
    batch = await collect(job, settings);
  } catch (error) {
    batch = {
      error:
        error instanceof Error && error.name === "TimeoutError"
          ? "timeout"
          : error instanceof TypeError
            ? "unavailable"
            : "invalid",
    };
  }
  return await settings.finish(job.ticket, batch);
}
