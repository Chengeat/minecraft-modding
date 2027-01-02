# 1.20.x API 路径（Fabric 1.20.x / NeoForge 1.20.2–1.20.6 / Forge 1.20.2–1.20.6）

这个文件用于 `minecraft_version` 为 `1.20.1`–`1.20.6` 的项目。Forge 1.20.1 走 [forge-1.20.1-api.md](./forge-1.20.1-api.md)；1.21+ 走 [neoforge-api.md](./neoforge-api.md) / [fabric-api.md](./fabric-api.md)；更低的 1.19 / 1.18 走 [legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md)。

## 1. 版本、Java 与元数据

| 加载器 | MC 版本 | 加载器版本 | Java | 构建 / 映射 | 元数据文件（相对 `src/main/resources`） |
|---|---|---|---|---|---|
| NeoForge | 1.20.2 | 20.2.x（20.2.59-beta 起为新注册表） | 17 | NeoGradle / ModDevGradle，Mojang official | `META-INF/mods.toml` |
| NeoForge | 1.20.3 / 1.20.4 | 20.4.x | 17 | 同上 | `META-INF/mods.toml` |
| NeoForge | 1.20.5 / 1.20.6 | 20.5.x / 20.6.x | 21 | 同上 | `META-INF/neoforge.mods.toml` |
| Fabric | 1.20.1 – 1.20.4 | loader 0.14–0.16 + Loom 1.4–1.6 | 17 | Fabric Loom，Yarn | `fabric.mod.json` |
| Fabric | 1.20.5 / 1.20.6 | loader 0.15+ + Loom 1.7+ | 21 | 同上 | `fabric.mod.json` |
| Forge | 1.20.1 | 47.4.x | 17 | ForgeGradle 6，Mojang official | `META-INF/mods.toml` |
| Forge | 1.20.2 / 1.20.4 / 1.20.6 | 48.1.0 / 49.2.13 / 50.2.17 | 17 / 17 / 21 | ForgeGradle 6 | `META-INF/mods.toml` |

加载器版本取官方推荐/最新值，实际以项目 `gradle.properties` 与 `build.gradle` 为准；Forge 1.20.2–1.20.6 官方有构建但生态极小，新项目不要选，见第 6 节。

## 2. 三个硬断点（先判断项目落在哪一侧）

| 断点 | 发生的变化 | 影响 |
|---|---|---|
| 1.20.1 → 1.20.2 | NeoForge 注册表重写（20.2.59-beta 起） | `RegistryObject` 被 `DeferredHolder` 取代；`DeferredRegister.createBlocks` / `createItems` 出现，返回 `DeferredBlock` / `DeferredItem`；`IForgeRegistry` 换成 vanilla `Registry`，原版注册表用 `BuiltInRegistries`，NeoForge 注册表用 `NeoForgeRegistries` |
| 1.20.4 → 1.20.5 | Java 17 → 21；vanilla 数据组件；NeoForge 第二次网络重写 | `ItemStack` 不再有 `CompoundTag`，改用 `DataComponentType`；`CustomPacketPayload` 改为 `Type<T>` + `StreamCodec`，注册事件 `RegisterPayloadHandlersEvent`（复数）+ `PayloadRegistrar`；元数据改名 `META-INF/neoforge.mods.toml`；`@Mod.EventBusSubscriber` 顶层化为 `@EventBusSubscriber`，`Bus.FORGE` 改为 `Bus.GAME`；`BlockEntity.saveAdditional` 等序列化方法多一个 `HolderLookup.Provider` 参数 |
| 1.20.5 → 1.20.6 | 移除 `Event.Result`（NeoForge）等增量改动 | 以 20.6 的 MDK 与文档为准，不要拿 1.20.5 示例硬套 |

## 3. Fabric 1.20.1 – 1.20.4

```java
public final class ModBlocks {
    public static final Block EXAMPLE_BLOCK = Registry.register(
        Registries.BLOCK,
        new Identifier(MyMod.MODID, "example_block"),
        new Block(FabricBlockSettings.create().strength(2.0F).requiresTool())
    );

    public static void initialize() {}
}
```

