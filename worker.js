
// Biniyog Uddokta - Cloudflare GitHub Auto Deploy

const PROJECT_ID = "biniyog-uddokta";
const COLLECTION = "legacy_members";
const DEFAULT_PIN = "1234";
const PBKDF2_ITERATIONS = 100000;
const PBKDF2_HASH = "SHA-256";
const PBKDF2_LENGTH = 256;

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization",
  "Content-Type": "application/json; charset=utf-8"
};

function response(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: corsHeaders
  });
}

function base64UrlEncode(value) {
  const bytes = typeof value === "string"
    ? new TextEncoder().encode(value)
    : value;

  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);

  return btoa(binary)
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");
}

function base64Encode(bytes) {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary);
}

function base64Decode(value) {
  const binary = atob(value);
  const bytes = new Uint8Array(binary.length);

  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }

  return bytes;
}

function normalizePhone(value) {
  let digits = String(value || "").replace(/\D/g, "");
  return digits.replace(/^0+/, "");
}

function getField(fields, names, fallback = "") {
  for (const name of names) {
    const field = fields?.[name];
    if (!field) continue;

    if (field.stringValue !== undefined) return field.stringValue;
    if (field.integerValue !== undefined) return String(field.integerValue);
    if (field.doubleValue !== undefined) return String(field.doubleValue);
    if (field.booleanValue !== undefined) return field.booleanValue;
  }

  return fallback;
}

function getMemberPhone(fields) {
  return getField(fields, [
    "phone", "Phone", "mobile", "Mobile",
    "phoneNumber", "PhoneNumber", "মোবাইল"
  ]);
}

function getMemberEmail(fields) {
  return String(getField(fields, [
    "email", "Email", "gmail", "Gmail"
  ])).trim().toLowerCase();
}

function getMemberName(fields) {
  return getField(fields, [
    "name", "Name", "memberName", "MemberName", "নাম"
  ], "ব্যবহারকারী");
}

function getMemberRole(fields) {
  return String(getField(fields, [
    "role", "Role", "userRole", "UserRole"
  ], "member")).trim().toLowerCase();
}

function isMemberActive(fields) {
  const status = String(getField(fields, [
    "status", "Status", "accountStatus", "AccountStatus"
  ], "active")).trim().toLowerCase();

  return ![
    "inactive", "disabled", "blocked",
    "suspended", "false", "0", "বন্ধ"
  ].includes(status);
}

function memberUid(fields) {
  const phone = normalizePhone(getMemberPhone(fields));
  return phone ? `somiti_${phone}` : "";
}

async function createServiceAccountToken(serviceAccount) {
  const now = Math.floor(Date.now() / 1000);

  const header = { alg: "RS256", typ: "JWT" };

  const payload = {
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/datastore",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600
  };

  const unsignedToken =
    `${base64UrlEncode(JSON.stringify(header))}.` +
    `${base64UrlEncode(JSON.stringify(payload))}`;

  const privateKeyPem = serviceAccount.private_key
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s/g, "");

  const privateKey = await crypto.subtle.importKey(
    "pkcs8",
    base64Decode(privateKeyPem),
    {
      name: "RSASSA-PKCS1-v1_5",
      hash: "SHA-256"
    },
    false,
    ["sign"]
  );

  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    privateKey,
    new TextEncoder().encode(unsignedToken)
  );

  const assertion =
    `${unsignedToken}.${base64UrlEncode(new Uint8Array(signature))}`;

  const tokenResponse = await fetch(
    "https://oauth2.googleapis.com/token",
    {
      method: "POST",
      headers: {
        "Content-Type": "application/x-www-form-urlencoded"
      },
      body: new URLSearchParams({
        grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
        assertion
      })
    }
  );

  const tokenData = await tokenResponse.json();

  if (!tokenResponse.ok || !tokenData.access_token) {
    throw new Error(
      tokenData.error_description || tokenData.error || "Google OAuth failed"
    );
  }

  return tokenData.access_token;
}

async function firestoreRequest(url, accessToken, options = {}) {
  const result = await fetch(url, {
    ...options,
    headers: {
      Authorization: `Bearer ${accessToken}`,
      "Content-Type": "application/json",
      ...(options.headers || {})
    }
  });

  const text = await result.text();
  let data = {};

  try {
    data = text ? JSON.parse(text) : {};
  } catch {
    throw new Error("Firestore returned invalid JSON");
  }

  if (!result.ok) {
    throw new Error(
      data.error?.message || `Firestore error: ${result.status}`
    );
  }

  return data;
}

