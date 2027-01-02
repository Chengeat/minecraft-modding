# DataGen 与资源

这个文件用于跨加载器配置数据生成，对比 NeoForge 的 `GatherDataEvent` 与 Fabric 的 `DataGeneratorEntrypoint`，并列出语言文件、模型、配方、战利品表、标签的生成方式与 Gradle 任务。

## 1. 入口点对照

| 项 | NeoForge 1.21+ | Fabric 1.21+ | Forge 1.20.1 |
|---|---|---|---|
| 入口 | `GatherDataEvent`（mod 总线） | `DataGeneratorEntrypoint` | `GatherDataEvent`（mod 总线） |
| 注册方式 | `@EventBusSubscriber(bus = MOD)` + `@SubscribeEvent` | `fabric.mod.json` 的 `fabric-datagen` entrypoint | `@Mod.EventBusSubscriber(bus = MOD)` |
| 输出对象 | `DataGenerator` / `PackOutput` | `FabricDataGenerator.Pack` | `DataGenerator` / `PackOutput` |
| 添加 provider | `generator.addProvider(boolean, provider)` | `pack.addProvider(Factory)` | `generator.addProvider(boolean, provider)` |
| Gradle 任务 | `runData` | `runDatagen` | `runData` |
| 默认输出目录 | `src/generated/resources` | `src/main/generated` 或模板指定目录 | `src/generated/resources` |
| Forge 1.16.5–1.20.1 | `GatherDataEvent`（mod 总线） | `@Mod.EventBusSubscriber(bus = MOD)` | `DataGenerator` | `generator.addProvider(boolean, provider)` | `runData` | `src/generated/resources` |
| Forge 1.12.2 | 无 DataGen | — | — | — | — | 手写 `assets/<modid>/...` |

**版本提示**：NeoForge 1.21.8 附近 `GatherDataEvent` 拆分为 `GatherDataEvent.Client` 与 `GatherDataEvent.Server` 两个子事件；1.21.1 / 1.21.4 与 NeoForge 1.20.5–1.20.6 使用单一 `GatherDataEvent`，通过 `event.includeClient()` / `event.includeServer()` 判断生成范围。写代码前先确认项目版本对应的事件类是否存在。

**低版本提示**：1.12.2 **没有 DataGen**，blockstate / 模型 / 语言 / 配方 / 战利品表全部手写，且路径与 1.13+ 不同（配方与战利品表在 `assets/<modid>/` 下，语言是 `.lang`），见 [forge-1.12.2-api.md](./forge-1.12.2-api.md) 第 6 节。Forge 1.16.5–1.20.1 的 provider 构造器吃 `DataGenerator`（不是 `PackOutput`），`RecipeProvider` 的签名也随小版本变化，写前对照该版本 MDK；对应骨架见 [legacy-1.16.5-api.md](./legacy-1.16.5-api.md) 第 5 节与 [legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md) 第 3.6 节。Fabric 1.16.5–1.20.4 的 `DataGeneratorEntrypoint` 签名与 1.21 不同，旧版本项目若未接入 `fabric-datagen`，按手写 JSON 处理并核对路径。

## 2. NeoForge 1.21.8+ 入口

```java
@EventBusSubscriber(modid = MyMod.MODID, bus = EventBusSubscriber.Bus.MOD)
public final class ModDataGenerators {
    private ModDataGenerators() {}

    @SubscribeEvent
    public static void gatherClient(GatherDataEvent.Client event) {
        DataGenerator generator = event.getGenerator();
        PackOutput packOutput = generator.getPackOutput();
        CompletableFuture<HolderLookup.Provider> lookupProvider = event.getLookupProvider();

        generator.addProvider(true, new ModLanguageProvider(packOutput));
        generator.addProvider(true, new ModBlockStateProvider(packOutput, lookupProvider));
        generator.addProvider(true, new ModItemModelProvider(packOutput, lookupProvider));
    }

    @SubscribeEvent
    public static void gatherServer(GatherDataEvent.Server event) {
        DataGenerator generator = event.getGenerator();
        PackOutput packOutput = generator.getPackOutput();
        CompletableFuture<HolderLookup.Provider> lookupProvider = event.getLookupProvider();

        generator.addProvider(true, new ModRecipeProvider.Runner(packOutput, lookupProvider));
        generator.addProvider(true, new ModLootTableProvider(packOutput, lookupProvider));
        generator.addProvider(true, new ModBlockTagProvider(packOutput, lookupProvider));
    }
}
```

`addProvider` 的第一个参数表示是否同时添加到已存在的资源包中；传 `true` 可让生成结果覆盖旧文件，避免残留。

## 3. NeoForge 1.21.1 / 1.21.4 入口

```java
@EventBusSubscriber(modid = MyMod.MODID, bus = EventBusSubscriber.Bus.MOD)
public final class ModDataGenerators {
    @SubscribeEvent
    public static void gatherData(GatherDataEvent event) {
        DataGenerator generator = event.getGenerator();
        PackOutput packOutput = generator.getPackOutput();
        CompletableFuture<HolderLookup.Provider> lookupProvider = event.getLookupProvider();
        ExistingFileHelper existingFileHelper = event.getExistingFileHelper();

        if (event.includeClient()) {
            generator.addProvider(true, new ModLanguageProvider(packOutput));
            generator.addProvider(true, new ModBlockStateProvider(packOutput, lookupProvider));
        }
        if (event.includeServer()) {
            generator.addProvider(true, new ModRecipeProvider.Runner(packOutput, lookupProvider));
            generator.addProvider(true, new ModLootTableProvider(packOutput, lookupProvider));
        }
    }
}
```

