"""Server-owned rules. Nothing in this module collects or disburses money."""

import re
from datetime import timedelta
from uuid import UUID, uuid4

from django.conf import settings
from django.core import signing
from django.core.exceptions import PermissionDenied
from django.db import transaction
from django.db.models import F, Q
from django.shortcuts import get_object_or_404
from django.utils import timezone

from . import paystack
from .access import audit, check_access, digest
from .models import HELD, Account, Bill, Biller, Circle, Member, Payment


class Invalid(Exception):
    pass


USER = ("user",)
ADMIN = ("admin", "super_admin")
REVIEW = ADMIN + ("moderator",)
POLICY = {
    "post": USER,
    "create": USER,
    "member": USER,
    "budget": USER,
    "quote": USER,
    "sponsor": USER,
    "checkout": USER,
    "recheck": USER,
    "resolve": USER + ADMIN,
    "review": REVIEW,
    "suspend": ADMIN,
    "biller": ADMIN,
    "role": ("super_admin",),
}
REASONS = ["Normal", "Urgent", "Disconnection", "Eviction", "Exam deadline"]
LIMITS = {1: 20000, 2: 100000, 3: 500000}
THRESHOLD = 60


def require(ok, message):
    if not ok:
        raise Invalid(message)


def identifier(value):
    try:
        return UUID(str(value))
    except ValueError:
        raise Invalid("Choose a valid record.")


def number(value, low=100, high=999999999):
    require(
        re.fullmatch(r"[0-9]{1,9}", str(value)) and low <= int(value) <= high,
        "Check the amount or selection.",
    )
    return int(value)


def locked(model, pk):
    return get_object_or_404(model.objects.select_for_update(), pk=pk)


def my_circles(user):
    return Circle.objects.filter(Q(owner=user) | Q(members__account=user)).distinct()


def allowed(user, circle):
    return circle.owner.is_active and (
        circle.owner_id == user.pk
        or Member.objects.filter(circle=circle, account=user, spend=True).exists()
    )


def priority(b):
    return (["Emergency", "Vouched", "Urgent", "Normal"].index(b.priority), b.due)


def feed(user):
    return sorted(
        Bill.objects.select_related("biller")
        .filter(
            state="Approved",
            biller__enabled=True,
            requester__is_active=True,
            trust__gte=THRESHOLD,
            funded__lt=F("amount"),
        )
        .exclude(requester=user),
        key=priority,
    )


def submit(user, data):
    dest = locked(Biller, number(data.get("biller"), 1))
    require(dest.enabled, "This biller is unavailable.")
    amount = number(data.get("amount"), 100, min(dest.limit, LIMITS[user.tier]))
    ref = data.get("reference", "").strip().upper()
    require(
        re.fullmatch(r"[A-Z0-9-]{6,16}", ref) and len(set(ref)) > 1,
        "Use a made-up reference of 6 to 16 letters or numbers.",
    )
    key = digest("bill-ref", ref)
    require(
        not Bill.objects.filter(reference_hash=key).exists(), "Reference unavailable."
    )
    reason = data.get("reason")
    require(reason in REASONS, "Select a bill priority.")
    due = timezone.now() + timedelta(hours=number(data.get("hours"), 1, 8760))
    # No free-text story or upload in the pilot. Every bill needs independent review.
    b = Bill(
        requester=user,
        biller=dest,
        amount=amount,
        reference_hash=key,
        reference_encrypted=settings.CIPHER.encrypt(ref.encode()).decode(),
        due=due,
        reason=reason,
        trust=92 + (user.tier - 1) * 4,
    )
    active = (
        Bill.objects.filter(requester=user, state__in=["Pending", "Approved"])
        .filter(Q(funded__lt=F("amount")) | Q(payment__state__in=HELD))
        .select_related("biller")
        .distinct()
    )
    require(len(active) < 3, "Three bills are already active.")
    require(
        b.priority != "Emergency" or all(x.priority != "Emergency" for x in active),
        "Only one active emergency bill is allowed.",
    )
    b.save()
    audit(user, "Submitted bill", b.pk)


