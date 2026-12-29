from datetime import timedelta
from concurrent.futures import ThreadPoolExecutor
from threading import Barrier
import pyotp
from django.conf import settings
from django.contrib.auth.hashers import make_password
from django.core.exceptions import PermissionDenied
from django.db import connection, connections
from django.test import TestCase, TransactionTestCase, Client
from .models import Account, Attempt, Event, Bill, Biller, Circle, Payment
from .service import execute, advance, Invalid, feed


def acct(name, role="user", **kw):
    return Account.objects.create(
        username=name,
        role=role,
        factor=settings.CIPHER.encrypt(pyotp.random_base32().encode()).decode(),
        **kw,
    )


def call(user, command, **data):
    return execute(user.pk, user.epoch, command, data)


def signed(user):
    client = Client()
    client.force_login(user)
    session = client.session
    session["epoch"] = user.epoch
    session.save()
    return client


def setup_bill(requester, moderator):
    call(
        requester,
        "post",
        biller=Biller.objects.get(name="MTN").pk,
        amount=3000,
        hours=54,
        reason="Normal",
        reference="ABC4321",
    )
    b = Bill.objects.get()
    call(moderator, "review", bill=b.pk, decision="Approved")
    b.refresh_from_db()
    return b


class Dashboards(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.owner = acct("owner")
        cls.requester = acct("privatehandle")
        cls.root = acct("operator", "super_admin")
        cls.admin = acct("admin", "admin")
        cls.mod = acct("reviewer", "moderator")
        cls.member = acct("viewer")
        cls.b = setup_bill(cls.requester, cls.mod)
        call(cls.owner, "create", name="Lagos", budget=5000)
        cls.c = Circle.objects.get()

    def quote(self, **kw):
        return call(
            self.owner, "quote", bill=self.b.pk, circle=self.c.pk, amount=1000, **kw
        )["token"]

    def test_role_pages_are_distinct_and_private(self):
        for u in [self.root, self.admin, self.mod, self.owner]:
            client = signed(u)
            for role, _ in Account.roles:
                resp = client.get("/" + role.replace("_", "-") + "/")
                self.assertEqual(resp.status_code, 200 if u.role == role else 403)
                if role == u.role:
                    self.assertContains(resp, u.get_role_display() + " dashboard")
                    self.assertContains(
                        resp,
                        "We pay the biller directly. We never send money to individuals.",
                    )
                    self.assertIn("no-store", resp["Cache-Control"])
                    self.assertNotIn("unsafe-inline", resp["Content-Security-Policy"])
        self.assertRedirects(Client().get("/admin/"), "/")

    def test_csrf_post_required(self):
        client = Client(enforce_csrf_checks=True)
        self.assertEqual(client.post("/", {}).status_code, 403)
        self.assertEqual(client.get("/actions/create/").status_code, 405)
        self.assertEqual(client.get("/logout/").status_code, 405)

    def test_role_change_revokes_existing_session(self):
        client = signed(self.mod)
        call(self.root, "role", account=self.mod.id, role="admin")
        self.assertRedirects(client.get("/moderator/"), "/")
        with self.assertRaises(PermissionDenied):
            call(self.mod, "biller", biller=1, enabled="no")
        self.assertTrue(Event.objects.filter(action="Assigned admin").exists())

    def test_no_upward_role_or_account_changes(self):
        for u in [self.owner, self.mod, self.admin]:
            self.assertEqual(
                signed(u)
                .post("/actions/role/", {"role": "admin", "account": self.member.pk})
                .status_code,
                403,
            )
        with self.assertRaises(Invalid):
            call(self.root, "role", account=self.member.pk, role="super_admin")
        with self.assertRaises(PermissionDenied):
            call(self.admin, "suspend", account=self.mod.pk, active="no")
        with self.assertRaises(PermissionDenied):
            call(self.root, "suspend", account=self.root.pk, active="no")
        with self.assertRaises(Invalid):
            call(self.root, "role", account=self.owner.pk, role="admin")

    def test_suspension_and_reactivation(self):
        client = signed(self.member)
        call(self.admin, "suspend", account=self.member.pk, active="no")
        self.assertRedirects(client.get("/user/"), "/")
        call(self.admin, "suspend", account=self.member.pk, active="yes")
        self.assertRedirects(client.get("/user/"), "/")

    def test_hidden_reference_and_requester(self):
        client = signed(self.owner)
        for response in [
            client.get("/user/"),
            client.post(
                "/actions/quote/",
                {"bill": self.b.pk, "circle": self.c.pk, "amount": 1000},
            ),
        ]:
            self.assertContains(response, "MTN")
            for secret in [
                self.requester.username,
                "ABC4321",
                self.b.reference_encrypted,
                self.b.reference_hash,
            ]:
                self.assertNotContains(response, secret)
        self.assertNotIn("ABC4321", self.b.reference_encrypted)
        self.assertNotContains(signed(self.member).get("/user/"), "Lagos</h3>")
        self.assertNotIn(self.b, feed(self.requester))

    def test_moderation_and_trust(self):
        self.b.state = "Pending"
        self.b.trust = 59
        self.b.save()
        self.assertNotIn(self.b, feed(self.owner))
        with self.assertRaises(Invalid):
            call(self.mod, "review", bill=self.b.pk, decision="Approved")
        call(self.mod, "review", bill=self.b.pk, decision="Rejected")
        with self.assertRaises(Invalid):
            call(self.mod, "review", bill=self.b.pk, decision="Approved")

    def test_tier_duplicate_active_and_emergency_limits(self):
        def post(ref, h, amt=500):
            call(
                self.requester,
                "post",
                biller=Biller.objects.get(name="Eko Electricity (EKEDC)").pk,
                amount=amt,
                reason="Normal",
                hours=h,
                reference=ref,
            )

        with self.assertRaises(Invalid):
            post("ABC4321", 98)
        with self.assertRaises(Invalid):
            post("FAKE101", 120, 20001)
        post("FAKE100", 48)
        with self.assertRaises(Invalid):
            post("FAKE104", 20)
        post("FAKE103", 200)
        with self.assertRaises(Invalid):
            post("FAKE105", 200)
        self.assertEqual(Bill.objects.count(), 3)

    def test_biller_pause_invalidates_quote(self):
        token = self.quote()
        call(self.admin, "biller", biller=self.b.biller_id, enabled="no")
        with self.assertRaises(Invalid):
            call(self.owner, "sponsor", token=token)
        self.assertNotIn(self.b, feed(self.owner))
        self.assertFalse(Payment.objects.exists())

    def test_only_granted_members_can_spend(self):
        def change(op):
            call(self.owner, "member", handle="viewer", circle=self.c.id, op=op)

        def quote():
            return call(
                self.member, "quote", circle=self.c.pk, bill=self.b.id, amount=1000
            )["token"]

        change("add")
        with self.assertRaises(PermissionDenied):
            quote()
        change("allow")
        token = quote()
        change("block")
        with self.assertRaises(PermissionDenied):
            call(self.member, "sponsor", token=token)
        with self.assertRaises(PermissionDenied):
            call(self.member, "budget", circle=self.c.id, budget=9999)
        change("remove")
        self.assertNotContains(signed(self.member).get("/user/"), "Lagos</h3>")

    def test_double_submit_confirm_and_fee(self):
        token = self.quote(tip="yes")
        with self.assertRaises(PermissionDenied):
            call(self.member, "sponsor", token=token)
        with self.assertRaises(Invalid):
            call(self.owner, "sponsor", token=token + "x")
        for _ in range(2):
            call(self.owner, "sponsor", token=token, amount=1)
        p = Payment.objects.get()
        self.assertEqual(p.total, 1220)
        with self.assertRaises(Invalid):
            call(self.owner, "budget", circle=self.c.id, budget=1219)
        for age in [3, 8, 100]:
            advance(p.id, p.since + timedelta(seconds=age))
        call(self.owner, "sponsor", token=token)
        self.c.refresh_from_db()
        self.b.refresh_from_db()
        self.assertEqual(
            (self.c.reserved, self.c.spent, self.c.available, self.b.funded),
            (0, 1220, 3780, 1000),
        )

    def test_timeout_refund_releases_once(self):
        call(self.owner, "sponsor", token=self.quote(timeout="yes"))
        p = Payment.objects.get()
        advance(p.id, p.since + timedelta(seconds=21))
        self.assertContains(signed(self.admin).get("/admin/"), "Request refund")
        with self.assertRaises(PermissionDenied):
            call(self.member, "resolve", payment=p.id, choice="refund")
        call(self.admin, "resolve", payment=p.id, choice="refund")
        with self.assertRaises(Invalid):
            call(self.owner, "resolve", payment=p.id, choice="refund")
        for _ in range(2):
            advance(p.id, p.since + timedelta(seconds=30))
        self.c.refresh_from_db()
        self.b.refresh_from_db()
        self.assertEqual(
            (self.c.refunded, self.c.available, self.b.funded), (1020, 5000, 0)
        )


class SignIn(TestCase):
    def test_password_factor_and_replay(self):
        import secrets

        password = secrets.token_urlsafe(24)
        u = acct("enrolled", password=make_password(password))
        self.assertTrue(u.password.startswith("argon2"))
        factor = pyotp.TOTP(settings.CIPHER.decrypt(u.factor.encode()).decode())
        form = dict(username=u.username, password=password, code="")
        self.assertEqual(Client().post("/", form).status_code, 200)
        form["code"] = factor.now()
        self.assertRedirects(Client().post("/", form), "/user/")
        self.assertEqual(Client().post("/", form).status_code, 200)

    def test_rate_limit_is_shared_in_database(self):
        from .access import admit

        for _ in range(8):
            self.assertTrue(admit("login", "alias", 8, 300))
        self.assertFalse(admit("login", "alias", 8, 300))
        self.assertNotIn("alias", Attempt.objects.get().key)


class ConcurrentSpend(TransactionTestCase):
    def test_two_members_share_one_budget_under_load(self):
        if connection.vendor != "postgresql":
            self.skipTest("Requires PostgreSQL row locks")
        m = acct("mod", "moderator")
        owner, other = acct("owner"), acct("other")
        Biller.objects.get_or_create(
            name="MTN", defaults={"category": "Data", "limit": 20000}
        )
        b = setup_bill(acct("requester"), m)
        b2 = Bill.objects.get(pk=b.pk)
        b2.id = None
        b2.reference_hash = "another"
        b2.save()
        call(owner, "create", name="Together", budget=1020)
        c = Circle.objects.get()
        for op in ("add", "allow"):
            call(owner, "member", circle=c.pk, op=op, handle=other.username)
        barrier = Barrier(2)

        def spend(user, bill):
            try:
                token = call(user, "quote", bill=bill.pk, circle=c.pk, amount=1000)[
                    "token"
                ]
                barrier.wait(timeout=10)
                call(user, "sponsor", token=token)
                return True
            except Invalid:
                return False
            finally:
                connections.close_all()

        with ThreadPoolExecutor(2) as pool:
            outcomes = list(pool.map(spend, [owner, other], [b, b2]))
        c.refresh_from_db()
        self.assertEqual(
            (sum(outcomes), c.available, Payment.objects.count()), (1, 0, 1)
        )
