# 1.19.x / 1.18.x API 路径（Forge 与 Fabric）

这个文件用于 `minecraft_version` 为 `1.18.2`、`1.19.2`、`1.19.3`、`1.19.4` 的项目。1.16.5 见 [legacy-1.16.5-api.md](./legacy-1.16.5-api.md)；1.20+ 见 [legacy-1.20-api.md](./legacy-1.20-api.md) 与 [forge-1.20.1-api.md](./forge-1.20.1-api.md)。这一代全部是 Java 17、Mojang official 映射（Forge）或 Yarn（Fabric）。

## 1. 版本、Java 与元数据

| 加载器 | MC 版本 | 加载器版本 | Java | 构建 / 映射 | 元数据文件（相对 `src/main/resources`） |
|---|---|---|---|---|---|
| Forge | 1.18.2 | 40.3.x（推荐 40.3.0 / 最新 40.3.12） | 17 | ForgeGradle 5，Mojang official | `META-INF/mods.toml` |
| Forge | 1.19.2 | 43.5.x（推荐 43.5.0 / 最新 43.5.2） | 17 | ForgeGradle 5 | 同上 |
| Forge | 1.19.3 | 44.1.x | 17 | ForgeGradle 5/6 | 同上 |
| Forge | 1.19.4 | 45.4.x（推荐 45.4.0 / 最新 45.4.5） | 17 | ForgeGradle 5/6 | 同上 |
| Fabric | 1.18.2 | loader 0.13–0.14 + Loom 0.12–1.0 | 17 | Fabric Loom，Yarn | `fabric.mod.json` |
| Fabric | 1.19.2 | loader 0.14 + Loom 1.0 | 17 | 同上 | 同上 |
| Fabric | 1.19.3 / 1.19.4 | loader 0.14 + Loom 1.1–1.4 | 17 | 同上 | 同上 |

加载器版本取官方推荐/最新值，实际以 `gradle.properties` 与 `build.gradle` 为准。Forge 1.18.2 / 1.19.x 的 `build.gradle` 常见写法是 `mappings channel: 'official', version: '1.19.2'`；如出现 `parchment` 参数化映射，`Mapping 空间` 仍按 Mojang 名称判断。

## 2. 断点

| 断点 | 变化 | 影响 |
|---|---|---|
| 1.18.2 → 1.19.x | 注册与网络 API 无结构性变化 | 主要是内容类（生物、结构、聊天组件、世界生成）变化；迁移时按编译错误逐类处理，不要重写注册骨架 |
| 1.19.2 → 1.19.3 | 注册表体系随 22w42a–22w45a 重排 | Yarn：`Registry.BLOCK` → `Registries.BLOCK`，`net.minecraft.util.registry.Registry` → `net.minecraft.registry.Registries`；Mojang：改用 `BuiltInRegistries` / `Registries` 常量。创造模式标签页改为注册表对象（`Registries.CREATIVE_MODE_TAB`），`Item.Properties.tab(...)` / `Item.Settings.group(...)` 移除，改用事件添加条目；Fabric 的 `FabricItemGroupBuilder` 换成 `FabricItemGroup.builder(...)`（`fabric-item-group-api-v1` 取代 `fabric-item-groups-v0`） |
| 1.19.3 → 1.19.4 | 无注册/网络断点 | 创造模式标签页与 1.20 形态一致；按 1.19.4 的 MDK / 模板写 |
| 1.19.4 → 1.20.x | Fabric：`Material` 退出方块属性 | `FabricBlockSettings.of(Material.X)` → `FabricBlockSettings.create()`；其余见 [legacy-1.20-api.md](./legacy-1.20-api.md) |

## 3. Forge 1.18.2 – 1.19.4

### 3.1 入口与事件

