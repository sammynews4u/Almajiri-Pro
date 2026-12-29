"""Create a private env file once, without printing secrets."""

import base64, os, re, secrets, sys

if len(sys.argv) != 2 or not re.fullmatch(r"(?:[a-z0-9-]+\.)+[a-z]{2,}", sys.argv[1]):
    sys.exit("Supply a dedicated DNS hostname.")
values = {
    "AP_HOST": sys.argv[1],
    "AP_SECRET": secrets.token_urlsafe(64),
    "AP_FIELD_KEY": base64.urlsafe_b64encode(secrets.token_bytes(32)).decode(),
    "POSTGRES_PASSWORD": secrets.token_urlsafe(32),
    "AP_DB_PASSWORD": secrets.token_urlsafe(32),
}
with os.fdopen(os.open(".env", os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as f:
    for k, v in values.items():
        print(f"{k}={v}", file=f)