def circle_edit(user, action, data):
    if action == "create":
        name = data.get("name", "").strip()
        require(
            2 <= len(name) <= 48
            and not my_circles(user).filter(name__iexact=name).exists(),
            "Choose a unique circle name with 2 to 48 characters.",
        )
        c = Circle.objects.create(
            owner=user, name=name, budget=number(data.get("budget"), 102)
        )
    else:
        c = locked(Circle, identifier(data.get("circle")))
        if c.owner_id != user.pk:
            raise PermissionDenied
        if action == "budget":
            c.budget = number(data.get("budget"), 102)
            require(c.available >= 0, "Cover all confirmed and reserved costs first.")
            c.save()
        else:
            target = (
                Account.objects.filter(
                    username=data.get("handle", "").strip().lower(), role="user"
                )
                .exclude(pk=user.pk)
                .first()
            )
            require(target, "Use a different enrolled user handle.")
            member = Member.objects.filter(circle=c, account=target).first()
            op = data.get("op")
            if op == "add":
                require(
                    target.is_active
                    and not member
                    and not my_circles(target).filter(name__iexact=c.name).exists(),
                    "This membership is unavailable.",
                )
                Member.objects.create(circle=c, account=target)
            else:
                require(
                    member and op in ("allow", "block", "remove"),
                    "Choose an existing member.",
                )
                if op == "remove":
                    member.delete()
                else:
                    member.spend = op == "allow"
                    member.save()
            action = f"{op} member {target.pk}"
    audit(user, action + " circle", c.pk)


def sponsor(user, data, commit=False, sandbox=False):
    if commit:
        try:
            payload = signing.loads(
                data.get("token", ""), salt="circle-checkout", max_age=300
            )
        except signing.BadSignature:
            raise Invalid("This quote expired. Request another one.")
        if payload["actor"] != user.pk:
            raise PermissionDenied
    else:
        payload = {
            "circle": str(identifier(data.get("circle"))),
            "bill": str(identifier(data.get("bill"))),
            "amount": number(data.get("amount")),
            "actor": user.pk,
            "key": str(uuid4()),
            "tip": 200 if data.get("tip") == "yes" else 0,
            "timeout": data.get("timeout") == "yes",
        }
    c = locked(Circle, payload["circle"])
    if not allowed(user, c):
        raise PermissionDenied
    b = locked(Bill, payload["bill"])
    if (
        commit
        and Payment.objects.filter(
            key=payload["key"], actor=user, circle=c, bill=b
        ).exists()
    ):
        return
    dest = locked(Biller, b.biller_id)
    require(
        b.requester_id != user.pk
        and b.requester.is_active
        and b.state == "Approved"
        and b.trust >= THRESHOLD
        and dest.enabled
        and b.amount <= dest.limit,
        "Choose an eligible approved bill.",
    )
    amount = payload["amount"]
    fee = (amount * 2 + 50) // 100
    total = amount + fee + payload["tip"]
    require(
        100 <= amount <= b.remaining and total <= c.available,
        "Check the unpaid amount and available budget including all fees.",
    )
    require(
        not Payment.objects.filter(circle=c, bill=b, state__in=HELD).exists(),
        "This circle has a pending payment for that bill.",
    )
    if not commit:
        return {
            "token": signing.dumps(payload, salt="circle-checkout"),
            "circle": c,
            "destination": dest.name,
            "amount": amount,
            "fee": fee,
            "tip": payload["tip"],
            "total": total,
            "after": c.available - total,
            "timeout": payload["timeout"],
        }
    p = Payment.objects.create(
        circle=c,
        bill=b,
        actor=user,
        key=payload["key"],
        amount=amount,
        fee=fee,
        tip=payload["tip"],
        timeout=payload["timeout"],
        state="Checkout" if sandbox else "Sent",
    )
    b.funded += amount
    b.save()
    c.reserved += total
    c.save()
    audit(user, "Reserved Paystack test" if sandbox else "Reserved mock payment", p.pk)
    if sandbox:
        return p


def resolve(user, data):
    p = locked(Payment, identifier(data.get("payment")))
    c = locked(Circle, p.circle_id)
    if user.role not in ADMIN and not (
        c.owner_id == user.pk or (p.actor_id == user.pk and allowed(user, c))
    ):
        raise PermissionDenied
    require(
        p.state == "Unconfirmed" and data.get("choice") in ["refund", "retry"],
        "This payment cannot be changed.",
    )
    p.state = "Refund pending" if data["choice"] == "refund" else "Sent"
    p.timeout = False
    p.since = timezone.now()
    p.save()
    audit(user, p.state, p.pk)


