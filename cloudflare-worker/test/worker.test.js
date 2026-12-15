import assert from 'node:assert/strict';
import { generateKeyPairSync, sign } from 'node:crypto';
import test from 'node:test';
import worker from '../src/index.js';
import { evaluatePlaySubscription } from '../src/subscription_state.js';

const now = Date.parse('2026-01-01T00:00:00.000Z');

test('active subscription grants access until expiry', () => {
  const result = evaluatePlaySubscription(
    {
      subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
      lineItems: [
        {
          productId: 'oynmusic_premium',
          expiryTime: '2026-02-01T00:00:00.000Z',
        },
      ],
    },
    'oynmusic_premium',
    now,
  );

  assert.equal(result.active, true);
  assert.equal(result.expiresAt, '2026-02-01T00:00:00.000Z');
});

test('canceled subscriptions remain active only until expiry', () => {
  const result = evaluatePlaySubscription(
    {
      subscriptionState: 'SUBSCRIPTION_STATE_CANCELED',
      lineItems: [
        {
          productId: 'oynmusic_premium',
          expiryTime: '2026-02-01T00:00:00.000Z',
        },
      ],
    },
    'oynmusic_premium',
    now,
  );

  assert.equal(result.active, true);
});

test('expired or mismatched subscriptions do not grant access', () => {
  const expired = evaluatePlaySubscription(
    {
      subscriptionState: 'SUBSCRIPTION_STATE_EXPIRED',
      lineItems: [
        {
          productId: 'oynmusic_premium',
          expiryTime: '2025-12-01T00:00:00.000Z',
        },
      ],
    },
    'oynmusic_premium',
    now,
  );
  const mismatched = evaluatePlaySubscription(
    {
      subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
      lineItems: [
        {
          productId: 'other_product',
          expiryTime: '2026-02-01T00:00:00.000Z',
        },
      ],
    },
    'oynmusic_premium',
    now,
  );

  assert.equal(expired.active, false);
  assert.equal(mismatched.active, false);
});

test('worker verifies Firebase identity before checking Play subscription', async () => {
  const { privateKey, publicKey } = generateKeyPairSync('rsa', {
    modulusLength: 2048,
  });
  const publicJwk = publicKey.export({ format: 'jwk' });
  publicJwk.kid = 'test-key-id';
  const nowSeconds = Math.floor(Date.now() / 1000);
  const encode = (value) =>
    Buffer.from(JSON.stringify(value)).toString('base64url');
  const createIdToken = (uid) => {
    const unsignedToken = [
      encode({ alg: 'RS256', kid: publicJwk.kid, typ: 'JWT' }),
      encode({
        aud: 'music-app-62ae8',
        auth_time: nowSeconds,
        exp: nowSeconds + 3600,
        iat: nowSeconds,
        iss: 'https://securetoken.google.com/music-app-62ae8',
        sub: uid,
      }),
    ].join('.');
    return `${unsignedToken}.${sign(
      'RSA-SHA256',
      Buffer.from(unsignedToken),
      privateKey,
    ).toString('base64url')}`;
  };
  const idToken = createIdToken('firebase-user-id');
  const { privateKey: serviceAccountKey } = generateKeyPairSync('rsa', {
    modulusLength: 2048,
  });
  const serviceAccountPem = serviceAccountKey
    .export({ type: 'pkcs8', format: 'pem' })
    .toString();
  const originalFetch = globalThis.fetch;
  const calls = [];
  globalThis.fetch = async (input, init = {}) => {
    const url = String(input);
    calls.push(url);
    if (url.includes('/service_accounts/v1/jwk/')) {
      return Response.json(
        { keys: [publicJwk] },
        { headers: { 'Cache-Control': 'max-age=3600' } },
      );
    }
    if (url === 'https://oauth2.googleapis.com/token') {
      return Response.json({ access_token: 'google-access-token', expires_in: 3600 });
    }
    if (url.includes('/subscriptionsv2/tokens/')) {
      assert.equal(
        new Headers(init.headers).get('Authorization'),
        'Bearer google-access-token',
      );
      return Response.json({
        externalAccountIdentifiers: {
          obfuscatedExternalAccountId: 'firebase-user-id',
        },
        subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
        lineItems: [
          {
            productId: 'oynmusic_premium',
            expiryTime: new Date(Date.now() + 60 * 60 * 1000).toISOString(),
          },
        ],
      });
    }
    throw new Error(`Unexpected fetch URL: ${url}`);
  };

  try {
    const response = await worker.fetch(
      new Request(
        'https://worker.example/verifyPlaySubscription',
        {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${idToken}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            productId: 'oynmusic_premium',
            purchaseToken: 'purchase-token-value-that-is-long-enough',
          }),
        },
      ),
      {
        GOOGLE_SERVICE_ACCOUNT_EMAIL: 'play-verifier@example.iam.gserviceaccount.com',
        GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY: serviceAccountPem,
      },
    );
    const result = await response.json();
    const otherAccountResponse = await worker.fetch(
      new Request(
        'https://worker.example/verifyPlaySubscription',
        {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${createIdToken('another-firebase-user')}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            productId: 'oynmusic_premium',
            purchaseToken: 'purchase-token-value-that-is-long-enough',
          }),
        },
      ),
      {
        GOOGLE_SERVICE_ACCOUNT_EMAIL: 'play-verifier@example.iam.gserviceaccount.com',
        GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY: serviceAccountPem,
      },
    );

    assert.equal(response.status, 200);
    assert.equal(result.active, true);
    assert.equal(result.subscriptionState, 'SUBSCRIPTION_STATE_ACTIVE');
    assert.equal(otherAccountResponse.status, 403);
    assert.equal(calls.length, 4);
  } finally {
    globalThis.fetch = originalFetch;
  }
});

