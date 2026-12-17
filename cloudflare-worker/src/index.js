import { evaluatePlaySubscription } from './subscription_state.js';

const PROJECT_ID = 'music-app-62ae8';
const PACKAGE_NAME = 'com.ahmed.oyn_music';
const PRODUCT_ID = 'oynmusic_premium';
const FIREBASE_ISSUER = `https://securetoken.google.com/${PROJECT_ID}`;
const FIREBASE_KEYS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';
const GOOGLE_TOKEN_URL = 'https://oauth2.googleapis.com/token';
const GOOGLE_PUBLISHER_SCOPE =
  'https://www.googleapis.com/auth/androidpublisher';
const GOOGLE_SUBSCRIPTIONS_URL =
  `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${PACKAGE_NAME}/purchases/subscriptionsv2/tokens/`;
const GOOGLE_SUBSCRIPTION_ACKNOWLEDGE_PREFIX =
  `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${PACKAGE_NAME}/purchases/subscriptions/${PRODUCT_ID}/tokens/`;
const MAX_BODY_BYTES = 8192;

class VerificationDependencyError extends Error {}

let firebaseKeys;
let firebaseKeysExpireAt = 0;
let firebaseCryptoKeys = new Map();
let googleAccessToken;
let googleAccessTokenExpireAt = 0;

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Authorization, Content-Type',
  'Access-Control-Max-Age': '86400',
};

function jsonResponse(body, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      ...corsHeaders,
      'Cache-Control': 'no-store',
      'Content-Type': 'application/json; charset=utf-8',
    },
  });
}

function decodeBase64Url(value) {
  const base64 = value.replace(/-/g, '+').replace(/_/g, '/');
  const padded = base64.padEnd(Math.ceil(base64.length / 4) * 4, '=');
  const binary = atob(padded);
  return Uint8Array.from(binary, (character) => character.charCodeAt(0));
}

function encodeBase64Url(value) {
  const bytes =
    value instanceof Uint8Array ? value : new TextEncoder().encode(value);
  let binary = '';
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, '').replace(/\+/g, '-').replace(/\//g, '_');
}

function decodeJsonSegment(segment) {
  return JSON.parse(new TextDecoder().decode(decodeBase64Url(segment)));
}

async function loadFirebaseKeys(forceRefresh = false) {
  if (!forceRefresh && firebaseKeys && Date.now() < firebaseKeysExpireAt) {
    return firebaseKeys;
  }

  let response;
  let data;
  try {
    response = await fetch(FIREBASE_KEYS_URL);
    if (!response.ok) {
      throw new Error(`HTTP ${response.status}`);
    }
    data = await response.json();
    if (!Array.isArray(data.keys)) {
      throw new Error('Invalid public key response.');
    }
  } catch {
    throw new VerificationDependencyError(
      'Firebase public keys are temporarily unavailable.',
    );
  }

  const maxAge = Number(
    response.headers
        .get('Cache-Control')
        ?.match(/max-age=(\d+)/i)?.[1] ?? 3600,
  );
  firebaseKeys = new Map(data.keys.map((key) => [key.kid, key]));
  firebaseCryptoKeys = new Map();
  firebaseKeysExpireAt = Date.now() + Math.max(60, maxAge) * 1000;
  return firebaseKeys;
}

