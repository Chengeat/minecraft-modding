# 注册模式对比

这个文件用于跨加载器注册方块、物品及其配套资源时，对比三种平台的写法差异，并列出每个注册对象必须配齐的资源，避免注册成功但游戏内表现缺失。低版本（1.20.4 及更早、1.16.5、1.12.2）的注册骨架分别见 [legacy-1.20-api.md](./legacy-1.20-api.md)、[legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md)、[legacy-1.16.5-api.md](./legacy-1.16.5-api.md)、[forge-1.12.2-api.md](./forge-1.12.2-api.md)。

## 1. 注册 API 对照

| 项 | NeoForge 1.20.2+（含 1.21.x） | Fabric 1.21+（Yarn） | Forge 1.20.1 |
|---|---|---|---|
| 方块注册容器 | `DeferredRegister.createBlocks(MODID)` | 无容器，直接 `Registry.register` | `DeferredRegister.create(ForgeRegistries.BLOCKS, MODID)` |
| 物品注册容器 | `DeferredRegister.createItems(MODID)` | 无容器，直接 `Registry.register` | `DeferredRegister.create(ForgeRegistries.ITEMS, MODID)` |
| 注册返回类型 | `DeferredBlock<T>` / `DeferredItem<T>` | 返回注册对象本身 | `RegistryObject<T>` |
| 接线方式 | `register(modEventBus)` | 在 `onInitialize()` 中调用 | `register(modEventBus)` |
| 取得实例 | `DEFERRED.get()` | 直接用静态字段 | `REGISTRY_OBJECT.get()` |
| 方块物品 | `new BlockItem(block, new Item.Properties())` | `new BlockItem(block, new Settings())` | `new BlockItem(block, new Item.Properties())` |
| 资源命名空间 | `MODID` | `MODID`（`Identifier.of(MODID, path)`） | `MODID` |

**版本约束**：`DeferredBlock` / `DeferredItem` / `createBlocks` / `createItems` / `DeferredHolder` 自 NeoForge 1.20.2 起存在（20.2 注册表重写）；Forge 任何版本都是 `DeferredRegister.create(ForgeRegistries.X, MODID)` + `RegistryObject`（1.16.5 的方块属性是 `AbstractBlock.Properties`）；Fabric 1.19.3 起用 `Registries`、1.19.2 及更早用 `Registry`；Forge 1.12.2 不是 DeferredRegister，而是 `RegistryEvent.Register` + `setRegistryName`；26.x 沿用 Deferred 体系但需核对 MDK 模板。

## 2. 最小注册骨架对比

### 2.1 NeoForge 1.20.2+（含 1.21.x）

```java
public final class ModBlocks {
    private ModBlocks() {}

    public static final DeferredRegister.Blocks BLOCKS =
        DeferredRegister.createBlocks(MyMod.MODID);

    public static final DeferredBlock<Block> EXAMPLE_BLOCK =
        BLOCKS.register("example_block",
            () -> new Block(BlockBehaviour.Properties.of()
                .strength(2.0F)
                .requiresCorrectToolForDrops()));
}
```

```java
public final class ModItems {
    private ModItems() {}

    public static final DeferredRegister.Items ITEMS =
        DeferredRegister.createItems(MyMod.MODID);

    public static final DeferredItem<BlockItem> EXAMPLE_BLOCK_ITEM =
        ITEMS.register("example_block",
            () -> new BlockItem(ModBlocks.EXAMPLE_BLOCK.get(), new Item.Properties()));
}
```

```java
@Mod(MyMod.MODID)
public final class MyMod {
    public static final String MODID = "example_mod";

    public MyMod(IEventBus modEventBus) {
        ModBlocks.BLOCKS.register(modEventBus);
        ModItems.ITEMS.register(modEventBus);
    }
}
```

### 2.2 Fabric 1.21+（Yarn 映射）

