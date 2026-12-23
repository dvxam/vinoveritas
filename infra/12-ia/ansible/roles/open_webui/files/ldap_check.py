"""Run inside the container: print the accounts Open WebUI can authenticate and their groups, with its own settings."""
import json
import os
import ssl

from ldap3 import SIMPLE, Connection, Server, Tls

env = os.environ
tls = Tls(validate=ssl.CERT_REQUIRED, ca_certs_file=env["LDAP_CA_CERT_FILE"])
server = Server(env["LDAP_SERVER_HOST"], int(env["LDAP_SERVER_PORT"]), use_ssl=True, tls=tls, connect_timeout=10)
login, groups = env["LDAP_ATTRIBUTE_FOR_USERNAME"], env["LDAP_ATTRIBUTE_FOR_GROUPS"]
with Connection(server, env["LDAP_APP_DN"], env["LDAP_APP_PASSWORD"], authentication=SIMPLE, auto_bind=True) as directory:
    directory.search(env["LDAP_SEARCH_BASE"], env["LDAP_SEARCH_FILTER"], attributes=[login, groups, env["LDAP_ATTRIBUTE_FOR_MAIL"]])
    print(json.dumps({
        str(entry[login]): sorted(dn.split(",")[0].removeprefix("CN=") for dn in entry[groups].values)
        for entry in directory.entries if entry[env["LDAP_ATTRIBUTE_FOR_MAIL"]].value
    }, sort_keys=True))
