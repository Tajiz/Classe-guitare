const SUPABASE_ORIGIN = "https://ahmnrwctachnqjazbwil.supabase.co";

export default async (request) => {
  try {
    const incoming = new URL(request.url);
    const prefix = "/supabase";
    const upstreamPath = incoming.pathname.startsWith(prefix)
      ? incoming.pathname.slice(prefix.length) || "/"
      : incoming.pathname;

    const target = new URL(SUPABASE_ORIGIN + upstreamPath + incoming.search);

    const headers = new Headers(request.headers);
    for (const name of [
      "host","content-length","origin","referer",
      "x-forwarded-for","x-forwarded-host","x-forwarded-proto","cf-connecting-ip"
    ]) headers.delete(name);

    const method = request.method.toUpperCase();
    const init = { method, headers, redirect: "manual" };

    if (method !== "GET" && method !== "HEAD") {
      init.body = await request.arrayBuffer();
    }

    const response = await fetch(target, init);
    const responseHeaders = new Headers(response.headers);
    responseHeaders.delete("content-encoding");
    responseHeaders.delete("content-length");
    responseHeaders.delete("transfer-encoding");
    for (const name of ["access-control-allow-origin","access-control-allow-credentials","access-control-expose-headers"]) {
      responseHeaders.delete(name);
    }

    return new Response(response.body, {
      status: response.status,
      statusText: response.statusText,
      headers: responseHeaders
    });
  } catch (error) {
    console.error("Supabase proxy error:", error);
    return Response.json(
      { message: "Le relais vers la base de données est momentanément indisponible.", detail: error?.message || String(error) },
      { status: 502 }
    );
  }
};

export const config = { path: "/supabase/*" };
