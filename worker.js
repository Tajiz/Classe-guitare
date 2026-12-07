// Classe guitare — serveur Cloudflare (mode Worker).
// - /supabase/*            : relais vers Supabase (fonctionne aussi en 4G/5G et sur les réseaux d'école)
// - /api/register-teacher  : création d'un compte professeur avec le code d'inscription
// - tout le reste          : les fichiers du dossier public/ (site, jeux, PDF…)
// Secrets à créer dans Cloudflare : SUPABASE_SECRET_KEY et TEACHER_INVITE_CODE
const SUPABASE_ORIGIN = "https://ahmnrwctachnqjazbwil.supabase.co";

function json(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" }
  });
}

async function proxySupabase(request) {
  try {
    const incoming = new URL(request.url);
    const upstreamPath = incoming.pathname.replace(/^\/supabase/, "") || "/";
    const target = SUPABASE_ORIGIN + upstreamPath + incoming.search;

    const headers = new Headers(request.headers);
    for (const name of ["host", "content-length", "origin", "referer", "x-forwarded-for",
      "x-forwarded-host", "x-forwarded-proto", "x-real-ip", "cf-connecting-ip", "cf-ipcountry", "cf-ray", "cf-visitor"]) headers.delete(name);

    const method = request.method.toUpperCase();
    const init = { method, headers, redirect: "manual" };
    if (method !== "GET" && method !== "HEAD") init.body = request.body;

    const response = await fetch(target, init);
    const out = new Response(response.body, response);
    for (const name of ["access-control-allow-origin", "access-control-allow-credentials", "access-control-expose-headers"]) out.headers.delete(name);
    return out;
  } catch (error) {
    return json({ message: "Le relais vers la base de données est momentanément indisponible.", detail: String((error && error.message) || error) }, 502);
  }
}

async function registerTeacher(request, env) {
  if (request.method !== "POST") return json({ message: "Méthode non autorisée." }, 405);
  const secret = env.SUPABASE_SECRET_KEY;
  const expectedCode = env.TEACHER_INVITE_CODE;
  if (!secret || !expectedCode) return json({ message: "L’inscription professeur n’est pas encore configurée par l’administrateur." }, 503);

  let body;
  try { body = await request.json(); } catch { return json({ message: "Demande invalide." }, 400); }

  const name = (body.name || "").trim();
  const email = (body.email || "").trim().toLowerCase();
  const password = body.password || "";
  const inviteCode = (body.inviteCode || "").trim().toUpperCase();

  if (!name || !email || !password || !inviteCode) return json({ message: "Tous les champs sont obligatoires." }, 400);
  if (password.length < 8) return json({ message: "Le mot de passe doit contenir au moins 8 caractères." }, 400);
  if (inviteCode !== String(expectedCode).trim().toUpperCase()) return json({ message: "Code d’inscription professeur incorrect." }, 403);

  const response = await fetch(`${SUPABASE_ORIGIN}/auth/v1/admin/users`, {
    method: "POST",
    headers: { "apikey": secret, "Authorization": `Bearer ${secret}`, "Content-Type": "application/json" },
    body: JSON.stringify({ email, password, email_confirm: true, user_metadata: { display_name: name, role: "teacher" } })
  });
  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    return json({ message: data.msg || data.message || data.error_description || "Impossible de créer ce compte." }, response.status);
  }
  return json({ ok: true, message: "Compte professeur créé." }, 201);
}

export default {
  async fetch(request, env) {
    const { pathname } = new URL(request.url);
    if (pathname === "/supabase" || pathname.startsWith("/supabase/")) return proxySupabase(request);
    if (pathname === "/api/register-teacher" || pathname === "/.netlify/functions/register-teacher") return registerTeacher(request, env);
    return env.ASSETS.fetch(request);
  }
};
