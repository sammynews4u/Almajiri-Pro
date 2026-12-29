import re
import time
from datetime import timedelta
import pyotp
from cryptography.fernet import InvalidToken
from django.conf import settings
from django.contrib.auth import authenticate
from django.core.exceptions import PermissionDenied
from django.db import transaction
from django.utils import timezone
from django.utils.crypto import salted_hmac
from .models import Account, Attempt, Event


def digest(area, text):
    return salted_hmac(area, text, algorithm="sha256").hexdigest()


def audit(actor, action, target):
    Event.objects.create(actor=actor, action=action, subject=str(target))


@transaction.atomic
def admit(area, value, limit, seconds):
    now = timezone.now()
    window = timedelta(seconds=seconds)
    row, _ = Attempt.objects.select_for_update().get_or_create(
        key=digest(area, value), defaults={"until": now + window}
    )
    if row.until <= now:
        row.count = 0
        row.until = now + window
    if row.count >= limit:
        return False
    row.count += 1
    row.save()
    return True


def sign_in(request):
    username = request.POST.get("username", "").strip().lower()
    code = request.POST.get("code", "")
    password = request.POST.get("password", "")
    ip = (
        request.META.get("REMOTE_ADDR", "")
        if settings.DEV
        else request.META.get("HTTP_X_REAL_IP", "")
    )
    if not admit("ip", ip, 40, 300) or not admit("login", username, 8, 300):
        return None
    if (
        len(password) > 256
        or not re.fullmatch("[a-z0-9_-]{3,32}", username)
        or not re.fullmatch("[0-9]{6}", code)
    ):
        return None
    user = authenticate(request, username=username, password=password)
    if user is None:
        return None
    with transaction.atomic():
        account = Account.objects.select_for_update().get(pk=user.pk)
        if (
            not account.is_active
            or user.password != account.password
            or not account.factor
        ):
            return None
        try:
            totp = pyotp.TOTP(settings.CIPHER.decrypt(account.factor.encode()).decode())
        except InvalidToken:
            return None
        now = int(time.time())
        slot = now // 30
        if slot <= account.last_slot or not totp.verify(code, for_time=now):
            return None
        account.last_slot = slot
        account.save(update_fields=["last_slot"])
        audit(account, "Signed in", account.pk)
        return account


def check_access(actor, epoch, roles):
    if not actor.is_active or epoch != actor.epoch or actor.role not in roles:
        raise PermissionDenied