## 4. Fabric 入口

```java
public final class MyModDataGenerator implements DataGeneratorEntrypoint {
    @Override
    public void onInitializeDataGenerator(FabricDataGenerator generator) {
        FabricDataGenerator.Pack pack = generator.createPack();

        pack.addProvider(ModLanguageProvider::new);
        pack.addProvider(ModBlockStateProvider::new);
        pack.addProvider(ModItemModelProvider::new);
        pack.addProvider(ModRecipeProvider::new);
        pack.addProvider(ModLootTableProvider::new);
        pack.addProvider(ModBlockTagProvider::new);
    }
}
```

`fabric.mod.json` 声明：

```json
{
  "entrypoints": {
    "main": ["com.example.mymod.MyMod"],
    "client": ["com.example.mymod.client.MyModClient"],
    "fabric-datagen": ["com.example.mymod.datagen.MyModDataGenerator"]
  }
}
```

## 5. Provider 类型对照

| 生成内容 | NeoForge 基类 | Fabric 基类（Yarn） | 输出路径 |
|---|---|---|---|
| 语言文件 | `LanguageProvider` | `FabricLanguageProvider` | `assets/<modid>/lang/en_us.json` |
| 方块状态与模型 | `BlockStateProvider` | `FabricBlockStateProvider` | `assets/<modid>/blockstates/`、`models/block/` |
| 物品模型 | `ItemModelProvider` | `FabricItemModelProvider` | `assets/<modid>/models/item/` |
| 配方 | `RecipeProvider` + `RecipeProvider.Runner` | `FabricRecipeProvider` | `data/<modid>/recipes/` |
| 战利品表 | `LootTableProvider` + `LootTableSubProvider` | `FabricLootTableProvider` + `LootTableSubProvider` | `data/<modid>/loot_tables/` |
| 方块标签 | `BlockTagsProvider` | `FabricBlockTagProvider` | `data/<modid>/tags/blocks/` |
| 物品标签 | `ItemTagsProvider` | `FabricItemTagProvider` | `data/<modid>/tags/items/` |

## 6. 语言文件示例（NeoForge）

```java
public final class ModLanguageProvider extends LanguageProvider {
    public ModLanguageProvider(PackOutput output) {
        super(output, MyMod.MODID, "en_us");
    }

    @Override
    protected void addTranslations() {
        add(ModBlocks.EXAMPLE_BLOCK.get(), "Example Block");
        add(ModItems.EXAMPLE_BLOCK_ITEM.get(), "Example Block");
        add("itemGroup." + MyMod.MODID, "Example Mod");
    }
}
```

## 7. 配方示例（NeoForge 1.21.4+）

```java
public final class ModRecipeProvider extends RecipeProvider {
    public ModRecipeProvider(HolderLookup.Provider provider, RecipeOutput output) {
        super(provider, output);
    }

    @Override
    protected void buildRecipes() {
        shapeless(RecipeCategory.MISC, ModItems.EXAMPLE_BLOCK_ITEM.get(), 1)
            .requires(Items.STICK)
            .unlockedBy("has_stick", has(Items.STICK))
            .save(output, "example_block_from_stick");
    }

    public static final class Runner extends RecipeProvider.Runner {
        public Runner(PackOutput packOutput, CompletableFuture<HolderLookup.Provider> provider) {
            super(packOutput, provider);
        }

        @Override
        protected RecipeProvider createRecipeProvider(HolderLookup.Provider provider, RecipeOutput output) {
            return new ModRecipeProvider(provider, output);
        }

        @Override
        public String getName() {
            return "Example Mod Recipes";
        }
    }
}
```

注意：`buildRecipes(RecipeOutput)` 的签名在 1.21.x 不同小版本间有变化；以项目 pinned 版本的父类签名为准。

## 8. 运行与验证

```bash
./gradlew runData        # NeoForge / Forge
./gradlew runDatagen     # Fabric
./gradlew build
```

执行后检查：

1. 生成目录中的文件数量与注册对象一一对应。
2. 没有任何 `assets/<modid>/` 下的文件使用默认命名空间（应为自己的 MODID）。
3. 语言键与代码中的 `Component.translatable(...)` 键完全一致。
4. 战利品表文件路径与方块注册名一致，否则破坏方块无掉落。
5. 把生成目录加入 `sourceSets.main.resources.srcDirs`（MDK 模板通常已配置）。

## 9. 何时手写 JSON

只有以下情况允许手写：

- 1.12.2 项目（该版本没有 DataGen），资源路径按 [forge-1.12.2-api.md](./forge-1.12.2-api.md) 第 6 节。
- 项目未接入 DataGen 的旧版 Fabric 工程（1.16.5–1.20.4 常见）。
- 纯数据包内容，不涉及 Java 注册表。
- 第三方模组提供的资源格式，DataGen 无对应 provider。
- 需要逐字节控制的特殊模型（如复杂 multipart）。

手写时仍要验证路径与 ID 一致，并在 SKILL 的实现说明中标明为何不使用 DataGen。
