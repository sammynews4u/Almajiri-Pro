import uuid
from datetime import timedelta

from django.contrib.auth.models import AbstractUser
from django.db import models as m
from django.db.models import F, Q
from django.utils import timezone


class Account(AbstractUser):
    roles = [
        ("user", "User"),
        ("moderator", "Moderator"),
        ("admin", "Admin"),
        ("super_admin", "Super admin"),
    ]
    role = m.CharField(max_length=16, choices=roles, default="user")
    factor = m.TextField()
    last_slot = m.BigIntegerField(default=-1)
    epoch = m.PositiveIntegerField(default=0)
    tier = m.PositiveSmallIntegerField(default=1)


class Attempt(m.Model):
    key = m.CharField(max_length=64, primary_key=True)
    until = m.DateTimeField()
    count = m.PositiveIntegerField(default=0)


class Event(m.Model):
    at = m.DateTimeField(auto_now_add=True)
    actor = m.ForeignKey(Account, on_delete=m.PROTECT, null=True)
    action = m.CharField(max_length=80)
    subject = m.CharField(max_length=72)


class Biller(m.Model):
    name = m.CharField(max_length=80, unique=True)
    category = m.CharField(max_length=40)
    limit = m.PositiveIntegerField()
    enabled = m.BooleanField(default=True)

    def __str__(self):
        return self.name


class Bill(m.Model):
    id = m.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    requester = m.ForeignKey(Account, on_delete=m.PROTECT)
    biller = m.ForeignKey(Biller, on_delete=m.PROTECT)
    reference_hash = m.CharField(max_length=64, unique=True)
    reference_encrypted = m.TextField()
    amount = m.PositiveIntegerField()
    funded = m.PositiveIntegerField(default=0)
    due = m.DateTimeField()
    reason = m.CharField(max_length=24)
    trust = m.PositiveSmallIntegerField()
    vouched = m.BooleanField(default=False)
    state = m.CharField(max_length=12, default="Pending")

    @property
    def remaining(self):
        return self.amount - self.funded

    @property
    def priority(self):
        if (
            self.biller.category == "Hospital"
            or self.reason in ("Disconnection", "Eviction", "Exam deadline")
            or self.due <= timezone.now() + timedelta(hours=48)
        ):
            return "Emergency"
        if self.vouched:
            return "Vouched"
        if self.reason == "Urgent" or self.due <= timezone.now() + timedelta(days=7):
            return "Urgent"
        return "Normal"

    class Meta:
        constraints = [
            m.CheckConstraint(
                condition=Q(funded__lte=F("amount"), amount__gte=100),
                name="bill_balance_valid",
            )
        ]


class Circle(m.Model):
    id = m.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    owner = m.ForeignKey(Account, on_delete=m.PROTECT)
    name = m.CharField(max_length=48)
    budget = m.PositiveIntegerField()
    reserved = m.PositiveIntegerField(default=0)
    spent = m.PositiveIntegerField(default=0)
    refunded = m.PositiveBigIntegerField(default=0)

    @property
    def available(self):
        return self.budget - self.spent - self.reserved

    class Meta:
        constraints = [
            m.CheckConstraint(
                condition=Q(budget__gte=F("spent") + F("reserved")),
                name="circle_no_overdraft",
            ),
            m.UniqueConstraint(fields=["owner", "name"], name="distinct_circle"),
        ]


class Member(m.Model):
    circle = m.ForeignKey(Circle, on_delete=m.PROTECT, related_name="members")
    account = m.ForeignKey(Account, on_delete=m.PROTECT)
    spend = m.BooleanField(default=False)

    class Meta:
        constraints = [
            m.UniqueConstraint(fields=["circle", "account"], name="one_membership")
        ]


HELD = ("Checkout", "Sent", "Processing", "Unconfirmed", "Refund pending")


class Payment(m.Model):
    id = m.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    key = m.UUIDField(unique=True)
    circle = m.ForeignKey(Circle, on_delete=m.PROTECT, related_name="payments")
    actor = m.ForeignKey(Account, on_delete=m.PROTECT)
    bill = m.ForeignKey(Bill, on_delete=m.PROTECT)
    amount = m.PositiveIntegerField()
    fee = m.PositiveIntegerField()
    tip = m.PositiveIntegerField()
    state = m.CharField(max_length=24, default="Sent")
    timeout = m.BooleanField(default=False)
    since = m.DateTimeField(default=timezone.now)
    created = m.DateTimeField(auto_now_add=True)

    @property
    def total(self):
        return self.amount + self.fee + self.tip

    class Meta:
        constraints = [
            m.UniqueConstraint(
                fields=["bill", "circle"],
                condition=Q(state__in=HELD),
                name="one_open_payment_per_bill_and_circle",
            )
        ]
