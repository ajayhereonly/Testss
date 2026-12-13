import { GoogleAuth } from "npm:google-auth-library@10.3.0";
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    if (!supabaseUrl || !serviceRoleKey) {
      return json({ error: "Supabase server configuration is missing." }, 500);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { autoRefreshToken: false, persistSession: false },
    });

    let serviceAccountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON");
    if (!serviceAccountJson) {
      const { data: vaultSecret, error: vaultError } = await admin.rpc("get_firebase_service_account");
      if (vaultError) throw vaultError;
      serviceAccountJson = typeof vaultSecret === "string" ? vaultSecret : null;
    }
    if (!serviceAccountJson) {
      return json({
        error: "Firebase service account is not saved yet. Store it in Supabase Vault as trishakti_fcm_service_account.",
        sent_count: 0,
      }, 503);
    }

    const authHeader = req.headers.get("Authorization") ?? "";
    const jwt = authHeader.startsWith("Bearer ") ? authHeader.slice(7) : "";
    if (!jwt) return json({ error: "Authentication required." }, 401);
    const { data: userResult, error: userError } = await admin.auth.getUser(jwt);
    const user = userResult?.user;
    if (userError || !user) return json({ error: "Invalid session." }, 401);

    const role = user.app_metadata?.role ?? user.app_metadata?.app_role;
    if (role !== "teacher") return json({ error: "Teacher access is required." }, 403);

    const body = await req.json().catch(() => ({}));
    const testId = String(body.test_id ?? "").trim();
    if (!testId) return json({ error: "test_id is required." }, 400);

    const { data: test, error: testError } = await admin
      .from("academy_tests")
      .select("id,title,description,status")
      .eq("id", testId)
      .maybeSingle();
    if (testError) throw testError;
    if (!test || test.status !== "published") {
      return json({ error: "Published test was not found." }, 404);
    }

    const credentials = JSON.parse(serviceAccountJson);
    if (credentials.project_id !== "trishakti-app" ||
        !credentials.client_email || !credentials.private_key) {
      return json({ error: "Firebase service account JSON is invalid or belongs to a different project." }, 400);
    }

    const { data: students, error: studentsError } = await admin
      .from("Students")
      .select("user_id")
      .not("user_id", "is", null);
    if (studentsError) throw studentsError;
    const studentIds = [...new Set((students ?? []).map((row: { user_id: string }) => row.user_id))];
    if (studentIds.length === 0) {
      return json({ recipient_count: 0, sent_count: 0, failed_count: 0, message: "No student accounts are registered." });
    }

    const { data: tokens, error: tokenError } = await admin
      .from("app_push_tokens")
      .select("user_id,fcm_token")
      .in("user_id", studentIds);
    if (tokenError) throw tokenError;
    if (!tokens || tokens.length === 0) {
      return json({ recipient_count: studentIds.length, sent_count: 0, failed_count: 0, message: "No Android devices have registered for notifications yet." });
    }

    const title = "New test available";
    const notificationBody = String(test.title) + " is now published. Tap to start the test.";
    const uniqueRecipients = [...new Set(tokens.map((row: { user_id: string }) => row.user_id))];
    const historyRows = uniqueRecipients.map((userId) => ({
      user_id: userId,
      title,
      body: notificationBody,
      data: { test_id: test.id, kind: "published_test" },
    }));
    const { data: history, error: historyError } = await admin
      .from("app_notifications")
      .insert(historyRows)
      .select("id,user_id");
    if (historyError) throw historyError;
    const historyByUser = new Map((history ?? []).map((row: { id: string; user_id: string }) => [row.user_id, row.id]));

    const googleAuth = new GoogleAuth({
      credentials,
      scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
    });
    const authClient = await googleAuth.getClient();
    const accessResult = await authClient.getAccessToken();
    const accessToken = typeof accessResult === "string" ? accessResult : accessResult?.token;
    if (!accessToken) throw new Error("Could not obtain Firebase OAuth access token.");

    let sent = 0;
    let failed = 0;
    const sendUrl = "https://fcm.googleapis.com/v1/projects/" + credentials.project_id + "/messages:send";

    for (const row of tokens as Array<{ user_id: string; fcm_token: string }>) {
      const notificationId = historyByUser.get(row.user_id);
      const response = await fetch(sendUrl, {
        method: "POST",
        headers: {
          Authorization: "Bearer " + accessToken,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: row.fcm_token,
            notification: { title, body: notificationBody },
            data: {
              test_id: String(test.id),
              notification_id: String(notificationId ?? ""),
              kind: "published_test",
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
      recipient_count: uniqueRecipients.length,
      device_count: tokens.length,
      sent_count: sent,
      failed_count: failed,
    });
  } catch (error) {
    console.error("send-android-push failed:", error);
    return json({ error: error instanceof Error ? error.message : "Notification delivery failed." }, 500);
  }
});
