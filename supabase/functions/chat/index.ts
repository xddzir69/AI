// Supabase Edge Function: chat
// Secrets: GROQ_KEY (Groq model-er jonno), OPENROUTER_KEY (OpenRouter model-er jonno)
// Notun model add korte: PROVIDERS-e nam jog korun + app-er `models` map-eo same nam jog korun.

const PROVIDERS: Record<string, "groq" | "openrouter"> = {
  "openai/gpt-oss-120b": "groq",
  "openai/gpt-oss-20b": "groq",
  "cognitivecomputations/dolphin-mistral-24b-venice-edition:free": "openrouter",
};

const ENDPOINTS = {
  groq: {
    url: "https://api.groq.com/openai/v1/chat/completions",
    keyName: "GROQ_KEY",
  },
  openrouter: {
    url: "https://openrouter.ai/api/v1/chat/completions",
    keyName: "OPENROUTER_KEY",
  },
};

const DEFAULT_SYSTEM =
  "You are a helpful assistant. Reply in the same language the user writes (Bangla, Banglish or English).";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  let reply = "";
  try {
    const { messages, model, system } = await req.json();
    const useModel = model in PROVIDERS ? model : Object.keys(PROVIDERS)[0];
    const ep = ENDPOINTS[PROVIDERS[useModel]];
    const key = Deno.env.get(ep.keyName);
    if (!key) throw new Error(`${ep.keyName} secret Supabase-e set kora nai`);

    const sys =
      typeof system === "string" && system.trim()
        ? system.slice(0, 3000)
        : DEFAULT_SYSTEM;
    const msgs = Array.isArray(messages) ? messages.slice(-30) : [];

    const r = await fetch(ep.url, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${key}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        model: useModel,
        temperature: 0.8,
        messages: [{ role: "system", content: sys }, ...msgs],
      }),
    });
    const d = await r.json();
    reply =
      d.choices?.[0]?.message?.content ||
      "Error: " + JSON.stringify(d.error ?? d);
  } catch (e) {
    reply = "Error: " + (e as Error).message;
  }

  return new Response(JSON.stringify({ reply }), {
    headers: { ...cors, "Content-Type": "application/json" },
  });
});
