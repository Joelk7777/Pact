// Apple authorization codes and admin credentials must never appear in responses or logs.
const reply = (status: number, message: string) => Response.json({ message }, { status });
Deno.serve(async (request: Request) => {
  if (request.method !== "POST") return reply(405, "POST required");
  const url = Deno.env.get("SUPABASE_URL")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const authorization = request.headers.get("authorization");
  if (!authorization) return reply(401, "Sign in required");
  try {
    const lookup = await fetch(url + "/auth/v1/user", { headers: { apikey: serviceKey, authorization } });
    if (!lookup.ok) return reply(401, "Sign in again");
    const user = await lookup.json();
    const identity = user.identities?.find((item: {provider: string}) => item.provider === "apple");
    if (!identity) return reply(403, "Apple identity required");
    const { code } = await request.json();
    if (typeof code !== "string" || !code.length || code.length > 2048) return reply(400, "Apple authorization required");
    const client_id = Deno.env.get("APPLE_CLIENT_ID");
    const client_secret = Deno.env.get("APPLE_CLIENT_SECRET");
    if (!client_id || !client_secret) return reply(503, "Apple deletion configuration unavailable");
    const apple = async (path: string, values: Record<string,string>) => fetch("https://appleid.apple.com/auth/" + path, {
      method: "POST", body: new URLSearchParams({client_id, client_secret, ...values})
    });
    const exchange = await apple("token", { grant_type: "authorization_code", code });
    if (!exchange.ok) return reply(403, "Renew Apple authorization");
    const tokens = await exchange.json();
    // The token is obtained directly from Apple's TLS token endpoint, never from the caller.
    const claims = JSON.parse(atob(tokens.id_token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/")));
    if (claims.sub !== identity.identity_data?.sub || claims.aud !== client_id) return reply(403, "Apple identity mismatch");
    const revoke = await apple("revoke", {token: tokens.refresh_token, token_type_hint: "refresh_token"});
    if (!revoke.ok) return reply(502, "Could not revoke Apple access");
    const headers = {apikey: serviceKey, authorization: "Bearer " + serviceKey, "content-type": "application/json"};
    const signature = await fetch(url + "/storage/v1/object/signatures", {
      method: "DELETE", headers, body: JSON.stringify({prefixes:[user.id + "/commitment.png"]})
    });
    if (!signature.ok) return reply(502, "Could not remove signature");
    const folder = user.id + "/";
    for (let page = 0; page < 50; page++) {
      const listing = await fetch(url + "/storage/v1/object/list/task-videos", {
        method: "POST", headers, body: JSON.stringify({prefix: folder, limit: 1000, offset: 0})
      });
      if (!listing.ok) return reply(502, "Could not remove task videos");
      const names = (await listing.json()).map((item: {name: string}) => folder + item.name);
      if (!names.length) break;
      const removal = await fetch(url + "/storage/v1/object/task-videos", {
        method: "DELETE", headers, body: JSON.stringify({prefixes: names})
      });
      if (!removal.ok) return reply(502, "Could not remove task videos");
    }
    const deletion = await fetch(url + "/auth/v1/admin/users/" + encodeURIComponent(user.id), {method:"DELETE",headers});
    if (!deletion.ok) return reply(502, "Could not finish deletion");
    return reply(200, "Deleted");
  } catch { return reply(500, "Deletion could not be completed"); }
});
