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

# First non-empty value among several candidate property names.
extract_any() {
    local key value
    for key in "$@"; do
        value="$(extract_prop "$key")"
        if [ -n "$value" ]; then
            printf '%s\n' "$value"
            return 0
        fi
    done
    return 0
}

MC_VERSION="$(extract_any minecraft_version mc_version minecraftVersion mcVersion)"
MC_NOTE=""

# 1.12.2 (and other ForgeGradle 2.x/3.x) projects often only declare the version
# inside the minecraft { version = "1.12.2-14.23.5.2859" } block.
if [ -z "$MC_VERSION" ]; then
    MC_FORGE_TOKEN="$(printf '%s\n' "$CONTENT" \
        | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?-[0-9]+\.[0-9]+\.[0-9]+(\.[0-9]+)?' \
        | head -n 1)"
    if [ -n "$MC_FORGE_TOKEN" ]; then
        MC_VERSION="${MC_FORGE_TOKEN%%-*}"
        MC_NOTE=" (inferred from <mc>-<forge> version string in build files)"
        if [ -z "${LOADER_VERSION:-}" ]; then
            LOADER_VERSION="${MC_FORGE_TOKEN#*-}"
        fi
    fi
fi

# Last resort: read mcversion from mcmod.info (Forge 1.12.x metadata).
if [ -z "$MC_VERSION" ] && [ -f "$ROOT/src/main/resources/mcmod.info" ]; then
    MC_VERSION="$(grep -oE '"mcversion"[[:space:]]*:[[:space:]]*"[^"]+"' "$ROOT/src/main/resources/mcmod.info" \
        | head -n 1 \
        | sed -E 's/.*"([^"]+)"$/\1/')"
    if [ -n "$MC_VERSION" ]; then
        MC_NOTE=" (from mcmod.info)"
    fi
fi

LOADER_VERSION="${LOADER_VERSION:-$(extract_any loader_version neoforge_version neo_version fabric_loader_version forge_version)}"
JAVA_VERSION="$(extract_any java_version java_toolchain sourceCompatibility)"
MAPPINGS="$(extract_any mappings mappings_version)"
MOD_ID="$(extract_any mod_id modid)"

# Normalize Java values such as "1.8" / "VERSION_1_8" / "17".
case "$JAVA_VERSION" in
    "") ;;
    *VERSION_1_8*|1.8|*1.8.*) JAVA_VERSION="8" ;;
    *VERSION_1_17*|1.17|*1.17.*|17) JAVA_VERSION="17" ;;
    *VERSION_1_21*|1.21|*1.21.*|21) JAVA_VERSION="21" ;;
esac
if [ -z "$JAVA_VERSION" ]; then
    JAVA_VERSION="$(printf '%s\n' "$CONTENT" | grep -oE 'JavaLanguageVersion\.of\([0-9]+\)' | head -n 1 | grep -oE '[0-9]+' || true)"
fi

# Detect mod metadata files.
METADATA=()
for path in \
    "src/main/resources/META-INF/neoforge.mods.toml" \
    "src/main/resources/neoforge.mods.toml" \
    "src/main/resources/META-INF/mods.toml" \
    "src/main/resources/fabric.mod.json" \
    "src/main/resources/mcmod.info"; do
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
            *mcmod.info)
                PLATFORM="Forge"
                EVIDENCE="mcmod.info found (Forge 1.12.x layout)"
                break
                ;;
        esac
    done
fi

# Classify the Minecraft version into an API era with a reference file.
detect_era() {
    case "${1:-}" in
        "") echo "unknown" ;;
        26.*|26) echo "26.x" ;;
        1.21*) echo "1.21.x" ;;
        1.20.5*|1.20.6*) echo "1.20.5-1.20.6" ;;
        1.20*) echo "1.20.x" ;;
        1.19.*|1.19|1.18.*|1.18) echo "1.18.2-1.19.4" ;;
        1.17*) echo "1.17" ;;
        1.16.5*) echo "1.16.5" ;;
        1.16*) echo "1.16.x" ;;
        1.12.2*) echo "1.12.2" ;;
        1.12*) echo "1.12.x" ;;
        *) echo "unknown" ;;
    esac
}

