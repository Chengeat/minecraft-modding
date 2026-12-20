---
name: minecraft-modding
description: Use this skill when creating, modifying, debugging, or porting Minecraft Java mods on NeoForge, Fabric, or Forge 1.20.1. Covers block/item registration, event and network sync, DataGen, crash triage, and version migration. English trigger phrases — "add a custom block", "my NeoForge mod crashes on startup", "port my Forge 1.20.1 mod to NeoForge 1.21.x", "make a Fabric client HUD", "add network sync to an item", "run DataGen to generate models", "payload decode failed". 中文触发场景："帮我加一个自定义方块""这个 NeoForge 模组启动就崩溃""把 Forge 1.20.1 的模组迁到 NeoForge 1.21.x""用 Fabric 做一个客户端 HUD""给物品加网络同步""跑一下 DataGen 生成模型""这个 payload 解码失败怎么查"。Applies whenever the task touches Java/Kotlin mod source, loader APIs, registries, mixins, or Gradle mod build config. Skip for pure data packs, Bukkit/Paper plugins, shell scripts, or JSON-only edits with no Java code.
agent_created: true
---

# Minecraft Modding Skill

## 1. Overview and Platform Matrix

This skill turns "identify platform and version → load the right reference on demand → implement a minimal vertical slice → build and verify" into a fixed workflow. Its main goal is to stop API guessing: NeoForge, Fabric, and Forge 1.20.1 share very similar class names, event buses, networking stacks, and mapping spaces, but their differences cause `ClassNotFoundException`, `NoSuchFieldError`, and startup crashes.

| Platform | MC version | Java | Build system | Mappings | Metadata file | Status |
|---|---|---|---|---|---|---|
| NeoForge (current) | 26.1 / 26.2 (calendar versioning) | Java 21 | NeoForge MDK + Gradle (Groovy / Kotlin DSL) | Mojang official | `src/main/resources/neoforge.mods.toml` | Current mainline |
| NeoForge (1.21.x) | 1.21.1 / 1.21.4 / 1.21.8 | Java 21 | NeoForge MDK + Gradle | Mojang official | `src/main/resources/neoforge.mods.toml` | Previous generation, widest ecosystem |
| Fabric (current) | 26.1 / 26.2 | Java 21 | Fabric Template + Loom | Yarn (switchable to Mojang layered) | `src/main/resources/fabric.mod.json` | Current mainline |
| Fabric (1.21.x) | 1.21.1 / 1.21.4 / 1.21.8 | Java 21 | Fabric Template + Loom | Yarn first | `src/main/resources/fabric.mod.json` | Previous generation, widest ecosystem |
| Forge (legacy) | 1.20.1 | Java 17 | Forge MDK + Gradle | Mojang official (PFG) | `src/main/resources/META-INF/mods.toml` | Legacy maintenance branch |

Additional rules:

- Since 26.1 (2026-03), Minecraft Java Edition uses calendar version numbers. 26.x still follows the registration/networking/DataGen shape established in late 1.21.x, but mappings and some package names may change; **never assume 1.21.x code compiles unchanged on 26.x**.
- This skill covers only Forge 1.20.1. Forge and NeoForge forked after 1.20.2, and 1.20.1 is the last widely used Forge path.
- Multi-loader projects such as Architectury contain several metadata files. Use `gradle.properties` keys `platform` / `enabled_platforms` and the subproject layout to identify them; see [platform-matrix.md](./references/platform-matrix.md).

**Hard prerequisite: before writing any code, confirm the platform and version from `gradle.properties` or `build.gradle`.** Do not start implementing without reading those files, and never use "it looks like Fabric" as evidence.

## 2. Routing Boundaries

### When to use this skill

- Write or modify Java / Kotlin mod source: `@Mod`, `ModInitializer`, `DeferredRegister`, `Registry.register`, mixin classes.
- Register blocks, items, block entities, creative tabs, tags, recipes, loot tables.
- Handle event subscriptions: game bus vs mod bus, Fabric API callbacks, Forge `EVENT_BUS`.
- Implement client/server network sync: payload definitions, codecs, sending, receiving, thread scheduling.
- Configure or use DataGen: generation of language files, models, recipes, loot tables, tags.
- Triage crashes and logs: failed mixin injection, missing registry entries, network decode errors, side mixing, version mismatches.
- Port across versions: 1.20.1 → 1.21.x, 1.21.x → 26.x, Forge → NeoForge, Yarn → Mojang.
- Adjust loader-specific parts of the mod build: `gradle.properties`, `build.gradle`, dependency versions, entrypoint declarations.