test('worker rejects unauthenticated and malformed requests', async () => {
  const missingAuth = await worker.fetch(
    new Request('https://worker.example/verifyPlaySubscription', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        productId: 'oynmusic_premium',
        purchaseToken: 'purchase-token-value-that-is-long-enough',
      }),
    }),
    {},
  );
  const invalidProduct = await worker.fetch(
    new Request('https://worker.example/verifyPlaySubscription', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer invalid-token',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        productId: 'unexpected-product',
        purchaseToken: 'purchase-token-value-that-is-long-enough',
      }),
    }),
    {},
  );
  const invalidToken = await worker.fetch(
    new Request('https://worker.example/verifyPlaySubscription', {
      method: 'POST',
      headers: {
        Authorization: 'Bearer invalid-token',
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        productId: 'oynmusic_premium',
        purchaseToken: 'purchase-token-value-that-is-long-enough',
      }),
    }),
    {},
  );

  assert.equal(missingAuth.status, 401);
  assert.equal(invalidProduct.status, 400);
  assert.equal(invalidToken.status, 401);
});

test('worker acknowledges pending active subscriptions via Google Play API', async () => {
  const { privateKey, publicKey } = generateKeyPairSync('rsa', {
    modulusLength: 2048,
  });
  const publicJwk = publicKey.export({ format: 'jwk' });
  publicJwk.kid = 'ack-test-key-id';
  const nowSeconds = Math.floor(Date.now() / 1000);
  const encode = (value) =>
    Buffer.from(JSON.stringify(value)).toString('base64url');
  const unsignedToken = [
    encode({ alg: 'RS256', kid: publicJwk.kid, typ: 'JWT' }),
    encode({
      aud: 'music-app-62ae8',
      auth_time: nowSeconds,
      exp: nowSeconds + 3600,
      iat: nowSeconds,
      iss: 'https://securetoken.google.com/music-app-62ae8',
      sub: 'ack-firebase-user',
    }),
  ].join('.');
  const idToken = `${unsignedToken}.${sign(
    'RSA-SHA256',
    Buffer.from(unsignedToken),
    privateKey,
  ).toString('base64url')}`;
  const { privateKey: serviceAccountKey } = generateKeyPairSync('rsa', {
    modulusLength: 2048,
  });
  const serviceAccountPem = serviceAccountKey
    .export({ type: 'pkcs8', format: 'pem' })
    .toString();
  const originalFetch = globalThis.fetch;
  const acknowledgeCalls = [];
  globalThis.fetch = async (input, init = {}) => {
    const url = String(input);
    if (url.includes('/service_accounts/v1/jwk/')) {
      return Response.json(
        { keys: [publicJwk] },
        { headers: { 'Cache-Control': 'max-age=3600' } },
      );
    }
    if (url === 'https://oauth2.googleapis.com/token') {
      return Response.json({ access_token: 'google-access-token', expires_in: 3600 });
    }
    if (url.includes('/subscriptionsv2/tokens/')) {
      return Response.json({
        acknowledgementState: 'ACKNOWLEDGEMENT_STATE_PENDING',
        externalAccountIdentifiers: {
          obfuscatedExternalAccountId: 'ack-firebase-user',
        },
        subscriptionState: 'SUBSCRIPTION_STATE_ACTIVE',
        lineItems: [
          {
            productId: 'oynmusic_premium',
            expiryTime: new Date(Date.now() + 60 * 60 * 1000).toISOString(),
          },
        ],
      });
    }
    if (url.endsWith(':acknowledge')) {
      acknowledgeCalls.push({ url, method: init.method });
      return new Response(null, { status: 204 });
    }
    throw new Error(`Unexpected fetch URL: ${url}`);
  };

  try {
    const response = await worker.fetch(
      new Request('https://worker.example/verifyPlaySubscription', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${idToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          productId: 'oynmusic_premium',
          purchaseToken: 'pending-ack-purchase-token-123456',
        }),
      }),
      {
        GOOGLE_SERVICE_ACCOUNT_EMAIL: 'play-verifier@example.iam.gserviceaccount.com',
        GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY: serviceAccountPem,
      },
    );
    const result = await response.json();

    assert.equal(response.status, 200);
    assert.equal(result.active, true);
    assert.equal(acknowledgeCalls.length, 1);
    assert.equal(acknowledgeCalls[0].method, 'POST');
    assert.ok(
      acknowledgeCalls[0].url.includes(
        '/purchases/subscriptions/oynmusic_premium/tokens/pending-ack-purchase-token-123456:acknowledge',
      ),
    );
  } finally {
    globalThis.fetch = originalFetch;
  }
});
