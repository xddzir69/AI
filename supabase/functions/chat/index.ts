Deno.serve(async (req) => {
  const cors = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  };
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  const { messages } = await req.json();
  const r = await fetch("https://openrouter.ai/api/v1/chat/completions", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${Deno.env.get("OPENROUTER_KEY")}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      // Free model-er nam change hole openrouter.ai/models theke notun nam boshan
      model: "deepseek/deepseek-chat-v3-0324:free",
      messages: [
        { role: "system", content: "You are a helpful assistant. Reply in the same language the user writes (Bangla or English)." },
        ...messages,
      ],
    }),
  });
  const d = await r.json();
  const reply = d.choices?.[0]?.message?.content ?? "Error: " + JSON.stringify(d);
  return new Response(JSON.stringify({ reply }), {
    headers: { ...cors, "Content-Type": "application/json" },
  });
});
