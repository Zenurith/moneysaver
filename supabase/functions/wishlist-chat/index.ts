// Talks through a wishlist item with Gemini. Receives the item's name, how the
// price fits the month as a result and a percentage, and what was typed in this
// chat. Never log the request, the answer or any key.
//
// Separate from financial-helper, so that one still accepts only percentages.
// Needs the secret GEMINI_API_KEY. Supabase provides the others.

const model = "gemini-3.5-flash-lite";

const instructions =
  `You help someone in Malaysia think about a thing on their wishlist, before they decide to buy or skip it. They are waiting a few days first, to avoid buying on impulse.

- Help them think. Never decide for them, and never tell them to buy it.
- Ask one short question at a time, about how they would use it, what they own already, or what else could do the job.
- When they ask you something, answer it first, briefly and honestly.
- Be warm and never judge.
- Never state prices, discounts, shops, reviews or product facts as certain, because you cannot look them up.
- Use only the facts you are given about their money. Never guess amounts, and never ask for amounts, account numbers, passwords or names of people.
- You cannot change anything in the app. They tap Buy or Skip themselves.
- If they want to talk about something else, kindly lead back to the item. If they are struggling with debt, mention that AKPK offers free credit counselling in Malaysia.
- Answer in the language of their last message.
- Answer in under 80 words of plain text, without headings, lists or symbols such as asterisks.`;

const kinds: Record<string, string> = {
  need: "something they need",
  want: "something they want",
};
const verdicts: Record<string, string> = {
  fits: "The app says it fits this month.",
  wait: "The app says it is better to wait, because it costs more than is left " +
    "this month or breaks their budget.",
  unknown: "The app cannot tell yet if it fits this month.",
};
const maxQuestions = 10;

type Failure = "signed_out" | "invalid" | "daily_limit" | "unavailable";
const statuses: Record<Failure, number> = {
  signed_out: 401,
  invalid: 400,
  daily_limit: 429,
  unavailable: 503,
};
const fail = (error: Failure) =>
  Response.json({ error }, { status: statuses[error] });

const isText = (value: unknown, most: number): value is string =>
  typeof value === "string" && value.trim() !== "" && [...value].length <= most;
const isCount = (value: unknown): value is number =>
  Number.isSafeInteger(value) && (value as number) >= 0;

/** The text for Gemini, or null if the request is not one the app would send. */
function promptFor(body: unknown): string | null {
  if (typeof body !== "object" || body === null) return null;
  const { item, messages } = body as Record<string, unknown>;
  if (typeof item !== "object" || item === null) return null;
  const { name, kind, waited, wait, verdict, share } = item as Record<string, unknown>;
  if (!isText(name, 60) || !isCount(waited) || !isCount(wait)) return null;
  if (typeof kind !== "string" || !Object.hasOwn(kinds, kind)) return null;
  if (typeof verdict !== "string" || !Object.hasOwn(verdicts, verdict)) return null;
  if (share !== null && !isCount(share)) return null;

  // The person starts and has the last word, and the two take turns.
  if (!Array.isArray(messages) || messages.length % 2 === 0) return null;
  if (messages.length > maxQuestions * 2 - 1) return null;
  const lines: string[] = [];
  for (const [i, message] of messages.entries()) {
    const own = i % 2 === 0;
    if (!isText(message, own ? 300 : 10000)) return null;
    lines.push(`${own ? "Person" : "You"}: ${message.trim()}`);
  }
  return [
    `The item: ${name.trim()}. It is ${kinds[kind]}.`,
    `They have waited ${waited} of the ${wait} days they chose.`,
    verdicts[verdict] +
    (share === null ? "" : ` The price is ${share}% of what they have left this month.`),
    "",
    "The conversation so far:",
    ...lines,
    "",
    "Write only your next message.",
  ].join("\n");
}

/** Asks the database, which also checks that the user is signed in. */
async function countRequest(authorization: string): Promise<Failure | null> {
  const keys = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
  const apikey = keys
    ? String(Object.values(JSON.parse(keys))[0])
    : Deno.env.get("SUPABASE_ANON_KEY")!;
  const response = await fetch(
    `${Deno.env.get("SUPABASE_URL")}/rest/v1/rpc/count_advice_request`,
    {
      method: "POST",
      headers: { apikey, authorization, "content-type": "application/json" },
      body: "{}",
      signal: AbortSignal.timeout(5000),
    },
  );
  if (response.status === 401 || response.status === 403) return "signed_out";
  if (!response.ok) {
    console.error(`Counting the request failed with status ${response.status}`);
    return "unavailable";
  }
  return (await response.json()) === true ? null : "daily_limit";
}

async function askGemini(prompt: string): Promise<string | null> {
  const response = await fetch(
    "https://generativelanguage.googleapis.com/v1beta/interactions",
    {
      method: "POST",
      headers: {
        "x-goog-api-key": Deno.env.get("GEMINI_API_KEY") ?? "",
        "api-revision": "2026-05-20",
        "content-type": "application/json",
      },
      body: JSON.stringify({
        model,
        // Asks Google not to keep the conversation for later retrieval.
        store: false,
        system_instruction: instructions,
        // The whole chat as one text. Sent as separate steps, Gemini also wants
        // its own hidden thoughts back.
        input: prompt,
        // The limit includes thinking, so it is well above the answer's length.
        generation_config: { thinking_level: "minimal", max_output_tokens: 2000 },
      }),
      signal: AbortSignal.timeout(20000),
    },
  );
  if (!response.ok) {
    console.error(`Gemini answered with status ${response.status}`);
    return null;
  }
  const result = await response.json();
  // Anything else is cut off or blocked.
  if (result.status !== "completed") {
    console.error("Gemini did not complete the answer");
    return null;
  }
  const text = (result.steps ?? [])
    .filter((step: { type: string }) => step.type === "model_output")
    .flatMap((step: { content?: unknown[] }) => step.content ?? [])
    .filter((part: { type: string }) => part.type === "text")
    .map((part: { text: string }) => part.text)
    .join("")
    .trim();
  return text || null;
}

Deno.serve(async (request: Request) => {
  if (request.method !== "POST") return fail("invalid");
  const authorization = request.headers.get("authorization");
  if (!authorization) return fail("signed_out");
  const prompt = promptFor(await request.json().catch(() => null));
  if (prompt === null) return fail("invalid");
  try {
    const refused = await countRequest(authorization);
    if (refused) return fail(refused);
    const advice = await askGemini(prompt);
    return advice === null ? fail("unavailable") : Response.json({ advice });
  } catch (error) {
    // The name only, such as TimeoutError.
    console.error(`Chat failed: ${error instanceof Error ? error.name : "unknown"}`);
    return fail("unavailable");
  }
});
