import time
from django.core.management.base import BaseCommand
from django.contrib.sessions.models import Session
from django.utils import timezone
from core.models import Attempt
from core.service import tick


class Command(BaseCommand):
    help = "Advance simulated confirmations. No payment provider is called."

    def add_arguments(self, parser):
        parser.add_argument("--loop", action="store_true")

    def handle(self, loop, **opts):
        count = 0
        while True:
            tick()
            if count % 1800 == 0:
                Attempt.objects.filter(until__lt=timezone.now()).delete()
                Session.objects.filter(expire_date__lt=timezone.now()).delete()
            if not loop:
                break
            count += 1
            time.sleep(1)