Trigger when the user says "add a block to my mod", "the world crashes on load", "sync this data", "switch the mapping", or "mixin reports an injection point not found".

### When not to use this skill

- Pure data packs (JSON under `data/<namespace>/` with no Java source).
- Paper / Bukkit / Spigot plugins or any server-plugin ecosystem task.
- Standalone command scripts, launcher scripts, server ops configuration.
- JSON-only resource edits (models, recipes, language files) with no Java code, DataGen, or registry involvement.
- Bedrock Edition add-ons, behavior packs, resource packs.
- General Java or Gradle questions unrelated to modding.

When the boundary is unclear, run platform identification first: if the project has no `gradle.properties` / `build.gradle` and no mod source, exit this skill's workflow.

### 2.1 Routing examples

| User request | Decision | Reason |
|---|---|---|
| "Add a custom block with a model" | Use | Java registration plus companion resources |
| "Add right-click behavior to this item" | Use | Event and interaction Java code |
| "Change the recipe in my data pack to 3 planks" | Skip | Pure JSON, no Java |
| "Write a command for a server plugin" | Skip | Bukkit / Paper ecosystem |
| "My mod crashes on startup, check the log" | Use | Crash triage is in scope |
| "Port Forge 1.20.1 to NeoForge" | Use | Cross-loader migration |
| "Write a script to auto-restart my server" | Skip | Ops script |
| "Generate a set of loot table JSON" | Depends | Use if produced by DataGen; skip if hand-written JSON only |

The decision order is fixed: confirm mod source and build files exist, then confirm the task touches Java/Kotlin code, loader APIs, or DataGen. Only when both hold, enter the main workflow in section 5.

## 3. Platform Identification Workflow

Run these steps in order before any task. Use the script for a quick answer, then cross-check with grep; when they disagree, trust the source and build files.

### 3.1 Quick detection

```bash
./scripts/detect-platform.sh /path/to/project
```

The script prints `platform`, `minecraft_version`, `loader_version`, `mappings`, metadata files, and the evidence. If it prints `UNKNOWN`, proceed to 3.2 for manual confirmation.

### 3.2 Manual grep (mandatory before writing code)

```bash
grep -r "net.neoforged" gradle.properties build.gradle build.gradle.kts settings.gradle settings.gradle.kts
grep -r "net.minecraftforge" gradle.properties build.gradle build.gradle.kts settings.gradle settings.gradle.kts
grep -r "fabric" gradle.properties build.gradle build.gradle.kts settings.gradle settings.gradle.kts
```

Decision priority (do not reorder):

1. `net.neoforged` or `neoforge` found → NeoForge. NeoForge strings contain `forge`, so check this first or it will be misread as Forge.
2. `net.minecraftforge` found and no `net.neoforged` → Forge.
3. `fabric` or `fabric-loader` found → Fabric.
4. Multi-loader projects (Architectury) match several patterns. Read `include` in `settings.gradle` and platform switches in `gradle.properties`, then confirm each subproject individually.

### 3.3 Key-file reference

| Platform | Build fingerprint | Required metadata file | Common entry class |
|---|---|---|---|
| NeoForge | `net.neoforged.gradle.userdev` / `neoforge` plugin | `src/main/resources/neoforge.mods.toml` | Main class annotated with `@Mod` |
| Fabric | `fabric-loom` plugin | `src/main/resources/fabric.mod.json` | `entrypoints.main` / `client` in `fabric.mod.json` |
| Forge 1.20.1 | `net.minecraftforge.gradle` plugin | `src/main/resources/META-INF/mods.toml` | Main class annotated with `@Mod` |
| Architectury | `architectury-plugin` + multiple subprojects | One set of the above files per subproject | Independent entry point per subproject |

### 3.4 Extract version information

Read `minecraft_version`, `loader_version`, `mappings`, and `java_version` (or `java_toolchain`) from `gradle.properties`. Read dependency coordinates from `build.gradle`, for example `net.neoforged:neoforge:21.4.x` or `net.fabricmc:fabric-loader:0.16.x`.

Feed these values into every later decision: code snippets must match them. If any key value is missing, ask the user instead of guessing.

### 3.5 Identification record template

Write the conclusion in a fixed format and refer back to it at every step:

```text
Platform: NeoForge / Fabric / Forge 1.20.1 / Architectury (multi-loader)
MC version: <from minecraft_version>
Loader version: <from loader_version / neoforge_version / fabric_loader_version>
Mappings: <Yarn / Mojang official>
Java: <17 / 21>
Mod ID: <from mod_id>
Metadata file: <actual path that exists>
Source sets: <main / main+client / common+platform subprojects>
Evidence: <matched grep keyword or build plugin coordinate>
```

If traces of two platforms coexist, do not collapse them into "multi-platform"; list a conclusion per subproject and run section 5 separately for each.

## 4. Core References Index

This table is the only bridge between SKILL.md and references/. Normally read only SKILL.md; when a specific topic arises, read the corresponding file from this table, then start work.

| Topic | Read when | File |
|---|---|---|
| Platform and version matrix | Before any task | [platform-matrix.md](./references/platform-matrix.md) |
| Project context audit | First contact with a project | [project-context.md](./references/project-context.md) |
| NeoForge-specific API | Platform is NeoForge and you need entry/registration/event/DataGen/networking details | [neoforge-api.md](./references/neoforge-api.md) |
| Fabric-specific API | Platform is Fabric and you need entry/registration/event/DataGen/networking/mixin details | [fabric-api.md](./references/fabric-api.md) |
| Forge 1.20.1 path | Platform is Forge 1.20.1, or you need to distinguish it from NeoForge | [forge-1.20.1-api.md](./references/forge-1.20.1-api.md) |
| Registration patterns | Registering blocks/items and their companion resources | [registration-patterns.md](./references/registration-patterns.md) |
| Networking and events | Implementing network sync or event subscriptions | [networking-and-events.md](./references/networking-and-events.md) |
| DataGen and assets | Generating language/model/recipe/loot-table/tag data | [datagen-and-assets.md](./references/datagen-and-assets.md) |
| Crash triage | Stack traces, startup failures, runtime crashes | [debugging-and-crash-triage.md](./references/debugging-and-crash-triage.md) |
| Version migration | Cross-version or cross-loader porting | [version-migration.md](./references/version-migration.md) |
| NeoForge block template | A minimal runnable block registration skeleton is needed | [neoforge-block-registration.md](./references/templates/neoforge-block-registration.md) |
| Fabric item template | A minimal runnable item registration skeleton is needed | [fabric-item-registration.md](./references/templates/fabric-item-registration.md) |
| NeoForge payload template | A minimal runnable bidirectional network packet is needed | [networking-payload-neoforge.md](./references/templates/networking-payload-neoforge.md) |

The platform detection script is at [detect-platform.sh](./scripts/detect-platform.sh); call it in step 3.1. It does not need to be loaded into context.

### 4.1 Reading order for common tasks

| Task | Reading order |
|---|---|
| Add a block | platform-matrix → project-context → registration-patterns → platform API → matching template → datagen-and-assets |
| Add an item | project-context → registration-patterns → platform API → matching template |
| Add a network packet | project-context → networking-and-events → platform API → payload template |
| Startup crash | project-context → debugging-and-crash-triage → platform API |
| Version port | platform-matrix → version-migration → project-context → platform API |
| DataGen generation | project-context → datagen-and-assets → platform API |
| Multi-loader project | platform-matrix → project-context → each platform API and cross-loader topic file |

Do not reorder: fix platform and version first, then read the platform-specific API, then the template. Cross-loader topic files (registration-patterns, networking-and-events, datagen-and-assets) come before platform files because they give the comparison pattern first and avoid jumping straight into one loader's details.

## 5. Standard Workflow (Loader-Agnostic)

Follow the steps in order; do not skip. Each step has an observable completion condition.

### Step 1: Audit project context

Read [project-context.md](./references/project-context.md), open `gradle.properties`, `build.gradle`, `settings.gradle`, and the mod metadata file. Produce a "project facts table": MC version, loader version, mapping space, Java toolchain, source-set layout (common/client/server), registration style, existing dependencies.

Completion: you can accurately answer which platform, which MC version, and which mapping space the project uses.

### Step 2: Find the closest reference implementation

In the vanilla reference section of the same reference file, decide where to look for a vanilla or in-repo implementation:

- Decompiled vanilla source: NeoForge sources of `net.neoforged:neoforge`, Fabric's `fernflower` output generated by Loom, Forge MDK sources jar.
- Existing in-repo code: reuse the project's own block/item/packet conventions first to stay consistent.
- Official platform examples: NeoForge MDK, Fabric example mod, Forge MDK.

