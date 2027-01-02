# 网络与事件

这个文件用于在实现客户端/服务端同步或事件订阅时，对比 NeoForge、Fabric、Forge 的网络栈与事件总线差异，并给出线程与权威性的硬性规则。低版本（NeoForge 20.2–20.4、Fabric 1.20.4 及更早、Forge 1.16.5 / 1.12.2）的写法见第 9 节与对应 legacy 文件。

## 1. 网络 API 对照

| 项 | NeoForge 20.5+（含 1.21.x） | Fabric 1.20.5+ / 1.21+ | Forge 1.20.1（1.16.5–1.20.6 同形） |
|---|---|---|---|
| payload 接口 | `CustomPacketPayload` | `CustomPayload` | 无 payload 接口，用消息类 |
| 类型标识 | `CustomPacketPayload.Type<T>` | `CustomPayload.Type<T>` | `SimpleChannel` + 消息 ID |
| 编解码 | `StreamCodec<ByteBuf, T>` | `StreamCodec<RegistryByteBuf, T>` | `FriendlyByteBuf` 手写 encode/decode |
| 注册事件 | `RegisterPayloadHandlersEvent`（mod 总线） | `PayloadTypeRegistry.playC2S()/playS2C()` | `NetworkRegistry.newSimpleChannel` |
| 注册器 | `PayloadRegistrar`，`event.registrar("1")` | 直接调用 `register(TYPE, CODEC)` | `CHANNEL.messageBuilder(...)` |
| 接收 | `registrar.playToServer(TYPE, CODEC, handler)` | `ServerPlayNetworking.registerGlobalReceiver(TYPE, handler)` | `.consumerMainThread(MyMessage::handle)` |
| 发送（C→S） | `PacketDistributor.sendToServer(payload)` | `ClientPlayNetworking.send(payload)` | `CHANNEL.sendToServer(msg)` |
| 发送（S→C） | `PacketDistributor.sendToPlayer(player, payload)` | `ServerPlayNetworking.send(player, payload)` | `CHANNEL.send(PacketDistributor.PLAYER.with(...), msg)` |
| 线程调度 | `context.enqueueWork(...)` | `context.server().execute(...)` / `context.client().execute(...)` | `ctx.get().enqueueWork(...)` |
| 负载上限 | 发往客户端 ≤ 1 MiB；发往服务端 < 32 KiB | 遵循 vanilla 1 MiB / 32 KiB 限制 | `FriendlyByteBuf` 受 vanilla 限制 |

**禁止混用**：1.20.5 之前的 Fabric 网络写法（`PacketByteBuf` + `Identifier`）与 1.20.5+ 完全不同；NeoForge 20.4 的 `RegisterPayloadHandlerEvent`（单数）+ `IPayloadRegistrar` + `write`/`id` 与 20.5 起的 `RegisterPayloadHandlersEvent`（复数）+ `PayloadRegistrar` + `StreamCodec` 是两套 API（边界是 20.5，不是 1.21.4）；Forge 的 `SimpleChannel` 与 1.12.2 的 `SimpleNetworkWrapper` 也无兼容关系。

## 2. 服务端权威性

所有网络实现必须遵守：

1. 客户端发送的 payload 一律不可信。校验数值范围、玩家权限、目标实体是否存在、当前状态是否允许。
2. 世界状态只在逻辑服务端修改。客户端 payload 只表达"意图"，不直接携带最终状态。
3. 服务端到客户端的 payload 用于展示同步（GUI 数据、粒子、音效），不用于权威状态。
4. 不要用网络包传输大对象；只传最小必要字段（ID、坐标、枚举序号）。

## 3. 线程规则

- 接收回调默认在 Netty 网络线程执行（Fabric 明确如此；NeoForge 20.5+ 默认主线程，可用 `executesOn(HandlerThread.NETWORK)` 改回网络线程）。
- 不要在网络线程访问世界、实体、玩家背包或渲染对象。
- NeoForge 20.5+：用 `context.enqueueWork(() -> { ... }).exceptionally(e -> ...)` 调度到主线程并处理异常，否则异常会被吞掉；NeoForge 20.4 及以前用 `context.workHandler().submitAsync(...)`。
- Fabric：用 `context.server().execute(...)` 或 `context.client().execute(...)`（1.20.5+）；1.20.4 及更早的 `ServerPlayNetworking` 回调直接拿 `MinecraftServer`，用 `server.execute(...)`。
- Forge 1.13–1.20.6：用 `ctx.get().enqueueWork(...)`，并调用 `ctx.get().setPacketHandled(true)`。
- Forge 1.12.2：用 `MinecraftServer.addScheduledTask(...)`（服务端）或 `Minecraft.getMinecraft().addScheduledTask(...)`（客户端）。

