import getpass
import re
import sys
import time
import pyotp
from django.conf import settings
from django.contrib.auth.password_validation import validate_password
from django.core.management.base import BaseCommand, CommandError
from django.core.exceptions import ValidationError
from django.db import transaction
from core.models import Account
from core.access import audit


class Command(BaseCommand):
    help = "Enrol one account at a private terminal. The person signing in must set up their authenticator."

    def add_arguments(self, parser):
        parser.add_argument("username")
        parser.add_argument("--bootstrap", action="store_true")

    @transaction.atomic
    def handle(self, username, bootstrap, **kwargs):
        if not sys.stdin.isatty() or not sys.stdout.isatty():
            raise CommandError("Use a private interactive terminal.")
        if not re.fullmatch("[a-z0-9_-]{3,32}", username):
            raise CommandError("Choose a short lowercase account handle.")
        if Account.objects.filter(username=username).exists():
            raise CommandError("Handle unavailable.")
        if bootstrap and Account.objects.exists():
            raise CommandError("Bootstrap is only for the first account.")
        if not bootstrap and not Account.objects.filter(role="super_admin").exists():
            raise CommandError("Bootstrap the first super admin first.")
        user = Account(username=username, role="super_admin" if bootstrap else "user")
        password = getpass.getpass("New password (14–256 characters): ")
        try:
            validate_password(password, user)
        except ValidationError as exc:
            raise CommandError(" ".join(exc.messages))
        if len(password) > 256 or password != getpass.getpass("Repeat password: "):
            raise CommandError("Check the password and confirmation.")
        key = pyotp.random_base32()
        self.stdout.write(
            "Enter this setup key in your authenticator. Keep it private.\n" + key
        )
        if not pyotp.TOTP(key).verify(getpass.getpass("Current six-digit code: ")):
            raise CommandError("Code did not match.")
        user.set_password(password)
        user.last_slot = int(time.time()) // 30
        user.factor = settings.CIPHER.encrypt(key.encode()).decode()
        user.save()
        audit(None, "Provisioned " + user.role, user.pk)
        self.stdout.write(
            "Account enrolled. Clear your terminal. Wait for a fresh code before signing in."
        )
