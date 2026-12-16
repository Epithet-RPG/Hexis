// Função "ia" do Hexis: o site manda o pedido, a chave fica escondida aqui.
// Segredos (Edge Functions > Secrets): GROQ_API_KEY e/ou GEMINI_API_KEY.
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const out = (b: unknown, s = 200) =>
  new Response(JSON.stringify(b), { status: s, headers: { ...CORS, "Content-Type": "application/json" } });

let groqModel = "", geminiModel = "";

async function pickGroq(key: string) {
  if (groqModel) return groqModel;
  const r = await fetch("https://api.groq.com/openai/v1/models", { headers: { Authorization: `Bearer ${key}` } });
  const ids: string[] = r.ok ? ((await r.json()).data || []).map((m: any) => m.id) : [];
  const pref = [/gpt-oss-120b/, /llama-3\.3-70b/, /llama-4/, /llama/, /qwen/, /gpt-oss/];
  for (const p of pref) { const f = ids.find((i) => p.test(i) && !/guard|whisper|tts/.test(i)); if (f) return (groqModel = f); }
  return (groqModel = "llama-3.3-70b-versatile");
}
async function groq(key: string, prompt: string) {
  const r = await fetch("https://api.groq.com/openai/v1/chat/completions", {
    method: "POST",
    headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
    body: JSON.stringify({ model: await pickGroq(key), temperature: 0.4, response_format: { type: "json_object" },
      messages: [{ role: "system", content: "Responda somente com um objeto JSON válido." }, { role: "user", content: prompt }] }),
  });
  if (!r.ok) { groqModel = ""; throw new Error("groq " + r.status + " " + (await r.text()).slice(0, 200)); }
  return (await r.json()).choices[0].message.content as string;
}

async function pickGemini(key: string) {
  if (geminiModel) return geminiModel;
  const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models?key=${key}`);
  const ms: any[] = r.ok ? (await r.json()).models || [] : [];
  const ok = ms.filter((m) => (m.supportedGenerationMethods || []).includes("generateContent")).map((m) => m.name.replace("models/", ""));
  const f = ok.find((n) => /flash/.test(n) && !/lite|image|tts|live|exp|preview/.test(n)) || ok.find((n) => /flash/.test(n)) || ok[0];
  return (geminiModel = f || "gemini-2.5-flash");
}
async function gemini(key: string, prompt: string) {
  const r = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${await pickGemini(key)}:generateContent?key=${key}`, {
    method: "POST", headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ contents: [{ parts: [{ text: prompt }] }], generationConfig: { responseMimeType: "application/json", temperature: 0.4 } }),
  });
  if (!r.ok) { geminiModel = ""; throw new Error("gemini " + r.status + " " + (await r.text()).slice(0, 200)); }
  const j = await r.json();
  return (j.candidates?.[0]?.content?.parts || []).map((p: any) => p.text || "").join("");
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return out({ error: "use POST" }, 405);
  let prompt = "";
  try { prompt = String((await req.json()).prompt || ""); } catch { return out({ error: "json inválido" }, 400); }
  if (!prompt || prompt.length > 12000) return out({ error: "pedido vazio ou grande demais" }, 400);
  const gk = Deno.env.get("GROQ_API_KEY"), mk = Deno.env.get("GEMINI_API_KEY");
  const erros: string[] = [];
  for (const [nome, fn, k] of [["groq", groq, gk], ["gemini", gemini, mk]] as const) {
    if (!k) continue;
    try { const t = await fn(k, prompt); if (t) return out({ text: t, via: nome }); } catch (e) { erros.push(String(e)); }
  }
  return out({ error: "sem resposta", detalhes: erros }, 503);
});
