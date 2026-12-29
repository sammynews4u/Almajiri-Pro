# AlmajiriPro web app (PWA): deploy guide

Coming soon. This is a mock demo. Use made-up details and a throwaway password. Test the folder on localhost or a private HTTPS host.
PWAs only install and work offline over HTTPS (localhost also works for testing).

## Private demo only

Keep this client on a separate origin from the Django portal. Its simulator includes local passwords and a mock admin interface. Do not upload it to the portal origin or use it with real personal data. Use one browser tab per demo. The portal is the only release candidate with server enforcement.

Under Profile → Sponsor Circles create a shared cap. Add member@almajiripro.ng and grant spending permission. Choose a bill and select the circle at checkout. The simulated receipt appears in the circle. Default demo accounts use Demo1234.

## Files
- circle_core.js contains the compiled Dart budget ledger. Rebuild it from the Flutter archive.
- circles.js and circles.css provide the accessible dialog and checkout integration.
- _headers sets response headers for Netlify-compatible hosts. Verify configuration on other hosts.
- index.html: the app (landing page, sign in, register, feed, payments, admin, all mock data)
- manifest.webmanifest: name, icons, colours, standalone display
- sw.js: service worker. Caches the app shell for offline use. Bump VERSION in sw.js on every deploy.
- icons/: 192, 512 and maskable 512 PNG icons

## Free hosting (pick one)
- **Netlify Drop:** go to app.netlify.com/drop and drag this folder in. You get an https link in under a minute.
- **Vercel:** `npx vercel` inside this folder, accept the defaults.
- **GitHub Pages:** push the folder to a repo, then Settings > Pages > deploy from the main branch.

Use a custom domain (for example almajiripro.ng) once you have one. Keep the same https address
so users' installed copies and saved data stay connected.

## Test that it is a real PWA
1. Open the https link in Chrome on Android. Use the menu, then "Install app", or accept the banner.
2. In Chrome desktop, open DevTools > Application > Manifest and check for no errors. Service Workers should show "activated and running".
3. Turn on airplane mode, then reload. The app should still open (the shell is cached).
4. On iPhone (Safari), tap Share, then "Add to Home Screen". iOS shows the install hint automatically.

## Notes
- All data is mock and stored in the browser (localStorage). Clearing site data resets the demo.
- Payments, KYC, SMS, WhatsApp and USSD are simulated. Complete the integrations and seek legal review of the payment model, licensing and data protection before taking real money.
- Do not cache payment or biller APIs (the service worker already skips cross-origin requests).
