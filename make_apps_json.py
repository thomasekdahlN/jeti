#!/usr/bin/env python3
"""Write Apps.json, the app list that lets Jeti Studio install the apps from this repository.

Usage: python3 make_apps_json.py [base address]

The apps come from Apps.csv. The .lc files are compiled with Jeti Studio. Nothing is written if one
is missing or older than its .lua source, so old code is never published by mistake.

       python3 make_apps_json.py --sounds
writes jeti-sounds.zip with only the sound folder, for people who want the voices without the apps.
"""
import datetime
import glob
import hashlib
import json
import os
import sys
import zipfile
from email.utils import format_datetime
from urllib.parse import quote

BASE = "https://thomasekdahln.github.io/jeti/"
# Not needed on the transmitter. Keep in line with pack_for_jeti_appstore.sh
SKIP_FOLDERS = ("ecu/Arduino", "ecu/docs/screenshots")
SKIP_FILES = (".DS_Store", "ecu/lib/fakesensor.lc")
# Libraries that no app loads, so they do not have to be compiled
UNUSED_LIBS = ("ecu/lib/ecuvhelper", "ecu/lib/fakesensor")


def app_files(entries):
    """All files of an app, as paths from the repository root."""
    for entry in entries:
        if not os.path.isdir(entry):
            yield entry
            continue
        for folder, folders, names in os.walk(entry):
            folders[:] = sorted(d for d in folders if f"{folder}/{d}" not in SKIP_FOLDERS)
            for name in sorted(names):
                path = f"{folder}/{name}"
                if name not in SKIP_FILES and path not in SKIP_FILES and not name.endswith(".lua"):
                    yield path


def sounds():
    """Fixed times and order, so the archive only changes when a sound does."""
    names = sorted(n for n in os.listdir("sound") if n.endswith(".wav"))
    with zipfile.ZipFile("jeti-sounds.zip", "w", zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for name in names:
            with open(f"sound/{name}", "rb") as f:
                archive.writestr(zipfile.ZipInfo(f"sound/{name}", (2000, 1, 1, 0, 0, 0)), f.read(), zipfile.ZIP_DEFLATED)
    print(f"jeti-sounds.zip: {len(names)} sounds, {os.path.getsize('jeti-sounds.zip') / 1e6:.1f} MB")


def main():
    os.chdir(os.path.dirname(os.path.abspath(__file__)))
    if "--sounds" in sys.argv:
        sounds()
        return
    base = (sys.argv[1] if len(sys.argv) > 1 else BASE).rstrip("/") + "/"

    def address(path):
        return base + quote(path)

    with open("Apps.csv", encoding="utf-8") as f:
        rows = [line.strip().split(";") for line in f.read().splitlines()[1:] if line.strip()]

    problems, apps = [], []
    for name, author, version, hardware, date, description, entries, icon in rows:
        entries = entries.split(",")
        compiled = [e for e in entries if e.endswith(".lc")]
        for source in sorted(s for e in entries for s in glob.glob(f"{e}/lib/*.lua")):
            if source[:-4] not in UNUSED_LIBS:
                compiled.append(source[:-4] + ".lc")
        for lc in compiled:
            source = lc[:-3] + ".lua"
            if not os.path.isfile(lc):
                problems.append(f"{lc} is missing - compile {source} with Jeti Studio")
            elif os.path.getmtime(source) > os.path.getmtime(lc):
                problems.append(f"{lc} is older than {source} - compile it again with Jeti Studio")
        if problems:
            continue

        files = []
        for path in app_files(entries):
            with open(path, "rb") as f:
                data = f.read()
            files.append({"url": address(path), "destination": "Apps/" + path,
                          "size": len(data), "hash": hashlib.sha1(data).hexdigest()})
        released = datetime.datetime.strptime(date, "%d-%m-%Y").replace(tzinfo=datetime.timezone.utc)
        apps.append({
            "id": 0, "name": json.loads(name), "author": author, "version": json.loads(version),
            "hw": [int(code) for code in hardware.split(",")],
            "releaseDate": format_datetime(released),
            "description": {k: address(v) for k, v in json.loads(description).items()},
            "previewIcon": address(icon), "files": files,
        })

    if problems:
        sys.exit("\n".join("ERROR: " + p for p in problems) + "\nApps.json was not written.")
    with open("Apps.json", "w", encoding="utf-8") as f:
        json.dump({"applications": apps}, f, indent=1, ensure_ascii=False)
        f.write("\n")
    for app in apps:
        print(f"{app['name']['en']} {app['version']}: {len(app['files'])} files, "
              f"{sum(x['size'] for x in app['files']) / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