async function listAllMembers(accessToken) {
  const documents = [];
  let pageToken = "";

  do {
    const url = new URL(
      `https://firestore.googleapis.com/v1/projects/${PROJECT_ID}` +
      `/databases/(default)/documents/${COLLECTION}`
    );

    url.searchParams.set("pageSize", "1000");

    if (pageToken) {
      url.searchParams.set("pageToken", pageToken);
    }

    const data = await firestoreRequest(url.toString(), accessToken);

    documents.push(...(data.documents || []));
    pageToken = data.nextPageToken || "";

    if (documents.length > 10000) {
      throw new Error("Member collection exceeds the supported scan limit.");
    }
  } while (pageToken);

  return documents;
}

async function findMember(identifier, accessToken) {
  const input = String(identifier || "").trim();
  const inputPhone = normalizePhone(input);
  const inputEmail = input.toLowerCase();

  const documents = await listAllMembers(accessToken);

  for (const document of documents) {
    const fields = document.fields || {};
    const phone = normalizePhone(getMemberPhone(fields));
    const email = getMemberEmail(fields);

    if (
      (inputPhone && phone && inputPhone === phone) ||
      (inputEmail.includes("@") && email && inputEmail === email)
    ) {
      return {
        document,
        fields,
        phone: getMemberPhone(fields),
        uid: memberUid(fields)
      };
    }
  }

  return null;
}

async function findMemberByUid(uid, accessToken) {
  const documents = await listAllMembers(accessToken);

  for (const document of documents) {
    const fields = document.fields || {};

    if (memberUid(fields) === uid) {
      return {
        document,
        fields,
        phone: getMemberPhone(fields),
        uid
      };
    }
  }

  return null;
}

async function updateMemberPin(member, pin, accessToken) {
  if (!/^\d{4,12}$/.test(String(pin))) {
    throw new Error("PIN অবশ্যই ৪ থেকে ১২ সংখ্যার হতে হবে।");
  }

  const salt = crypto.getRandomValues(new Uint8Array(16));

  const key = await crypto.subtle.importKey(
    "raw",
    new TextEncoder().encode(pin),
    "PBKDF2",
    false,
    ["deriveBits"]
  );

  const derivedBits = await crypto.subtle.deriveBits(
    {
      name: "PBKDF2",
      salt,
      iterations: PBKDF2_ITERATIONS,
      hash: PBKDF2_HASH
    },
    key,
    PBKDF2_LENGTH
  );

  const hash = base64Encode(new Uint8Array(derivedBits));

  const updateUrl = new URL(
    `https://firestore.googleapis.com/v1/${member.document.name}`
  );

  for (const field of ["PinSalt", "PinHash", "PinIterations"]) {
    updateUrl.searchParams.append("updateMask.fieldPaths", field);
  }

  await firestoreRequest(
    updateUrl.toString(),
    accessToken,
    {
      method: "PATCH",
      body: JSON.stringify({
        fields: {
          PinSalt: { stringValue: base64Encode(salt) },
          PinHash: { stringValue: hash },
          PinIterations: {
            integerValue: String(PBKDF2_ITERATIONS)
          }
        }
      })
    }
  );
}

async function verifyPin(member, pin) {
  const fields = member.fields;

  const storedHash = getField(fields, ["PinHash"]);
  const storedSalt = getField(fields, ["PinSalt"]);

  if (!storedHash || !storedSalt) {
    return {
      valid: pin === DEFAULT_PIN,
      firstLogin: pin === DEFAULT_PIN,
      error: "প্রথম লগইনের ডিফল্ট PIN হলো 1234।"
    };
  }

  const storedIterations = Number(
    getField(fields, ["PinIterations"], "0")
  );

  if (
    !Number.isInteger(storedIterations) ||
    storedIterations < 10000 ||
    storedIterations > 1000000
  ) {
    return {
      valid: false,
      error:
        "এই অ্যাকাউন্টের PIN যাচাই করা যাচ্ছে না। অ্যাডমিনের কাছে PIN Reset করতে বলুন।"
    };
  }

  try {
    const salt = base64Decode(storedSalt);

    const key = await crypto.subtle.importKey(
      "raw",
      new TextEncoder().encode(pin),
      "PBKDF2",
      false,
      ["deriveBits"]
    );

    const derivedBits = await crypto.subtle.deriveBits(
      {
        name: "PBKDF2",
        salt,
        iterations: storedIterations,
        hash: PBKDF2_HASH
      },
      key,
      PBKDF2_LENGTH
    );

    const calculatedHash = base64Encode(
      new Uint8Array(derivedBits)
    );

    return {
      valid: calculatedHash === storedHash,
      firstLogin: false
    };
  } catch {
    return {
      valid: false,
      error: "PIN যাচাই করা যায়নি।"
    };
  }
}

