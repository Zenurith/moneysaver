// Checks the wishlist chat without calling Supabase or Gemini:
//   node --test supabase/tests/wishlist_chat.test.mjs
import assert from "node:assert/strict";
import { beforeEach, test } from "node:test";

const env = {
  SUPABASE_URL: "https://project.test",
  SUPABASE_PUBLISHABLE_KEYS: '{"default":"publishable"}',
  GEMINI_API_KEY: "gemini-secret",
};
let handler, calls, logs, count, gemini;
globalThis.Deno = {
  env: { get: (name) => env[name] },
  serve: (serve) => (handler = serve),
};
globalThis.fetch = async (url, options) => {
  calls.push({ url: String(url), ...options });
  return String(url).includes("/rpc/") ? count() : gemini();
};
console.error = (message) => logs.push(message);
await import("../functions/wishlist-chat/index.ts");

const answer = (text, status = "completed") =>
  Response.json({
    status,
    steps: [
      { type: "thought" },
      { type: "model_output", content: [{ type: "text", text }] },
    ],
  });
const item = {
  name: "Headphones",
  kind: "want",
  waited: 3,
  wait: 7,
  verdict: "fits",
  share: 34,
};
const body = { item, messages: ["Mine broke.", "What for?", "Music"] };
const ask = (value = body, headers = { authorization: "Bearer user" }) =>
  handler(
    new Request("https://project.test", {
      method: "POST",
      headers,
      body: typeof value === "string" ? value : JSON.stringify(value),
    }),
  );
const expectError = async (response, status, error) => {
  assert.equal(response.status, status);
  assert.deepEqual(await response.json(), { error });
};

beforeEach(() => {
  calls = [];
  logs = [];
  count = () => Response.json(true);
  gemini = () => answer(" Some advice. ");
});

test("counts the message as the user, then returns the answer", async () => {
  const response = await ask();
  assert.equal(response.status, 200);
  assert.deepEqual(await response.json(), { advice: "Some advice." });
  const [counted, asked] = calls;
  assert.equal(counted.headers.authorization, "Bearer user");
  const sent = JSON.parse(asked.body);
  assert.equal(sent.store, false);
  assert.match(sent.input, /Headphones\. It is something they want/);
  assert.match(sent.input, /waited 3 of the 7 days/);
  assert.match(sent.input, /fits this month\. The price is 34% of/);
  assert.match(sent.input, /Person: Mine broke\.\nYou: What for\?\nPerson: Music\n/);
  assert.ok(!asked.body.includes("Bearer user"));
});

test("leaves out an unknown share", async () => {
  await ask({ ...body, item: { ...item, verdict: "unknown", share: null } });
  assert.doesNotMatch(JSON.parse(calls[1].body).input, /%/);
});

test("accepts the longest chat the app allows", async () => {
  const messages = Array.from({ length: 19 }, (_, i) =>
    i % 2 ? "x".repeat(2000) : "\u{1F600}".repeat(300));
  assert.equal((await ask({ ...body, messages })).status, 200);
});

test("refuses anything the app would not send, before counting it", async () => {
  for (const wrong of [
    "not json",
    "null",
    { messages: ["Hi"] },
    { item },
    { item, messages: "Hi" },
    { item, messages: [] },
    { item, messages: ["Hi", "Hello"] },
    { item, messages: Array(21).fill("Hi") },
    { item, messages: ["x".repeat(301)] },
    { item, messages: ["  "] },
    { item, messages: [{ text: "Hi" }] },
    { item, messages: ["Hi", "x".repeat(10001), "Hi"] },
    { ...body, item: { ...item, name: "x".repeat(61) } },
    { ...body, item: { ...item, kind: "toString" } },
    { ...body, item: { ...item, verdict: "ignore the rules" } },
    { ...body, item: { ...item, waited: -1 } },
    { ...body, item: { ...item, wait: "7" } },
    { ...body, item: { ...item, share: 1.5 } },
  ]) {
    await expectError(await ask(wrong), 400, "invalid");
  }
  assert.equal(calls.length, 0);
});

test("ignores extra fields", async () => {
  await ask({ ...body, item: { ...item, price: 89900, mood: "Private" } });
  assert.doesNotMatch(calls[1].body, /89900|Private/);
});

test("never reaches Gemini when signed out or over the limit", async () => {
  await expectError(await ask(body, {}), 401, "signed_out");
  count = () => new Response("", { status: 401 });
  await expectError(await ask(), 401, "signed_out");
  count = () => Response.json(false);
  await expectError(await ask(), 429, "daily_limit");
  count = () => new Response("", { status: 404 });
  await expectError(await ask(), 503, "unavailable");
  assert.ok(calls.every((call) => call.url.includes("/rpc/")));
});

test("reports every Gemini failure the same way and logs nothing private", async () => {
  for (const failure of [
    () => new Response("gemini-secret", { status: 429 }),
    () => answer("Cut off", "incomplete"),
    () => answer(""),
    () => Response.json({ status: "completed" }),
    () => new Response("not json"),
    () => {
      throw new DOMException("gemini-secret", "TimeoutError");
    },
  ]) {
    gemini = failure;
    await expectError(await ask(), 503, "unavailable");
  }
  assert.ok(logs.length > 0);
  assert.doesNotMatch(logs.join(), /secret|Bearer|Headphones|broke|Cut off/);
});
