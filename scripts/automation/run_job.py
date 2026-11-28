"""Run the reviewed job inside Blender under the standard Sandbox account."""

import json
from pathlib import Path
import runpy

import bpy


def main():
    input_dir = Path(__file__).resolve().parent
    output_dir = input_dir.parent / "output"
    manifest = json.loads((input_dir / "job.json").read_text(encoding="utf-8-sig"))
    report = {"run_id": manifest["run_id"], "status": "failed"}
    try:
        if bpy.app.online_access or bpy.context.preferences.filepaths.use_scripts_auto_execute:
            raise RuntimeError("Blender must start offline with auto-run disabled.")
        data_path = input_dir / "input.json"
        inputs = json.loads(data_path.read_text(encoding="utf-8-sig")) if data_path.exists() else {}
        if not isinstance(inputs, dict):
            raise ValueError("The optional JSON input must contain an object.")
        job = runpy.run_path(str(input_dir / "job.py"))
        details = job["run"](inputs, output_dir / "artifacts")
        if not isinstance(details, dict):
            raise TypeError("run() must return an object with job details.")
        report.update(status="passed", details=details)
        serialized = json.dumps(report, indent=2, allow_nan=False)
        if len(serialized.encode("utf-8")) > 65536:
            raise ValueError("Job details exceed the 64 KiB report limit.")
    except Exception as error:
        report = {
            "run_id": manifest["run_id"],
            "status": "failed",
            "error_type": type(error).__name__,
            "error": str(error)[:2048],
        }
        serialized = json.dumps(report, indent=2)
    with (output_dir / "job-result.json").open("x", encoding="utf-8") as stream:
        stream.write(serialized)
    if report["status"] == "failed":
        raise RuntimeError(report["error"])


if __name__ == "__main__":
    main()
