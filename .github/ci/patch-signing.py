"""
Patches the release build type to explicitly use the debug signing config.
This ensures every release APK is signed with the same stable certificate,
preventing "App not installed as package appears to be invalid" errors
on Android 16 and other versions where Gradle's default debug fallback
may generate an ephemeral certificate.
"""

import sys
path = sys.argv[1]
src = open(path).read()
is_kts = path.endswith(".kts")

# Find the release build type block.
# Handle both Groovy DSL ("release {") and Kotlin DSL ("getByName("release") {").
marker = 'getByName("release")' if is_kts else "release {"
marker_idx = src.find(marker)
if marker_idx == -1:
    raise SystemExit(f"could not find a release buildType block in {path} to patch")

# Find the opening brace of the release block.
if is_kts:
    open_brace_idx = src.find("{", marker_idx + len(marker))
else:
    # Groovy DSL: marker is "release {", brace is at the end of the marker.
    open_brace_idx = marker_idx + len("release {") - 1

# Use brace-counting to find the matching closing brace of the release block.
open_count = 1
close_idx = open_brace_idx + 1
while close_idx < len(src) and open_count > 0:
    if src[close_idx] == "{":
        open_count += 1
    elif src[close_idx] == "}":
        open_count -= 1
    close_idx += 1

# Extract the release block content.
release_block = src[open_brace_idx:close_idx]

# Only check the release block for the existing signing config, not the entire file.
# (The debug block may already have signingConfig, which should NOT cause a skip.)
already_in_release = (
    'signingConfig = signingConfigs.getByName("debug")' in release_block
    or "signingConfig signingConfigs.debug" in release_block
)
if already_in_release:
    print("Release buildType already points at the debug signingConfig - no patch needed")
else:
    if is_kts:
        snippet = chr(10) + '            signingConfig = signingConfigs.getByName("debug")'
    else:
        snippet = chr(10) + '            signingConfig signingConfigs.debug'
    # Insert the snippet right after the opening brace of the release block.
    src = src[:open_brace_idx + 1] + snippet + src[open_brace_idx + 1:]
    open(path, "w").write(src)
    print("Patched the release buildType to use the debug signingConfig")
