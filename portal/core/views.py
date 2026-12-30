import json
import re

from django.contrib import messages
from django.contrib.auth import login, logout
from django.core.exceptions import PermissionDenied
from django.db import IntegrityError
from django.http import HttpResponse
from django.shortcuts import redirect, render
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.debug import sensitive_post_parameters
from django.views.decorators.http import require_GET, require_http_methods, require_POST

from . import paystack
from .access import admit, sign_in
from .models import Account, Bill, Biller, Event, Payment
from .service import (
    ADMIN,
    REASONS,
    REVIEW,
    USER,
    Invalid,
    allowed,
    execute,
    feed,
    my_circles,
    priority,
    verify_checkout,
)


def home(user):
    return redirect("dashboard", role=user.role.replace("_", "-"))


def principal(request):
    if not request.user.is_authenticated:
        return None
    if request.user.epoch != request.session.get("epoch"):
        logout(request)
        return None
    return request.user


@sensitive_post_parameters()
@require_http_methods(["GET", "POST"])
def index(request):
    user = principal(request)
    if user:
        return home(user)
    if request.method == "POST":
        user = sign_in(request)
        if user:
            login(request, user)
            request.session["epoch"] = user.epoch
            return home(user)
        messages.error(
            request,
            "Check your sign-in details and use a fresh code. After repeated attempts, wait five minutes.",
        )
    return render(request, "login.html")


@require_POST
def exit_portal(request):
    logout(request)
    return redirect("index")


@require_GET
def dashboard(request, role):
    u = principal(request)
    if not u:
        return redirect("index")
    if role != u.role.replace("_", "-"):
        raise PermissionDenied
    ctx = {
        "title": u.get_role_display() + " dashboard",
        "staff": u.role in REVIEW,
        "admin": u.role in ADMIN,
        "root": u.role == "super_admin",
    }
    if u.role in USER:
        circles = list(
            my_circles(u)
            .select_related("owner")
            .prefetch_related("members__account", "payments__bill__biller")
        )
        for c in circles:
            c.can_spend = allowed(u, c)
            c.history = sorted(c.payments.all(), key=lambda p: p.created, reverse=True)
            for p in c.history:
                p.resolve = c.owner_id == u.id or (p.actor_id == u.id and c.can_spend)
        ctx.update(
            circles=circles,
            sources=[c for c in circles if c.can_spend],
            mine=Bill.objects.filter(requester=u)
            .select_related("biller")
            .order_by("due"),
            billers=Biller.objects.filter(enabled=True),
            reasons=REASONS,
            feed=feed(u),
        )
    else:
        queue = sorted(
            Bill.objects.filter(state="Pending").select_related("biller"), key=priority
        )
        ctx.update(
            queue=queue,
            recent=Event.objects.filter(
                actor=u, action__in=["Approved", "Rejected"]
            ).order_by("-id")[:12],
        )
        if u.role in ADMIN:
            targets = Account.objects.exclude(role="super_admin").order_by("username")
            if u.role == "admin":
                targets = targets.filter(role="user")
            ctx.update(
                targets=targets,
                billers=Biller.objects.order_by("name"),
                exceptions=Payment.objects.filter(state="Unconfirmed").select_related(
                    "bill__biller"
                ),
                confirmed=Payment.objects.filter(state="Confirmed").count(),
            )
        if u.role == "super_admin":
            ctx["events"] = Event.objects.select_related("actor").order_by("-id")[:75]
    return render(request, "dashboard.html", ctx)


@require_POST
@sensitive_post_parameters()
def perform(request, action):
    user = principal(request)
    if not user:
        return redirect("index")
    if not admit("changes", str(user.pk), 60, 60):
        return HttpResponse("Please wait one minute.", status=429)
    try:
        quote = execute(user.pk, request.session["epoch"], action, request.POST)
        if action == "checkout":
            if quote:
                return render(
                    request,
                    "checkout.html",
                    {
                        "title": "Paystack test",
                        "total": quote.total,
                        "destination": quote.bill.biller.name,
                        "url": paystack.initialize(quote),
                    },
                )
            messages.info(
                request, "This quote was already used. Check payment history."
            )
            return home(user)
        if action == "recheck":
            verified = verify_checkout(quote)
            messages.info(
                request,
                "Test verified. Mock biller confirmation pending."
                if verified
                else "No change. Check payment history.",
            )
            return home(user)
        if quote:
            quote["sandbox"] = paystack.enabled()
            return render(request, "confirm.html", quote)
        messages.success(
            request,
            "Mock sponsorship recorded. Refresh to see the latest status."
            if action == "sponsor"
            else "Changes saved.",
        )
    except paystack.ProviderError:
        messages.error(
            request,
            "Paystack test unavailable. Check the payment in history. Test holds expire after 15 minutes.",
        )
    except Invalid as exc:
        messages.error(request, str(exc))
    except IntegrityError:
        messages.error(
            request,
            "The record changed or already exists. Check its status before trying again.",
        )
    return home(user)


@require_GET
def health(request):
    from django.db import connection

    with connection.cursor() as cursor:
        cursor.execute("SELECT 1")
    return HttpResponse("OK", content_type="text/plain")


@require_GET
def pilot_worker(request):
    from django.conf import settings

    return HttpResponse(
        (settings.ROOT / "static" / "pilot-worker.js").read_bytes(),
        content_type="application/javascript",
    )


@csrf_exempt
@require_POST
def paystack_event(request):
    # Only the webhook is CSRF-exempt. Never trust a browser redirect as proof.
    if not paystack.enabled():
        return HttpResponse(status=404)
    if not paystack.signed(request.body, request.headers.get("Paystack-Signature", "")):
        return HttpResponse(status=401)
    try:
        body = json.loads(request.body)
        if not isinstance(body, dict) or not isinstance(body.get("data"), dict):
            return HttpResponse(status=400)
    except (ValueError, RecursionError):
        return HttpResponse(status=400)
    ref = body["data"].get("reference")
    if (
        body.get("event") == "charge.success"
        and isinstance(ref, str)
        and re.fullmatch("AP-[0-9a-f]{32}", ref)
    ):
        payment = Payment.objects.filter(pk=ref[3:], state="Checkout").first()
        try:
            if (
                payment
                and not verify_checkout(payment)
                and Payment.objects.filter(pk=payment.pk, state="Checkout").exists()
            ):
                return HttpResponse(status=503)
        except paystack.ProviderError:
            return HttpResponse(status=503)
    return HttpResponse(status=200)
