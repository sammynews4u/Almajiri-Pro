"""Run separately with python manage.py test core.browser."""

import os
import secrets
from pathlib import Path
import pyotp
from playwright.sync_api import sync_playwright
from django.conf import settings
from django.contrib.staticfiles.testing import StaticLiveServerTestCase
from django.contrib.auth.hashers import make_password
from .models import Payment, Bill, Biller
from .tests import acct, call


class PilotBrowser(StaticLiveServerTestCase):
    def test_pilot(self):
        output = Path(os.environ.get("AP_SHOTS", "../checks"))
        output.mkdir(exist_ok=True)
        secret = secrets.token_urlsafe(24)
        hashed = make_password(secret)
        roles = ["user", "moderator", "admin", "super_admin"]
        accounts = [acct("pilot_" + r, r, password=hashed) for r in roles]
        requester = acct("anonymous_requester")
        call(
            requester,
            "post",
            biller=Biller.objects.get(name="MTN").pk,
            reference="PILOT99",
            amount=2500,
            reason="Urgent",
            hours=20,
        )
        with sync_playwright() as pw:
            browser = pw.chromium.launch(
                executable_path=os.environ.get("CHROME_EXECUTABLE", "/usr/bin/chromium")
            )
            try:
                errors = []
                for idx in [1, 0, 2, 3]:
                    user = accounts[idx]
                    page = browser.new_page(viewport={"width": 360, "height": 640})
                    page.set_default_timeout(8000)
                    page.on("pageerror", lambda err: errors.append(str(err)))
                    page.on(
                        "response",
                        lambda res: (
                            errors.append(res.url) if res.status >= 400 else None
                        ),
                    )
                    page.on(
                        "console",
                        lambda msg: (
                            errors.append(msg.text) if msg.type == "error" else None
                        ),
                    )
                    page.goto(self.live_server_url)
                    page.get_by_label("Account handle").fill(user.username)
                    page.get_by_label("Password").fill(secret)
                    totp = pyotp.TOTP(
                        settings.CIPHER.decrypt(user.factor.encode()).decode()
                    )
                    page.get_by_label("Authenticator code").fill(totp.now())
                    page.get_by_role("button", name="Sign in").click()
                    page.get_by_role(
                        "heading", name=user.get_role_display() + " dashboard"
                    ).wait_for()
                    self.assertNotIn("PILOT99", page.locator("main").inner_text())
                    if idx <= 1:
                        self.assertNotIn(
                            "anonymous_requester", page.locator("main").inner_text()
                        )
                    for theme, size in [("Light", "100%"), ("Dark", "130%")]:
                        page.locator("#settings").click()
                        page.locator("#palette").select_option(label=theme)
                        page.locator("#size").select_option(label=size)
                        page.locator("#settings").click()
                        page.evaluate("window.scrollTo(0,0)")
                        page.screenshot(
                            path=str(output / f"{user.role}-{theme}.png"),
                            full_page=True,
                        )
                        self.assertLessEqual(
                            page.evaluate("document.documentElement.scrollWidth"), 360
                        )
                        self.assertEqual(
                            page.evaluate(
                                """[...document.querySelectorAll('button,summary,a,select,input:not([type=hidden])')].map(e=>e.type=='checkbox'?e.parentElement:e).filter(e=>e.getBoundingClientRect().height>0 && (e.getBoundingClientRect().width<48||e.getBoundingClientRect().height<48)).map(e=>e.outerHTML.slice(0,120))"""
                            ),
                            [],
                        )
                    page.locator("#settings").click()
                    page.locator("#size").select_option(label="115%")
                    page.locator("#simple").check()
                    page.locator("#contrast").check()
                    for lang in ["pcm", "yo", "ha", "ig", "en"]:
                        page.locator("#language").select_option(value=lang)
                        self.assertEqual(
                            page.locator("html").get_attribute("lang"), lang + "-NG"
                        )
                        self.assertLessEqual(
                            page.evaluate("document.documentElement.scrollWidth"), 360
                        )
                    page.locator("#simple").uncheck()
                    page.locator("#contrast").uncheck()
                    page.locator("#settings").click()
                    if idx == 1:
                        page.get_by_role("button", name="Approve").click()
                    if idx == 0:
                        page.get_by_text("Create a circle", exact=True).click()
                        page.get_by_label("Circle name").fill("Lagos Friends")
                        page.get_by_label("Shared budget in naira").fill("5000")
                        page.get_by_role("button", name="Create circle").click()
                        page.get_by_label("Bill amount in naira").fill("1000")
                        page.get_by_role("button", name="Review sponsorship").click()
                        self.assertIn(
                            "We pay the biller directly. We never send money to individuals.",
                            page.locator("main").inner_text(),
                        )
                        page.screenshot(
                            path=str(output / "mock-quote.png"), full_page=True
                        )
                        page.get_by_role(
                            "button", name="Confirm mock payment of ₦1,020"
                        ).click()
                        page.get_by_text("₦3,980", exact=True).wait_for()
                    page.get_by_role("button", name="Sign out").click()
                    page.get_by_role("button", name="Sign in").wait_for()
                    self.assertFalse(errors, errors)
                    print(
                        user.role,
                        "MFA, light and dark, 360px width, 48px targets, sign-out passed",
                    )
                    page.close()
            finally:
                browser.close()
        self.assertEqual(Bill.objects.get().state, "Approved")
        self.assertEqual(Payment.objects.get().total, 1020)