## 4. NeoForge 20.5+（含 1.21.x）完整链路

```java
// 1) payload 定义（common 源码集）
public record MyData(String name, int age) implements CustomPacketPayload {
    public static final Type<MyData> TYPE =
        new Type<>(ResourceLocation.fromNamespaceAndPath("example_mod", "my_data"));

    public static final StreamCodec<ByteBuf, MyData> STREAM_CODEC = StreamCodec.composite(
        ByteBufCodecs.STRING_UTF8, MyData::name,
        ByteBufCodecs.VAR_INT, MyData::age,
        MyData::new
    );

    @Override
    public Type<? extends CustomPacketPayload> type() {
        return TYPE;
    }
}
```

```java
// 2) 注册（mod 事件总线）
@SubscribeEvent
public static void register(final RegisterPayloadHandlersEvent event) {
    PayloadRegistrar registrar = event.registrar("1");
    registrar.playToServer(
        MyData.TYPE,
        MyData.STREAM_CODEC,
        (payload, context) -> {
            context.enqueueWork(() -> {
                // 服务端主线程：先校验 payload.age() 再使用
            }).exceptionally(e -> {
                context.disconnect(Component.translatable("example_mod.networking.failed", e.getMessage()));
                return null;
            });
        }
    );
}
```

```java
// 3) 发送
PacketDistributor.sendToServer(new MyData("Steve", 20));                    // 客户端
PacketDistributor.sendToPlayer(serverPlayer, new MyData("Alex", 21));       // 服务端
PacketDistributor.sendToAllPlayers(new MyData("Alex", 21));                // 服务端广播
```

## 5. Fabric 1.20.5+ / 1.21+ 完整链路（Yarn 映射）

```java
// 1) payload 定义（common 源码集）
public record MyData(String name, int age) implements CustomPayload {
    public static final Identifier ID = Identifier.of("example_mod", "my_data");

    public static final CustomPayload.Type<MyData> TYPE =
        new CustomPayload.Type<>(ID, CODEC);

    public static final StreamCodec<RegistryByteBuf, MyData> CODEC =
        StreamCodec.composite(
            ByteBufCodecs.STRING_UTF8, MyData::name,
            ByteBufCodecs.VAR_INT, MyData::age,
            MyData::new
        );

    @Override
    public Type<? extends CustomPayload> getId() {
        return TYPE;
    }
}
```

```java
// 2) 注册（common 初始化）
PayloadTypeRegistry.playC2S().register(MyData.TYPE, MyData.CODEC);
ServerPlayNetworking.registerGlobalReceiver(MyData.TYPE, (payload, context) -> {
    ServerPlayerEntity player = context.player();
    context.server().execute(() -> {
        // 服务端主线程：校验后使用 payload.age()
    });
});
```

```java
// 3) 发送
ClientPlayNetworking.send(new MyData("Steve", 20));               // 客户端
ServerPlayNetworking.send(serverPlayer, new MyData("Alex", 21));  // 服务端
```

Mojang 映射下把 `Identifier` 换成 `ResourceLocation`、`ServerPlayerEntity` 换成 `ServerPlayer`。

## 6. 事件总线对照

| 平台 | 游戏/世界事件总线 | 生命周期/注册事件总线 | 订阅方式 |
|---|---|---|---|
| NeoForge 20.5+（含 1.21.x） | `NeoForge.EVENT_BUS` | 构造器注入的 `IEventBus` | `@SubscribeEvent` + `@EventBusSubscriber(bus = ...)` 或 `addListener` |
| NeoForge 20.2–20.4 | `NeoForge.EVENT_BUS` | 构造器注入的 `IEventBus` | `@SubscribeEvent` + `@Mod.EventBusSubscriber(bus = Mod.EventBusSubscriber.Bus.FORGE / MOD)` |
| Fabric 1.19.3+ | 无全局事件总线 | 无 | Fabric API 回调，如 `UseBlockCallback.EVENT.register(...)` |
| Forge 1.13–1.20.6 | `MinecraftForge.EVENT_BUS` | `FMLJavaModLoadingContext.get().getModEventBus()` | `@SubscribeEvent` + `@Mod.EventBusSubscriber` 或 `addListener` |
| Forge 1.12.2 | `MinecraftForge.EVENT_BUS` | 无 mod 总线；生命周期用 `@Mod.EventHandler`（`FMLPreInitializationEvent`、`FMLInitializationEvent`、`FMLServerStartingEvent`） | `@SubscribeEvent`（`net.minecraftforge.fml.common.eventhandler`）+ `@Mod.EventBusSubscriber` |

NeoForge 常见事件归属（20.5+）：

