# Fabric API 要点

这个文件用于平台为 Fabric 时，提供入口点、注册、元数据、事件、DataGen、网络与 mixin 的可运行骨架；适用版本为 1.20.5+（含 1.21.x）与 26.x，默认 Yarn 映射，Mojang 映射替换见 [version-migration.md](./version-migration.md)。Fabric 1.20.1–1.20.4 见 [legacy-1.20-api.md](./legacy-1.20-api.md)，1.18.2–1.19.4 见 [legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md)，1.16.5 见 [legacy-1.16.5-api.md](./legacy-1.16.5-api.md)。

## 1. 入口点

```java
package com.example.mymod;

import net.fabricmc.api.ModInitializer;

public final class MyMod implements ModInitializer {
    public static final String MODID = "example_mod";

    @Override
    public void onInitialize() {
        ModItems.initialize();
        MyModNetwork.initialize();
    }
}
```

```java
package com.example.mymod.client;

import net.fabricmc.api.ClientModInitializer;

public final class MyModClient implements ClientModInitializer {
    @Override
    public void onInitializeClient() {
        // 渲染、GUI、键位、客户端网络接收器
    }
}
```

## 2. 注册

```java
package com.example.mymod.items;

import com.example.mymod.MyMod;
import net.minecraft.item.BlockItem;
import net.minecraft.item.Item;
import net.minecraft.registry.Registries;
import net.minecraft.registry.Registry;
import net.minecraft.util.Identifier;

public final class ModItems {
    public static final Item EXAMPLE_ITEM = Registry.register(
        Registries.ITEM,
        Identifier.of(MyMod.MODID, "example_item"),
        new Item(new Item.Settings())
    );

    public static final BlockItem EXAMPLE_BLOCK_ITEM = Registry.register(
        Registries.ITEM,
        Identifier.of(MyMod.MODID, "example_block"),
        new BlockItem(ModBlocks.EXAMPLE_BLOCK, new Item.Settings())
    );

    private ModItems() {}

    public static void initialize() {}
}
```

方块注册用 `Registry.register(Registries.BLOCK, Identifier.of(MODID, path), new Block(FabricBlockSettings.create()...))`，同样在 `initialize()` 中调用。

版本提醒：`Registries` 容器自 1.19.3 起才有（1.19.2 及更早是 `Registry`）；`Identifier.of(...)` 是 1.21 起的推荐写法（1.20.x 及更早用 `new Identifier(...)`）；`FabricBlockSettings.create()` 自 1.20 起才有（1.19.2 及更早是 `FabricBlockSettings.of(Material.X)`）。低版本按对应 legacy 文件写。

Mojang 映射替换：`Registries` → `BuiltInRegistries`、`Identifier` → `ResourceLocation`、`Item.Settings` → `Item.Properties`、`FabricBlockSettings` → `BlockBehaviour.Properties`。

## 3. `fabric.mod.json`

路径：`src/main/resources/fabric.mod.json`

```json
{
  "schemaVersion": 1,
  "id": "example_mod",
  "version": "1.0.0",
  "name": "Example Mod",
  "environment": "*",
  "entrypoints": {
    "main": ["com.example.mymod.MyMod"],
    "client": ["com.example.mymod.client.MyModClient"],
    "fabric-datagen": ["com.example.mymod.datagen.MyModDataGenerator"]
  },
  "depends": {
    "fabricloader": ">=0.16.0",
    "minecraft": ">=1.21.4",
    "java": ">=21",
    "fabric-api": "*"
  }
}
```

`environment` 取 `*` / `client` / `server`；mixin 配置见第 7 节。

## 4. Fabric API 事件

Fabric 没有全局事件总线，使用静态回调注册：

```java
UseBlockCallback.EVENT.register((player, world, hand, hitResult) -> {
    if (world.isClient()) return ActionResult.PASS;
    // 服务端逻辑
    return ActionResult.PASS;
});
```

其他常用回调：`ServerLifecycleEvents.SERVER_STARTED`、`PlayerBlockBreakEvents.AFTER`。客户端事件（如 `ClientTickEvents.END_CLIENT_TICK`）必须放在 client entrypoint 中；不要在 common 代码中引用客户端专属类。

## 5. DataGen：`DataGeneratorEntrypoint`

```java
public final class MyModDataGenerator implements DataGeneratorEntrypoint {
    @Override
    public void onInitializeDataGenerator(FabricDataGenerator generator) {
        FabricDataGenerator.Pack pack = generator.createPack();
        pack.addProvider(ModLanguageProvider::new);
        pack.addProvider(ModBlockStateProvider::new);
        pack.addProvider(ModRecipeProvider::new);
    }
}
```

入口点必须在 `fabric.mod.json` 的 `fabric-datagen` 键中声明。运行任务：`./gradlew runDatagen`。provider 清单见 [datagen-and-assets.md](./datagen-and-assets.md)。

## 6. 网络（1.20.5+ / 1.21+）

```java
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
PayloadTypeRegistry.playC2S().register(MyData.TYPE, MyData.CODEC);
ServerPlayNetworking.registerGlobalReceiver(MyData.TYPE, (payload, context) -> {
    context.server().execute(() -> {
        // 主线程：校验并使用 payload.age()
    });
});

ClientPlayNetworking.send(new MyData("Steve", 20));
ServerPlayNetworking.send(serverPlayer, new MyData("Alex", 21));
```

规则：`playC2S` 用于客户端→服务端，`playS2C` 用于服务端→客户端；接收器运行在网络线程，必须切回主线程；不要使用 1.20.4 及更早的 `PacketByteBuf` + `Identifier` 写法。

## 7. Mixin 基础

`src/main/resources/example_mod.mixins.json`：

```json
{
  "required": true,
  "package": "com.example.mymod.mixin",
  "compatibilityLevel": "JAVA_21",
  "mixins": ["ExampleMixin"],
  "client": ["ExampleClientMixin"],
  "injectors": { "defaultRequire": 1 }
}
```

```java
package com.example.mymod.mixin;

import net.minecraft.entity.player.PlayerEntity;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;

@Mixin(PlayerEntity.class)
public abstract class ExampleMixin {
    @Inject(method = "tick", at = @At("TAIL"))
    private void onTick(CallbackInfo ci) {}
}
```

`compatibilityLevel` 必须与 Java toolchain 一致（Java 21 用 `JAVA_21`）。客户端 mixin 放进 `client` 数组，避免专用服务端加载失败。`@Inject` 目标方法名基于当前映射空间，切换映射后必须重新确认。

## 8. 版本核对清单

1.20.4 及更早的网络 API 完全不同（`PacketByteBuf` + `Identifier`，见 [legacy-1.20-api.md](./legacy-1.20-api.md) / [legacy-1.19-1.18-api.md](./legacy-1.19-1.18-api.md)）；1.20.5–1.21.x 用本文件的 Yarn 名称；26.x 入口点与 DataGen 稳定，但 Loom 模板与默认映射可能变化，先读 `gradle.properties`。1.16.5 的 `compatibilityLevel` 是 `JAVA_8`，1.18+ 是 `JAVA_17`。
