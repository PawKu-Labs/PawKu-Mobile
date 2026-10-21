// Edge Function: payment-webhook
// Dipanggil Midtrans saat status pembayaran berubah. Deploy dengan
// --no-verify-jwt karena Midtrans tidak mengirim JWT Supabase.
//
// Lapisan keamanan:
//  1) tanda tangan (signature_key) notifikasi diverifikasi
//  2) status dikonfirmasi ulang langsung ke Midtrans (Get Status API)
//  3) nominal dicocokkan dengan pesanan di database
//  4) aktivasi aman dipanggil berulang (idempotent)

import { createClient } from "npm:@supabase/supabase-js@2";

const SERVER_KEY = Deno.env.get("MIDTRANS_SERVER_KEY") ?? "";
const IS_PRODUCTION = Deno.env.get("MIDTRANS_IS_PRODUCTION") === "true";
const MIDTRANS_BASE = IS_PRODUCTION
  ? "https://api.midtrans.com"
  : "https://api.sandbox.midtrans.com";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

async function sha512Hex(input: string): Promise<string> {
  const buf = await crypto.subtle.digest(
    "SHA-512",
    new TextEncoder().encode(input),
  );
  return Array.from(new Uint8Array(buf))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function ok(msg: string, status = 200) {
  return new Response(JSON.stringify({ message: msg }), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return ok("ok");
  if (!SERVER_KEY) return ok("MIDTRANS_SERVER_KEY belum diatur", 500);

  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  let n: any;
  try {
    n = await req.json();
  } catch {
    return ok("Body tidak valid", 400);
  }

  const orderId = String(n.order_id ?? "");
  const statusCode = String(n.status_code ?? "");
  const grossAmount = String(n.gross_amount ?? "");
  const signature = String(n.signature_key ?? "");
  if (!orderId || !signature) return ok("Data tidak lengkap", 400);

  // 1) Verifikasi tanda tangan
  const expected = await sha512Hex(orderId + statusCode + grossAmount + SERVER_KEY);
  if (expected !== signature) {
    console.error("Signature tidak cocok untuk", orderId);
    return ok("Signature tidak valid", 401);
  }

  const admin = createClient(SUPABASE_URL, SERVICE_KEY);

  const { data: order } = await admin
    .from("premium_orders")
    .select("order_id,amount,status")
    .eq("order_id", orderId)
    .maybeSingle();

  // Notifikasi uji dari dashboard Midtrans memakai order_id acak.
  if (!order) return ok("Order tidak dikenal, diabaikan");

  // 2) Konfirmasi ulang status ke Midtrans
  const res = await fetch(`${MIDTRANS_BASE}/v2/${encodeURIComponent(orderId)}/status`, {
    headers: {
      Accept: "application/json",
      Authorization: "Basic " + btoa(SERVER_KEY + ":"),
    },
  });
  const st = await res.json();
  if (String(st.order_id) !== orderId) {
    console.error("Status API tidak cocok:", JSON.stringify(st));
    return ok("Gagal konfirmasi status", 502);
  }

  // 3) Cocokkan nominal
  if (Math.round(Number(st.gross_amount)) !== order.amount) {
    console.error("Nominal tidak cocok:", st.gross_amount, order.amount);
    return ok("Nominal tidak cocok", 400);
  }

  const ts = String(st.transaction_status ?? "");
  const fraud = String(st.fraud_status ?? "accept");

  if (ts === "settlement" || (ts === "capture" && fraud === "accept")) {
    // 4) Aktivasi premium (idempotent)
    const { error } = await admin.rpc("activate_premium_order", {
      p_order_id: orderId,
    });
    if (error) {
      console.error("Aktivasi gagal:", error.message);
      return ok("Aktivasi gagal", 500); // Midtrans akan mencoba lagi
    }
    return ok("Premium diaktifkan");
  }

  if (ts === "expire") {
    await admin
      .from("premium_orders")
      .update({ status: "expired", updated_at: new Date().toISOString() })
      .eq("order_id", orderId)
      .eq("status", "pending");
    return ok("Pesanan kedaluwarsa");
  }

  if (ts === "cancel" || ts === "deny" || ts === "failure") {
    await admin
      .from("premium_orders")
      .update({ status: "failed", updated_at: new Date().toISOString() })
      .eq("order_id", orderId)
      .eq("status", "pending");
    return ok("Pesanan gagal");
  }

  return ok("Status " + ts + " dicatat");
});