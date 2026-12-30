import os
import re
from pathlib import Path

from cryptography.fernet import Fernet
from django.core.exceptions import ImproperlyConfigured
from django.core.management.utils import get_random_secret_key

ROOT = Path(__file__).resolve().parent.parent
DEV = os.getenv("AP_DEV") == "1"
DEBUG = False


def config(key, dev=None):
    value = os.getenv(key, dev if DEV else None)
    if not value:
        raise ImproperlyConfigured("Missing " + key)
    return value


SECRET_KEY = config("AP_SECRET", get_random_secret_key() + get_random_secret_key())
if len(SECRET_KEY) < 64:
    raise ImproperlyConfigured(
        "Use a random application secret of at least 64 characters."
    )
FIELD_KEY = config("AP_FIELD_KEY", Fernet.generate_key().decode())
CIPHER = Fernet(FIELD_KEY.encode())
DOMAIN = config("AP_HOST", "localhost")
if not DEV and not re.fullmatch(r"(?:[a-z0-9-]+\.)+[a-z]{2,}", DOMAIN):
    raise ImproperlyConfigured("Set AP_HOST to one DNS hostname.")
ALLOWED_HOSTS = ["localhost", "127.0.0.1", "testserver"] if DEV else [DOMAIN]
if os.getenv("AP_PAYMENTS", "mock") != "mock":
    raise ImproperlyConfigured("Only mock payments are supported.")
if DEV and not os.getenv("PGHOST"):
    DATABASES = {
        "default": {
            "ENGINE": "django.db.backends.sqlite3",
            "NAME": ROOT / "local.sqlite3",
            "OPTIONS": {"transaction_mode": "IMMEDIATE"},
        }
    }
else:
    DATABASES = {
        "default": {
            "ENGINE": "django.db.backends.postgresql",
            "HOST": config("PGHOST"),
            "NAME": config("PGDATABASE"),
            "USER": config("PGUSER"),
            "PASSWORD": config("PGPASSWORD"),
            "PORT": os.getenv("PGPORT", "5432"),
            "OPTIONS": {
                "sslmode": os.getenv("PGSSLMODE", "verify-full"),
                "connect_timeout": 6,
            },
        }
    }
INSTALLED_APPS = [
    "django.contrib.auth",
    "django.contrib.contenttypes",
    "django.contrib.sessions",
    "django.contrib.messages",
    "django.contrib.staticfiles",
    "core",
]
MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "core.headers.SecurityHeaders",
    "whitenoise.middleware.WhiteNoiseMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.common.CommonMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]
ROOT_URLCONF = "core.urls"
TEMPLATES = [
    {
        "BACKEND": "django.template.backends.django.DjangoTemplates",
        "APP_DIRS": True,
        "OPTIONS": {
            "context_processors": [
                "django.template.context_processors.request",
                "django.contrib.messages.context_processors.messages",
            ]
        },
    }
]
STATIC_URL = "/static/"
STATIC_ROOT = ROOT / "public"
STATICFILES_DIRS = [ROOT / "static"]
WHITENOISE_USE_FINDERS = DEV
AUTH_USER_MODEL = "core.Account"
DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"
PASSWORD_HASHERS = ["django.contrib.auth.hashers.Argon2PasswordHasher"]
AUTH_PASSWORD_VALIDATORS = [
    {"NAME": "django.contrib.auth.password_validation." + v}
    for v in [
        "UserAttributeSimilarityValidator",
        "CommonPasswordValidator",
        "NumericPasswordValidator",
    ]
] + [
    {
        "NAME": "django.contrib.auth.password_validation.MinimumLengthValidator",
        "OPTIONS": {"min_length": 14},
    }
]
USE_TZ = True
TIME_ZONE = "Africa/Lagos"
SESSION_COOKIE_AGE = 1800
SESSION_COOKIE_HTTPONLY = CSRF_COOKIE_HTTPONLY = True
CSRF_COOKIE_SAMESITE = SESSION_COOKIE_SAMESITE = "Strict"
SESSION_COOKIE_SECURE = CSRF_COOKIE_SECURE = SECURE_SSL_REDIRECT = not DEV
SESSION_COOKIE_NAME = "ap_dev" if DEV else "__Host-ap"
CSRF_COOKIE_NAME = "ap_dev_csrf" if DEV else "__Host-ap-csrf"
SECURE_HSTS_SECONDS = 0 if DEV else 31536000
SECURE_HSTS_INCLUDE_SUBDOMAINS = SECURE_HSTS_PRELOAD = not DEV
if not DEV:
    SECURE_PROXY_SSL_HEADER = ("HTTP_X_FORWARDED_PROTO", "https")
SECURE_REFERRER_POLICY = "same-origin"
DATA_UPLOAD_MAX_MEMORY_SIZE = 32768
DATA_UPLOAD_MAX_NUMBER_FIELDS = 24
DATA_UPLOAD_MAX_NUMBER_FILES = 0

# No production checkout or identity provider can be enabled by configuration.
PAYSTACK_TEST_KEY = os.getenv("AP_PAYSTACK_TEST_KEY", "")
PAYSTACK_WEBHOOK_SECRET = os.getenv("AP_PAYSTACK_WEBHOOK_SECRET", "")
if PAYSTACK_TEST_KEY or PAYSTACK_WEBHOOK_SECRET:
    if not DEV or not re.fullmatch(r"sk_test_[A-Za-z0-9]+", PAYSTACK_TEST_KEY):
        raise ImproperlyConfigured("Use only a Paystack test key in development.")
    if PAYSTACK_WEBHOOK_SECRET and not PAYSTACK_WEBHOOK_SECRET.startswith("whsec_"):
        raise ImproperlyConfigured("Invalid webhook signing secret.")
