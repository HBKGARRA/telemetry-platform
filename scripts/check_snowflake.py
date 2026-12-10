import os
import snowflake.connector
from dotenv import load_dotenv
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.backends import default_backend

load_dotenv()
account = os.getenv("SNOWFLAKE_ACCOUNT")
user = os.getenv("SNOWFLAKE_USER")
key_path = os.getenv("SNOWFLAKE_PRIVATE_KEY_PATH")

if not account or not user or not key_path:
    raise SystemExit("Missing SNOWFLAKE_ACCOUNT, SNOWFLAKE_USER or SNOWFLAKE_PRIVATE_KEY_PATH in .env")

with open(key_path, "rb") as f:
    datos = f.read()

pk = serialization.load_pem_private_key(datos, password=None, backend=default_backend())

pkb = pk.private_bytes(
    encoding=serialization.Encoding.DER,
    format=serialization.PrivateFormat.PKCS8,
    encryption_algorithm=serialization.NoEncryption(),
)

conn = None

try:
    conn = snowflake.connector.connect(account=account, user=user, private_key=pkb)
    cur = conn.cursor()
    cur.execute("SELECT CURRENT_USER(), CURRENT_ROLE(), CURRENT_WAREHOUSE()")
    print(cur.fetchone())
finally:
    if conn is not None:
        conn.close()