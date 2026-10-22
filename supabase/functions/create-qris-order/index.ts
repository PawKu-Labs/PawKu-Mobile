// Edge Function: create-qris-order
// Dipanggil app (user login) untuk membuat pembayaran QRIS di Midtrans.
// Harga SELALU dibaca dari database, bukan dari app.
//
// Secret yang dibutuhkan: MIDTRANS_SERVER_KEY
// Opsional: MIDTRANS_IS_PRODUCTION=true (default sandbox)

import { createClient } from "npm:@supabase/supabase-js@2";

const SERVER_KEY = Deno.env.get("MIDTRANS_SERVER_KEY") ?? "";
const IS_PRODUCTION = Deno.env.get("MIDTRANS_IS_PRODUCTION") === "true";
const MIDTRANS_BASE = IS_PRODUCTION
  ? "https://api.midtrans.com"
  : "https://api.sandbox.midtrans.com";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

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

// Midtrans mengirim waktu dalam WIB ("yyyy-MM-dd HH:mm:ss").
function parseMidtransTime(value?: string): string {
  if (value) {
    const d = new Date(value.replace(" ", "T") + "+07:00");
    if (!isNaN(d.getTime())) return d.toISOString();
  }
  return new Date(Date.now() + 15 * 60 * 1000).toISOString();
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") return json({ error: "Method tidak didukung" }, 405);
  if (!SERVER_KEY) {
    return json({ error: "MIDTRANS_SERVER_KEY belum diatur" }, 500);
  }

  // 1) Siapa yang memanggil
  const userClient = createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
  });
  const { data: userData, error: userErr } = await userClient.auth.getUser();
  if (userErr || !userData.user) return json({ error: "Belum login" }, 401);
  const user = userData.user;

  // 2) Input
  let body: { product?: string; plan_code?: string };
  try {
    body = await req.json();
  } catch {
    return json({ error: "Body tidak valid" }, 400);
  }
  const product = body.product ?? "";
  const planCode = body.plan_code ?? "";
  // Mitra menyusul setelah tabel paket Mitra dicek.
  if (product !== "owner") return json({ error: "Produk belum didukung" }, 400);
  if (!planCode) return json({ error: "plan_code wajib diisi" }, 400);

  const admin = createClient(SUPABASE_URL, SERVICE_KEY);

  // 3) Harga dari database
  const { data: plan, error: planErr } = await admin
    .from("owner_premium_plans")
    .select("code,name,price,duration_days")
    .eq("code", planCode)
    .eq("is_active", true)
    .maybeSingle();
  if (planErr || !plan) return json({ error: "Paket tidak ditemukan" }, 404);

  // 4) Pakai ulang pesanan yang masih menunggu pembayaran (hindari QR ganda)
  const { data: existing } = await admin
    .from("premium_orders")
    .select("order_id,plan_name,amount,qr_string,qr_url,expires_at")
    .eq("user_id", user.id)
    .eq("product", product)
    .eq("plan_code", plan.code)
    .eq("status", "pending")
    .gt("expires_at", new Date().toISOString())
    .order("created_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  if (existing) return json(existing);

  // 5) Buat pembayaran QRIS di Midtrans
  const orderId = `PAWKU-OWN-${Date.now()}-${crypto.randomUUID().slice(0, 6)}`;
  const res = await fetch(`${MIDTRANS_BASE}/v2/charge`, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Accept: "application/json",
      Authorization: "Basic " + btoa(SERVER_KEY + ":"),
    },
    body: JSON.stringify({
      payment_type: "qris",
      transaction_details: { order_id: orderId, gross_amount: plan.price },
      qris: { acquirer: "gopay" },
      item_details: [
        { id: plan.code, price: plan.price, quantity: 1, name: plan.name },
      ],
    }),
  });
  const mt = await res.json();
  if (String(mt.status_code) !== "201") {
    console.error("Midtrans charge gagal:", JSON.stringify(mt));
    return json({ error: mt.status_message ?? "Gagal membuat pembayaran" }, 502);
  }

  const qrUrl: string | null =
    (mt.actions ?? []).find((a: { name: string }) => a.name === "generate-qr-code")
      ?.url ?? null;

  // 6) Simpan pesanan
  const row = {
    order_id: orderId,
    user_id: user.id,
    product,
    plan_code: plan.code,
    plan_name: plan.name,
    duration_days: plan.duration_days,
    amount: plan.price,
    status: "pending",
    midtrans_transaction_id: mt.transaction_id ?? null,
    qr_string: mt.qr_string ?? null,
    qr_url: qrUrl,
    expires_at: parseMidtransTime(mt.expiry_time),
  };
  const { error: insErr } = await admin.from("premium_orders").insert(row);
  if (insErr) {
    console.error("Gagal simpan order:", insErr.message);
    return json({ error: "Gagal menyimpan pesanan" }, 500);
  }

  return json({
    order_id: row.order_id,
    plan_name: row.plan_name,
    amount: row.amount,
    qr_string: row.qr_string,
    qr_url: row.qr_url,
    expires_at: row.expires_at,
  });
});