async function verifyFirebaseIdToken(token) {
  const segments = token.split('.');
  if (segments.length !== 3) throw new Error('Malformed Firebase ID token.');

  const [encodedHeader, encodedPayload, encodedSignature] = segments;
  const header = decodeJsonSegment(encodedHeader);
  const claims = decodeJsonSegment(encodedPayload);
  if (header.alg !== 'RS256' || typeof header.kid !== 'string') {
    throw new Error('Unsupported Firebase ID token signature.');
  }

  const nowSeconds = Math.floor(Date.now() / 1000);
  if (
    claims.iss !== FIREBASE_ISSUER ||
    claims.aud !== PROJECT_ID ||
    typeof claims.sub !== 'string' ||
    claims.sub.length === 0 ||
    claims.sub.length > 128 ||
    typeof claims.exp !== 'number' ||
    claims.exp <= nowSeconds ||
    typeof claims.iat !== 'number' ||
    claims.iat > nowSeconds + 60 ||
    typeof claims.auth_time !== 'number' ||
    claims.auth_time > nowSeconds + 60 ||
    (typeof claims.nbf === 'number' && claims.nbf > nowSeconds)
  ) {
    throw new Error('Firebase ID token claims are invalid.');
  }

  let keys;
  try {
    keys = await loadFirebaseKeys();
    if (!keys.has(header.kid)) keys = await loadFirebaseKeys(true);
  } catch (error) {
    if (error instanceof VerificationDependencyError) throw error;
    throw new VerificationDependencyError(
      'Firebase public keys are temporarily unavailable.',
    );
  }
  let publicKey = firebaseCryptoKeys.get(header.kid);
  if (!publicKey) {
    const key = keys.get(header.kid);
    if (!key) throw new Error('Firebase ID token signing key was not found.');

    try {
      publicKey = await crypto.subtle.importKey(
        'jwk',
        key,
        { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
        false,
        ['verify'],
      );
    } catch {
      throw new VerificationDependencyError(
        'Firebase public keys are temporarily unavailable.',
      );
    }
    firebaseCryptoKeys.set(header.kid, publicKey);
  }
  const valid = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    publicKey,
    decodeBase64Url(encodedSignature),
    new TextEncoder().encode(`${encodedHeader}.${encodedPayload}`),
  );
  if (!valid) throw new Error('Firebase ID token signature is invalid.');
  return claims;
}

