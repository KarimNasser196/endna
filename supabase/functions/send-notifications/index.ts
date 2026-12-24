import "@supabase/functions-js/edge-runtime.d.ts";

type JsonObject = Record<string, unknown>;

type OutboxRow = {
  id: string;
  recipient_user_id: string | null;
  recipient_role: string | null;
  restaurant_id: string | null;
  order_id: string | null;
  event_type: string;
  title: string;
  body: string;
  data: JsonObject;
  attempts: number;
};

type DeviceRow = {
  id: string;
  user_id: string;
  fcm_token: string;
  platform: string;
  app_role: string;
};

type ServiceAccount = {
  project_id: string;
  client_email: string;
  private_key: string;
  token_uri?: string;
};

const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const cronSecret = Deno.env.get("NOTIFICATION_CRON_SECRET") ?? "";
const serviceAccountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON") ?? "";

let cachedAccessToken: { value: string; expiresAt: number } | null = null;

function jsonResponse(body: JsonObject, status = 200): Response {
  return Response.json(body, { status });
}

function requireEnvironment(): ServiceAccount {
  if (!supabaseUrl || !serviceRoleKey || !cronSecret || !serviceAccountJson) {
    throw new Error("Notification function secrets are not configured");
  }
  const parsed = JSON.parse(serviceAccountJson) as ServiceAccount;
  if (!parsed.project_id || !parsed.client_email || !parsed.private_key) {
    throw new Error("Firebase service account secret is invalid");
  }
  return parsed;
}

async function supabaseRequest<T>(
  path: string,
  init: RequestInit = {},
): Promise<T> {
  const response = await fetch(`${supabaseUrl}/rest/v1/${path}`, {
    ...init,
    headers: {
      apikey: serviceRoleKey,
      Authorization: `Bearer ${serviceRoleKey}`,
      "Content-Type": "application/json",
      Prefer: "return=representation",
      ...(init.headers ?? {}),
    },
  });
  const text = await response.text();
  if (!response.ok) {
    throw new Error(`Supabase request failed (${response.status}): ${text}`);
  }
  return (text ? JSON.parse(text) : null) as T;
}

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary)
    .replaceAll("+", "-")
    .replaceAll("/", "_")
    .replaceAll("=", "");
}

function base64UrlJson(value: JsonObject): string {
  return base64Url(new TextEncoder().encode(JSON.stringify(value)));
}

function pemToArrayBuffer(pem: string): ArrayBuffer {
  const base64 = pem
    .replace("-----BEGIN PRIVATE KEY-----", "")
    .replace("-----END PRIVATE KEY-----", "")
    .replace(/\s/g, "");
  const binary = atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let index = 0; index < binary.length; index++) {
    bytes[index] = binary.charCodeAt(index);
  }
  return bytes.buffer;
}

