// supabase/functions/manage-admin/index.ts
//
// Dipanggil dari Flutter lewat supabase.functions.invoke('manage-admin', ...).
// Aksi yang didukung: create, block, unblock, delete.
//
// PENTING: fungsi ini yang pegang service_role key, BUKAN Flutter app.
// Di sini juga diverifikasi ulang bahwa yang manggil beneran super_admin
// (jangan percaya begitu aja klaim dari klien).

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
// Dipakai secret custom (bukan SUPABASE_SERVICE_ROLE_KEY bawaan) karena
// di project ini env var otomatisnya nggak valid -- kemungkinan besar
// gara-gara migrasi ke sistem API key baru (publishable/secret keys).
// Diset manual lewat: supabase secrets set SERVICE_ROLE_KEY=...
const SERVICE_ROLE_KEY = Deno.env.get("SERVICE_ROLE_KEY")!;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) return json({ error: "Missing authorization" }, 401);

    // Client dengan token si pemanggil, buat tahu siapa dia
    const callerClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
      global: { headers: { Authorization: authHeader } },
    });
    const { data: userData, error: userErr } =
      await callerClient.auth.getUser();
    if (userErr || !userData?.user) {
      return json({ error: "Invalid session" }, 401);
    }

    // Client service_role, buat operasi admin (createUser, ban, delete, dst)
    const adminClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);

    // Verifikasi ulang di server: pemanggil harus super_admin.
    // Jangan percaya role yang diklaim dari sisi Flutter.
    const { data: callerProfile, error: profileErr } = await adminClient
      .from("profiles")
      .select("role")
      .eq("id", userData.user.id)
      .maybeSingle();

    console.log(
      "DEBUG caller:",
      JSON.stringify({
        userId: userData.user.id,
        email: userData.user.email,
        profile: callerProfile,
        profileErr: profileErr?.message,
      }),
    );

    if (profileErr || callerProfile?.role !== "super_admin") {
      return json({ error: "Forbidden: hanya super_admin" }, 403);
    }

    const body = await req.json();
    const action = body.action as string;

    switch (action) {
      case "create": {
        const { email, password, username } = body;
        if (!email || !password || !username) {
          return json(
            { error: "email, password, dan username wajib diisi" },
            400,
          );
        }
        if (String(password).length < 6) {
          return json({ error: "Password minimal 6 karakter" }, 400);
        }

        const { data: created, error: createErr } =
          await adminClient.auth.admin.createUser({
            email,
            password,
            email_confirm: true,
          });
        if (createErr || !created?.user) {
          return json(
            { error: createErr?.message ?? "Gagal membuat akun" },
            400,
          );
        }

        const { error: profileInsertErr } = await adminClient
          .from("profiles")
          .upsert({
            id: created.user.id,
            username,
            role: "admin",
            is_active: true,
            is_blocked: false,
            created_by: userData.user.id,
          });
        if (profileInsertErr) {
          // Rollback: kalau gagal simpan profile, hapus lagi auth user-nya
          // biar gak ada akun "nyangkut" tanpa profile.
          await adminClient.auth.admin.deleteUser(created.user.id);
          return json({ error: profileInsertErr.message }, 400);
        }

        return json({ ok: true, userId: created.user.id });
      }

      case "block": {
        const { userId } = body;
        if (!userId) return json({ error: "userId wajib diisi" }, 400);

        // ban_duration panjang = efektifnya diblokir permanen sampai
        // di-unblock manual. Supabase gak punya opsi "selamanya" literal.
        const { error: banErr } = await adminClient.auth.admin.updateUserById(
          userId,
          { ban_duration: "876000h" },
        );
        if (banErr) return json({ error: banErr.message }, 400);

        await adminClient
          .from("profiles")
          .update({ is_blocked: true })
          .eq("id", userId);
        return json({ ok: true });
      }

      case "unblock": {
        const { userId } = body;
        if (!userId) return json({ error: "userId wajib diisi" }, 400);

        const { error: unbanErr } =
          await adminClient.auth.admin.updateUserById(userId, {
            ban_duration: "none",
          });
        if (unbanErr) return json({ error: unbanErr.message }, 400);

        await adminClient
          .from("profiles")
          .update({ is_blocked: false })
          .eq("id", userId);
        return json({ ok: true });
      }

      case "delete": {
        const { userId } = body;
        if (!userId) return json({ error: "userId wajib diisi" }, 400);

        const { error: delErr } =
          await adminClient.auth.admin.deleteUser(userId);
        if (delErr) return json({ error: delErr.message }, 400);

        await adminClient.from("profiles").delete().eq("id", userId);
        return json({ ok: true });
      }

      default:
        return json({ error: "Aksi tidak dikenal" }, 400);
    }
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});