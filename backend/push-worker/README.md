# Push Worker (Cloudflare)

Sends ResumeCraft AI push notifications without the paid Firebase plan. The app calls it after
sending a chat message or changing an application status:

```
POST https://<your-worker>.workers.dev/notify
Authorization: Bearer <Firebase ID token of the signed-in user>
{"type": "chat", "conversationId": "<jobId>_<seekerId>"}
{"type": "status", "applicationId": "<id>"}
```

The Worker

1. verifies the Firebase ID token (Google's public keys, audience and issuer = the project),
2. reads the conversation or application with Firestore REST and checks that the caller is a
   participant of the chat, or the employer of the job,
3. reads the other person's device tokens from `users/{uid}.fcmTokens`,
4. sends with the FCM HTTP v1 API, and removes tokens FCM reports as unregistered.

If the app is built without `PUSH_WORKER_URL`, it never calls the Worker; chat and statuses work
the same, only without push.

## Tests

```
npm install
npm test          # vitest: Google keys, OAuth, Firestore and FCM are mocked
npm run typecheck
```

## Deploy

1. Firebase console > Project settings > Service accounts > Generate new private key. Keep the
   JSON file **outside the repository**.
2. `npx wrangler login`
3. `npx wrangler secret put GOOGLE_SERVICE_ACCOUNT` and paste the whole JSON (it is stored only as
   a Worker secret), then delete the downloaded file.
4. `npm run deploy` and note the URL, for example `https://resumecraft-push.<you>.workers.dev`.
5. Run the app with `--dart-define=PUSH_WORKER_URL=https://resumecraft-push.<you>.workers.dev`.

`FIREBASE_PROJECT_ID` is set in `wrangler.toml` (`resumecraft-ai-d3239`).

## Test without the Worker

Firebase console > Messaging > New campaign > Notifications > "Send test message", paste the
device token (shown in the app's debug log, or read from `users/{uid}.fcmTokens`). This works with
no Worker at all.