Completion: you can name a concrete class or file path as the basis, instead of "probably something like this".

### Step 3: Define observable behavior

Before writing code, write four things clearly:

1. **Observable behavior**: what the player does, what they see, how server state changes.
2. **Server authority**: who owns the state? Is the client display-only? Are all writes validated on the server?
3. **Persistence needs**: does it need saving? Data components/NBT, a block entity, or world save data?
4. **Acceptance criteria**: what counts as done (for example, "right-click opens a GUI on the client, the server removes one item, and state survives a restart").

Example (adding a placeable block):

```text
Observable behavior: right-clicking ground with example_block places it; breaking it drops itself; it appears in the creative tab.
Server authority: placement and breaking are handled server-side; the client only expresses intent and never mutates block state directly.
Persistence: block state is saved with the world; the block itself is enough, no extra NBT.
Acceptance: runClient allows place/break/drop; runServer completes the same flow; the block still exists after restart.
```

Completion: all four items are verifiable sentences with no "probably" or "should".

### Step 4: Implement the minimal vertical slice

Follow registration → class/behavior → resource references → initialization wiring to build one end-to-end runnable path:

1. **Registration**: use the platform's DeferredRegister or `Registry.register`; register only what this slice needs.
2. **Class/behavior**: implement the core logic; skip edge cases for now.
3. **Resource references**: if referencing models, textures, or language keys, confirm the resource path or DataGen output path.
4. **Initialization wiring**: connect registration calls in the mod constructor, `onInitialize`, or event subscriber; do not miss a bus.

Completion: compilation passes and the slice can be triggered in a minimal test environment.

### Step 5: Add only applicable assets/data

- Prefer DataGen over hand-written JSON. Read [datagen-and-assets.md](./references/datagen-and-assets.md).
- Generate only what the slice needs: blockstates, models, language entries, loot tables, tags.
- Do not generate resources for "features we might add later".

Completion: generated files map one-to-one to slice requirements, with no orphan resources.

### Step 6: Build → DataGen → launch → read logs

```bash
./gradlew build
./gradlew runData        # NeoForge
./gradlew runDatagen     # Fabric
./gradlew runClient
./gradlew runServer      # when dedicated-server validation is needed
```

After launch, read `logs/latest.log`, `logs/debug.log`, and `crash-reports/`. Classify any exception with [debugging-and-crash-triage.md](./references/debugging-and-crash-triage.md) first, then return to the relevant step; never keep editing code without reading logs.

Completion: build succeeds, DataGen is clean, client and server (where applicable) launch to an interactive state, and logs contain no mod-related ERROR.

### 5.1 Rollback rules

Rollback is allowed only to a clearly identified previous step:

- Step 3 cannot be written as verifiable sentences → return to step 1 and ask the user for missing requirement details.
- Step 4 fails to compile with an API-signature error → return to step 2 and recheck the vanilla reference and mapping space.
- Step 5 generated resources disagree with registry IDs → return to step 4, fix the registration name, then rerun DataGen.
- Step 6 throws an exception → classify it with [debugging-and-crash-triage.md](./references/debugging-and-crash-triage.md), return to the matching step, and do not change unrelated code.
- Platform identification turns out wrong at any step → stop immediately and restart from step 1; already written platform-specific code is void.

## 6. Guardrails

Never violate the following:

1. **Never write an API from memory.** Every class name, method signature, and package must be derived from the pinned version and mappings, or checked against this skill's references. When reference code disagrees with the project version, the project version wins.
2. **Never mix registration APIs across MC versions.** `new ResourceLocation(...)` from 1.20.1 cannot be used in 1.21+; `ResourceLocation.fromNamespaceAndPath(...)` from 1.21+ cannot be used in 1.20.1.
3. **Never apply NeoForge code to Forge 1.20.1.** Metadata files, event buses, networking stacks, and DeferredRegister factories all differ. Read [forge-1.20.1-api.md](./references/forge-1.20.1-api.md) first.
4. **Client-only code must never appear in common/server initialization paths.** Do not reference `MinecraftClient` / `Minecraft` instances, render classes, or GUI classes from common or server source sets. Use `@Environment(EnvType.CLIENT)`, `Dist.CLIENT`, or source-set isolation.
5. **Never assume mapping spaces match.** Yarn and Mojang class/method names differ; read `mappings` in `gradle.properties` before choosing `Identifier` vs `ResourceLocation` or `getWorld()` vs `level()`.
6. **Keep the server authoritative.** Treat every client payload as untrusted: validate ranges, permissions, and state before modifying the world. Never trust client-supplied coordinates, counts, or player identity.
7. **Never touch the world or rendering on the Netty network thread.** NeoForge uses `context.enqueueWork(...)`; Fabric uses `context.server().execute(...)` / `context.client().execute(...)`.
8. **Never skip DataGen and hand-write large amounts of JSON.** Hand-written resources drift from registry IDs; DataGen keeps IDs consistent and reproducible.
9. **Never "try a quick change" without observing logs.** Every edit must be backed by a specific error signature.
10. **Never use deprecated APIs without a version note.** For example, pre-1.20.5 Fabric networking (`PacketByteBuf` + `Identifier`) is completely different from 1.20.5+ (`CustomPayload` + `StreamCodec`); old snippets must carry an explicit version range.
11. **Never edit this skill's reference files to fit one project.** Put project-specific conclusions in project memory; keep references platform-general.
12. **Never overwrite an existing similar implementation.** Read existing code and modify incrementally unless the user explicitly asks for a rewrite.

