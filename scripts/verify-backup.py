"""Offline verification for Turnia logical snapshots v2. Requires cryptography."""
import argparse
import base64
import hashlib
import io
import json
import os
from pathlib import Path
import sys
import zipfile

from cryptography.hazmat.primitives.ciphers.aead import AESGCM


def verify(args):
    key = base64.b64decode(args.key.read_bytes().strip(), validate=True)
    with zipfile.ZipFile(args.archive) as archive:
        sealed = archive.read("Turnia.aes")
    payload = AESGCM(key).decrypt(sealed[:12], sealed[12:], b"Turnia-logical-v2")
    with zipfile.ZipFile(io.BytesIO(payload)) as snap:
        hashes = json.loads(snap.read("SHA256.json"))
        if len(hashes) + 1 != len(snap.namelist()) or set(snap.namelist()) != set(hashes) | {"SHA256.json"}:
            raise ValueError()
        for name, expected in hashes.items():
            if hashlib.sha256(snap.read(name)).hexdigest() != expected:
                raise ValueError()
        data = snap.read("data.json")
        doc = json.loads(data)
        for obj in doc["objects"]:
            if "storage/" + obj["bucket_id"] + "/" + obj["name"] not in hashes:
                raise ValueError()
        print("Copia verificada.", len(doc["tables"]), "tablas,",
              sum(map(len, doc["tables"].values())), "filas y",
              len(doc["objects"]), "archivos de Storage.", file=sys.stderr)
        if args.pipe:
            if sys.stdout.isatty():
                raise ValueError()
            sys.stdout.buffer.write(data)
        elif args.output:
            # Exclusive creation. Never unpack untrusted file names to disk.
            with os.fdopen(os.open(args.output, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "wb") as dst:
                dst.write(payload)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", type=Path)
    parser.add_argument("key", type=Path)
    dest = parser.add_mutually_exclusive_group()
    dest.add_argument("--pipe", action="store_true", help="Send sensitive data to an isolated local rehearsal")
    dest.add_argument("--output", type=Path, help="Create a NEW unencrypted private zip in a secure directory")
    try:
        verify(parser.parse_args())
    except Exception:
        sys.exit("Verificación o salida fallida. Comprueba archivo, llave y destino privado.")
