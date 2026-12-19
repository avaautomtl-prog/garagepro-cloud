import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
  auth: { persistSession: false, autoRefreshToken: false },
});
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (data: unknown, status = 200) =>
  new Response(JSON.stringify(data), {
    status,
    headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" },
  });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);

  const authorization = req.headers.get("Authorization") || "";
  const match = authorization.match(/^Bearer\s+(.+)$/i);
  if (!match) return json({ error: "Sign in to invite a team member." }, 401);

  const userClient = createClient(SUPABASE_URL, ANON_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: `Bearer ${match[1]}` } },
  });
  const { data: authData, error: authError } = await userClient.auth.getUser();
  if (authError || !authData.user) return json({ error: "Your session is invalid. Sign in again." }, 401);

  let body: { orgId?: string; email?: string; role?: string };
  try { body = await req.json(); } catch { return json({ error: "Invalid request body." }, 400); }

  const orgId = String(body.orgId || "");
  const email = String(body.email || "").trim().toLowerCase();
  const role = String(body.role || "technician");
  const allowedRoles = ["admin", "manager", "service_advisor", "technician"];
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(orgId)) {
    return json({ error: "Invalid garage workspace." }, 400);
  }
  if (email.length > 254 || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    return json({ error: "Enter a valid employee email address." }, 400);
  }
  if (!allowedRoles.includes(role)) return json({ error: "That team role cannot be assigned." }, 400);

  const { data: membership, error: membershipError } = await admin
    .from("garage_members")
    .select("role")
    .eq("org_id", orgId)
    .eq("user_id", authData.user.id)
    .maybeSingle();
  if (membershipError) return json({ error: "Could not verify garage permissions." }, 500);
  if (!membership || !["owner", "admin"].includes(membership.role)) {
    return json({ error: "Only the garage owner or an admin can invite team members." }, 403);
  }

  const { data: invited, error: inviteError } = await admin.auth.admin.inviteUserByEmail(email, {
    redirectTo: "https://garagepro-cloud.vercel.app/login.html",
  });
  if (inviteError) {
    const message = inviteError.message || "Invitation could not be sent.";
    if (/already|registered|exists/i.test(message)) {
      return json({
        error: "This email may already have a GaragePro account. Use “Add existing account” instead.",
        code: "ACCOUNT_EXISTS",
      }, 409);
    }
    return json({ error: message }, 400);
  }
  if (!invited.user) return json({ error: "The invitation service did not return an account." }, 502);

  const { error: addError } = await admin.from("garage_members").insert({
    org_id: orgId,
    user_id: invited.user.id,
    role,
  });
  if (addError) {
    await admin.auth.admin.deleteUser(invited.user.id);
    return json({ error: "The invitation could not be attached to this garage. Please try again." }, 500);
  }

  return json({
    success: true,
    email,
    role,
    message: "Invitation email sent. The employee must open the email link to activate their account.",
  });
});
