"""Test the runtime grants on the isolated local PostgreSQL database. Run as its test owner."""

import os
import django

os.environ.setdefault("DJANGO_SETTINGS_MODULE", "core.settings")
django.setup()
from django.db import connection, transaction
from django.conf import settings
from pathlib import Path
from core.tests import acct, call, setup_bill
from core.models import Circle, Payment
from core.service import advance
from datetime import timedelta

if not settings.DEV or not os.environ.get("PGHOST", "").startswith("/tmp/"):
    raise RuntimeError("Only run against an isolated local development instance.")
with transaction.atomic():
    with connection.cursor() as cur:
        cur.execute("CREATE ROLE ap_runtime NOLOGIN")
        cur.execute("GRANT USAGE ON SCHEMA public TO ap_runtime")
        grants = (
            Path("deploy/grants.sql")
            .read_text()
            .strip()
            .removeprefix("BEGIN;")
            .removesuffix("COMMIT;")
        )
        cur.execute(grants)
        cur.execute("SET LOCAL ROLE ap_runtime")
        cur.execute(
            "SELECT has_table_privilege('core_event','UPDATE'),has_table_privilege('core_event','DELETE'),has_table_privilege('core_event','INSERT'),has_schema_privilege('public','CREATE')"
        )
        assert cur.fetchone() == (False, False, True, False)
        user = acct("participant")
        b = setup_bill(acct("client"), acct("checker", "moderator"))
        call(user, "create", name="Friends", budget=5000)
        circle = Circle.objects.get(owner=user)
        quote = call(user, "quote", circle=circle.id, bill=b.id, amount=1000)
        call(user, "sponsor", token=quote["token"])
        payment = Payment.objects.get(circle=circle)
        advance(payment.pk, payment.since + timedelta(seconds=10))
        circle.refresh_from_db()
        assert circle.available == 3980 and circle.spent == 1020
    transaction.set_rollback(True)
print(
    "PASS: runtime role can post, approve, sponsor and confirm. Audit UPDATE, DELETE and schema CREATE unavailable. Rolled back."
)
