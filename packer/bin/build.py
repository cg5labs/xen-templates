#!/usr/bin/env python3

import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

try:
    from jinja2 import Environment, StrictUndefined, TemplateError
except ImportError as error:
    raise SystemExit(
        "Jinja2 is required; install dependencies with "
        "`python3 -m pip install -r requirements.txt`."
    ) from error


PACKER_ROOT = Path(__file__).resolve().parents[1]
REQUIRED_PACKER_VARS = (
    "PKR_VAR_remote_host",
    "PKR_VAR_remote_password",
    "PKR_VAR_remote_username",
    "PKR_VAR_sr_name",
    "PKR_VAR_sr_iso_name",
    "PKR_VAR_ssh_username",
    "PKR_VAR_ssh_password",
)


def available_distributions() -> list[str]:
    hcl_distributions = {
        path.name.removesuffix(".pkr.hcl")
        for path in (PACKER_ROOT / "ubuntu").glob("*.pkr.hcl")
    }
    template_distributions = {
        path.parent.name
        for path in (PACKER_ROOT / "http").glob("*/user-data.j2")
    }
    return sorted(hcl_distributions & template_distributions)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Render Ubuntu cloud-init user-data for a Packer distribution."
    )
    parser.add_argument(
        "--dist",
        required=True,
        choices=available_distributions(),
        help="distribution name matching ubuntu/<dist>.pkr.hcl and http/<dist>/",
    )
    return parser.parse_args()


def generate_password_hash(password: str) -> str:
    openssl = shutil.which("openssl")
    if openssl is None:
        raise RuntimeError("OpenSSL is required to generate the SHA-512 password hash.")
    if not password or "\n" in password or "\r" in password:
        raise RuntimeError("The SSH password must be non-empty and cannot contain newlines.")

    result = subprocess.run(
        [openssl, "passwd", "-6", "-stdin"],
        input=(password + "\n").encode(),
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=False,
    )
    if result.returncode != 0:
        raise RuntimeError("OpenSSL failed to generate the SHA-512 password hash.")

    password_hash = result.stdout.decode().strip()
    if not password_hash.startswith("$6$"):
        raise RuntimeError("OpenSSL returned an unexpected password hash format.")
    return password_hash


def render_user_data(template_path: Path, username: str, password_hash: str) -> str:
    environment = Environment(
        autoescape=False,
        undefined=StrictUndefined,
        keep_trailing_newline=True,
    )
    environment.filters["yaml_quote"] = lambda value: json.dumps(value, ensure_ascii=True)
    template = environment.from_string(template_path.read_text(encoding="utf-8"))
    return template.render(username=username, password_hash=password_hash)


def write_private_file(path: Path, contents: str) -> None:
    file_descriptor, temporary_name = tempfile.mkstemp(
        prefix=f".{path.name}.",
        dir=path.parent,
        text=True,
    )
    try:
        with os.fdopen(file_descriptor, "w", encoding="utf-8") as output:
            output.write(contents)
            output.flush()
            os.fsync(output.fileno())
        os.chmod(temporary_name, 0o600)
        os.replace(temporary_name, path)
    except OSError:
        try:
            os.unlink(temporary_name)
        except FileNotFoundError:
            pass
        raise


def main() -> int:
    args = parse_args()
    missing_vars = [
        name for name in REQUIRED_PACKER_VARS if not os.environ.get(name)
    ]
    if missing_vars:
        print(
            "Missing required Packer environment variables:\n"
            + "\n".join(f"  {name}" for name in missing_vars),
            file=sys.stderr,
        )
        return 2

    try:
        template_path = PACKER_ROOT / "http" / args.dist / "user-data.j2"
        output_path = PACKER_ROOT / "http" / args.dist / "user-data"
        password_hash = generate_password_hash(os.environ["PKR_VAR_ssh_password"])
        rendered_user_data = render_user_data(
            template_path,
            os.environ["PKR_VAR_ssh_username"],
            password_hash,
        )
        write_private_file(output_path, rendered_user_data)
    except (OSError, RuntimeError, TemplateError) as error:
        print(f"Failed to prepare Packer user-data: {error}", file=sys.stderr)
        return 1

    print(f"Rendered cloud-init user-data: {output_path}")
    print(f"Run Packer from {PACKER_ROOT}:")
    print(f"  packer build ubuntu/{args.dist}.pkr.hcl")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())