```java
@Mod(MyMod.MODID)
public final class MyMod {
    public static final String MODID = "example_mod";

    public MyMod() {
        IEventBus modBus = FMLJavaModLoadingContext.get().getModEventBus();
        ModBlocks.BLOCKS.register(modBus);
        ModItems.ITEMS.register(modBus);
    }
}
```

构造器注入 `IEventBus` 是 NeoForge 1.20.2+ 与 Forge 1.20.2+ 的写法；1.18.2–1.19.4 仍用 `FMLJavaModLoadingContext.get().getModEventBus()`。事件订阅仍是 `@Mod.EventBusSubscriber`，`bus = Mod.EventBusSubscriber.Bus.MOD` 对应 mod 总线，默认是 `MinecraftForge.EVENT_BUS`。

### 3.2 注册

```java
public final class ModBlocks {
    public static final DeferredRegister<Block> BLOCKS =
        DeferredRegister.create(ForgeRegistries.BLOCKS, MyMod.MODID);

    public static final RegistryObject<Block> EXAMPLE_BLOCK = BLOCKS.register(
        "example_block",
        () -> new Block(BlockBehaviour.Properties.of(Material.STONE)
            .strength(2.0F)
            .requiresCorrectToolForDrops())
    );
}

public final class ModItems {
    public static final DeferredRegister<Item> ITEMS =
        DeferredRegister.create(ForgeRegistries.ITEMS, MyMod.MODID);

    public static final RegistryObject<BlockItem> EXAMPLE_BLOCK_ITEM = ITEMS.register(
        "example_block",
        () -> new BlockItem(ModBlocks.EXAMPLE_BLOCK.get(), new Item.Properties())
    );
}
```

`BlockBehaviour.Properties.of(Material.STONE)` 在这一代是标准写法（1.16.5 叫 `AbstractBlock.Properties.of(Material.STONE)`，1.17 起重命名）。`RegistryObject` 与 `DeferredRegister.create(ForgeRegistries.X, MODID)` 一直沿用到 Forge 1.20.6；NeoForge 1.20.2 起才换成 `DeferredHolder` / `createBlocks` / `createItems`。

### 3.3 创造模式标签页

- 1.18.2 – 1.19.2：物品用 `new Item.Properties().tab(ItemGroup.TAB_MISC)` 直接挂到原版标签页；自定义标签页走 `CreativeModeTab` 的非注册表写法（各 MDK 模板不同，以项目已有写法为准）。
- 1.19.3 – 1.19.4：标签页改为注册表对象，自定义用 `DeferredRegister.create(Registries.CREATIVE_MODE_TAB, MODID)` + `CreativeModeTab` 构建，条目用 `CreativeModeTabEvent.BuildContents`（mod 总线）添加；原版标签页用 `CreativeModeTab.TAB_BUILDING_BLOCKS` 这类常量引用。在此代不要再用 `Item.Properties().tab(...)`。

### 3.4 网络（`SimpleChannel` + `FriendlyByteBuf`）

与 [forge-1.20.1-api.md](./forge-1.20.1-api.md) 第 6 节同形，差异只有两条：

- 1.17 起缓冲区类名是 `FriendlyByteBuf`（1.16.5 叫 `PacketBuffer`）。
- 1.18.2 / 1.19.x 的 `SimpleChannel.MessageBuilder` 不一定有 `consumerMainThread(...)`；模板里没有这个方法时用：

```java
CHANNEL.messageBuilder(MyMessage.class, messageId++)
    .encoder(MyMessage::encode)
    .decoder(MyMessage::decode)
    .consumer((message, contextSupplier) -> {
        NetworkEvent.Context context = contextSupplier.get();
        context.enqueueWork(() -> {
            // 主线程处理
        });
        context.setPacketHandled(true);
    })
    .add();
```

`NetworkRegistry.newSimpleChannel(new ResourceLocation(MODID, "main_channel"), () -> PROTOCOL, PROTOCOL::equals, PROTOCOL::equals)` 与 `CHANNEL.sendToServer(...)` / `CHANNEL.send(PacketDistributor.PLAYER.with(() -> player), msg)` 保持不变。