@transaction.atomic
def advance(pk, now):
    p = locked(Payment, pk)
    if p.state == "Checkout":
        if now - p.since >= timedelta(minutes=15):
            c = locked(Circle, p.circle_id)
            b = locked(Bill, p.bill_id)
            c.reserved -= p.total
            b.funded -= p.amount
            c.save()
            b.save()
            p.state = "Expired"
            p.save()
            audit(None, "Paystack test expired", p.pk)
        return
    if p.state not in ("Sent", "Processing", "Refund pending"):
        return
    age = (now - p.since).total_seconds()
    if p.state == "Refund pending":
        if age < 3.5:
            return
        c = locked(Circle, p.circle_id)
        b = locked(Bill, p.bill_id)
        c.reserved -= p.total
        c.refunded += p.total
        b.funded -= p.amount
        b.save()
        c.save()
        p.state = "Refunded"
    elif p.timeout and age >= 20:
        p.state = "Unconfirmed"
    elif not p.timeout and age >= 7:
        c = locked(Circle, p.circle_id)
        c.reserved -= p.total
        c.spent += p.total
        c.save()
        p.state = "Confirmed"
    elif age >= 2.5 and p.state == "Sent":
        p.state = "Processing"
    else:
        return
    p.save()
    audit(None, p.state, p.pk)


def verify_checkout(payment):
    # Keep the provider call outside the transaction. Lock and recheck after I/O.
    if payment.state != "Checkout" or not paystack.verified(payment):
        return False
    with transaction.atomic():
        p = locked(Payment, payment.pk)
        if p.state != "Checkout":
            return False
        now = timezone.now()
        if now - p.since >= timedelta(minutes=15):
            advance(p.pk, now)
            return False
        p.state = "Sent"
        p.since = now
        p.save()
        audit(None, "Paystack test verified, mock biller pending", p.pk)
        return True


def tick():
    now = timezone.now()
    for pk in Payment.objects.filter(
        state__in=["Checkout", "Sent", "Processing", "Refund pending"]
    ).values_list("pk", flat=True):
        advance(pk, now)


@transaction.atomic
def execute(actor_id, epoch, action, data):
    user = locked(Account, actor_id)
    check_access(user, epoch, POLICY.get(action, ()))
    if action == "post":
        submit(user, data)
    elif action in ("create", "member", "budget"):
        circle_edit(user, action, data)
    elif action in ("quote", "sponsor"):
        return sponsor(user, data, action == "sponsor")
    elif action in ("checkout", "recheck"):
        if not paystack.enabled():
            raise PermissionDenied
        if action == "checkout":
            return sponsor(user, data, commit=True, sandbox=True)
        payment = locked(Payment, identifier(data.get("payment")))
        if payment.actor_id != user.pk or not allowed(user, payment.circle):
            raise PermissionDenied
        return payment
    elif action == "resolve":
        resolve(user, data)
    elif action == "review":
        b = locked(Bill, identifier(data.get("bill")))
        decision = data.get("decision")
        require(
            b.state == "Pending" and decision in ("Approved", "Rejected"),
            "This bill has already been handled.",
        )
        if decision == "Approved":
            require(
                b.trust >= THRESHOLD and b.biller.enabled and b.requester.is_active,
                "Approval requires an eligible bill and a trust score of at least 60.",
            )
        b.state = decision
        b.save()
        audit(user, decision, b.pk)
    elif action == "biller":
        dest = locked(Biller, number(data.get("biller"), 1))
        dest.enabled = data.get("enabled") == "yes"
        dest.save()
        audit(user, "Enabled biller" if dest.enabled else "Paused biller", dest.pk)
    elif action in ("role", "suspend"):
        target = locked(Account, number(data.get("account"), 1))
        if target == user or target.role == "super_admin":
            raise PermissionDenied
        if action == "role":
            role = data.get("role")
            require(
                role in ("user", "moderator", "admin")
                and target.factor
                and target.is_active,
                "Select an active, enrolled account and a permitted role.",
            )
            require(
                not (
                    Bill.objects.filter(requester=target).exists()
                    or my_circles(target).exists()
                    or Payment.objects.filter(actor=target).exists()
                ),
                "Use a dedicated staff account with no financial activity.",
            )
            target.role = role
            event = "Assigned " + role
        else:
            if target.role != "user" and user.role != "super_admin":
                raise PermissionDenied
            target.is_active = data.get("active") == "yes"
            event = "Reactivated" if target.is_active else "Suspended"
        target.epoch += 1
        target.save()
        audit(user, event, target.pk)