```java
public final class ModBlocks {
    public static final Block EXAMPLE_BLOCK = register(
        "example_block",
        new Block(FabricBlockSettings.create().strength(2.0F))
    );

    private static <T extends Block> T register(String path, T block) {
        return Registry.register(Registries.BLOCK, Identifier.of(MyMod.MODID, path), block);
    }

    public static void initialize() {}
}
```

```java
public final class ModItems {
    public static final Item EXAMPLE_BLOCK_ITEM = Registry.register(
        Registries.ITEM,
        Identifier.of(MyMod.MODID, "example_block"),
        new BlockItem(ModBlocks.EXAMPLE_BLOCK, new Item.Settings())
    );

    public static void initialize() {}
}
```

```java
public final class MyMod implements ModInitializer {
    public static final String MODID = "example_mod";

    @Override
    public void onInitialize() {
        ModBlocks.initialize();
        ModItems.initialize();
    }
}
```

若项目使用 Mojang 映射，把 `Registries` 换成 `BuiltInRegistries`、`Identifier` 换成 `ResourceLocation`、`Item.Settings` 换成 `Item.Properties`、`FabricBlockSettings` 换成 `BlockBehaviour.Properties`。

### 2.3 Forge 1.20.1

```java
public final class ModBlocks {
    public static final DeferredRegister.Blocks BLOCKS =
        DeferredRegister.createBlocks(MyMod.MODID);

    public static final RegistryObject<Block> EXAMPLE_BLOCK =
        BLOCKS.register("example_block",
            () -> new Block(BlockBehaviour.Properties.of()
                .strength(2.0F)
                .requiresCorrectToolForDrops()));
}
```

注意：Forge 1.20.1 的 `DeferredRegister.Blocks` 创建的仍是 `RegistryObject<T>`，不是 NeoForge 的 `DeferredBlock<T>`；不要直接复制 NeoForge 的返回类型声明。Forge 1.18.2–1.20.6 的注册骨架与此同形（属性写法见 [legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md)）；Forge 1.16.5 把 `BlockBehaviour.Properties.of(Material.X)` 换成 `AbstractBlock.Properties.of(Material.X)`。

### 2.4 版本代差异速记

| 版本代 | 方块注册 | 物品注册 | 资源路径 |
|---|---|---|---|
| NeoForge 1.20.2+ / 1.21.x | `DeferredRegister.createBlocks(MODID)` → `DeferredBlock<T>` | `DeferredRegister.createItems(MODID)` → `DeferredItem<T>` | 见第 3、4 节 |
| Fabric 1.19.3+ | `Registry.register(Registries.BLOCK, ...)` | `Registry.register(Registries.ITEM, ...)` | 见第 3、4 节 |
| Fabric 1.18.2–1.19.2 | `Registry.register(Registry.BLOCK, ...)` | `Registry.register(Registry.ITEM, ...)` | 见第 3、4 节 |
| NeoForge 1.20.2–1.20.4 | `createBlocks` 可用，但元数据是 `META-INF/mods.toml` | 同左 | 见第 3、4 节 |
| Forge 1.13–1.20.6 | `DeferredRegister.create(ForgeRegistries.BLOCKS, MODID)` → `RegistryObject<T>` | 同左 | 见第 3、4 节 |
| Forge 1.12.2 | `RegistryEvent.Register<Block>` + `setRegistryName` | `RegistryEvent.Register<Item>` | 配方/战利品表在 `assets/<modid>/`，语言是 `en_us.lang`，纹理目录为 `textures/blocks/`、`textures/items/`（详见 [forge-1.12.2-api.md](./forge-1.12.2-api.md) 第 6 节） |

## 3. 方块配套资源清单

注册一个方块后，逐项确认下列资源。缺项会导致紫黑方块、无掉落、无 lang 名称或创造模式不可见。

