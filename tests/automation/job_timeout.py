"""Exercise the guest launcher's deadline after creating a partial artifact."""

from time import sleep


def run(inputs, output_dir):
    (output_dir / "verification.blend").write_bytes(b"intentional timeout fixture")
    sleep(90)
    return {"wait_completed": True}
