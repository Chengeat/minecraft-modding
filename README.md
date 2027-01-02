# Minecraft Modding Skill

A ready-to-use Agent Skill for creating, modifying, debugging, and porting Minecraft Java Edition mods. It supports NeoForge, Fabric, and Forge across the current generation (26.x), 1.21.x, and the legacy lines below 1.21: 1.20.x, 1.19.x / 1.18.x, 1.16.5, and 1.12.2. Coverage includes block/item registration, event and network sync, DataGen, crash triage, and version migration.

中文说明请见 [README_ZH.md](./README_ZH.md)。

## Supported platforms

| Platform | MC versions | Java | Build system | Metadata |
|---|---|---|---|---|
| NeoForge | 26.1 / 26.2, 1.21.1 / 1.21.4 / 1.21.8, 1.20.5–1.20.6 | 21 | NeoForge MDK + Gradle | `META-INF/neoforge.mods.toml` |
| NeoForge | 1.20.2–1.20.4 | 17 | NeoForge MDK (20.2.x / 20.4.x) | `META-INF/mods.toml` |
| Fabric | 26.1 / 26.2, 1.21.x, 1.20.5–1.20.6 | 21 | Fabric Template + Loom | `fabric.mod.json` |
| Fabric | 1.20.1–1.20.4, 1.18.2–1.19.4 | 17 | Fabric Template + Loom | `fabric.mod.json` |
| Fabric | 1.16.5 | 8 | Fabric Template + Loom | `fabric.mod.json` |
| Forge | 1.20.1 | 17 | Forge MDK + ForgeGradle 6 | `META-INF/mods.toml` |
| Forge | 1.20.2 / 1.20.4 / 1.20.6 | 17 / 17 / 21 | Forge MDK (48.x / 49.x / 50.x) | `META-INF/mods.toml` |
| Forge | 1.18.2–1.19.4 | 17 | Forge MDK (40.x–45.x) | `META-INF/mods.toml` |
| Forge | 1.16.5 | 8 | Forge MDK (36.2.x, ForgeGradle 4/5) | `META-INF/mods.toml` |
| Forge | 1.12.2 | 8 | ForgeGradle 2.3 / 3.x (Forge 14.23.5.2859) | `mcmod.info` |

Minecraft switched to calendar version numbers at 26.1 (2026-03). 1.21.x is treated as the previous generation; do not assume 1.21.x code compiles unchanged on 26.x. Forge released builds for 1.20.2–1.21.5 as well, but those ecosystems are small; this skill's verified Forge detail is for 1.20.1, 1.16.5, 1.12.2 and (partially) 1.18.2–1.20.6.

## Quick start

Copy this folder into your skills directory so the agent can discover it:

```bash
# User-level skill (all projects)
cp -r ./minecraft-modding ~/.workbuddy/skills/minecraft-modding

# Or project-level skill (this repository only)
cp -r ./minecraft-modding ./.workbuddy/skills/minecraft-modding
```

Then start a task with any of these prompts:

- "Add a custom block with a model and loot table."
- "My NeoForge mod crashes on startup — read the log."
- "Port my Forge 1.20.1 mod to NeoForge 1.21.x."
- "Add network sync to this item."
- "Run DataGen to generate the models."
- "Fix my 1.16.5 Forge mod — the block properties don't compile."
- "Port my 1.12.2 mod to 1.16.5."
- "My 1.19.2 Fabric mod broke after updating registries."

Chinese prompts work too: "帮我加一个自定义方块", "这个 NeoForge 模组启动就崩溃", "把 Forge 1.20.1 的模组迁到 NeoForge 1.21.x", "1.16.5 的 Forge 方块属性编译不过", "把 1.12.2 模组迁到 1.16.5".

The skill is not meant for pure data packs, Bukkit/Paper plugins, shell scripts, or JSON-only edits with no Java code.

## Directory structure

```text
minecraft-modding/
├── SKILL.md                          # English skill entry point
├── SKILL_ZH.md                       # Chinese skill entry point
├── README.md                         # This file
├── README_ZH.md                      # Chinese overview
├── LICENSE                           # MIT
├── .gitignore
├── references/
│   ├── platform-matrix.md            # Platform / version / Java / build matrix + era routing
│   ├── project-context.md            # How to audit a mod project
│   ├── neoforge-api.md               # NeoForge API (1.20.5+ / 1.21.x / 26.x)
│   ├── fabric-api.md                 # Fabric API (1.20.5+ / 1.21.x / 26.x)
│   ├── forge-1.20.1-api.md           # Forge 1.20.1 path
│   ├── legacy-1.20-api.md            # 1.20.x: Fabric 1.20.x, NeoForge 20.2–20.6, Forge 1.20.2–1.20.6
│   ├── legacy-1.19-1.18-api.md       # 1.18.2–1.19.4: Forge 40.x–45.x and Fabric
│   ├── legacy-1.16.5-api.md          # 1.16.5: Forge 36.2.x and Fabric (Java 8 line)
│   ├── forge-1.12.2-api.md           # 1.12.2: pre-flattening Forge, MCP, mcmod.info
│   ├── registration-patterns.md      # Cross-loader registration
│   ├── networking-and-events.md      # Cross-loader networking and events
│   ├── datagen-and-assets.md         # DataGen and resource generation
│   ├── debugging-and-crash-triage.md # Crash-log classification
│   ├── version-migration.md          # Migration checklists (including 1.12→1.16→1.18→1.20→1.21)
│   └── templates/
│       ├── neoforge-block-registration.md
│       ├── fabric-item-registration.md
│       └── networking-payload-neoforge.md
└── scripts/
    └── detect-platform.sh            # Platform and version detector
```

## How it works

The skill uses progressive disclosure. The agent normally reads only `SKILL.md`; the Core References index table points it to a specific reference file when a topic comes up. This keeps context usage low while ensuring API details are version-checked. Anything below 1.21 is routed to its own era file so 1.21 snippets are never "trimmed down" into older versions.

The mandatory workflow is:

1. Audit project context (platform, MC version, loader, mappings, Java, source sets).
2. Find the closest vanilla or in-repo implementation.
3. Define observable behavior, server authority, persistence, and acceptance criteria.
4. Implement a minimal vertical slice: registration → class → resource references → wiring.
5. Add only applicable assets/data, preferring DataGen over hand-written JSON.
6. Build → run DataGen → launch → read logs.

Guardrails forbid API guessing, mixing MC-version APIs, applying NeoForge code to Forge (or vice versa), putting client-only code on common/server paths, trusting client payloads, and approximating a legacy version by its neighbor.

## Platform detection script

```bash
./scripts/detect-platform.sh /path/to/project
```

It prints `platform`, `minecraft_version`, `version era`, `loader_version`, `java_version`, `mappings`, `mod_id`, expected Java for that era, the reference file to read first, metadata files, and the detection evidence. It checks `net.neoforged` before `net.minecraftforge` because NeoForge strings contain "forge". It reads `mc_version` and ForgeGradle `<mc>-<forge>` version strings so 1.12.2 projects are recognised too. Exit codes: `0` detected, `2` no build files, `3` unknown platform.

## Maintenance

After each Minecraft major release, update `platform-matrix.md`, `version-migration.md`, the platform API files, the templates, and the detector. Update both `SKILL.md` and `SKILL_ZH.md` together. Every version-dependent statement must carry a version range, and the reference-closure check must still pass (every linked file exists, every file is linked).

## License

MIT — see [LICENSE](./LICENSE).
