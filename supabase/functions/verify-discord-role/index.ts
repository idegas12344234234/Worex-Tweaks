// WOREX TWEAKS - Discord Premium role verification
// Deploy as a Supabase Edge Function. Keep DISCORD_BOT_TOKEN server-side only.

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: Record<string, unknown>, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const botToken = Deno.env.get("DISCORD_BOT_TOKEN");

  if (!supabaseUrl || !anonKey || !serviceRoleKey || !botToken) {
    return json({ error: "Server authentication is not configured." }, 500);
  }

  const authorization = req.headers.get("Authorization") ?? "";
  const accessToken = authorization.replace(/^Bearer\s+/i, "").trim();
  if (!accessToken) return json({ error: "Sign in is required." }, 401);

  try {
    // Validate the caller's Supabase session.
    const authResponse = await fetch(`${supabaseUrl}/auth/v1/user`, {
      headers: { apikey: anonKey, Authorization: `Bearer ${accessToken}` },
    });
    if (!authResponse.ok) return json({ error: "Your session is invalid or expired." }, 401);
    const authUser = await authResponse.json();
    if (!authUser?.id) return json({ error: "Unable to identify signed-in user." }, 401);

    // Read the linked Discord identity from Supabase Auth using the server-only key.
    const adminResponse = await fetch(
      `${supabaseUrl}/auth/v1/admin/users/${encodeURIComponent(authUser.id)}`,
      { headers: { apikey: serviceRoleKey, Authorization: `Bearer ${serviceRoleKey}` } },
    );
    if (!adminResponse.ok) return json({ error: "Could not read linked Discord account." }, 502);
    const adminUser = await adminResponse.json();
    const discordIdentity = (adminUser.identities ?? []).find(
      (identity: any) => identity.provider === "discord",
    );
    const discordUserId =
      discordIdentity?.identity_data?.sub ??
      discordIdentity?.identity_data?.id ??
      discordIdentity?.provider_id;

    if (!discordUserId || !/^\d{17,20}$/.test(String(discordUserId))) {
      return json({ authorized: false, reason: "discord_not_linked" }, 200);
    }

    // Ask Discord for this exact guild member. A 404 means the user is not in the server.
    const guildId = "1282016130289893417";
    const requiredRoleId = "1508231229739237406";
    const memberResponse = await fetch(
      `https://discord.com/api/v10/guilds/${guildId}/members/${discordUserId}`,
      { headers: { Authorization: `Bot ${botToken}` } },
    );

    if (memberResponse.status === 404) {
      return json({ authorized: false, reason: "not_in_guild" }, 200);
    }
    if (!memberResponse.ok) {
      return json({ error: "Discord role verification failed. Check bot access and configuration." }, 502);
    }

    const member = await memberResponse.json();
    const hasPremiumRole = Array.isArray(member.roles) && member.roles.includes(requiredRoleId);
    return json({
      authorized: hasPremiumRole,
      reason: hasPremiumRole ? "premium" : "missing_premium_role",
    });
  } catch (_error) {
    return json({ error: "Unexpected verification error." }, 500);
  }
});
