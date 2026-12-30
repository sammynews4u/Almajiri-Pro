"""Paystack test checkout. Never send bill, member or requester details."""

import hashlib
import hmac
import json
import re
import time
from http.client import HTTPException, HTTPSConnection

from django.conf import settings
from django.core.exceptions import ImproperlyConfigured


class ProviderError(Exception):
    pass


def enabled():
    key = settings.PAYSTACK_TEST_KEY
    if not key:
        return False
    if not settings.DEV or not re.fullmatch(r"sk_test_[a-zA-Z0-9]+", key):
        raise ImproperlyConfigured("Paystack requires a development-only test key.")
    return True


def request(path, payload=None):
    if not enabled():
        raise ProviderError
    conn = HTTPSConnection("api.paystack.co", timeout=6)
    try:
        conn.request(
            "POST" if payload else "GET",
            path,
            json.dumps(payload) if payload else None,
            {
                "Authorization": "Bearer " + settings.PAYSTACK_TEST_KEY,
                "Content-Type": "application/json",
            },
        )
        response = conn.getresponse()
        if response.status != 200:
            raise ProviderError
        raw = response.read(65537)
        if len(raw) > 65536:
            raise ProviderError
        body = json.loads(raw)
        if (
            not isinstance(body, dict)
            or body.get("status") is not True
            or not isinstance(body.get("data"), dict)
        ):
            raise ProviderError
        return body["data"]
    except (ValueError, OSError, HTTPException, RecursionError):
        raise ProviderError from None
    finally:
        conn.close()


def reference(payment):
    return "AP-" + payment.pk.hex


def initialize(payment):
    ref = reference(payment)
    data = request(
        "/transaction/initialize",
        {
            "amount": str(payment.total * 100),
            "currency": "NGN",
            "email": "ap-sandbox@example.com",
            "reference": ref,
        },
    )
    url = data.get("authorization_url")
    if (
        data.get("reference") != ref
        or not isinstance(url, str)
        or not re.fullmatch(r"https://checkout\.paystack\.com/[A-Za-z0-9_-]+", url)
    ):
        raise ProviderError
    return url


def verified(payment):
    ref = reference(payment)
    data = request("/transaction/verify/" + ref)
    return (
        data.get("reference") == ref
        and data.get("status") == "success"
        and data.get("domain") == "test"
        and data.get("currency") == "NGN"
        and type(data.get("amount")) is int
        and data["amount"] == payment.total * 100
    )


def signed(raw, header):
    """Require the timestamped Paystack-Signature format, including on retries."""
    secret = settings.PAYSTACK_WEBHOOK_SECRET
    if not secret.startswith("whsec_") or len(header) > 2048:
        return False
    parts = [item.strip() for item in header.split(",")]
    stamps = [part[2:] for part in parts if part.startswith("t=")]
    if (
        len(stamps) != 1
        or not re.fullmatch("[0-9]{10}", stamps[0])
        or abs(time.time() - int(stamps[0])) > 300
    ):
        return False
    expected = hmac.new(
        secret.encode(), stamps[0].encode() + b"." + raw, hashlib.sha512
    ).hexdigest()
    return any(
        hmac.compare_digest(match[1], expected)
        for part in parts
        if (match := re.fullmatch(r"v1=whk_[A-Za-z0-9_-]+:([0-9a-f]{128})", part))
    )
