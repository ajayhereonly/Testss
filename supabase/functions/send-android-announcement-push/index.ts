import { GoogleAuth } from "npm:google-auth-library@10.3.0";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-internal-notify-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json", "Cache-Control": "no-store" },
  });
}

function constantTimeEqual(a: string, b: string) {
  const x = new TextEncoder().encode(a);
  const y = new TextEncoder().encode(b);
  let diff = x.length ^ y.length;
  const n = Math.max(x.length, y.length);
  for (let i = 0; i < n; i++) diff |= (x[i] ?? 0) ^ (y[i] ?? 0);
  return diff === 0;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "POST required" }, 405);

  try {
    const url = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!url || !serviceRoleKey) return json({ error: "Server database configuration is missing." }, 500);

    const admin = createClient(url, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    const provided = req.headers.get("x-internal-notify-secret") ?? "";
    const { data: expected, error: secretError } = await admin.rpc("get_android_push_trigger_secret");
    if (secretError) throw secretError;
    if (typeof expected !== "string" || !constantTimeEqual(provided, expected)) {
      return json({ error: "Unauthorized notification trigger." }, 401);
    }

    let serviceAccountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
    if (!serviceAccountJson) {
      const { data, error } = await admin.rpc("get_firebase_service_account");
      if (error) throw error;
      serviceAccountJson = typeof data === "string" ? data : null;
    }
    if (!serviceAccountJson) return json({ error: "Firebase service account is missing from Vault." }, 503);

    const body = await req.json().catch(() => ({}));
    const announcementId = String(body.announcement_id ?? "").trim();
    if (!announcementId) return json({ error: "announcement_id is required." }, 400);

    const { data: announcement, error: announcementError } = await admin
      .from("academy_announcements")
      .select("id,title,body,status,target_batch_id,target_student_id")
      .eq("id", announcementId)
      .maybeSingle();
    if (announcementError) throw announcementError;
    if (!announcement || announcement.status !== "published") {
      return json({ error: "Published academy announcement was not found." }, 404);
    }

    const credentials = JSON.parse(serviceAccountJson);
    if (credentials.project_id !== "trishakti-app" || !credentials.client_email || !credentials.private_key) {
      return json({ error: "Firebase service account is invalid or belongs to another project." }, 400);
    }

    let studentIds: string[] = [];
    if (announcement.target_student_id) {
      studentIds = [String(announcement.target_student_id)];
    } else if (announcement.target_batch_id) {
      const { data: membership, error } = await admin
        .from("academy_batch_students")
        .select("student_id")
        .eq("batch_id", announcement.target_batch_id);
      if (error) throw error;
      studentIds = [...new Set((membership ?? []).map((row: { student_id: string }) => row.student_id))];
    } else {
      const { data: students, error } = await admin
        .from("Students")
        .select("user_id")
        .not("user_id", "is", null);
      if (error) throw error;
      studentIds = [...new Set((students ?? []).map((row: { user_id: string }) => row.user_id))];
    }

    if (studentIds.length === 0) {
      return json({ recipient_count: 0, device_count: 0, sent_count: 0, failed_count: 0,
        message: "No students match this announcement target." });
    }

    const { data: tokens, error: tokenError } = await admin
      .from("app_push_tokens")
      .select("user_id,fcm_token")
      .in("user_id", studentIds);
    if (tokenError) throw tokenError;
    const title = String(announcement.title).slice(0, 80);
    const notificationBody = String(announcement.body).trim().slice(0, 240);
    // Save in-app history for every targeted student, even without an FCM token.
    const recipients = studentIds;
    const historyRows = recipients.map((userId) => ({
      user_id: userId,
      title,
      body: notificationBody,
      data: { announcement_id: announcement.id, kind: "academy_announcement" },
    }));
    const { data: history, error: historyError } = await admin
      .from("app_notifications")
      .insert(historyRows)
      .select("id,user_id");
    if (historyError) throw historyError;
    const historyByUser = new Map((history ?? []).map((row: { id: string; user_id: string }) => [row.user_id, row.id]));

    if (!tokens || tokens.length === 0) {
      return json({
        recipient_count: recipients.length,
        device_count: 0,
        sent_count: 0,
        failed_count: 0,
        message: "In-app notifications were saved; no targeted Android devices have registered for push yet.",
      });
    }

    const googleAuth = new GoogleAuth({
      credentials,
      scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
    });
    const authClient = await googleAuth.getClient();
    const tokenResult = await authClient.getAccessToken();
    const accessToken = typeof tokenResult === "string" ? tokenResult : tokenResult?.token;
    if (!accessToken) throw new Error("Could not obtain Firebase OAuth access token.");

    const sendUrl = "https://fcm.googleapis.com/v1/projects/" + credentials.project_id + "/messages:send";
    let sent = 0;
    let failed = 0;

    for (const row of tokens as Array<{ user_id: string; fcm_token: string }>) {
      const notificationId = historyByUser.get(row.user_id);
      const response = await fetch(sendUrl, {
        method: "POST",
        headers: { Authorization: "Bearer " + accessToken, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            token: row.fcm_token,
            notification: { title, body: notificationBody },
            data: {
              announcement_id: String(announcement.id),
              notification_id: String(notificationId ?? ""),
              kind: "academy_announcement",
            },
            android: {
              priority: "HIGH",
              notification: { channel_id: "trishakti_updates", sound: "default" },
            },
          },
        }),
      });

      if (response.ok) {
        sent++;
      } else {
        failed++;
        const details = await response.json().catch(() => ({}));
        const errorCode = details?.error?.details?.[0]?.errorCode ?? details?.error?.status ?? "";
        if (response.status === 404 || errorCode === "UNREGISTERED") {
          await admin.from("app_push_tokens").delete()
            .eq("user_id", row.user_id).eq("fcm_token", row.fcm_token);
        }
      }
    }

    return json({
      recipient_count: recipients.length,
      device_count: tokens.length,
      sent_count: sent,
      failed_count: failed,
    });
  } catch (error) {
    console.error("send-android-announcement-push failed:", error);
    return json({ error: error instanceof Error ? error.message : "Announcement push failed." }, 500);
  }
});
