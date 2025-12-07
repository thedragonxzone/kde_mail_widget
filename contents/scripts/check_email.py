#!/usr/bin/env python3
import imaplib
import ssl
import json
import os
import sys
import time
from typing import List, Dict

CONFIG_PATH = os.path.expanduser("/home/radek_debian/projects/kde_mail_widget/contents/scripts/imap_accounts.json")
LOG_PATH = "/tmp/kde_mail_widget_imap.log"


def log(msg: str) -> None:
    """Logujemy tylko do pliku, stdout musi zostać czysty (tylko liczba)."""
    try:
        with open(LOG_PATH, "a") as f:
            ts = time.strftime("%Y-%m-%d %H:%M:%S")
            f.write(f"{ts} {msg}\n")
    except Exception:
        # Jak nawet log padnie, ignorujemy – plasmoid ma dostać liczbę, nie wyjątek
        pass


def load_config(path: str) -> List[Dict]:
    if not os.path.exists(path):
        log(f"Config not found: {path}")
        return []

    try:
        with open(path, "r") as f:
            data = json.load(f)
    except Exception as e:
        log(f"Error reading config: {e}")
        return []

    accounts = data.get("accounts", [])
    if not isinstance(accounts, list):
        log("Config 'accounts' is not a list")
        return []

    return accounts


def unread_for_account(acc: Dict) -> int:
    server = acc.get("server")
    port = acc.get("port", 993)
    username = acc.get("username")
    password = acc.get("password")

    if not server or not username or not password:
        log(f"Account misconfigured: {acc.get('name', server)}")
        return 0

    try:
        context = ssl.create_default_context()
        with imaplib.IMAP4_SSL(server, port, ssl_context=context) as imap:
            imap.login(username, password)
            typ, _ = imap.select("INBOX")
            if typ != "OK":
                log(f"select INBOX failed for {username}")
                return 0

            # UNSEEN = nieprzeczytane
            typ, data = imap.search(None, "UNSEEN")
            if typ != "OK":
                log(f"search UNSEEN failed for {username}")
                return 0

            if not data or not data[0]:
                return 0

            ids = data[0].split()
            return len(ids)
    except Exception as e:
        log(f"IMAP error for {username}: {e}")
        return 0


def main() -> int:
    accounts = load_config(CONFIG_PATH)
    if not accounts:
        # Brak configu / kont – zwracamy 0, żeby plasmoid się nie wywalił
        return 0

    total_unread = 0
    for acc in accounts:
        n = unread_for_account(acc)
        log(f"Account {acc.get('name', acc.get('username'))}: {n} unread")
        total_unread += n

    return total_unread


if __name__ == "__main__":
    try:
        unread = main()
    except Exception as e:
        # W razie kompletnego faila → log + 0, stdout MUSI mieć liczbę
        log(f"Fatal error: {e}")
        unread = 0

    # DLA PLASMOIDA: tylko liczba i nic więcej
    sys.stdout.write(str(unread))
    sys.stdout.flush()