| 资源 | 路径（相对 `src/main/resources`） | 生成方式 | 缺失后果 |
|---|---|---|---|
| 方块状态 | `assets/<modid>/blockstates/<name>.json` | DataGen 或手写 | 模型无法映射，显示为缺失纹理 |
| 方块模型 | `assets/<modid>/models/block/<name>.json` | DataGen 或手写 | 同上 |
| 物品模型 | `assets/<modid>/models/item/<name>.json` | DataGen 或手写 | 手持/物品栏显示异常 |
| 纹理 | `assets/<modid>/textures/block/<name>.png` | 手工美术资源 | 紫黑棋盘 |
| 语言条目 | `assets/<modid>/lang/en_us.json` | DataGen 优先 | 显示 `block.<modid>.<name>` 原始键 |
| 战利品表 | `data/<modid>/loot_tables/blocks/<name>.json` | DataGen 优先 | 破坏后无掉落 |
| 标签 | `data/minecraft/tags/blocks/<tag>.json` | DataGen 优先 | 工具/挖掘等级不生效 |
| 创造模式标签页 | Java 代码中注册并添加 | 代码 | 创造模式看不到物品 |

## 4. 物品配套资源清单

| 资源 | 路径 | 生成方式 | 缺失后果 |
|---|---|---|---|
| 物品模型 | `assets/<modid>/models/item/<name>.json` | DataGen 优先 | 物品图标缺失 |
| 纹理 | `assets/<modid>/textures/item/<name>.png` | 手工 | 紫黑棋盘 |
| 语言条目 | `assets/<modid>/lang/en_us.json` | DataGen 优先 | 原始键名 |
| 创造模式标签页 | Java 代码添加 | 代码 | 创造模式不可见 |

## 5. 创造模式标签页

- NeoForge 1.20.2+（含 1.21.x）：`DeferredRegister.create(CreativeModeTabs.MOD_TABS, MODID)` 创建标签页，用 `BuildCreativeModeTabContentsEvent` 添加条目。
- Fabric 1.19.3+（含 1.21.x）：`ItemGroupEvents.modifyEntriesEvent(ItemGroups.BUILDING_BLOCKS).register(entries -> entries.add(...))`。Yarn 映射下为 `ItemGroupEvents` / `ItemGroups`（1.19.2 及更早是 `ItemGroup` + `FabricItemGroupBuilder.build`，`Item.Settings().group(...)`）。
- Forge 1.19.3–1.20.1：`DeferredRegister.create(Registries.CREATIVE_MODE_TAB, MODID)` + `CreativeModeTab` 构建器 + `CreativeModeTabEvent.Register` / `CreativeModeTabEvent.BuildContents`；1.19.2 及更早用 `Item.Properties().tab(ItemGroup.TAB_*)`。
- Forge 1.12.2：`setCreativeTab(CreativeTabs.BUILDING_BLOCKS)`，无注册表标签页。

不要在 common 源码集中直接引用客户端专用的标签页图标或渲染类。

## 6. 方块状态与属性

需要多变体方块时：

1. 定义 `BlockStateDefinition` 属性，例如 `BooleanProperty` / `EnumProperty<...>`。
2. 覆写 `getStateForPlacement` 返回带属性值的初始状态。
3. 在 DataGen 中为每个属性值组合生成独立模型，或用多部分模型（multipart）。
4. 在语言中为不同变体分别提供条目（如需要）。

属性名必须全小写、下划线分隔；DataGen 生成的 blockstate JSON 中的属性值必须与代码中的枚举名完全一致。

## 7. 实现检查清单

- [ ] 注册名全部小写、下划线分隔，且与资源路径一致。
- [ ] 方块/物品 ID 未与已有模组冲突（用模组 ID 作为命名空间）。
- [ ] DeferredRegister 已接到正确的事件总线。
- [ ] `get()` 只在注册阶段之后调用，不要在静态初始化早期取值。
- [ ] 配套资源已由 DataGen 产出或手写齐备。
- [ ] 创造模式标签页已添加条目。
- [ ] 客户端与服务端启动时模型/语言资源均可解析。
