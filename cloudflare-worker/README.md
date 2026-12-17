# Play Billing verification Worker

The Worker keeps Firebase Authentication as the app identity provider,
verifies each Play purchase token with Google Play Developer API, and checks
that the purchase's obfuscated account ID matches the signed-in Firebase UID.
It does not store user data or purchase tokens.

## Required account setup

1. In Google Cloud Console, select project `music-app-62ae8` and enable the
   Google Play Android Developer API.
2. Create a dedicated service account and a JSON key. Add the service
   account's email in Play Console under **Users and permissions**, scoped to
   this app, with permissions to view financial/order data and manage
   subscriptions.
3. Keep the downloaded JSON key private. Do not send it in chat or commit it to
   the repository. You need only its `client_email` and `private_key` values.
4. Open a terminal in this directory, sign in to Cloudflare, and deploy:
   ```powershell
   npx wrangler@latest login
   npx wrangler@latest deploy
   ```
   If prompted, enable a `workers.dev` subdomain. Wrangler prints the full
   Worker URL after deployment.
5. Add the two Google service account values as Worker secrets. Each command
   prompts for the value; do not put the value in the command itself:
   ```powershell
   npx wrangler@latest secret put GOOGLE_SERVICE_ACCOUNT_EMAIL
   npx wrangler@latest secret put GOOGLE_SERVICE_ACCOUNT_PRIVATE_KEY
   ```
   For the private key, enter the full `private_key` value from the downloaded
   JSON. Cloudflare stores the values as secrets; they are not app config.
6. From the repository root, build the release AAB with the actual Worker URL
   and `/verifyPlaySubscription` path:
   ```powershell
   flutter build appbundle --release --dart-define="PLAY_BILLING_WORKER_URL=https://<worker-host>/verifyPlaySubscription"
   ```

The URL is passed during the Flutter build; it is not inferred from the
Cloudflare account or stored in the repository.

This Worker must stay deployed under the name `oynmusic`. That hostname is
`https://oynmusic.ahmedoyan101.workers.dev`, and the Android app calls
`/verifyPlaySubscription` there. Deploying the Flutter web build, or any other
project, onto the same Worker name replaces the verifier and deletes its
secrets. Put the website on a different Worker name.

## Local checks

Run `npm test` from this directory. The tests use generated test keys and do
not require production credentials.
