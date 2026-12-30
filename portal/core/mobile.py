"""Versioned pilot API for Flutter. Keep Django sessions, CSRF and service rules."""

from django.contrib.auth import login, logout
from django.core.exceptions import PermissionDenied
from django.db import IntegrityError
from django.http import JsonResponse, Http404
from django.middleware.csrf import get_token
from django.views.decorators.debug import sensitive_post_parameters
from django.views.decorators.http import require_http_methods
from .access import sign_in, admit
from .views import principal
from .service import execute, Invalid, allowed, my_circles, feed, REASONS
from .models import Bill, Biller


def failure(message, status):
    return JsonResponse({"error": message}, status=status)


def summary(b):
    return dict(
        id=str(b.pk),
        biller=b.biller.name,
        amount=b.amount,
        remaining=b.remaining,
        priority=b.priority,
        state=b.state,
        due=b.due.isoformat(),
    )


def group(c, u):
    return dict(
        id=str(c.pk),
        name=c.name,
        owner=c.owner.username,
        owns=c.owner_id == u.pk,
        canSpend=allowed(u, c),
        available=c.available,
        budget=c.budget,
        reserved=c.reserved,
        confirmed=c.spent,
        refunded=c.refunded,
        members=[
            dict(handle=m.account.username, spend=m.spend) for m in c.members.all()
        ],
        payments=[
            dict(
                id=str(p.pk),
                biller=p.bill.biller.name,
                state=p.state,
                total=p.total,
                amount=p.amount,
                fee=p.fee,
                tip=p.tip,
                resolve=p.state == "Unconfirmed"
                and (u.pk == c.owner_id or (p.actor_id == u.pk and allowed(u, c))),
            )
            for p in sorted(c.payments.all(), key=lambda p: p.created, reverse=True)
        ],
    )


def snapshot(request, u):
    circles = (
        my_circles(u)
        .select_related("owner")
        .prefetch_related("members__account", "payments__bill__biller")
        .order_by("name")
    )
    return JsonResponse(
        dict(
            csrf=get_token(request),
            handle=u.username,
            circles=[group(c, u) for c in circles],
            feed=[summary(b) for b in feed(u)],
            mine=[
                summary(b)
                for b in Bill.objects.filter(requester=u)
                .select_related("biller")
                .order_by("due")
            ],
            reasons=REASONS,
            billers=list(Biller.objects.filter(enabled=True).values("id", "name")),
        )
    )


@sensitive_post_parameters()
@require_http_methods(["GET", "POST"])
def endpoint(request, action):
    if request.method == "GET":
        if action == "csrf":
            return JsonResponse({"csrf": get_token(request)})
        if action != "state":
            return failure("Use POST.", 405)
    elif action == "logout":
        logout(request)
        return JsonResponse({"signedOut": True})
    elif action == "login":
        if request.user.is_authenticated:
            return failure("Sign out before switching accounts.", 409)
        u = sign_in(request)
        if u is None:
            return failure("Check your login and use a new authenticator code.", 401)
        if u.role != "user":
            return failure("Use the web portal for staff access.", 403)
        login(request, u)
        request.session["epoch"] = u.epoch
        return snapshot(request, u)
    u = principal(request)
    if not u:
        return failure("Sign in again.", 401)
    if u.role != "user":
        return failure("Access denied.", 403)
    if request.method == "GET":
        return snapshot(request, u)
    if action not in {
        "create",
        "member",
        "budget",
        "post",
        "quote",
        "sponsor",
        "resolve",
    }:
        return failure("Access denied.", 403)
    if not admit("changes", str(u.pk), 60, 60):
        return failure("Wait a minute and try again.", 429)
    try:
        quote = execute(u.pk, request.session["epoch"], action, request.POST)
    except Invalid as exc:
        return failure(str(exc), 400)
    except (Http404, PermissionDenied):
        return failure("That record is unavailable. Refresh first.", 409)
    except IntegrityError:
        return failure("Record changed. Refresh before trying again.", 409)
    if quote:
        quote["circle"] = quote["circle"].name
        return JsonResponse({"quote": quote})
    return snapshot(request, u)
