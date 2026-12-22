"""Turns SVG and HTML into PNG with headless Chrome, a few at a time."""
import os
import shutil
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

CHROME = next(
    (
        c
        for c in (
            os.environ.get("CHROME"),
            r"C:\Program Files\Google\Chrome\Application\chrome.exe",
            "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
            shutil.which("google-chrome"),
            shutil.which("chromium"),
        )
        if c and Path(c).exists()
    ),
    None,
)


def _shoot(job):
    page, out, width, height = job
    out = Path(out).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    out.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as profile:
        subprocess.run(
            [
                CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                "--no-first-run", "--allow-file-access-from-files",
                "--force-device-scale-factor=1", "--force-color-profile=srgb",
                "--default-background-color=00000000",
                f"--user-data-dir={profile}", f"--window-size={width},{height}",
                f"--screenshot={out}", Path(page).resolve().as_uri(),
            ],
            check=True, capture_output=True, timeout=90,
        )
    if not out.exists():
        raise RuntimeError(f"Chrome wrote nothing for {out}")


def shoot(jobs):
    """[jobs] are (page, png, width, height)."""
    if CHROME is None:
        raise SystemExit("Chrome was not found. Set CHROME to its path.")
    with ThreadPoolExecutor(5) as pool:
        list(pool.map(_shoot, jobs))
