import test from "node:test";
import assert from "node:assert/strict";
import { runOnce } from "../functions/collect/worker.mts";
import { handle } from "../functions/collect/handler.mts";

const endpoint = "https://source.invalid/offres";
const claim = async () => ({
  endpoint,
  ticket: "job",
  cursor: "a&b",
  fields: ["url", "title"],
});
const finish = async (ticket: string, batch: unknown) => {
  assert.equal(ticket, "job");
  return JSON.stringify(batch);
};
const settings = { endpoints: [endpoint], claim, finish };

const trigger = "https://function.invalid/";
const token = "x".repeat(40);
const configuration: Record<string, string> = {
  ROLEAP_COLLECTION_TOKEN: token,
  SUPABASE_URL: "https://db.invalid",
  SUPABASE_SERVICE_ROLE_KEY: "simulation",
  ROLEAP_COLLECTION_ENDPOINTS: endpoint,
};
const post = (value = token) =>
  new Request(trigger, { method: "POST", headers: { "x-roleap-cron": value } });

test("Déclenchement fermé sans autorisation et sans configuration complète", async () => {
  let calls = 0;
  const send = async () => {
    calls++;
    throw new Error("simulation");
  };
  const read = (k: string) => configuration[k];
  assert.equal((await handle(new Request(trigger), read, send)).status, 405);
  for (const value of ["", "x".repeat(32), "y".repeat(40)])
    assert.equal((await handle(post(value), read, send)).status, 403);
  for (const absent of Object.keys(configuration)) {
    assert.equal(
      (await handle(post(), (k) => (k === absent ? undefined : read(k)), send))
        .status,
      absent === "ROLEAP_COLLECTION_TOKEN" ? 403 : 503,
    );
  }
  assert.equal(calls, 0);
  const error = await handle(post(), read, send);
  assert.equal(error.status, 503);
  assert.equal(await error.text(), "");
  assert.equal(calls, 1);
});

test("Le serveur réserve, lit sans identifiants et clôt le lot", async () => {
  const requests: string[] = [];
  const response = await handle(
    post(),
    (key) => configuration[key],
    async (url, init) => {
      requests.push(url.href);
      const headers = new Headers(init.headers);
      assert.equal(headers.has("x-roleap-cron"), false);
      if (url.origin === "https://db.invalid") {
        assert.equal(headers.get("apikey"), "simulation");
        assert.equal(init.method, "POST");
        if (url.pathname.endsWith("claim_collection"))
          return Response.json(await claim());
        assert.deepEqual(JSON.parse(String(init.body)), {
          ticket: "job",
          batch: { items: [{ title: "Stage" }], cursor: null },
        });
        return Response.json("success");
      }
      assert.equal(
        headers.has("apikey") || headers.has("authorization"),
        false,
      );
      return Response.json({
        items: [{ title: "Stage", nonAutorise: "ignoré" }],
      });
    },
  );
  assert.deepEqual(requests, [
    "https://db.invalid/rest/v1/rpc/claim_collection",
    endpoint + "?cursor=a%26b",
    "https://db.invalid/rest/v1/rpc/finish_collection",
  ]);
  assert.deepEqual(await response.json(), { status: "success" });
});

test("Sans autorisation, aucun appel ni réservation", async () => {
  assert.equal(
    await runOnce({
      ...settings,
      endpoints: [],
      claim: async () => assert.fail(),
    }),
    "disabled",
  );
  assert.equal(await runOnce({ ...settings, claim: async () => null }), "idle");
  for (const url of [
    "https://autre.invalid/",
    "http://source.invalid/",
    "https://127.0.0.1/",
    "https://a:b@site.invalid/",
  ]) {
    let requested = false;
    const status = await runOnce({
      ...settings,
      endpoints: url.includes("autre") ? [endpoint] : [url],
      claim: async () => ({ ...(await claim()), endpoint: url }),
      request: async () => {
        requested = true;
        return Response.json({ items: [] });
      },
    });
    assert.equal(requested, false);
    assert.equal(JSON.parse(status).error, "forbidden");
  }
});

test("Un lot avec curseur ne relaie que les champs autorisés", async () => {
  const result = await runOnce({
    ...settings,
    request: async (url, init) => {
      assert.equal(String(url), endpoint + "?cursor=a%26b");
      assert.equal(init?.redirect, "error");
      assert.equal(init?.credentials, "omit");
      assert.deepEqual(init?.headers, { Accept: "application/json" });
      return Response.json({
        items: [
          { title: "Essai", url: endpoint, other: "ignoré", official: true },
        ],
        cursor: "suite",
      });
    },
  });
  assert.deepEqual(JSON.parse(result), {
    items: [{ title: "Essai", url: endpoint }],
    cursor: "suite",
  });
});

test("Réponses trop grandes, invalides ou interrompues, sans journal de contenu", async () => {
  for (const response of [
    Response.json({ items: Array(51).fill({}) }),
    Response.json([]),
    new Response("invalide"),
    Response.json({ items: [null] }),
    Response.json({ items: ["1234567890".repeat(110000)] }),
  ]) {
    assert.deepEqual(
      JSON.parse(await runOnce({ ...settings, request: async () => response })),
      { error: "invalid" },
    );
  }
  assert.deepEqual(
    JSON.parse(
      await runOnce({
        ...settings,
        request: async () => new Response(null, { status: 503 }),
      }),
    ),
    { error: "unavailable" },
  );
  assert.deepEqual(
    JSON.parse(
      await runOnce({
        ...settings,
        request: async () => {
          throw new DOMException("", "TimeoutError");
        },
      }),
    ),
    { error: "timeout" },
  );
});
