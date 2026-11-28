"""Exercise failure reporting after a job has created a partial artifact."""


def run(inputs, output_dir):
    (output_dir / "verification.blend").write_bytes(b"intentional partial artifact")
    raise RuntimeError("Phase 3 controlled failure after writing a partial artifact.")