- mod 总线：`RegisterPayloadHandlersEvent`、`GatherDataEvent`、`BuildCreativeModeTabContentsEvent`、`EntityRenderersEvent`、`ModelEvent`。
- 游戏总线：`BlockEvent.BreakEvent`、`PlayerEvent`、`LivingEvent`、`TickEvent`、`RenderGuiOverlayEvent`（客户端）。

Fabric 常见回调：`ServerLifecycleEvents.SERVER_STARTED`、`UseBlockCallback.EVENT`、`PlayerBlockBreakEvents.AFTER`、`ClientTickEvents.END_CLIENT_TICK`（客户端）。

Forge 1.12.2 常见订阅：`PlayerInteractEvent.RightClickBlock`、`BlockEvent.BreakEvent`、`TickEvent.PlayerTickEvent`。

## 7. 侧别隔离

- 客户端专属接收器必须放在 client 源码集或 `ClientModInitializer` 中。
- NeoForge 20.5+ 用 `@EventBusSubscriber(value = Dist.CLIENT)` 或 `@EventBusSubscriber(modid = MODID, bus = MOD)` 配合类级 `@OnlyIn(Dist.CLIENT)`；20.2–20.4 用 `@Mod.EventBusSubscriber(value = Dist.CLIENT)`。
- Fabric 用 `@Environment(EnvType.CLIENT)` 或 `client` entrypoint。
- Forge 1.13–1.20.6 用 `@Mod.EventBusSubscriber(value = Dist.CLIENT)` 或 `DistExecutor`；1.12.2 用 `@SideOnly(Side.CLIENT)`（`net.minecraftforge.fml.relauncher`）与 `@SidedProxy`。
- 在 common/server 代码中引用 `MinecraftClient` / `Minecraft` 会在 dedicated server 上抛 `NoClassDefFoundError`（1.12.2 上对应 `Minecraft.getMinecraft()`）。

## 8. 排查顺序

网络问题出现时按顺序检查：

1. payload 是否在两端都注册，且 TYPE / ID 一致。
2. C2S 与 S2C 是否注册到正确的方向（`playToServer` vs `playToClient`；`playC2S` vs `playS2C`）。
3. 编解码字段顺序是否一致，字段类型是否匹配。
4. 接收端是否在主线程操作世界。
5. 负载是否超过 1 MiB / 32 KiB 限制。
6. 客户端与服务端模组版本是否一致（协议版本字符串是否匹配）。

## 9. 低版本网络速查

| 版本代 | 发送 | 接收 / 注册 | 缓冲 / 编解码 | 线程调度 | 详细文件 |
|---|---|---|---|---|---|
| NeoForge 20.2–20.4 | `PacketDistributor` | `RegisterPayloadHandlerEvent` + `IPayloadRegistrar` | `CustomPacketPayload.write(FriendlyByteBuf)` / `id()`，手写读写 | `context.workHandler().submitAsync(...)` | [legacy-1.20-api.md](./legacy-1.20-api.md) 第 4 节 |
| Fabric 1.18–1.20.4 | `ClientPlayNetworking.send(Identifier, buf)`、`ServerPlayNetworking.send(player, Identifier, buf)` | `ServerPlayNetworking.registerGlobalReceiver(Identifier, ...)` / `ClientPlayNetworking.registerGlobalReceiver(...)` | `PacketByteBuf` / `PacketByteBufs.create()`，手写读写 | `server.execute(...)` / `client.execute(...)` | [legacy-1.20-api.md](./legacy-1.20-api.md) 第 3 节、[legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md) 第 4 节 |
| Forge 1.13–1.20.6 | `SimpleChannel.sendToServer` / `send(PacketDistributor..., msg)` | `NetworkRegistry.newSimpleChannel` + `messageBuilder(...).encoder().decoder().consumer(...)` | 1.16.5 为 `PacketBuffer`，1.17+ 为 `FriendlyByteBuf` | `ctx.get().enqueueWork(...)` + `setPacketHandled(true)` | [forge-1.20.1-api.md](./forge-1.20.1-api.md) 第 6 节、[legacy-1.16.5-api.md](./legacy-1.16.5-api.md) 第 3.5 节 |
| Forge 1.12.2 | `SimpleNetworkWrapper.sendToServer` / `sendToAll` / `sendTo` | `NetworkRegistry.INSTANCE.newSimpleChannel` + `registerMessage(Handler.class, Packet.class, discriminator, Side)` | `IMessage.fromBytes(ByteBuf)` / `toBytes(ByteBuf)` | `MinecraftServer.addScheduledTask(...)` / `Minecraft.getMinecraft().addScheduledTask(...)` | [forge-1.12.2-api.md](./forge-1.12.2-api.md) 第 5 节 |
