"""Exercise the extracted preview and a local rollback in an isolated install."""
import hashlib
import json
import os
from pathlib import Path
import platform
import plistlib
import shutil
import subprocess
import tempfile
import time

system = platform.system()
name = {"Darwin": "macos.zip", "Linux": "linux.tar.gz", "Windows": "windows.zip"}[system]
out = Path(__file__).resolve().parents[1] / "out"
version = (out.parent / "VERSION").read_text().strip()
archive = out / name
prior = Path(os.environ.get("BLOOD_PREVIOUS_PACKAGE", str(archive))).resolve(strict=True)
checksum = hashlib.sha256(archive.read_bytes()).hexdigest()
(out / (name + ".sha256")).write_text(f"{checksum}  {name}\n")
evidence = {"system": system, "arch": platform.machine(), "sha256": checksum, "probes": []}

with tempfile.TemporaryDirectory(prefix="Blood release ", dir="/private/tmp" if system == "Darwin" else None) as directory:
    root = Path(directory)
    env = {**os.environ, "HOME": str(root), "USERPROFILE": str(root),
           "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": os.devnull}
    env.pop("LD_LIBRARY_PATH", None)
    if system == "Windows":
        env["BLOOD_UI_FORCE_WARP"] = "1"
    if system == "Linux":
        runtime = root / "runtime"
        runtime.mkdir(mode=0o700)
        env["XDG_RUNTIME_DIR"] = str(runtime)

    def run(*args):
        return subprocess.run(args, cwd=root, env=env, check=True, timeout=60,
                              stdout=subprocess.PIPE).stdout

    checkout = root / "Fixture with spaces"
    run("git", "init", "-b", "main", checkout)
    (checkout / "notes.txt").write_text("Test the installed package\n")
    run("git", "-C", checkout, "add", "--", "notes.txt")
    def git(*args):
        return run("git", "-C", checkout, "-c", "user.name=Fixture", "-c",
                   "user.email=fixture@example.invalid", "-c", "commit.gpgsign=false",
                   "-c", "core.hooksPath=" + os.devnull, *args)

    # The replay snapshot arrives 3.4 s into the animation. A one-commit
    # fixture would already be finished and never exercise the player.
    git("commit", "-m", "First commit")
    for index in range(5):
        git("commit", "--allow-empty", "-m", f"Checkpoint {index + 1}")
    git("switch", "-q", "-c", "forecast")
    (checkout / "forecast.txt").write_text("Cloudy\n")
    git("add", "--", "forecast.txt")
    git("commit", "-m", "Record a forecast")
    git("switch", "-q", "main")
    git("merge", "--no-ff", "-m", "Merge forecast", "forecast")
    evidence["fixtureCommits"] = int(git("rev-list", "--count", "HEAD"))

    def unpack(folder, source):
        folder.mkdir()
        if system == "Darwin":
            run("ditto", "-x", "-k", source, folder)
        else:
            shutil.unpack_archive(source, folder)

    def probe(folder, stage):
        binary = folder
        if system == "Darwin":
            app = folder / "Bloodline.app"
            if not app.is_dir() and stage != "replacement":
                app = folder / "Git Lizard Blood.app"
            run("codesign", "--verify", "--deep", "--strict", app)
            binary = app / "Contents/MacOS"
            with (app / "Contents/Info.plist").open("rb") as stream:
                metadata = plistlib.load(stream)
            if metadata["CFBundleIdentifier"] != "com.gitlizard.blood.preview":
                raise RuntimeError("Unexpected preview application identifier")
            if stage == "replacement":
                if metadata["CFBundleShortVersionString"] != version:
                    raise RuntimeError("Unexpected Bloodline version")
                if {entry.name for entry in binary.iterdir()} != {"gg", "lizard"}:
                    raise RuntimeError("Expected only the two Blood executables")
                for exe in (binary / "gg", binary / "lizard"):
                    links = run("otool", "-L", exe).decode().splitlines()[1:]
                    paths = [line.strip().split(" (compatibility version", 1)[0] for line in links]
                    if not paths or any(not path.startswith(("/System/Library/", "/usr/lib/"))
                                        or "libswift" in path.lower() for path in paths):
                        raise RuntimeError(f"Unexpected runtime linked by {exe.name}")
                    evidence.setdefault("systemLibraries", {})[exe.name] = paths
                if not (app / "Contents/Resources/LICENSE").is_file():
                    raise RuntimeError("Missing distribution license")
                if metadata["CFBundleName"] != "Bloodline" or not (app / "Contents/Resources/Bloodline.icns").is_file():
                    raise RuntimeError("Missing Bloodline name or artwork")
                for folder_name in ("Documents", "Desktop", "Downloads"):
                    if not metadata.get(f"NS{folder_name}FolderUsageDescription"):
                        raise RuntimeError(f"Missing {folder_name} access explanation")
        suffix = ".exe" if system == "Windows" else ""
        gg = binary / ("gg" + suffix)
        app = binary / ("lizard" + suffix)
        if not app.is_file() or not gg.is_file():
            raise RuntimeError("Incomplete package")
        if stage == "replacement" and system != "Darwin":
            if not (binary / "LICENSE").is_file():
                raise RuntimeError("Missing distribution license")
            if system == "Linux":
                if (binary / "VERSION").read_text().strip() != version:
                    raise RuntimeError("Unexpected Linux preview version")
                if (binary / "bloodline").resolve(strict=True) != app:
                    raise RuntimeError("Bloodline launcher does not target the bundled app")
            if system == "Windows":
                for program, subsystem in ((app, 2), (gg, 3)):
                    # Check the installed GUI/console distinction before launch.
                    pe = program.read_bytes()
                    offset = int.from_bytes(pe[60:64], "little")
                    header = pe[offset:offset+94]
                    if (header[:6] != b"PE\0\0\x64\x86" or header[24:26] != b"\x0b\x02"
                            or int.from_bytes(header[92:94], "little") != subsystem):
                        raise RuntimeError(f"Wrong PE architecture or subsystem for {program.name}")
                    metadata = json.loads(run("powershell.exe", "-NoProfile", "-NonInteractive", "-Command",
                        "(Get-Item -LiteralPath '" + str(program).replace("'", "''") +
                        "').VersionInfo | Select-Object ProductName, ProductVersion | ConvertTo-Json -Compress"))
                    if metadata["ProductName"] != "Bloodline" or metadata["ProductVersion"] not in (version, version + ".0"):
                        raise RuntimeError(f"Unexpected product metadata on {program.name}")
        json.loads(run(gg, "status", checkout, "--json"))
        legacy = system == "Darwin" and metadata["CFBundleVersion"] == "1"
        run("node", Path(__file__).with_name("requests.mjs").resolve(), gg, *(["--build-1"] if legacy else []))
        if not legacy:
            run("node", Path(__file__).with_name("tasks.mjs").resolve(), gg)
        item = {"stage": stage, "cli": True, "desktopRender": False}
        item["executableSHA256"] = hashlib.sha256(app.read_bytes()).hexdigest()
        item["cliSHA256"] = hashlib.sha256(gg.read_bytes()).hexdigest()
        if system == "Windows":
            item["authenticode"] = run("powershell.exe", "-NoProfile", "-NonInteractive", "-Command",
                "Get-AuthenticodeSignature -LiteralPath '" + str(app).replace("'", "''") + "' | Select-Object -ExpandProperty Status").decode().strip()
        elif system == "Linux":
            item["signature"] = "unsigned preview"
        if system == "Darwin":
            item["signature"] = "codesign verified"
            item["notarization"] = "unverified"
            item["version"] = metadata["CFBundleShortVersionString"]
            item["build"] = int(metadata["CFBundleVersion"])
        frame = root / f"{stage}.png"
        start = time.perf_counter()
        run(app, "--read-only", "--render", frame, checkout)
        data = frame.read_bytes()
        if not data.startswith(b"\x89PNG\r\n\x1a\n") or not data.endswith(b"IEND\xaeB\x60\x82"):
            raise RuntimeError("Missing or incomplete desktop frame")
        item.update(desktopRender=True, startupAndRenderSeconds=round(time.perf_counter()-start, 3))
        if stage == "replacement":
            item["version"] = version
            item["views"] = []
            for view in ("narrow", "contrast", "bloodline-flat", "bloodline-replay", "bloodline-trace"):
                target = root / f"{view}.png"
                run(app, "--read-only", "--view", view, "--render", target, checkout)
                if not target.read_bytes().endswith(b"IEND\xaeB\x60\x82"):
                    raise RuntimeError(f"Incomplete frame for {view}")
                item["views"].append(view)
        if run("git", "-C", checkout, "status", "--porcelain"):
            raise RuntimeError("Installed preview changed checkout")
        evidence["probes"].append(item)

    current = root / "Installed"
    previous = root / "Previous"
    candidate = root / "Candidate"
    unpack(current, prior)
    probe(current, "installed")
    unpack(candidate, archive)
    original = evidence["probes"][0]
    evidence["previousSHA256"] = hashlib.sha256(prior.read_bytes()).hexdigest()
    evidence["distinctPackages"] = evidence["previousSHA256"] != checksum

    # A damaged candidate must not displace the installed version. The
    # post-swap check is also guarded, in case a launch or a probe fails.
    def replace_and_restore(candidate, stage):
        current.rename(previous)
        try:
            candidate.rename(current)
            probe(current, stage)
        finally:
            if current.exists():
                current.rename(candidate)
            previous.rename(current)

    broken = root / "Incomplete"
    broken.mkdir()
    try:
        replace_and_restore(broken, "incomplete")
    except (FileNotFoundError, RuntimeError, subprocess.CalledProcessError):
        evidence["incompleteRejected"] = True
    else:
        raise RuntimeError("An incomplete installation was accepted")
    probe(current, "recovered")
    replace_and_restore(candidate, "replacement")
    probe(current, "restored")
    for item in evidence["probes"]:
        if item["stage"] == "replacement":
            if system == "Darwin" and prior != archive.resolve() and item["build"] <= original["build"]:
                raise RuntimeError("Expected a newer build for the upgrade drill")
        elif any(item[key] != original[key] for key in ("executableSHA256", "cliSHA256")):
            raise RuntimeError("Rollback did not restore the previous binary")

report = json.dumps(evidence, indent=2)
(out / "install-evidence.json").write_text(report + "\n")
print(report)