### 3.5 元数据 `META-INF/mods.toml`

```toml
modLoader = "javafml"
loaderVersion = "[43,)"
license = "All Rights Reserved"

[[mods]]
modId = "example_mod"
version = "1.0.0"
displayName = "Example Mod"
description = '''Example Forge 1.19.2 mod.'''

[[dependencies.example_mod]]
modId = "forge"
mandatory = true
versionRange = "[43,)"
ordering = "NONE"
side = "BOTH"

[[dependencies.example_mod]]
modId = "minecraft"
mandatory = true
versionRange = "[1.19.2,1.20)"
ordering = "NONE"
side = "BOTH"
```

`loaderVersion` 与 `forge` 依赖区间按版本填：1.18.2 → `[40,)`，1.19.2 → `[43,)`，1.19.3 → `[44,)`，1.19.4 → `[45,)`。`minecraft` 区间上界写成下一个大版本，不要把 1.19.x 的 `[1.19.2,1.20)` 复制到 1.18.2 工程。

### 3.6 DataGen

单一 `GatherDataEvent`（mod 总线），通过 `@Mod.EventBusSubscriber(modid = MODID, bus = Mod.EventBusSubscriber.Bus.MOD)` 订阅，`event.includeClient()` / `event.includeServer()` 区分范围，`generator.addProvider(true, provider)` 添加。Provider 构造器吃 `DataGenerator`：`LanguageProvider(DataGenerator, modid, "en_us")`、`BlockStateProvider(DataGenerator, modid, ExistingFileHelper)`、`ItemModelProvider(DataGenerator, modid, ExistingFileHelper)`、`RecipeProvider(DataGenerator)`。Gradle 任务 `./gradlew runData`。`PackOutput` 与 `RecipeProvider.Runner` 是 1.20.2+ / 1.21+ 的写法，不要出现在 1.18/1.19 工程里。

## 4. Fabric 1.18.2 – 1.19.2（Yarn）

```java
public final class ModBlocks {
    public static final Block EXAMPLE_BLOCK = Registry.register(
        Registry.BLOCK,
        new Identifier(MyMod.MODID, "example_block"),
        new Block(FabricBlockSettings.of(Material.STONE).strength(2.0F))
    );

    public static void initialize() {}
}

public final class ModItems {
    public static final Item EXAMPLE_BLOCK_ITEM = Registry.register(
        Registry.ITEM,
        new Identifier(MyMod.MODID, "example_block"),
        new BlockItem(ModBlocks.EXAMPLE_BLOCK, new Item.Settings().group(ItemGroup.MISC))
    );

    public static final ItemGroup EXAMPLE_GROUP = FabricItemGroupBuilder.build(
        new Identifier(MyMod.MODID, "example"),
        () -> new ItemStack(EXAMPLE_BLOCK_ITEM)
    );

    public static void initialize() {}
}
```

```java
// 接收（客户端 → 服务端），1.18.2 – 1.20.4 通用形态
ServerPlayNetworking.registerGlobalReceiver(
    new Identifier(MyMod.MODID, "my_packet"),
    (server, player, handler, buf, responseSender) -> {
        int value = buf.readInt();
        server.execute(() -> {
            // 服务端主线程处理
        });
    });

// 发送
PacketByteBuf buf = PacketByteBufs.create();
buf.writeInt(42);
ClientPlayNetworking.send(new Identifier(MyMod.MODID, "my_packet"), buf);
```

- 注册表容器是 `Registry.BLOCK` / `Registry.ITEM`（`net.minecraft.util.registry.Registry`），不是 `Registries`。
- 物品组用 `FabricItemGroupBuilder.build(id, iconSupplier)`，物品用 `Item.Settings().group(ItemGroup.MISC)` 挂靠。
- 网络是 `PacketByteBuf` + `Identifier` 的旧 API；`CustomPayload` / `StreamCodec` / `PayloadTypeRegistry` 是 1.20.5+ 才有的。