async function createFirebaseCustomToken(uid, member, serviceAccount) {
  const now = Math.floor(Date.now() / 1000);
  const fields = member.fields;

  const role = getMemberRole(fields);

  const header = { alg: "RS256", typ: "JWT" };

  const payload = {
    iss: serviceAccount.client_email,
    sub: serviceAccount.client_email,
    aud: "https://identitytoolkit.googleapis.com/google.identity.identitytoolkit.v1.IdentityToolkit",
    iat: now,
    exp: now + 3600,
    uid,
    phone: getMemberPhone(fields),
    name: getMemberName(fields),
    role,
    isAdmin: role === "admin"
  };

  const unsignedToken =
    `${base64UrlEncode(JSON.stringify(header))}.` +
    `${base64UrlEncode(JSON.stringify(payload))}`;

  const privateKeyPem = serviceAccount.private_key
    .replace(/-----BEGIN PRIVATE KEY-----/g, "")
    .replace(/-----END PRIVATE KEY-----/g, "")
    .replace(/\s/g, "");

  const privateKey = await crypto.subtle.importKey(
    "pkcs8",
    base64Decode(privateKeyPem),
    {
      name: "RSASSA-PKCS1-v1_5",
      hash: "SHA-256"
    },
    false,
    ["sign"]
  );

  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    privateKey,
    new TextEncoder().encode(unsignedToken)
  );

  return `${unsignedToken}.${base64UrlEncode(new Uint8Array(signature))}`;
}

