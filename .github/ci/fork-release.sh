#!/usr/bin/env bash
# The fork still builds Eclipse 4.40. Its Maven snapshots and I-build repository
# can expire. Use the corresponding release commit and verify both input files.
set -euo pipefail
dir=$(realpath -m "${1:-../eclipse-platform-parent}")
base='https://raw.githubusercontent.com/eclipse-platform/eclipse.platform.releng.aggregator/0cc158ecd52bb57974704dc74dbacd81dbc01b99'
mkdir -p "$dir"
cd "$dir"
if [[ ${2:-setup} != install ]]; then
  curl -fsSL --max-time 90 "$base/eclipse-platform-parent/pom.xml" -o pom.xml
  curl -fsSL --max-time 90 "$base/eclipse.platform.releng.prereqs.sdk/eclipse-sdk-prereqs.target" -o eclipse-sdk-prereqs.target
  printf '%s\n' "$base/eclipse-platform-parent/pom.xml" > parent-url.txt
fi
sha256sum --check <<'DIGESTS'
b88ebd2dc425e19d4edc3febf863695aed7ed6a4ba3868cf5b844adcfe9ed656  pom.xml
64b39e3ab3fda90076cd7919b1c14be15543f90ee447f34fabc546d6fae00d4b  eclipse-sdk-prereqs.target
DIGESTS
if [[ ${2:-setup} == fetch ]]; then exit 0; fi
# The upstream version check forces Maven snapshot updates. A locally
# installed SNAPSHOT can still resolve to a removed timestamped artifact.
# Point only the CI parent copy at the verified file through Tycho's file input.
python3 - "${3:-$dir}" <<'PY'
from pathlib import Path
import sys
from xml.sax.saxutils import escape

directory = Path(sys.argv[1])
target = Path("eclipse-sdk-prereqs.target").resolve(strict=True)
source = Path("pom.xml").read_text(encoding="utf-8")
coordinate = """<artifact>
              <groupId>org.eclipse</groupId>
              <artifactId>eclipse-sdk-prereqs</artifactId>
              <version>4.40.0-SNAPSHOT</version>
            </artifact>"""
if source.count(coordinate) != 1:
    raise SystemExit("Expected one matching Eclipse SDK target in the release parent")
prepared = source.replace(coordinate, f"<file>{escape(str(target))}</file>")
(directory / "pom.xml").write_text(prepared, encoding="utf-8")
PY
echo "MAVEN_ARGS=${MAVEN_ARGS:-} -Declipse-sdk-repo=https://download.eclipse.org/eclipse/updates/4.40/R-4.40-202606010713/" >> "${GITHUB_ENV:?}"