reference_for() {
    local era="$1" platform="$2" mc="$3"
    case "$era" in
        26.x|1.21.x)
            case "$platform" in
                NeoForge) echo "references/neoforge-api.md" ;;
                Fabric) echo "references/fabric-api.md" ;;
                Forge) echo "references/forge-1.20.1-api.md (Forge 1.21.x not verified here; check Forge docs)" ;;
                *) echo "references/platform-matrix.md" ;;
            esac
            ;;
        1.20.5-1.20.6|1.20.x)
            if [ "$platform" = "Forge" ] && [ "$mc" = "1.20.1" ]; then
                echo "references/forge-1.20.1-api.md"
            else
                echo "references/legacy-1.20-api.md"
            fi
            ;;
        1.17|1.16.x|1.12.x) echo "references/platform-matrix.md (unsupported minor version; nearest era file only after manual check)" ;;
        1.18.2-1.19.4) echo "references/legacy-1.19-1.18-api.md" ;;
        1.16.5) echo "references/legacy-1.16.5-api.md" ;;
        1.12.2) echo "references/forge-1.12.2-api.md" ;;
        *) echo "references/platform-matrix.md" ;;
    esac
}

expected_java() {
    case "$1" in
        1.12.2*|1.16.5*) echo "8" ;;
        1.17*) echo "16" ;;
        1.18*|1.19*|1.20.0*|1.20.1*|1.20.2*|1.20.3*|1.20.4*) echo "17" ;;
        1.20.5*|1.20.6*|1.21*|26*) echo "21" ;;
        *) echo "" ;;
    esac
}

ERA="$(detect_era "$MC_VERSION")"
EXPECTED_JAVA="$(expected_java "$MC_VERSION")"
REFERENCE="$(reference_for "$ERA" "$PLATFORM" "$MC_VERSION")"

show() {
    if [ -n "$1" ]; then
        printf '%s\n' "$1"
    else
        printf '%s\n' "(not extracted)"
    fi
}

echo "Platform:          $PLATFORM"
echo "Evidence:          $EVIDENCE"
echo "Minecraft version: $(show "$MC_VERSION")${MC_NOTE}"
echo "Version era:       $ERA"
echo "Loader version:    $(show "$LOADER_VERSION")"
echo "Java version:      $(show "$JAVA_VERSION")"
echo "Mappings:          $(show "$MAPPINGS")"
echo "Mod ID:            $(show "$MOD_ID")"
echo "Expected Java:     $(show "$EXPECTED_JAVA")"
echo "Read first:        $REFERENCE"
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

# Warn when the metadata file does not match the era.
if [ "$ERA" = "1.12.2" ]; then
    for path in "${METADATA[@]}"; do
        case "$path" in
            *mods.toml) echo "Warning: mods.toml found in a 1.12.2 project (mods.toml is 1.13+; 1.12.2 uses mcmod.info)." ;;
        esac
    done
fi

# Warn when Java does not match the era.
if [ -n "$JAVA_VERSION" ] && [ -n "$EXPECTED_JAVA" ] && [ "$JAVA_VERSION" != "$EXPECTED_JAVA" ]; then
    echo "Warning: Java $JAVA_VERSION declared, but MC $MC_VERSION expects Java $EXPECTED_JAVA."
fi

# Warn when metadata disagrees with the build-file verdict.
if [ "$PLATFORM" = "NeoForge" ]; then
    for path in "${METADATA[@]}"; do
        case "$path" in
            *fabric.mod.json)
                echo "Warning: Fabric metadata found in a NeoForge project (multi-loader layout?)."
                ;;
            *neoforge.mods.toml)
                ;;
            *mods.toml)
                if [ "$ERA" = "1.20.5-1.20.6" ] || [ "$ERA" = "1.21.x" ] || [ "$ERA" = "26.x" ]; then
                    echo "Warning: META-INF/mods.toml found, but NeoForge 20.5+ requires META-INF/neoforge.mods.toml."
                fi
                ;;
        esac
    done
fi

if [ "$ERA" = "1.17" ] || [ "$ERA" = "1.16.x" ] || [ "$ERA" = "1.12.x" ]; then
    echo "Warning: MC $MC_VERSION is outside the verified version list (1.12.2, 1.16.5, 1.18.2-1.19.4, 1.20.x, 1.21.x, 26.x). Pick the nearest era file only after manual verification."
fi

if [ "$ERA" != "unknown" ] && [ "$ERA" != "26.x" ] && [ "$ERA" != "1.21.x" ]; then
    echo "Note: MC $MC_VERSION is below 1.21. Load the era reference printed above before writing any code."
fi

if [ "$PLATFORM" = "UNKNOWN" ]; then
    echo "Result: UNKNOWN. Inspect the build files manually before writing any code."
    exit 3
fi

echo "Result: detected $PLATFORM ($ERA). Verify the versions above before writing any code."
exit 0
