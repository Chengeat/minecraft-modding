#!/usr/bin/env bash
# Detect the Minecraft mod platform and key version info of a project.
# Usage: ./detect-platform.sh [project-root]
# Default project root is the current directory.

set -uo pipefail

ROOT="${1:-.}"
if [ ! -d "$ROOT" ]; then
    echo "Error: project root does not exist: $ROOT" >&2
    exit 1
fi
ROOT="$(cd "$ROOT" && pwd)"

echo "=== Minecraft Mod Platform Detection ==="
echo "Project root: $ROOT"
echo

# Collect build files that can reveal platform and version.
CANDIDATES=(gradle.properties build.gradle build.gradle.kts settings.gradle settings.gradle.kts)
FOUND=()
for name in "${CANDIDATES[@]}"; do
    if [ -f "$ROOT/$name" ]; then
        FOUND+=("$ROOT/$name")
    fi
done

if [ "${#FOUND[@]}" -eq 0 ]; then
    echo "Platform: UNKNOWN"
    echo "Reason: none of gradle.properties / build.gradle / settings.gradle was found."
    echo "Hint: pass the mod project root as the first argument."
    exit 2
fi

CONTENT=""
for file in "${FOUND[@]}"; do
    CONTENT+="$(cat "$file")"$'\n'
done

# Detect platform. Order matters: NeoForge strings contain "forge".
PLATFORM="UNKNOWN"
EVIDENCE="none"
if printf '%s\n' "$CONTENT" | grep -qiE 'net\.neoforged|neoforge'; then
    PLATFORM="NeoForge"
    EVIDENCE="net.neoforged / neoforge in build files"
elif printf '%s\n' "$CONTENT" | grep -qiE 'net\.minecraftforge|minecraftforge'; then
    PLATFORM="Forge"
    EVIDENCE="net.minecraftforge / minecraftforge in build files"
elif printf '%s\n' "$CONTENT" | grep -qiE 'fabric'; then
    PLATFORM="Fabric"
    EVIDENCE="fabric keyword in build files"
fi

# Extract a key=value property from the collected content.
extract_prop() {
    printf '%s\n' "$CONTENT" \
        | grep -iE "^[[:space:]]*${1}[[:space:]]*=" \
        | head -n 1 \
        | sed -E 's/^[^=]*=[[:space:]]*//; s/[[:space:]]+$//' \
        | tr -d '\047\042'
}

MC_VERSION="$(extract_prop 'minecraft_version')"
LOADER_VERSION="$(extract_prop 'loader_version')"
if [ -z "$LOADER_VERSION" ]; then
    LOADER_VERSION="$(extract_prop 'neoforge_version')"
fi
if [ -z "$LOADER_VERSION" ]; then
    LOADER_VERSION="$(extract_prop 'fabric_loader_version')"
fi
if [ -z "$LOADER_VERSION" ]; then
    LOADER_VERSION="$(extract_prop 'forge_version')"
fi

JAVA_VERSION="$(extract_prop 'java_version')"
if [ -z "$JAVA_VERSION" ]; then
    JAVA_VERSION="$(extract_prop 'java_toolchain')"
fi
MAPPINGS="$(extract_prop 'mappings')"
MOD_ID="$(extract_prop 'mod_id')"
if [ -z "$MOD_ID" ]; then
    MOD_ID="$(extract_prop 'modid')"
fi

# Detect mod metadata files.
METADATA=()
for path in \
    "src/main/resources/neoforge.mods.toml" \
    "src/main/resources/META-INF/mods.toml" \
    "src/main/resources/fabric.mod.json"; do
    if [ -f "$ROOT/$path" ]; then
        METADATA+=("$path")
    fi
done

# If build files were inconclusive, fall back to metadata files.
if [ "$PLATFORM" = "UNKNOWN" ]; then
    for path in "${METADATA[@]}"; do
        case "$path" in
            *neoforge.mods.toml)
                PLATFORM="NeoForge"
                EVIDENCE="neoforge.mods.toml found"
                break
                ;;
            *mods.toml)
                PLATFORM="Forge"
                EVIDENCE="META-INF/mods.toml found"
                break
                ;;
            *fabric.mod.json)
                PLATFORM="Fabric"
                EVIDENCE="fabric.mod.json found"
                break
                ;;
        esac
    done
fi

show() {
    if [ -n "$1" ]; then
        printf '%s\n' "$1"
    else
        printf '%s\n' "(not extracted)"
    fi
}

echo "Platform:          $PLATFORM"
echo "Evidence:          $EVIDENCE"
echo "Minecraft version: $(show "$MC_VERSION")"
echo "Loader version:    $(show "$LOADER_VERSION")"
echo "Java version:      $(show "$JAVA_VERSION")"
echo "Mappings:          $(show "$MAPPINGS")"
echo "Mod ID:            $(show "$MOD_ID")"
echo

echo "Build files used:"
for file in "${FOUND[@]}"; do
    echo "  - ${file#"$ROOT"/}"
done
echo

echo "Metadata files:"
if [ "${#METADATA[@]}" -gt 0 ]; then
    for path in "${METADATA[@]}"; do
        echo "  - $path"
    done
else
    echo "  - (none found; check the project layout)"
fi
echo

# Warn when metadata disagrees with the build-file verdict.
if [ "$PLATFORM" = "NeoForge" ]; then
    for path in "${METADATA[@]}"; do
        case "$path" in
            *fabric.mod.json)
                echo "Warning: Fabric metadata found in a NeoForge project (multi-loader layout?)."
                ;;
        esac
    done
fi

if [ "$PLATFORM" = "UNKNOWN" ]; then
    echo "Result: UNKNOWN. Inspect the build files manually before writing any code."
    exit 3
fi

echo "Result: detected $PLATFORM. Verify the versions above before writing any code."
exit 0
