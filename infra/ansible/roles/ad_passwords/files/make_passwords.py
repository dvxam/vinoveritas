"""Create the missing password files given as arguments (0600, directory 0700) and print them.

Each password has 24 characters, with a lowercase letter, an uppercase letter, a digit and a
symbol: meets both the domain complexity policy and Wazuh's password rules.
"""
import os
import secrets
import string
import sys

SYMBOLS = "-_."
ALPHABET = string.ascii_letters + string.digits + SYMBOLS
CLASSES = (string.ascii_lowercase, string.ascii_uppercase, string.digits, SYMBOLS)

for path in sys.argv[1:]:
    if os.path.exists(path):
        continue
    os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
    while True:
        password = "".join(secrets.choice(ALPHABET) for _ in range(24))
        if all(any(c in chars for c in password) for chars in CLASSES):
            break
    with os.fdopen(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as file:
        file.write(password)
    print(path)