async function verifyFirebaseIdToken(idToken, apiKey) {
  if (!idToken || !apiKey) {
    throw new Error("Firebase ID token or API key missing.");
  }

  const result = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${encodeURIComponent(apiKey)}`,
    {
      method: "POST",
      headers: {
        "Content-Type": "application/json"
      },
      body: JSON.stringify({ idToken })
    }
  );

  const data = await result.json();

  if (!result.ok || !data.users?.length) {
    throw new Error("Firebase session invalid. আবার লগইন করুন।");
  }

  return data.users[0].localId;
}

async function handleLogin(data, accessToken, serviceAccount) {
  const identifier = data.phone || data.username || data.email;
  const pin = String(data.pin || "");

  if (!identifier || !/^\d{4,12}$/.test(pin)) {
    return response({
      success: false,
      message: "মোবাইল/ইমেইল এবং সঠিক PIN দিন।"
    }, 400);
  }

  const member = await findMember(identifier, accessToken);

  if (!member) {
    return response({
      success: false,
      message: "ব্যবহারকারী খুঁজে পাওয়া যায়নি।"
    }, 401);
  }

  if (!isMemberActive(member.fields)) {
    return response({
      success: false,
      message: "এই অ্যাকাউন্টটি সক্রিয় নয়।"
    }, 403);
  }

  if (!member.uid) {
    return response({
      success: false,
      message: "ব্যবহারকারীর মোবাইল নম্বর পাওয়া যায়নি।"
    }, 400);
  }

  const verification = await verifyPin(member, pin);

  if (!verification.valid) {
    return response({
      success: false,
      message: verification.error || "PIN সঠিক নয়।"
    }, 401);
  }

  if (verification.firstLogin) {
    await updateMemberPin(member, DEFAULT_PIN, accessToken);
  }

  const customToken = await createFirebaseCustomToken(
    member.uid,
    member,
    serviceAccount
  );

  return response({
    success: true,
    token: customToken,
    customToken,
    uid: member.uid,
    phone: member.phone,
    name: getMemberName(member.fields),
    role: getMemberRole(member.fields),
    isAdmin: getMemberRole(member.fields) === "admin"
  });
}

async function handleUpdatePin(data, accessToken, env) {
  const idToken = data.idToken;
  const identifier = data.phone || data.username;
  const oldPin = String(data.oldPin || "");
  const newPin = String(data.newPin || "");

  if (!identifier || !oldPin || !newPin || !idToken) {
    return response({
      success: false,
      message: "পুরোনো PIN, নতুন PIN এবং লগইন তথ্য প্রয়োজন।"
    }, 400);
  }

  if (!/^\d{4,12}$/.test(oldPin)) {
    return response({
      success: false,
      message: "পুরোনো PIN সঠিকভাবে দিন।"
    }, 400);
  }

  if (!/^\d{4,12}$/.test(newPin)) {
    return response({
      success: false,
      message: "নতুন PIN ৪ থেকে ১২ সংখ্যার হতে হবে।"
    }, 400);
  }

  if (newPin === DEFAULT_PIN) {
    return response({
      success: false,
      message: "নতুন PIN হিসেবে 1234 ব্যবহার করা যাবে না।"
    }, 400);
  }

  if (newPin === oldPin) {
    return response({
      success: false,
      message: "নতুন PIN অবশ্যই পুরোনো PIN থেকে আলাদা হতে হবে।"
    }, 400);
  }

  const authenticatedUid = await verifyFirebaseIdToken(
    idToken,
    env.FIREBASE_WEB_API_KEY
  );

  const member = await findMember(identifier, accessToken);

  if (!member) {
    return response({
      success: false,
      message: "ব্যবহারকারী পাওয়া যায়নি।"
    }, 404);
  }

  if (!isMemberActive(member.fields)) {
    return response({
      success: false,
      message: "এই অ্যাকাউন্টটি সক্রিয় নয়।"
    }, 403);
  }

  if (authenticatedUid !== member.uid) {
    return response({
      success: false,
      message: "এই অ্যাকাউন্টের PIN পরিবর্তনের অনুমতি নেই।"
    }, 403);
  }

  // সার্ভারেই পুরোনো PIN যাচাই করা হবে।
  const oldPinVerification = await verifyPin(member, oldPin);

  if (!oldPinVerification.valid) {
    return response({
      success: false,
      message: oldPinVerification.error || "পুরোনো PIN সঠিক নয়।"
    }, 401);
  }

  // পুরোনো PIN সঠিক হলে নতুন PIN সংরক্ষণ।
  await updateMemberPin(member, newPin, accessToken);

  return response({
    success: true,
    message: "PIN সফলভাবে পরিবর্তন হয়েছে।"
  });
}

// অ্যাডমিন PIN Reset: সদস্যকে লগইন করতে হবে না।
async function handleAdminResetPin(data, accessToken, env) {
  const idToken = data.idToken;
  const targetIdentifier =
    data.targetPhone ||
    data.targetUsername ||
    data.target ||
    "";

  if (!idToken || !targetIdentifier) {
    return response({
      success: false,
      message: "অ্যাডমিন সেশন এবং সদস্যের মোবাইল নম্বর দিন।"
    }, 400);
  }

  const authenticatedUid = await verifyFirebaseIdToken(
    idToken,
    env.FIREBASE_WEB_API_KEY
  );

  const admin = await findMemberByUid(
    authenticatedUid,
    accessToken
  );

  if (!admin || !isMemberActive(admin.fields)) {
    return response({
      success: false,
      message: "অ্যাডমিন অ্যাকাউন্ট যাচাই করা যায়নি।"
    }, 403);
  }

  if (getMemberRole(admin.fields) !== "admin") {
    return response({
      success: false,
      message: "শুধু Admin PIN Reset করতে পারবেন।"
    }, 403);
  }

  const targetMember = await findMember(
    targetIdentifier,
    accessToken
  );

  if (!targetMember) {
    return response({
      success: false,
      message: "যে সদস্যের PIN Reset করতে চান তাকে পাওয়া যায়নি।"
    }, 404);
  }

  if (!isMemberActive(targetMember.fields)) {
    return response({
      success: false,
      message: "এই সদস্যের অ্যাকাউন্ট সক্রিয় নয়।"
    }, 403);
  }

  await updateMemberPin(
    targetMember,
    DEFAULT_PIN,
    accessToken
  );

  return response({
    success: true,
    message: "সদস্যের PIN সফলভাবে 1234-এ Reset হয়েছে।",
    phone: targetMember.phone,
    defaultPin: DEFAULT_PIN
  });
}

export default {
  async fetch(request, env) {
    if (request.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: corsHeaders
      });
    }

    if (request.method === "GET") {
      return response({
        status: "success",
        message: "Biniyog Uddokta Firebase Auth Worker is running."
      });
    }

    if (request.method !== "POST") {
      return response({
        success: false,
        message: "Method not allowed."
      }, 405);
    }

    try {
      if (!env.FIREBASE_SERVICE_ACCOUNT) {
        throw new Error("FIREBASE_SERVICE_ACCOUNT secret missing.");
      }

      const serviceAccount = JSON.parse(
        env.FIREBASE_SERVICE_ACCOUNT
      );

      if (
        serviceAccount.project_id !== PROJECT_ID ||
        !serviceAccount.private_key ||
        !serviceAccount.client_email
      ) {
        throw new Error("Firebase service account configuration invalid.");
      }

      const data = await request.json();

      const accessToken = await createServiceAccountToken(
        serviceAccount
      );

      const action = String(data.action || "login");

      if (action === "login") {
        return await handleLogin(
          data,
          accessToken,
          serviceAccount
        );
      }

      if (action === "updatePin") {
        return await handleUpdatePin(
          data,
          accessToken,
          env
        );
      }

      if (action === "adminResetPin") {
        return await handleAdminResetPin(
          data,
          accessToken,
          env
        );
      }

      return response({
        success: false,
        message: "Unknown action."
      }, 400);

    } catch (error) {
      return response({
        success: false,
        message: error.message || "Internal server error."
      }, 500);
    }
  }
};