async function getFirebaseAccessToken(
  serviceAccount: ServiceAccount,
): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedAccessToken && cachedAccessToken.expiresAt > now + 60) {
    return cachedAccessToken.value;
  }

  const tokenUri = serviceAccount.token_uri ??
    "https://oauth2.googleapis.com/token";
  const header = base64UrlJson({ alg: "RS256", typ: "JWT" });
  const claim = base64UrlJson({
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: tokenUri,
    iat: now,
    exp: now + 3600,
  });
  const unsignedToken = `${header}.${claim}`;

  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemToArrayBuffer(serviceAccount.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    new TextEncoder().encode(unsignedToken),
  );
  const assertion = `${unsignedToken}.${base64Url(new Uint8Array(signature))}`;

  const response = await fetch(tokenUri, {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const payload = await response.json() as JsonObject;
  if (!response.ok || typeof payload.access_token !== "string") {
    throw new Error(`Firebase OAuth failed (${response.status})`);
  }

  const expiresIn = typeof payload.expires_in === "number"
    ? payload.expires_in
    : 3600;
  cachedAccessToken = {
    value: payload.access_token,
    expiresAt: now + expiresIn,
  };
  return payload.access_token;
}

async function resolveDevices(row: OutboxRow): Promise<DeviceRow[]> {
  let userIds: string[] = [];

  if (row.recipient_user_id) {
    userIds = [row.recipient_user_id];
  } else if (row.recipient_role) {
    const profiles = await supabaseRequest<Array<{ id: string }>>(
      `profiles?select=id&role=eq.${encodeURIComponent(row.recipient_role)}&is_active=eq.true`,
    );
    userIds = profiles.map((profile) => profile.id);
  }

  if (userIds.length === 0) return [];

  const encodedIds = userIds.map(encodeURIComponent).join(",");
  return await supabaseRequest<DeviceRow[]>(
    `user_devices?select=id,user_id,fcm_token,platform,app_role&user_id=in.(${encodedIds})&is_active=eq.true`,
  );
}

function stringData(row: OutboxRow): Record<string, string> {
  const data: Record<string, string> = {
    event_type: row.event_type,
    notification_id: row.id,
  };
  if (row.order_id) data.order_id = row.order_id;
  if (row.restaurant_id) data.restaurant_id = row.restaurant_id;

  for (const [key, value] of Object.entries(row.data ?? {})) {
    if (value !== null && value !== undefined) data[key] = String(value);
  }
  return data;
}

async function sendToDevice(
  serviceAccount: ServiceAccount,
  accessToken: string,
  row: OutboxRow,
  device: DeviceRow,
): Promise<{ ok: boolean; invalidToken: boolean; error?: string }> {
  const response = await fetch(
    `https://fcm.googleapis.com/v1/projects/${serviceAccount.project_id}/messages:send`,
    {
      method: "POST",
      headers: {
        Authorization: `Bearer ${accessToken}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: {
          token: device.fcm_token,
          notification: { title: row.title, body: row.body },
          data: stringData(row),
          android: {
            priority: "HIGH",
            ttl: "3600s",
            notification: {
              channel_id: "endna_orders",
              sound: "default",
              default_vibrate_timings: true,
              visibility: "PUBLIC",
            },
          },
          apns: {
            headers: { "apns-priority": "10" },
            payload: {
              aps: { sound: "default", badge: 1 },
            },
          },
        },
      }),
    },
  );

  if (response.ok) return { ok: true, invalidToken: false };

  const text = await response.text();
  const invalidToken = response.status === 404 ||
    text.includes("UNREGISTERED") ||
    text.includes("registration-token-not-registered") ||
    text.includes("not a valid FCM registration token");
  return {
    ok: false,
    invalidToken,
    error: `FCM ${response.status}: ${text.slice(0, 500)}`,
  };
}

async function completeRow(
  row: OutboxRow,
  status: "sent" | "skipped" | "failed",
  error: string | null = null,
): Promise<void> {
  await supabaseRequest("rpc/complete_notification_outbox", {
    method: "POST",
    body: JSON.stringify({
      p_id: row.id,
      p_status: status,
      p_error: error,
    }),
  });
}

async function processOutbox(): Promise<JsonObject> {
  const serviceAccount = requireEnvironment();
  const rows = await supabaseRequest<OutboxRow[]>(
    "rpc/claim_notification_outbox",
    {
      method: "POST",
      body: JSON.stringify({ p_limit: 50 }),
    },
  );

  if (rows.length === 0) {
    return { claimed: 0, sent: 0, skipped: 0, failed: 0 };
  }

  const accessToken = await getFirebaseAccessToken(serviceAccount);
  let sent = 0;
  let skipped = 0;
  let failed = 0;

  for (const row of rows) {
    try {
      const devices = await resolveDevices(row);
      if (devices.length === 0) {
        await completeRow(row, "skipped", "No active FCM device");
        skipped++;
        continue;
      }

      let delivered = 0;
      const errors: string[] = [];

      for (const device of devices) {
        const result = await sendToDevice(
          serviceAccount,
          accessToken,
          row,
          device,
        );
        if (result.ok) {
          delivered++;
        } else {
          if (result.error) errors.push(result.error);
          if (result.invalidToken) {
            await supabaseRequest(
              `user_devices?id=eq.${encodeURIComponent(device.id)}`,
              {
                method: "PATCH",
                body: JSON.stringify({ is_active: false }),
              },
            );
          }
        }
      }

      if (delivered > 0) {
        await completeRow(row, "sent", errors.join("\n") || null);
        sent++;
      } else {
        await completeRow(
          row,
          "failed",
          errors.join("\n") || "FCM delivery failed",
        );
        failed++;
      }
    } catch (error) {
      await completeRow(
        row,
        "failed",
        error instanceof Error ? error.message : String(error),
      );
      failed++;
    }
  }

  return { claimed: rows.length, sent, skipped, failed };
}

Deno.serve(async (request) => {
  if (request.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  try {
    requireEnvironment();
  } catch (error) {
    return jsonResponse(
      { error: error instanceof Error ? error.message : String(error) },
      500,
    );
  }

  const suppliedSecret = request.headers.get("x-endna-cron-secret") ?? "";
  const authorization = request.headers.get("authorization") ?? "";
  const authorized = suppliedSecret === cronSecret ||
    authorization === `Bearer ${serviceRoleKey}`;
  if (!authorized) return jsonResponse({ error: "Unauthorized" }, 401);

  try {
    return jsonResponse(await processOutbox());
  } catch (error) {
    console.error("send-notifications failed", error);
    return jsonResponse(
      { error: error instanceof Error ? error.message : String(error) },
      500,
    );
  }
});