```java
public final class ModItems {
    public static final Item EXAMPLE_BLOCK_ITEM = Registry.register(
        Registries.ITEM,
        new Identifier(MyMod.MODID, "example_block"),
        new BlockItem(ModBlocks.EXAMPLE_BLOCK, new Item.Settings())
    );

    public static final ItemGroup EXAMPLE_GROUP = FabricItemGroup.builder(
            new Identifier(MyMod.MODID, "example"))
        .displayName(Text.literal("Example"))
        .icon(() -> new ItemStack(EXAMPLE_BLOCK_ITEM))
        .entries((enabledFeatures, entries) -> entries.add(EXAMPLE_BLOCK_ITEM))
        .build();

    public static void initialize() {}
}
```

- 方块属性用 `FabricBlockSettings.create()`；`FabricBlockSettings.of(Material.X)` 是 1.19 及更早写法，1.20 起 `Material` 不再参与。
- 网络是旧 API（1.20.5 之前）：`PacketByteBuf` + `Identifier`，用 `ServerPlayNetworking.registerGlobalReceiver(Identifier, (server, player, handler, buf, responseSender) -> ...)`、`ClientPlayNetworking.send(Identifier, PacketByteBuf)`。不要在此版本写 `CustomPayload` / `StreamCodec`。
- 资源定位用 `new Identifier(namespace, path)`；`Identifier.of(...)` 是 1.21+ 写法。

## 4. NeoForge 1.20.2 – 1.20.4

```java
public final class ModBlocks {
    public static final DeferredRegister.Blocks BLOCKS =
        DeferredRegister.createBlocks(MyMod.MODID);

    public static final DeferredBlock<Block> EXAMPLE_BLOCK = BLOCKS.register(
        "example_block",
        () -> new Block(BlockBehaviour.Properties.of()
            .mapColor(MapColor.STONE)
            .strength(2.0F)
            .requiresCorrectToolForDrops())
    );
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

- `DeferredRegister.Blocks` / `.Items` 与 `DeferredBlock` / `DeferredItem` 在 20.2 就存在，不是 1.21 才有；`RegistryObject` 在此线已不可用。
- 自定义内容用 `DeferredHolder<RegistryType, MyType>`；查原版注册表用 `BuiltInRegistries.BLOCK`（不是 `ForgeRegistries.BLOCKS`）。
- 事件订阅仍是 `@Mod.EventBusSubscriber(modid = MODID)`（游戏总线）与 `@Mod.EventBusSubscriber(modid = MODID, bus = Mod.EventBusSubscriber.Bus.MOD)`（mod 总线）；`@EventBusSubscriber` 顶层类与 `Bus.GAME` 是 1.20.5 才有的。
- 元数据是 `META-INF/mods.toml`，依赖项写 `modId = "neoforge"`，`versionRange` 覆盖 `20.2` / `20.4` 线；1.20.2–1.20.4 不存在 `neoforge.mods.toml`。
- 网络（20.4 重构后的第一版 payload API，1.20.3–1.20.4 文档口径）：

```java
public record MyData(String name, int age) implements CustomPacketPayload {
    public static final ResourceLocation ID = new ResourceLocation("example_mod", "my_data");

    public MyData(FriendlyByteBuf buffer) {
        this(buffer.readUtf(), buffer.readInt());
    }

    @Override
    public void write(FriendlyByteBuf buffer) {
        buffer.writeUtf(name());
        buffer.writeInt(age());
    }

    @Override
    public ResourceLocation id() {
        return ID;
    }
}
```

```java
@SubscribeEvent // mod 总线
public static void register(final RegisterPayloadHandlerEvent event) {
    final IPayloadRegistrar registrar = event.registrar("example_mod"); // 命名空间
    registrar.play(MyData.ID, MyData::new, handler -> handler
        .client(ClientPayloadHandler.getInstance()::handleData)
        .server(ServerPayloadHandler.getInstance()::handleData));
}
```

  处理函数拿到 `PlayPayloadContext`：回调在网络线程执行，回主线程用 `context.workHandler().submitAsync(...)`，异常要显式处理。发送用 `PacketDistributor`。20.4 的 `PacketDistributor` 与注册器细节与 20.5+ 不同，编译不过时以 `https://docs.neoforged.net/docs/1.20.4/networking/payload` 为准，不要直接套 1.21 示例。

