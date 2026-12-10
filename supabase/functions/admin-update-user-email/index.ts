// Head office (superadmin) kisi user ka login email badalta hai (Supabase Auth).
// users table ka email app khud update karti hai (superadmin RLS se).
// service_role key sirf is function ke andar rehti hai, app mein nahi.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const authHeader = req.headers.get("Authorization") ?? "";

    const caller = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: { user } } = await caller.auth.getUser();
    if (!user) return json({ error: "Not authenticated" }, 401);

    const { data: me } = await caller
      .from("users").select("role, is_active").eq("id", user.id).maybeSingle();
    if (!me || me.role !== "superadmin" || me.is_active === false) {
      return json({ error: "Only head office can change user emails" }, 403);
    }

    const { user_id, new_email } = await req.json();
    const email = typeof new_email === "string" ? new_email.trim().toLowerCase() : "";
    if (!user_id || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
      return json({ error: "Enter a valid email" }, 400);
    }

    const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
    // email_confirm: true — naya email foran login ke liye chal jaye,
    // confirmation mail ka intezar na ho.
    const { error } = await admin.auth.admin.updateUserById(user_id, {
      email,
      email_confirm: true,
    });
    if (error) {
      const m = error.message.toLowerCase();
      if (m.includes("already") || m.includes("exists")) {
        return json({ error: `A user with the email "${email}" already exists` }, 400);
      }
      return json({ error: error.message }, 400);
    }

    return json({ ok: true });
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
