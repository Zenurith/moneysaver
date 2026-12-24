// Explains a "Can I afford it?" result with Gemini. Receives only percentages,
// the risk level and which ready-made question was asked. Never log the request,
// the advice or any key.
//
// Needs the secret GEMINI_API_KEY. Supabase provides the others.

// The fast model. Gemini 3.8 Flash took over 20 seconds (December 2026).
const model = "gemini-3.5-flash-lite";

const questions: Record<string, string> = {
  meaning: "What does this result mean for me?",
  lower_risk: "How can I lower my risk?",
  before_deciding: "What should I check before I decide?",
};
const risks = ["low", "moderate", "high"];

const instructions =
  `You are a kind, practical financial guide for people in Malaysia. You explain the result of an affordability check for a new loan or instalment.

- Use plain words and short sentences. Explain any financial term you use.
- Be encouraging and never judge.
- The risk level was already worked out by fixed rules. Explain it, and never change or question it.
- Use only the percentages you are given. Never guess amounts of money, and never invent facts about the person.
- Never promise or predict that a loan will be approved, and do not name banks or products.
- When the risk is high, suggest realistic alternatives, and mention that AKPK offers free credit counselling in Malaysia.
- Answer in under 120 words of plain text, without headings, lists or symbols such as asterisks.`;

type Failure = "signed_out" | "invalid" | "daily_limit" | "unavailable";
const statuses: Record<Failure, number> = {
  signed_out: 401,
  invalid: 400,
  daily_limit: 429,
  unavailable: 503,
};
const fail = (error: Failure) =>
  Response.json({ error }, { status: statuses[error] });

/** Tenths of a percent, as sent by the app: 433 becomes "43.3%". */
const percent = (tenths: number) => `${(tenths / 10).toFixed(1)}%`;

const isTenths = (value: unknown): value is number =>
  Number.isSafeInteger(value) && Math.abs(value as number) <= 1000000;

/** The text for Gemini, or null if the request is not one the app would send. */
function promptFor(body: unknown): string | null {
  if (typeof body !== "object" || body === null) return null;
  const { question, risk, now, after } = body as Record<string, unknown>;
  if (typeof question !== "string" || !Object.hasOwn(questions, question)) {
    return null;
  }
  if (typeof risk !== "string" || !risks.includes(risk)) return null;
  const standings: string[] = [];
  for (const [label, value] of [["Now", now], ["With the new instalment", after]]) {
    if (typeof value !== "object" || value === null) return null;
    const { repayments, left, debt } = value as Record<string, unknown>;
    if (!isTenths(repayments) || !isTenths(left)) return null;
    if (debt !== null && debt !== undefined && !isTenths(debt)) return null;
    standings.push(
      `${label}: ${percent(repayments)} of monthly income goes to loan repayments (DSR). ` +
        `${percent(left)} of monthly income is left after repayments and living costs.` +
        (isTenths(debt)
          ? ` Total debt is ${percent(debt)} of a year of income (DTI).`
          : ""),
    );
  }
  return [
    `Risk level with the new instalment: ${risk}.`,
    "Rules used: repayments under 40% of income are low risk, 40% and up is " +
    "moderate, 60% and up is high. Having less than nothing left is always high.",
    ...standings,
    `Question: ${questions[question]}`,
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
    console.error(`Advice failed: ${error instanceof Error ? error.name : "unknown"}`);
    return fail("unavailable");
  }
});