## 5. Fabric 1.19.3 – 1.19.4

只改与 1.19.3 断点相关的三处，其余（入口、网络、`FabricBlockSettings.of(Material.X)`）与第 4 节一致：

```java
import net.minecraft.registry.Registries;

public static final Block EXAMPLE_BLOCK = Registry.register(
    Registries.BLOCK,
    new Identifier(MyMod.MODID, "example_block"),
    new Block(FabricBlockSettings.of(Material.STONE).strength(2.0F))
);
```

```java
public static final ItemGroup EXAMPLE_GROUP = FabricItemGroup.builder(
        new Identifier(MyMod.MODID, "example"))
    .displayName(Text.literal("Example"))
    .icon(() -> new ItemStack(ModItems.EXAMPLE_BLOCK_ITEM))
    .entries((enabledFeatures, entries) -> entries.add(ModItems.EXAMPLE_BLOCK_ITEM))
    .build();

// 把物品加入原版标签页，替代 Item.Settings().group(...)
ItemGroupEvents.modifyEntriesEvent(ItemGroups.INGREDIENTS)
    .register(entries -> entries.add(ModItems.EXAMPLE_BLOCK_ITEM));
```

`ItemGroups` 常量类、`ItemGroupEvents` 来自 `fabric-item-group-api-v1`；1.19.2 及以前是 `ItemGroup` 常量与 `fabric-item-groups-v0`，两边不要混用。

## 6. 侧别与 mixin

- Forge：`@Mod.EventBusSubscriber(value = Dist.CLIENT)`、`DistExecutor` 或 `@OnlyIn(Dist.CLIENT)` 隔离客户端代码；游戏总线是 `MinecraftForge.EVENT_BUS`。
- Fabric：`@Environment(EnvType.CLIENT)` 或 `client` entrypoint。
- mixin 的 `compatibilityLevel` 用 `JAVA_17`（1.18 起）；1.16.5 是 `JAVA_8`，1.12.2 项目通常不接标准 mixin。
- Yarn 类名：`Identifier`、`ItemStack`、`Item.Settings`、`World`、`PlayerEntity`、`ServerPlayerEntity`；同一代 Mojang 映射下为 `ResourceLocation`、`ItemStack`、`Item.Properties`、`Level`、`Player`、`ServerPlayer`。两套名称不要混写在同一个文件里。

## 7. 常见错误

| 写法 | 出错版本 | 修复 |
|---|---|---|
| `Registries.BLOCK` / `ItemGroups` / `FabricItemGroup.builder` | Fabric 1.19.2 及更早 | 改 `Registry.BLOCK` / `ItemGroup` / `FabricItemGroupBuilder.build` |
| `Item.Properties().tab(...)` / `Item.Settings().group(...)` | 1.19.3+ | 改创造模式标签页事件（Forge `CreativeModeTabEvent.BuildContents`，Fabric `ItemGroupEvents.modifyEntriesEvent`） |
| `RegistryObject` + `DeferredRegister.create(ForgeRegistries.X, ...)` 改成 `createBlocks` | Forge 1.18.2–1.19.4 | 没有 `createBlocks`；只有 NeoForge 1.20.2+ 才有 |
| `fromNamespaceAndPath` | 1.18.2–1.19.4 | 不存在；用 `new ResourceLocation(...)`（Mojang）或 `new Identifier(...)`（Yarn） |
| `FriendlyByteBuf` | 1.16.5 | 1.16.5 叫 `PacketBuffer`，见 [legacy-1.16.5-api.md](./legacy-1.16.5-api.md) |
| `consumerMainThread` 编译报错 | Forge 1.18.2 / 1.19.x | 用 `consumer(...)` + `enqueueWork` + `setPacketHandled(true)` |