## 5. NeoForge 1.20.5 / 1.20.6

与 1.21.x 同形，直接读 [neoforge-api.md](./neoforge-api.md) 的骨架，并保留以下差异：

- `ResourceLocation`：20.5 的官方示例仍写 `new ResourceLocation(ns, path)`；1.21 起构造器不再公开，统一 `ResourceLocation.fromNamespaceAndPath(ns, path)`。项目里按 MDK 示例选一种，不要混写。
- 元数据在 `META-INF/neoforge.mods.toml`，`loaderVersion` 依赖区间写 `[20.6,)` 这类 20.x 值，不是 `[21,)`。
- 数据组件、`RegisterPayloadHandlersEvent` + `PayloadRegistrar` + `StreamCodec`、`@EventBusSubscriber`、`Bus.GAME` 全部与 1.21 相同。
- 1.20.6 额外移除了 NeoForge 的 `Event.Result` 体系；涉及事件取消/结果的代码查 20.6 迁移说明。

## 6. Forge 1.20.2 – 1.20.6（存在但不要新用）

Forge 官方在这几个版本上仍有构建（48.1.0 / 49.2.13 / 50.2.17），但：

- 代码主线仍是 Forge 路线：`META-INF/mods.toml`、`DeferredRegister.create(ForgeRegistries.X, MODID)`、`RegistryObject`、`SimpleChannel`；不要复制 NeoForge 的 `createBlocks` / `DeferredHolder`。
- 1.20.5+ 的 vanilla 侧变更（数据组件、`ResourceLocation`、`StreamCodec`）同样适用；网络层以该版本 Forge 文档与源码为准，本 Skill 未对 Forge 1.20.2–1.20.6 的网络细节做逐版本验证。
- 生态集中度远低于 Forge 1.20.1、NeoForge 1.20.4 与 1.21.x：迁移目标优先选 1.20.1 或 NeoForge 1.20.4 / 1.21.1。

## 7. 常见错误

| 写法 | 出错版本 | 修复 |
|---|---|---|
| `RegistryObject<Block>` + `DeferredRegister.create(ForgeRegistries.BLOCKS, ...)` | NeoForge 1.20.2–1.20.4 | 改 `DeferredRegister.createBlocks(MODID)` + `DeferredBlock<Block>` |
| `RegisterPayloadHandlersEvent` / `PayloadRegistrar` | NeoForge 1.20.4 及更早 | 改 `RegisterPayloadHandlerEvent` + `IPayloadRegistrar` + `write`/`id` |
| `RegisterPayloadHandlerEvent` / `IPayloadRegistrar` | NeoForge 1.20.5+ | 改 `RegisterPayloadHandlersEvent` + `PayloadRegistrar` + `StreamCodec` |
| `neoforge.mods.toml` | NeoForge 1.20.2–1.20.4 | 文件名改回 `META-INF/mods.toml` |
| `stack.getOrCreateTag()` / `CompoundTag` | 1.20.5+ 的 NeoForge（含 1.21） | 改数据组件 `stack.getOrDefault(...)` / `stack.set(...)` |
| `new ResourceLocation(...)` | 1.21+ | 改 `ResourceLocation.fromNamespaceAndPath(...)` |
| `CustomPayload` / `StreamCodec` / `Identifier.of` | Fabric 1.20.1–1.20.4 | 退回 `PacketByteBuf` + `Identifier` 与 `new Identifier(...)` |
| `FabricBlockSettings.of(Material.X)` | Fabric 1.20+ | 改 `FabricBlockSettings.create()` |
| `BlockBehaviour.Properties` / `FriendlyByteBuf` 等 1.17+ 名称出现在 1.16.5 工程 | 1.16.5 | 见 [legacy-1.16.5-api.md](./legacy-1.16.5-api.md) |
