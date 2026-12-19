import { timingSafeEqual } from "node:crypto";
import { runOnce } from "./worker.mts";

type GetSetting = (name: string) => string | undefined;
type Transport = (url: URL, init: RequestInit) => Promise<Response>;

// Aucune donnée d'entrée ne choisit une source ou une procédure.
// Seul le planificateur est autorisé à déclencher la prochaine tâche.
export async function handle(
  request: Request,
  get: GetSetting,
  send: Transport = fetch,
): Promise<Response> {
  if (request.method !== "POST") return new Response(null, { status: 405 });
  const secret = get("ROLEAP_COLLECTION_TOKEN");
  const given = request.headers.get("x-roleap-cron");
  const encode = (s: string) => new TextEncoder().encode(s);
  if (
    !secret ||
    secret.trim().length < 32 ||
    !given ||
    encode(secret).length !== encode(given).length ||
    !timingSafeEqual(encode(secret), encode(given))
  )
    return new Response(null, { status: 403 });

  const base = get("SUPABASE_URL");
  const key = get("SUPABASE_SERVICE_ROLE_KEY");
  const endpoints = (get("ROLEAP_COLLECTION_ENDPOINTS") ?? "")
    .split("\n")
    .map((s) => s.trim())
    .filter(Boolean);
  if (!base || !key || !endpoints.length)
    return new Response(null, { status: 503 });

  try {
    const origin = new URL(base);
    if (
      origin.protocol !== "https:" ||
      origin.username ||
      origin.password ||
      origin.pathname !== "/" ||
      origin.search ||
      origin.hash
    )
      return new Response(null, { status: 503 });

    const rpc = async (name: string, body: object) => {
      const result = await send(new URL("/rest/v1/rpc/" + name, origin), {
        method: "POST",
        redirect: "error",
        signal: AbortSignal.timeout(10000),
        headers: {
          "Content-Type": "application/json",
          apikey: key,
          Authorization: "Bearer " + key,
        },
        body: JSON.stringify(body),
      });
      if (!result.ok) throw new Error("storage");
      const text = await result.text();
      return text ? JSON.parse(text) : null;
    };
    const status = await runOnce({
      endpoints,
      request: send,
      claim: () => rpc("claim_collection", {}),
      finish: (ticket, batch) => rpc("finish_collection", { ticket, batch }),
    });
    return Response.json({ status });
  } catch {
    return new Response(null, { status: 503 });
  }
}
