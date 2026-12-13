#!/usr/bin/env python3
"""Download models into ai/models/ (gitignored). Needs internet once; the game never does.

    python ai/get_model.py ov OpenVINO/Qwen2.5-1.5B-Instruct-int4-ov     # ready-made OpenVINO model
    python ai/get_model.py hf Qwen/Qwen2.5-1.5B-Instruct                 # original weights (benchmark baseline)
    python ai/get_model.py export Qwen/Qwen2.5-1.5B-Instruct --weight-format int4   # convert it yourself
    python ai/get_model.py list                                          # what's here, and sizes

Suggested sizes to compare in Step 1 (all exist in the Hugging Face "OpenVINO" org,
checked Dec 2026; licences: Qwen2 / Qwen2.5 Apache-2.0, Phi-3.5 MIT):
    small   OpenVINO/Qwen2-0.5B-Instruct-int4-ov
    medium  OpenVINO/Qwen2.5-1.5B-Instruct-int4-ov
    large   OpenVINO/Phi-3.5-mini-instruct-int4-ov       (3.8B)

For the before/after benchmark use the same model in both setups, e.g. the "hf" and
"ov" commands above for Qwen2.5-1.5B-Instruct (or "export" to make the INT4 copy yourself).
Needs: pip install -r ai/requirements-bench.txt
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
os.environ["OPENVINO_TELEMETRY_OPTOUT"] = "1"

import argparse  # noqa: E402
import subprocess  # noqa: E402

from cityai.benchutil import folder_size_gb  # noqa: E402
from cityai.settings import AI_DIR  # noqa: E402

MODELS = AI_DIR / "models"


def download(repo, dest):
    from huggingface_hub import snapshot_download
    dest.parent.mkdir(parents=True, exist_ok=True)
    print(f"downloading {repo} -> {dest}")
    snapshot_download(repo_id=repo, local_dir=str(dest))
    print(f"done: {folder_size_gb(dest):.2f} GB on disk")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    for name in ("ov", "hf"):
        p = sub.add_parser(name)
        p.add_argument("repo")
        p.add_argument("--name", help="folder name (default: last part of the repo id)")
    p = sub.add_parser("export")
    p.add_argument("repo")
    p.add_argument("--weight-format", default="int4", choices=("int4", "int8", "fp16"))
    p.add_argument("--name")
    sub.add_parser("list")
    args = ap.parse_args(argv)

    if args.cmd == "list":
        found = False
        for d in sorted(MODELS.glob("*")) + sorted((MODELS / "hf").glob("*")):
            if d.is_dir() and d.name != "hf":
                kind = "OpenVINO" if (d / "openvino_model.xml").exists() else "Hugging Face"
                print(f"{folder_size_gb(d):6.2f} GB  {kind:12}  {d}")
                found = True
        if not found:
            print(f"no models in {MODELS}")
        return 0

    name = args.name or args.repo.rstrip("/").split("/")[-1]
    if args.cmd == "ov":
        download(args.repo, MODELS / name)
    elif args.cmd == "hf":
        download(args.repo, MODELS / "hf" / name)
    else:
        dest = MODELS / (args.name or f"{name}-{args.weight_format}-ov")
        cmd = ["optimum-cli", "export", "openvino", "--model", args.repo, "--task", "text-generation-with-past",
               "--weight-format", args.weight_format, str(dest)]
        print(" ".join(cmd))
        rc = subprocess.call(cmd)
        if rc == 0:
            print(f"done: {folder_size_gb(dest):.2f} GB on disk")
        return rc
    return 0


if __name__ == "__main__":
    sys.exit(main())
