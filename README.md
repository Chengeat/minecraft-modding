# Minecraft Modding Skill

A ready-to-use Agent Skill for creating, modifying, debugging, and porting Minecraft Java Edition mods. It supports NeoForge, Fabric, and Forge 1.20.1, and covers block/item registration, event and network sync, DataGen, crash triage, and version migration.

中文说明请见 [README_ZH.md](./README_ZH.md) 。

## Supported platforms

| Platform | MC versions | Java | Build system | Metadata |
|---|---|---|---|---|
| NeoForge | 26.1 / 26.2, 1.21.1 / 1.21.4 / 1.21.8 | 21 | NeoForge MDK + Gradle | `neoforge.mods.toml` |
| Fabric | 26.1 / 26.2, 1.21.1 / 1.21.4 / 1.21.8 | 21 | Fabric Template + Loom | `fabric.mod.json` |
| Forge | 1.20.1 | 17 | Forge MDK + Gradle | `META-INF/mods.toml` |

Minecraft switched to calendar version numbers at 26.1 (2026-03). 1.21.x is treated as the previous generation; do not assume 1.21.x code compiles unchanged on 26.x.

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

Chinese prompts work too: "帮我加一个自定义方块", "这个 NeoForge 模组启动就崩溃", "把 Forge 1.20.1 的模组迁到 NeoForge 1.21.x".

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
│   ├── platform-matrix.md            # Platform / version / Java / build matrix
│   ├── project-context.md            # How to audit a mod project
│   ├── neoforge-api.md               # NeoForge-specific API
│   ├── fabric-api.md                 # Fabric-specific API
│   ├── forge-1.20.1-api.md           # Legacy Forge path
│   ├── registration-patterns.md      # Cross-loader registration
│   ├── networking-and-events.md      # Cross-loader networking and events
│   ├── datagen-and-assets.md         # DataGen and resource generation
│   ├── debugging-and-crash-triage.md # Crash-log classification
│   ├── version-migration.md          # Migration checklist
│   └── templates/
│       ├── neoforge-block-registration.md
│       ├── fabric-item-registration.md
│       └── networking-payload-neoforge.md
└── scripts/
    └── detect-platform.sh            # Platform and version detector
```

## How it works

The skill uses progressive disclosure. The agent normally reads only `SKILL.md`; the Core References index table points it to a specific reference file when a topic comes up. This keeps context usage low while ensuring API details are version-checked.

The mandatory workflow is:

1. Audit project context (platform, MC version, loader, mappings, Java, source sets).
2. Find the closest vanilla or in-repo implementation.
3. Define observable behavior, server authority, persistence, and acceptance criteria.
4. Implement a minimal vertical slice: registration → class → resource references → wiring.
5. Add only applicable assets/data, preferring DataGen over hand-written JSON.
6. Build → run DataGen → launch → read logs.

Guardrails forbid API guessing, mixing MC-version APIs, applying NeoForge code to Forge 1.20.1, putting client-only code on common/server paths, and trusting client payloads.

## Platform detection script

```bash
./scripts/detect-platform.sh /path/to/project
```

It prints `platform`, `minecraft_version`, `loader_version`, `java_version`, `mappings`, `mod_id`, metadata files, and the detection evidence. It checks `net.neoforged` before `net.minecraftforge` because NeoForge strings contain "forge". Exit codes: `0` detected, `2` no build files, `3` unknown platform.

## Maintenance

After each Minecraft major release, update `platform-matrix.md`, `version-migration.md`, the platform API files, the templates, and the detector. Update both `SKILL.md` and `SKILL_ZH.md` together. Every version-dependent statement must carry a version range, and the reference-closure check must still pass (every linked file exists, every file is linked).

## License

MIT — see [LICENSE](./LICENSE).
#