function decodePrivateKey(pem) {
  const contents = pem
    .replace(/\\n/g, '\n')
    .replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, '');
  return decodeBase64Url(contents.replace(/\+/g, '-').replace(/\//g, '_'));
}

async function createGoogleAccessToken(env) {
  if (
    googleAccessToken &&
    Date.now() < googleAccessTokenExpireAt &&
    env.GOOGLE_SERVICE_ACCOUNT_EMAIL === googleAccessTokenEmail
  ) {
    return googleAccessToken;
  }
  if (!env.GOOGLE_SERVICE_ACCOUNT_EMAIL || !env.GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY) {
    throw new Error('Google Play verification credentials are not configured.');
  }

  const nowSeconds = Math.floor(Date.now() / 1000);
  const header = encodeBase64Url(
    JSON.stringify({ alg: 'RS256', typ: 'JWT' }),
  );
  const claims = encodeBase64Url(
    JSON.stringify({
      iss: env.GOOGLE_SERVICE_ACCOUNT_EMAIL,
      scope: GOOGLE_PUBLISHER_SCOPE,
      aud: GOOGLE_TOKEN_URL,
      iat: nowSeconds,
      exp: nowSeconds + 3600,
    }),
  );
  const unsignedAssertion = `${header}.${claims}`;
  const privateKey = await crypto.subtle.importKey(
    'pkcs8',
    decodePrivateKey(env.GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    privateKey,
    new TextEncoder().encode(unsignedAssertion),
  );
  const assertion = `${unsignedAssertion}.${encodeBase64Url(
    new Uint8Array(signature),
  )}`;
  const response = await fetch(GOOGLE_TOKEN_URL, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  if (!response.ok) {
    throw new Error(`Google OAuth token request failed: ${response.status}`);
  }

  const tokenData = await response.json();
  if (
    typeof tokenData.access_token !== 'string' ||
    typeof tokenData.expires_in !== 'number'
  ) {
    throw new Error('Google OAuth token response is invalid.');
  }

  googleAccessToken = tokenData.access_token;
  googleAccessTokenEmail = env.GOOGLE_SERVICE_ACCOUNT_EMAIL;
  googleAccessTokenExpireAt =
    Date.now() + Math.max(60, tokenData.expires_in - 60) * 1000;
  return googleAccessToken;
}

let googleAccessTokenEmail;

async function acknowledgePlaySubscription(purchaseToken, accessToken) {
  try {
    const response = await fetch(
      `${GOOGLE_SUBSCRIPTION_ACKNOWLEDGE_PREFIX}${encodeURIComponent(purchaseToken)}:acknowledge`,
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({}),
      },
    );
    if (!response.ok) {
      console.warn(
        `Google Play subscription acknowledge failed: ${response.status}`,
      );
    }
  } catch (error) {
    console.warn('Google Play subscription acknowledge error:', error.message);
  }
}

async function verifyPlaySubscription(purchaseToken, firebaseUid, env) {
  const accessToken = await createGoogleAccessToken(env);
  const response = await fetch(
    `${GOOGLE_SUBSCRIPTIONS_URL}${encodeURIComponent(purchaseToken)}`,
    { headers: { Authorization: `Bearer ${accessToken}` } },
  );

  if (response.status === 400 || response.status === 404) {
    return {
      active: false,
      expiresAt: null,
      subscriptionState: 'INVALID_PURCHASE_TOKEN',
    };
  }
 if (!response.ok) {
  const errBody = await response.text();
  throw new Error(`Google Play subscription lookup failed: ${response.status} - ${errBody}`);
}
  const subscription = await response.json();
  const linkedUid =
    subscription.externalAccountIdentifiers?.obfuscatedExternalAccountId;
  if (linkedUid !== firebaseUid) {
    return null;
  }
  const evaluation = evaluatePlaySubscription(subscription, PRODUCT_ID);
  if (
    evaluation.active &&
    (subscription.acknowledgementState === 'ACKNOWLEDGEMENT_STATE_PENDING' ||
      subscription.acknowledgementState === 'ACKNOWLEDGEMENT_STATE_UNSPECIFIED')
  ) {
    await acknowledgePlaySubscription(purchaseToken, accessToken);
  }
  return evaluation;
}

async function handleRequest(request, env) {
  if (request.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (request.method !== 'POST') {
    return jsonResponse({ error: 'method-not-allowed' }, 405);
  }
  if (new URL(request.url).pathname !== '/verifyPlaySubscription') {
    return jsonResponse({ error: 'not-found' }, 404);
  }
  if (
    Number(request.headers.get('Content-Length') ?? 0) > MAX_BODY_BYTES ||
    !request.headers.get('Content-Type')?.toLowerCase().startsWith('application/json')
  ) {
    return jsonResponse({ error: 'invalid-request' }, 400);
  }

  const authorization = request.headers.get('Authorization') ?? '';
  const bearerMatch = authorization.match(/^Bearer\s+(\S+)$/i);
  if (!bearerMatch || bearerMatch[1].length > 8192) {
    return jsonResponse({ error: 'unauthenticated' }, 401);
  }

  let body;
  try {
    const rawBody = await request.text();
    if (new TextEncoder().encode(rawBody).length > MAX_BODY_BYTES) {
      return jsonResponse({ error: 'invalid-request' }, 413);
    }
    body = JSON.parse(rawBody);
  } catch {
    return jsonResponse({ error: 'invalid-request' }, 400);
  }
  if (
    body?.productId !== PRODUCT_ID ||
    typeof body.purchaseToken !== 'string' ||
    body.purchaseToken.trim().length < 20 ||
    body.purchaseToken.length > 4096
  ) {
    return jsonResponse({ error: 'invalid-subscription-data' }, 400);
  }

  let claims;
  try {
    claims = await verifyFirebaseIdToken(bearerMatch[1]);
  } catch (error) {
    if (error instanceof VerificationDependencyError) {
      console.error('Firebase authentication key lookup failed.');
      return jsonResponse({ error: 'verification-unavailable' }, 503);
    }
    console.warn('Firebase ID token rejected:', error.message);
    return jsonResponse({ error: 'unauthenticated' }, 401);
  }

  try {
    const result = await verifyPlaySubscription(
      body.purchaseToken,
      claims.sub,
      env,
    );
    if (result === null) {
      return jsonResponse({ error: 'account-mismatch' }, 403);
    }
    return jsonResponse(result);
  } catch (error) {
    console.error('Google Play subscription verification failed:', error.message);
    return jsonResponse({ error: 'verification-unavailable' }, 503);
  }
}

export default {
  fetch: handleRequest,
};