### 6.1 Typical consequences of violations

| Violated guardrail | Typical consequence |
|---|---|
| API from memory | Unresolved symbol at compile time, or `NoSuchMethodError` at runtime |
| Mixed MC-version APIs | `NoSuchFieldError`, registration failure |
| NeoForge code in Forge 1.20.1 | Metadata parse failure, launch rejected |
| Client code in common path | `NoClassDefFoundError` on dedicated server |
| Mixed mapping spaces | Global compile errors; fixing piecemeal introduces new ones |
| Client payload mutating the world | Cheat exploits, corrupted world state |
| World access on the network thread | Concurrent modification exceptions, random crashes |
| Skipping DataGen for hand-written JSON | ID drift, missing resources |
| Editing without reading logs | New problems masking the original error |

## 7. Maintenance Notes

After every Minecraft major release, update this skill using the checklist below so it does not drift out of date:

| File | What to update | When |
|---|---|---|
| [platform-matrix.md](./references/platform-matrix.md) | New version rows, Java requirements, build plugin coordinates, current/legacy flags | Every MC major version |
| [project-context.md](./references/project-context.md) | New `gradle.properties` keys, metadata fields, source-set changes | When build templates change |
| [neoforge-api.md](./references/neoforge-api.md) | Registration factories, event buses, DataGen, payload registration signatures | When NeoForge changes APIs |
| [fabric-api.md](./references/fabric-api.md) | Entrypoints, Loom config, networking and DataGen APIs | Major Fabric API releases |
| [forge-1.20.1-api.md](./references/forge-1.20.1-api.md) | Extend only when adding a Forge branch; keep 1.20.1 content unchanged | When adding a Forge version |
| [version-migration.md](./references/version-migration.md) | Add a source → target version breakage list | Every MC major version |
| [registration-patterns.md](./references/registration-patterns.md) | New registry object types, companion resource requirements | When adding a registration type |
| [networking-and-events.md](./references/networking-and-events.md) | Payload size limits, thread model, event class changes | When networking changes |
| [datagen-and-assets.md](./references/datagen-and-assets.md) | Provider constructors, Gradle task names, output directories | When DataGen changes |
| [debugging-and-crash-triage.md](./references/debugging-and-crash-triage.md) | New error signatures and log paths | When new crash types appear |
| [templates/](./references/templates/) | Source skeletons and version-range labels in the three templates | When the matching platform API changes |
| [detect-platform.sh](./scripts/detect-platform.sh) | New build plugin keywords and property keys | When platform detection misses a case |

Update rule: confirm the new version against official MDKs/docs before editing, never infer from the old version, and attach a version range to every version-dependent statement. After updating, rerun the reference-closure check so the index table and actual files still match one-to-one.

This file keeps only workflow and constraints; no platform-specific API details live here. All details stay in references/ and are loaded on demand.

## 8. Repository Files

| File | Purpose |
|---|---|
| [SKILL.md](./SKILL.md) | English skill entry point |
| [SKILL_ZH.md](./SKILL_ZH.md) | Chinese skill entry point |
| [README.md](./README.md) | English project overview |
| [README_ZH.md](./README_ZH.md) | Chinese project overview |
| [.gitignore](./.gitignore) | Git ignore rules |
| [LICENSE](./LICENSE) | MIT license |

Both SKILL files carry the same workflow and guardrails; references/ and templates/ are shared. Keep the two entry points in sync when maintaining.
