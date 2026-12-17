import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), {
      status,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });

  if (req.method !== "POST") return json({ allowed: false, error: "Method not allowed" }, 405);

  const authHeader = req.headers.get("Authorization");
  if (!authHeader?.startsWith("Bearer ")) {
    return json({ allowed: false, error: "Authentication required" }, 401);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const botToken = Deno.env.get("DISCORD_BOT_TOKEN");
  const guildId = Deno.env.get("DISCORD_GUILD_ID");
  const premiumRoleId = Deno.env.get("DISCORD_PREMIUM_ROLE_ID");

  if (!supabaseUrl || !anonKey || !botToken || !guildId || !premiumRoleId) {
    return json({ allowed: false, error: "Server configuration is incomplete" }, 500);
  }

  const supabase = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authHeader } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: { user }, error: userError } = await supabase.auth.getUser();
  if (userError || !user) return json({ allowed: false, error: "Invalid or expired session" }, 401);

  const discordIdentity = user.identities?.find((identity) => identity.provider === "discord");
  const discordUserId =
    discordIdentity?.identity_data?.sub ??
    discordIdentity?.identity_data?.provider_id ??
    user.user_metadata?.provider_id;

  if (typeof discordUserId !== "string" || !/^\d{17,20}$/.test(discordUserId)) {
    return json({ allowed: false, error: "Sign in using Discord to continue" }, 403);
  }

  const discordResponse = await fetch(
    `https://discord.com/api/v10/guilds/${guildId}/members/${discordUserId}`,
    { headers: { Authorization: `Bot ${botToken}` } },
  );

  if (discordResponse.status === 404) {
    return json({ allowed: false, error: "Join the WOREX Tweaks Discord server first" }, 403);
  }
  if (!discordResponse.ok) {
    return json({ allowed: false, error: "Discord verification is temporarily unavailable" }, 502);
  }

  const member = await discordResponse.json();
  const roles: string[] = Array.isArray(member.roles) ? member.roles : [];
  const allowed = roles.includes(premiumRoleId);

  return json({
    allowed,
    message: allowed ? "Premium access verified" : "Worex Tweaks Premium role required",
  }, allowed ? 200 : 403);
});
