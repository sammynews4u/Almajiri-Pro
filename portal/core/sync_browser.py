"""One real Chromium session and the Dart client share a disposable test DB."""

import json, os, secrets, subprocess, time
from pathlib import Path
from datetime import timedelta
from django.contrib.staticfiles.testing import StaticLiveServerTestCase
from django.contrib.auth.hashers import make_password
from django.conf import settings
import pyotp
from playwright.sync_api import sync_playwright
from .tests import acct, setup_bill
from .models import Payment
from .service import advance


class SyncBrowser(StaticLiveServerTestCase):
    host = "127.0.0.1"

    def test_sync(self):
        password = secrets.token_urlsafe(24)
        hashed = make_password(password)
        owner = acct("owner", password=hashed)
        member = acct("sponsor", password=hashed)
        bill = setup_bill(acct("hidden_requester"), acct("reviewer", "moderator"))

        def code(user):
            if time.time() % 30 > 28:
                time.sleep(2)
            return pyotp.TOTP(
                settings.CIPHER.decrypt(user.factor.encode()).decode()
            ).now()

        proc = subprocess.Popen(
            ["dart", "tool/check_sync.dart", self.live_server_url],
            cwd=settings.ROOT.parent / "almajiripro",
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            text=True,
        )

        def send(op, **fields):
            proc.stdin.write(json.dumps(dict(op=op, **fields)) + "\n")
            proc.stdin.flush()
            row = proc.stdout.readline()
            self.assertTrue(row, "Dart client stopped")
            self.assertNotIn("hidden_requester", row)
            self.assertNotIn("ABC4321", row)
            return json.loads(row)

        try:
            data = send(
                "login", username=member.username, password=password, code=code(member)
            )
            self.assertEqual(data["circles"], [])
            self.assertEqual(data["feed"][0]["id"], str(bill.pk))
            with sync_playwright() as pw:
                browser = pw.chromium.launch_persistent_context(
                    "",
                    viewport={"width": 360, "height": 640},
                    executable_path=os.environ["CHROME_EXECUTABLE"],
                )
                page = browser.pages[0]
                page.set_default_timeout(7000)
                page.goto(self.live_server_url)
                page.evaluate("navigator.serviceWorker.ready")
                cdp = page.context.new_cdp_session(page)
                cdp.send("Page.enable")
                self.assertFalse(cdp.send("Page.getAppManifest")["errors"])
                self.assertFalse(
                    cdp.send("Page.getInstallabilityErrors")["installabilityErrors"]
                )
                page.get_by_label("Account handle").fill(owner.username)
                page.get_by_label("Password").fill(password)
                page.get_by_label("Authenticator code").fill(code(owner))
                page.get_by_role("button", name="Sign in").click()
                page.get_by_text("Create a circle", exact=True).click()
                page.get_by_label("Circle name").fill("Team Pilot")
                page.get_by_label("Shared budget in naira").fill("5000")
                page.get_by_role("button", name="Create circle").click()

                def members():
                    page.get_by_text("Members and budget", exact=True).click()

                def press(label):
                    page.get_by_role("button", name=label, exact=True).click()

                members()
                page.get_by_label("Member handle").fill("sponsor")
                press("Add member with view access")
                self.assertFalse(send("state")["circles"][0]["canSpend"])
                members()
                press("Allow spending")
                members()
                page.get_by_label("Budget in naira", exact=True).fill("7500")
                press("Change budget")
                circle = send("state")["circles"][0]
                self.assertTrue(circle["canSpend"])
                self.assertEqual(circle["budget"], 7500)
                print("PASS web to Dart: membership, grant, updated budget ₦7,500")
                quote = send(
                    "quote", circle=circle["id"], bill=str(bill.pk), amount="1000"
                )["quote"]
                self.assertEqual(quote["total"], 1020)
                for _ in range(2):
                    self.assertEqual(send("sponsor")["circles"][0]["available"], 6480)
                page.reload()
                page.get_by_text("₦6,480", exact=True).wait_for()
                self.assertEqual(page.locator(".receipt").count(), 1)
                self.assertNotIn("hidden_requester", page.locator("body").inner_text())
                self.assertNotIn("ABC4321", page.locator("body").inner_text())
                print(
                    "PASS Dart to web: replayed quote, one reservation, ₦6,480 remaining"
                )
                page.screenshot(
                    path=str(
                        Path(os.environ.get("AP_SHOTS", "../checks")) / "sync.png"
                    ),
                    full_page=True,
                )
                self.assertEqual(page.evaluate("caches.keys()"), [])
                page.context.set_offline(True)
                page.reload()
                page.get_by_text(
                    "AlmajiriPro needs a connection.", exact=False
                ).wait_for()
                browser.close()
            p = Payment.objects.get()
            advance(p.pk, p.since + timedelta(seconds=9))
            self.assertEqual(send("state")["circles"][0]["confirmed"], 1020)
            self.assertTrue(send("logout")["signedOut"])
            print(
                "PASS PWA installability, offline privacy, server confirmation and logout"
            )
        finally:
            proc.stdin.close()
            proc.wait(timeout=15)
            proc.stdout.close()
