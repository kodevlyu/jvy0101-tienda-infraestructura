#!/usr/bin/env python3

import json
import re
import subprocess
import time
import urllib.request
import sys
from pathlib import Path

OWNER = "kodevlyu"
STATE_DIR = Path("/var/lib/tienda-cd")

SERVICES = {
    "productos": 8083,
    "pagos": 8084,
    "pedidos": 8085,
    "usuarios": 8086,
}


def execute(*args):
    return subprocess.check_output(
        args, text=True, timeout=600
    ).strip()


def log(message):
    print(message, flush=True)


def latest_successful_commit(service):
    repo = f"{OWNER}/jvy0101-tienda-ms-{service}"

    url = (
        f"https://api.github.com/repos/{repo}"
        "/actions/workflows/ci-cd.yml/runs"
        "?branch=develop&event=push"
        "&status=success&per_page=1"
    )

    request = urllib.request.Request(
        url,
        headers={
            "Accept": "application/vnd.github+json",
            "User-Agent": "tienda-cloud-cd",
        },
    )

    with urllib.request.urlopen(request, timeout=20) as response:
        data = json.load(response)

    runs = data.get("workflow_runs", [])

    if not runs:
        return None

    run = runs[0]

    if (
        run.get("conclusion") != "success"
        or run.get("status") != "completed"
        or run.get("event") != "push"
        or run.get("head_branch") != "develop"
        or (run.get("head_repository") or {}).get("full_name") != repo
    ):
        return None

    sha = run.get("head_sha", "")

    if not re.fullmatch(r"[a-f0-9]{40}", sha):
        raise ValueError("SHA invalido")

    return sha, int(run["run_number"])


def current_image(service):
    return execute(
        "docker", "service", "inspect",
        "--format",
        "{{.Spec.TaskTemplate.ContainerSpec.Image}}",
        f"tienda_ms-{service}",
    )


def check_endpoint(service, port):
    url = f"http://127.0.0.1:{port}/api/{service}"

    for attempt in range(12):
        try:
            with urllib.request.urlopen(url, timeout=10) as response:
                if response.status == 200:
                    return True
        except Exception:
            pass

        time.sleep(5)

    return False


def read_state(service):
    path = STATE_DIR / f"{service}.json"

    if not path.exists():
        return {}

    return json.loads(path.read_text())


def save_state(service, sha, status, run_number):
    STATE_DIR.mkdir(mode=0o700, parents=True, exist_ok=True)

    path = STATE_DIR / f"{service}.json"
    temporary = path.with_suffix(".tmp")

    temporary.write_text(json.dumps({
        "sha": sha,
        "status": status,
        "run_number": run_number,
    }))

    temporary.chmod(0o600)
    temporary.replace(path)


def deploy(service, port, dry_run=False):
    release = latest_successful_commit(service)

    if not release:
        log(f"{service}: sin ejecuciones validas")
        return

    sha, run_number = release

    repository = (
        f"ghcr.io/{OWNER}/jvy0101-tienda-ms-{service}"
    )

    image = f"{repository}:{sha}"
    previous = current_image(service)

    log(f"{service}: version disponible {sha}")
    log(f"{service}: imagen actual {previous}")

    if dry_run:
        log(f"{service}: simulacion, sin cambios")
        return

    state = read_state(service)

    if run_number < state.get("run_number", 0):
        log(f"{service}: version antigua descartada")
        return

    if state.get("sha") == sha:
        log(f"{service}: version ya procesada ({state.get('status')})")
        return

    execute("docker", "pull", image)

    digests = json.loads(execute(
        "docker", "image", "inspect",
        "--format", "{{json .RepoDigests}}",
        image,
    ))

    digest = next(
        item for item in digests
        if item.startswith(repository + "@sha256:")
    )

    if previous == digest:
        save_state(service, sha, "success", run_number)
        log(f"{service}: ya actualizado")
        return

    name = f"tienda_ms-{service}"

    try:
        log(f"{service}: iniciando despliegue")

        execute(
            "docker", "service", "update",
            "--with-registry-auth",
            "--image", digest,
            "--update-failure-action", "rollback",
            "--detach=false",
            name,
        )

        if current_image(service) != digest:
            raise RuntimeError("Imagen desplegada incorrecta")

        if not check_endpoint(service, port):
            raise RuntimeError("Endpoint no disponible")

        save_state(service, sha, "success", run_number)
        log(f"{service}: DESPLIEGUE EXITOSO")

    except Exception:
        save_state(service, sha, "failed", run_number)
        log(f"{service}: error, verificando restauracion")

        if current_image(service) != previous:
            execute(
                "docker", "service", "rollback",
                "--detach=false", name,
            )

        if not check_endpoint(service, port):
            log(f"{service}: ALERTA, revisar restauracion")

        raise


def main():
    dry_run = "--dry-run" in sys.argv
    failed = False

    for service, port in SERVICES.items():
        try:
            deploy(service, port, dry_run)
        except Exception as error:
            log(f"{service}: ERROR: {error}")
            failed = True

    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
