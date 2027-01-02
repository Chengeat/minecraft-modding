# NeoForge 网络 Payload 模板

这个模板提供 NeoForge 下一个双向 payload 的最小可运行骨架：定义、注册、收发、错误处理，可直接复制后修改字段名。

**适用平台**：NeoForge
**适用 MC 版本**：NeoForge 1.20.5 – 1.21.8 与 26.x（`RegisterPayloadHandlersEvent` 复数 + `PayloadRegistrar` + `StreamCodec` 自 NeoForge 20.5 起）
**不适用**：NeoForge 20.2–20.4（第一版 payload API：`RegisterPayloadHandlerEvent` 单数 + `IPayloadRegistrar` + `write`/`id`，见 [legacy-1.20-api.md](../legacy-1.20-api.md)）、Forge 1.13–1.20.6（`SimpleChannel`，见 [forge-1.20.1-api.md](../forge-1.20.1-api.md)）、Forge 1.12.2（`SimpleNetworkWrapper`，见 [forge-1.12.2-api.md](../forge-1.12.2-api.md)）

## 1. Payload 定义（common 源码集）

```java
package com.example.mymod.networking;

import io.netty.buffer.ByteBuf;
import net.minecraft.network.codec.ByteBufCodecs;
import net.minecraft.network.codec.StreamCodec;
import net.minecraft.network.protocol.common.custom.CustomPacketPayload;
import net.minecraft.resources.ResourceLocation;

public record MyData(String name, int age) implements CustomPacketPayload {

    public static final CustomPacketPayload.Type<MyData> TYPE =
        new CustomPacketPayload.Type<>(
            ResourceLocation.fromNamespaceAndPath("example_mod", "my_data")
        );

    public static final StreamCodec<ByteBuf, MyData> STREAM_CODEC =
        StreamCodec.composite(
            ByteBufCodecs.STRING_UTF8, MyData::name,
            ByteBufCodecs.VAR_INT, MyData::age,
            MyData::new
        );

    @Override
    public CustomPacketPayload.Type<? extends CustomPacketPayload> type() {
        return TYPE;
    }
}
```

字段规则：

- 编解码顺序必须与 record 构造参数顺序一致。
- 字符串用 `ByteBufCodecs.STRING_UTF8`，不要用无界字符串。
- 整数用 `ByteBufCodecs.VAR_INT` 节省带宽；需要固定宽度时用 `ByteBufCodecs.INT`。
- 需要注册表对象（物品、方块）时改用 `StreamCodec<RegistryFriendlyByteBuf, T>` 与 `ByteBufCodecs.holderRegistry(...)`。

## 2. 注册与接收（mod 事件总线）

```java
package com.example.mymod.networking;

import net.minecraft.network.chat.Component;
import net.neoforged.bus.api.SubscribeEvent;
import net.neoforged.fml.common.EventBusSubscriber;
import net.neoforged.neoforge.network.event.RegisterPayloadHandlersEvent;
import net.neoforged.neoforge.network.handling.DirectionalPayloadHandler;
import net.neoforged.neoforge.network.registration.PayloadRegistrar;

@EventBusSubscriber(modid = "example_mod", bus = EventBusSubscriber.Bus.MOD)
public final class MyModNetwork {
    private MyModNetwork() {}

    @SubscribeEvent
    public static void register(final RegisterPayloadHandlersEvent event) {
        PayloadRegistrar registrar = event.registrar("1");

        registrar.playToServer(
            MyData.TYPE,
            MyData.STREAM_CODEC,
            (payload, context) -> context.enqueueWork(() -> {
                // 服务端主线程：先校验 payload.age() 范围，再使用
                int age = payload.age();
                if (age < 0 || age > 120) {
                    context.disconnect(Component.translatable("example_mod.networking.invalid_age"));
                    return;
                }
                // 权威状态修改放在这里
            }).exceptionally(e -> {
                context.disconnect(Component.translatable(
                    "example_mod.networking.failed", e.getMessage()));
                return null;
            })
        );

        registrar.playToClient(
            MyData.TYPE,
            MyData.STREAM_CODEC,
            (payload, context) -> context.enqueueWork(() -> {
                // 客户端主线程：展示同步数据
            })
        );
    }
}
```

`event.registrar("1")` 的字符串是协议版本，两端必须一致。

## 3. 双向注册（可选）

同一个 payload 需要双向使用时，用 `playBidirectional` 配 `DirectionalPayloadHandler`：

```java
registrar.playBidirectional(
    MyData.TYPE,
    MyData.STREAM_CODEC,
    new DirectionalPayloadHandler<>(
        ClientHandler::handle,   // 客户端回调
        ServerHandler::handle    // 服务端回调
    )
);
```

回调签名：`(MyData payload, IPayloadContext context) -> void`。

## 4. 网络线程处理（可选）

默认回调在主线程。需要耗时计算时切到网络线程，再显式回主线程：

```java
@SubscribeEvent
public static void register(final RegisterPayloadHandlersEvent event) {
    PayloadRegistrar registrar = event.registrar("1")
        .executesOn(HandlerThread.NETWORK);

    registrar.playToServer(MyData.TYPE, MyData.STREAM_CODEC,
        (payload, context) -> {
            int result = heavyCompute(payload);
            context.enqueueWork(() -> applyResult(result));
        });
}
```

注意 `executesOn` 返回新的 registrar 实例，必须保存返回值。

## 5. 发送

```java
// 客户端 → 服务端
PacketDistributor.sendToServer(new MyData("Steve", 20));

// 服务端 → 单个玩家
PacketDistributor.sendToPlayer(serverPlayer, new MyData("Alex", 21));

// 服务端 → 所有玩家
PacketDistributor.sendToAllPlayers(new MyData("Alex", 21));

// 服务端 → 追踪某区块的玩家
PacketDistributor.sendToPlayersTrackingChunk(serverLevel, chunkPos, payload);
```

## 6. 语言键

在 DataGen 的 `LanguageProvider` 中补上：

```java
add("example_mod.networking.failed", "Network synchronization failed: %s");
add("example_mod.networking.invalid_age", "Invalid data received from client.");
```

`Component.translatable(key, args)` 的参数顺序必须与 `%s` 占位符一致。

## 7. 常见错误

| 错误 | 原因 | 修复 |
|---|---|---|
| `Unknown custom payload type` | payload 未注册，或 TYPE 的 ID 与注册时不一致 | 检查 `register` 是否被调用、ID 字符串是否一致 |
| 服务端只收到空数据 | 编解码字段顺序与构造参数顺序不一致 | 对齐 `STREAM_CODEC` 与 record 组件 |
| `IndexOutOfBoundsException` | 两端字段数量不同，或客户端/服务端模组版本不同 | 统一两端版本与协议字符串 |
| 网络线程访问世界崩溃 | 回调中直接操作世界 | 用 `context.enqueueWork(...)` |
| 异常被吞掉 | 用了 `enqueueWork` 但没有 `exceptionally` | 补上异常处理并断开连接 |

## 8. 使用检查清单

- [ ] payload 类在 common 源码集，两端都能加载。
- [ ] 注册事件订阅在 mod 总线。
- [ ] `playToServer` / `playToClient` 方向正确。
- [ ] 服务端对客户端数据做了校验。
- [ ] 回调内没有直接操作渲染或世界（除非已切回主线程）。
- [ ] 负载大小在限制内（发往客户端 ≤ 1 MiB，发往服务端 < 32 KiB）。
- [ ] `runClient` 与 `runServer` 都能收发并验证效果。
