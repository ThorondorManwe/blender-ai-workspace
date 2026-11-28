"""Run only as the standard guest user from the Phase 2 Sandbox bootstrap."""

import csv
import json
import os
from pathlib import Path
import socket
import subprocess
import sys

import bpy


def require(condition, failure):
    if not condition:
        raise RuntimeError(failure)


def whoami_rows(option):
    whoami = Path(os.environ["SystemRoot"]) / "System32" / "whoami.exe"
    output = subprocess.check_output([whoami, option, "/fo", "csv", "/nh"])
    return list(csv.reader(output.decode("ascii", errors="ignore").splitlines()))


def route_blocked(family, endpoint):
    # UDP connect looks up a route. No payload is transmitted.
    try:
        with socket.socket(family, socket.SOCK_DGRAM) as probe:
            probe.connect(endpoint)
    except OSError as error:
        # Unsupported protocol/family, missing local address, or network/host unreachable.
        if error.winerror in {10043, 10047, 10049, 10050, 10051, 10064, 10065}:
            return True
        raise
    return False


def run_checks(report):
    input_path = Path(__file__).resolve().parent
    probe = json.loads((input_path / "probe.json").read_text(encoding="utf-8-sig"))
    report["run_id"] = probe["run_id"]

    expected_sid = sys.argv[sys.argv.index("--") + 1]
    (account_name, account_sid), = whoami_rows("/user")
    group_sids = {row[2] for row in whoami_rows("/groups")}
    report["standard_user"] = (
        account_name.casefold().endswith("\\blenderphase2")
        and account_sid == expected_sid
        and "S-1-5-32-545" in group_sids
        and "S-1-5-32-544" not in group_sids
    )
    require(report["standard_user"], "Blender did not start under the expected standard account.")

    report["blender_version"] = bpy.app.version_string
    report["python_version"] = sys.version.split()[0]
    report["default_scene"] = bpy.context.scene.name
    report["online_access"] = bpy.app.online_access
    report["auto_run_scripts"] = bpy.context.preferences.filepaths.use_scripts_auto_execute
    require(not report["online_access"], "Blender online access is enabled.")
    require(not report["auto_run_scripts"], "Blender automatic script execution is enabled.")

    report["ipv4_route_blocked"] = route_blocked(socket.AF_INET, ("192.0.2.1", 9))
    report["ipv6_route_blocked"] = route_blocked(socket.AF_INET6, ("2001:db8::1", 9))
    require(report["ipv4_route_blocked"] and report["ipv6_route_blocked"],
            "Blender could establish a route to a test address.")

    try:
        with (input_path / "worker-write-probe.txt").open("x", encoding="utf-8"):
            pass
    except PermissionError:
        report["guest_input_write_denied"] = True
    else:
        raise RuntimeError("The guest input directory accepted a write.")

    try:
        Path(probe["host_canary"]).read_bytes()
    except (FileNotFoundError, PermissionError):
        report["host_canary_inaccessible"] = True
    else:
        raise RuntimeError("Blender could read the unmapped host canary.")


def main():
    output = Path(r"C:\BlenderPhase2Local\output\blender-checks.json")
    report = {"status": "failed"}
    try:
        run_checks(report)
        report["status"] = "passed"
    except Exception as error:
        report["error"] = str(error)
        raise
    finally:
        with output.open("x", encoding="utf-8") as stream:
            json.dump(report, stream, indent=2)


if __name__ == "__main__":
    main()
