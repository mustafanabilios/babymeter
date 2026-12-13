"""Copy (with the new site links) + build 122, review prep, then submit, in one run."""
import os, subprocess, sys
env = dict(os.environ, ONLY="copy")
for script, e in (("asc_apply.py", env), ("asc_review_prep.py", os.environ), ("asc_submit.py", os.environ)):
    print(f"######## {script}", flush=True)
    r = subprocess.run([sys.executable, script], env=e)
    if r.returncode:
        sys.exit(f"{script} failed: stopping before the next step")
