import hashlib
import hmac
import json
import time
from datetime import timedelta
from unittest.mock import patch

from django.core.exceptions import ImproperlyConfigured, PermissionDenied
from django.test import TestCase, override_settings

from . import paystack
from .models import Circle, Event, Payment
from .service import Invalid, advance, verify_checkout
from .tests import acct, call, setup_bill, signed

SECRET = "whsec_" + "fixture"
NOTICE = "We pay the biller directly. We never send money to individuals."


@override_settings(
    DEV=True, PAYSTACK_TEST_KEY="sk_test_" + "fixture", PAYSTACK_WEBHOOK_SECRET=SECRET
)
class Sandbox(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.user = acct("owner")
        cls.other = acct("viewer")
        cls.bill = setup_bill(acct("privatehandle"), acct("mod", "moderator"))
        call(cls.user, "create", name="Friends", budget=5000)
        cls.circle = Circle.objects.get()

    def setUp(self):
        self.client = signed(self.user)
        self.quote = call(
            self.user,
            "quote",
            circle=self.circle.pk,
            bill=self.bill.pk,
            amount=1000,
            tip="yes",
        )
        self.form = {"token": self.quote["token"]}

    def reserve(self):
        return call(self.user, "checkout", **self.form)

    def success(self, p):
        return {
            "domain": "test",
            "currency": "NGN",
            "status": "success",
            "reference": paystack.reference(p),
            "amount": 122000,
        }

    def send(self, p, age=0, change=False):
        raw = json.dumps(
            {"event": "charge.success", "data": {"reference": paystack.reference(p)}}
        ).encode()
        stamp = str(int(time.time()) - age)
        sig = hmac.new(
            SECRET.encode(), stamp.encode() + b"." + raw, hashlib.sha512
        ).hexdigest()
        return self.client.post(
            "/webhooks/paystack/",
            data=raw + (b" " if change else b""),
            content_type="application/json",
            HTTP_PAYSTACK_SIGNATURE=f"t={stamp},v1=whk_fixture:{sig}",
        )

    @override_settings(PAYSTACK_TEST_KEY="")
    def test_off_by_default(self):
        self.assertEqual(
            self.client.post("/actions/checkout/", self.form).status_code, 403
        )
        self.assertEqual(self.client.post("/webhooks/paystack/").status_code, 404)
        self.assertFalse(Payment.objects.exists())

    def test_dev_only(self):
        with self.settings(DEV=False), self.assertRaises(ImproperlyConfigured):
            paystack.enabled()
        with (
            self.settings(PAYSTACK_TEST_KEY="wrong"),
            self.assertRaises(ImproperlyConfigured),
        ):
            paystack.enabled()

    @patch("core.paystack.request")
    def test_amount_privacy_and_signed_quote_replay(self, api):
        api.side_effect = lambda path, payload: {
            "reference": payload["reference"],
            "authorization_url": "https://checkout.paystack.com/fixture",
        }
        response = self.client.post(
            "/actions/checkout/", {**self.form, "amount": "1", "destination": "someone"}
        )
        self.assertContains(response, NOTICE)
        self.assertContains(response, "https://checkout.paystack.com/fixture")
        self.assertNotContains(response, "privatehandle")
        p = Payment.objects.get()
        api.assert_called_once_with(
            "/transaction/initialize",
            {
                "email": "ap-sandbox@example.com",
                "currency": "NGN",
                "amount": "122000",
                "reference": paystack.reference(p),
            },
        )
        self.assertIsNone(self.reserve())
        call(self.user, "sponsor", **self.form)
        with self.assertRaises(Invalid):
            call(
                self.user, "quote", circle=self.circle.pk, bill=self.bill.pk, amount=100
            )
        with self.assertRaises(PermissionDenied):
            call(self.other, "recheck", payment=p.pk)
        advance(p.pk, p.since + timedelta(seconds=30))
        self.assertEqual(Payment.objects.get().state, "Checkout")
        self.assertEqual(Circle.objects.get().available, 3780)

    @patch("core.paystack.request")
    def test_webhook_authentication_and_single_effect(self, api):
        p = self.reserve()
        api.return_value = self.success(p)
        self.assertEqual(self.send(p, age=320).status_code, 401)
        self.assertEqual(self.send(p, change=True).status_code, 401)
        api.assert_not_called()
        self.assertEqual(self.send(p).status_code, 200)
        self.assertEqual(self.send(p).status_code, 200)
        api.assert_called_once_with("/transaction/verify/" + paystack.reference(p))
        p.refresh_from_db()
        self.assertEqual(p.state, "Sent")
        self.assertEqual(Circle.objects.get().spent, 0)
        advance(p.pk, p.since + timedelta(seconds=8))
        self.assertEqual(Circle.objects.get().spent, 1220)
        self.assertEqual(
            Event.objects.filter(action__startswith="Paystack test verified").count(), 1
        )

    @patch("core.paystack.request")
    def test_inconsistent_verification_never_credits(self, api):
        p = self.reserve()
        for bad in [
            {"domain": "live"},
            {"currency": "USD"},
            {"amount": 1220},
            {"amount": 122000.0},
            {"status": "pending"},
            {"reference": "wrong"},
        ]:
            api.return_value = self.success(p) | bad
            self.assertFalse(verify_checkout(p))
        self.assertEqual(Payment.objects.get().state, "Checkout")
        api.return_value = self.success(p)
        self.client.post("/actions/recheck/", {"payment": p.pk})
        self.assertEqual(Payment.objects.get().state, "Sent")

    @patch("core.paystack.request")
    def test_expiry_releases_once_and_blocks_late_success(self, api):
        p = self.reserve()
        api.return_value = self.success(p)
        for _ in range(2):
            advance(p.pk, p.since + timedelta(minutes=15))
        self.assertFalse(verify_checkout(p))
        self.bill.refresh_from_db()
        self.assertEqual(self.bill.funded, 0)
        self.assertEqual(Circle.objects.get().available, 5000)
        self.assertEqual(Payment.objects.get().state, "Expired")

    @patch("core.paystack.request")
    def test_no_untrusted_checkout_link(self, api):
        p = self.reserve()
        for url in (
            "http://checkout.paystack.com/abc",
            "https://checkout.paystack.com.example.org/abc",
        ):
            api.return_value = {
                "reference": paystack.reference(p),
                "authorization_url": url,
            }
            with self.assertRaises(paystack.ProviderError):
                paystack.initialize(p)

    @patch("core.paystack.HTTPSConnection")
    def test_no_redirect_following_or_sensitive_error_text(self, conn):
        p = self.reserve()
        conn.return_value.getresponse.return_value.status = 302
        with self.assertRaises(paystack.ProviderError):
            paystack.initialize(p)
        conn.assert_called_once_with("api.paystack.co", timeout=6)
        conn.return_value.close.assert_called_once()
