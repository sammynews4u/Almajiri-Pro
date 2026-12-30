"""Exercise the development checkout without contacting Paystack."""

import os
from unittest.mock import patch

from django.conf import settings
from django.contrib.staticfiles.testing import StaticLiveServerTestCase
from django.test import override_settings
from playwright.sync_api import sync_playwright

from .models import Payment
from .tests import acct, call, setup_bill, signed


@override_settings(DEV=True, PAYSTACK_TEST_KEY="sk_test_" + "fixture")
class CheckoutBrowser(StaticLiveServerTestCase):
    @patch("core.paystack.request")
    def test_checkout(self, request):
        def mock_api(path, payload=None):
            if payload:
                return {
                    "reference": payload["reference"],
                    "authorization_url": "https://checkout.paystack.com/fixture",
                }
            return {
                "domain": "test",
                "reference": path.split("/")[-1],
                "amount": 102000,
                "currency": "NGN",
                "status": "success",
            }

        request.side_effect = mock_api
        owner = acct("owner")
        setup_bill(acct("anonymous_requester"), acct("moderator", "moderator"))
        call(owner, "create", name="Friends", budget=5000)
        session = signed(owner).cookies[settings.SESSION_COOKIE_NAME].value
        with sync_playwright() as pw:
            browser = pw.chromium.launch(
                executable_path=os.environ.get("CHROME_EXECUTABLE", "/usr/bin/chromium")
            )
            try:
                page = browser.new_page(viewport={"width": 360, "height": 640})
                page.set_default_timeout(6000)
                page.context.add_cookies(
                    [
                        {
                            "name": settings.SESSION_COOKIE_NAME,
                            "value": session,
                            "url": self.live_server_url,
                        }
                    ]
                )
                page.goto(self.live_server_url + "/user/")
                page.get_by_label("Bill amount in naira").fill("1000")
                page.get_by_role("button", name="Review sponsorship").click()
                page.get_by_role("button", name="Try Paystack test").click()
                page.get_by_role("heading", name="Paystack test checkout").wait_for()
                self.assertEqual(
                    page.get_by_text("Open Paystack", exact=False).get_attribute(
                        "href"
                    ),
                    "https://checkout.paystack.com/fixture",
                )
                for theme, size in [
                    ("Light", "100%"),
                    ("Dark", "115%"),
                    ("Dark", "130%"),
                ]:
                    page.locator("#settings").click()
                    page.locator("#palette").select_option(label=theme)
                    page.locator("#size").select_option(label=size)
                    page.locator("#settings").click()
                    self.assertLessEqual(
                        page.evaluate("document.documentElement.scrollWidth"), 360
                    )
                    self.assertTrue(
                        page.evaluate(
                            "Array.from(document.querySelectorAll('main a')).every(a=>a.offsetHeight>=48 && a.offsetWidth>=48)"
                        )
                    )
                    self.assertIn(
                        "We pay the biller directly. We never send money to individuals.",
                        page.locator("main").inner_text(),
                    )
                    self.assertNotIn(
                        "anonymous_requester", page.locator("main").inner_text()
                    )
                    page.screenshot(
                        path=f"../checks/checkout-{size[:-1]}.png", full_page=True
                    )
                page.get_by_text("View payment history").click()
                page.get_by_role("button", name="Check Paystack test").click()
                page.get_by_text("Test verified.", exact=False).wait_for()
                self.assertEqual(request.call_count, 2)
            finally:
                browser.close()
        self.assertEqual(Payment.objects.get().state, "Sent")
