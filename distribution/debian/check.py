#!/usr/bin/env python3
"""Validate a set of staged desktop packages without installing them."""
import argparse
import io
from pathlib import Path
import subprocess
import tarfile


def check(build, output):
    repo = Path(__file__).resolve().parents[2]
    apps = [line.split()[0] for line in (repo / "core/components.tsv").read_text().splitlines()]
    version = (repo / "VERSION").read_text().strip()
    arch = subprocess.check_output(["dpkg", "--print-architecture"], text=True).strip()
    owners = {}
    components = ["design", *apps, "setup", "shell"]
    for component in components:
        name = f"waveos-{component}"
        deb = output / f"{name}_{version}_{arch}.deb"
        fields = subprocess.check_output(
            ["dpkg-deb", "-f", deb, "Package", "Version", "Architecture", "Depends"], text=True)
        metadata = dict(line.split(": ", 1) for line in fields.splitlines())
        for key, value in (("Package", name), ("Version", version), ("Architecture", arch)):
            if metadata[key] != value:
                raise ValueError(f"{deb} has unexpected {key}")
        if component != "design" and f"waveos-design (= {version})" not in metadata["Depends"].split(", "):
            raise ValueError(f"{name} lacks its matching design runtime")
        data = subprocess.check_output(["dpkg-deb", "--fsys-tarfile", deb])
        entries = {}
        with tarfile.open(fileobj=io.BytesIO(data)) as archive:
            for member in archive:
                if member.isdir():
                    continue
                path = "/" + member.name.removeprefix("./")
                if ".." in Path(path).parts or not path.startswith(("/usr/", "/etc/")):
                    raise ValueError(f"{name} contains an unexpected path {path}")
                if path in owners:
                    raise ValueError(f"{path} belongs to both {owners[path]} and {name}")
                if member.uid or member.gid or member.mode & 0o002:
                    raise ValueError(f"{name} has unexpected owner or permissions for {path}")
                owners[path] = name
                entries[path] = member
        expected = set((build / component / "install_manifest.txt").read_text().splitlines())
        if not expected or expected - entries.keys():
            raise ValueError(f"{name} missing installation payload {expected - entries.keys()}")
        if component == "shell":
            for path in ("/usr/lib/systemd/user/waveos-shell.service",
                         "/etc/xdg/autostart/waveos-shell.desktop", "/usr/libexec/waveos-shell-keeper"):
                if path not in entries:
                    raise ValueError(f"missing shell startup file {path}")
        if component != "design":
            binary = entries[f"/usr/bin/{name}"]
            if not binary.isfile() or not binary.mode & 0o111:
                raise ValueError(f"{name} is not executable")
    print(f"Verified {len(components)} packages with {len(owners)} distinct files")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    check(args.build, args.output)
