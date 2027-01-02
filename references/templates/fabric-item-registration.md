# Fabric 物品注册模板

这个模板提供 Fabric 下普通物品 + 创造模式标签页 + 配套资源的最小可运行骨架，可直接复制后替换 `example_mod` 与 `example_item`。

**适用平台**：Fabric + Fabric API
**适用 MC 版本**：1.20.5 – 1.21.x 与 26.x（1.20.1–1.20.4 的旧网络与 `new Identifier(...)` 写法见 [legacy-1.20-api.md](../legacy-1.20-api.md)）
**映射**：默认 Yarn；切换到 Mojang 映射时按文末替换表处理

## 1. 物品注册

```java
package com.example.mymod.items;

import com.example.mymod.MyMod;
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

    private ModItems() {}

    public static void initialize() {
        // 静态字段在类首次加载时完成注册；保留此方法作为显式接线点
    }
}
```

工具、食物等需要额外属性的物品，把 `new Item.Settings()` 换成对应的 Settings 链：

```java
new Item.Settings()
    .maxCount(16)
    .fireproof()
    .food(FoodComponents.APPLE)
```

## 2. 主入口

```java
package com.example.mymod;

import com.example.mymod.items.ModItems;
import net.fabricmc.api.ModInitializer;

public final class MyMod implements ModInitializer {
    public static final String MODID = "example_mod";

    @Override
    public void onInitialize() {
        ModItems.initialize();
    }
}
```

## 3. 创造模式标签页

```java
package com.example.mymod.items;

import com.example.mymod.MyMod;
import net.fabricmc.fabric.api.itemgroup.v1.ItemGroupEvents;
import net.minecraft.item.ItemGroups;

public final class ModItemGroups {
    private ModItemGroups() {}

    public static void initialize() {
        ItemGroupEvents.modifyEntriesEvent(ItemGroups.TOOLS).register(entries -> {
            entries.add(ModItems.EXAMPLE_ITEM);
        });
    }
}
```

在 `MyMod.onInitialize()` 中调用 `ModItemGroups.initialize();`。

## 4. `fabric.mod.json`

```json
{
  "schemaVersion": 1,
  "id": "example_mod",
  "version": "1.0.0",
  "name": "Example Mod",
  "environment": "*",
  "entrypoints": {
    "main": ["com.example.mymod.MyMod"],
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

## 5. DataGen 配套资源

```java
package com.example.mymod.datagen;

import com.example.mymod.MyMod;
import com.example.mymod.items.ModItems;
import net.fabricmc.fabric.api.datagen.v1.DataGeneratorEntrypoint;
import net.fabricmc.fabric.api.datagen.v1.FabricDataGenerator;
import net.fabricmc.fabric.api.datagen.v1.provider.FabricLanguageProvider;

public final class MyModDataGenerator implements DataGeneratorEntrypoint {
    @Override
    public void onInitializeDataGenerator(FabricDataGenerator generator) {
        FabricDataGenerator.Pack pack = generator.createPack();
        pack.addProvider(ModLanguageProvider::new);
        pack.addProvider(ModItemModelProvider::new);
    }

    public static final class ModLanguageProvider extends FabricLanguageProvider {
        protected ModLanguageProvider(FabricDataGenerator.DataGeneratorBuilder builder) {
            super(builder, "en_us");
        }

        @Override
        public void generateTranslations(TranslationBuilder builder) {
            builder.add(ModItems.EXAMPLE_ITEM, "Example Item");
        }
    }
}
```

物品模型 provider 使用 `FabricItemModelProvider` 的 `basicItem(...)` 方法。运行 `./gradlew runDatagen`。

> `FabricLanguageProvider` 的构造器参数在不同 Fabric API 版本间有变化；以项目 pinned 版本的父类签名为准。

## 6. 手写资源时的最小文件集

| 文件 | 内容要点 |
|---|---|
| `assets/example_mod/models/item/example_item.json` | `"parent": "minecraft:item/generated"`，`textures.layer0` 指向 `example_mod:item/example_item` |
| `assets/example_mod/textures/item/example_item.png` | 16×16 纹理 |
| `assets/example_mod/lang/en_us.json` | `item.example_mod.example_item` 条目 |

## 7. Mojang 映射替换表

| Yarn（本模板） | Mojang official |
|---|---|
| `net.minecraft.item.Item` | `net.minecraft.world.item.Item` |
| `net.minecraft.item.Item.Settings` | `net.minecraft.world.item.Item.Properties` |
| `net.minecraft.registry.Registries` | `net.minecraft.core.registries.BuiltInRegistries` |
| `net.minecraft.registry.Registry` | `net.minecraft.core.Registry` |
| `net.minecraft.util.Identifier` | `net.minecraft.resources.ResourceLocation` |
| `Identifier.of(...)` | `ResourceLocation.fromNamespaceAndPath(...)` |
| `net.minecraft.item.ItemGroups` | `net.minecraft.world.item.CreativeModeTabs` |

## 8. 使用检查清单

- [ ] `ModItems.initialize()` 在 `onInitialize()` 中调用。
- [ ] 注册名与模型、语言文件路径一致。
- [ ] 创造模式标签页事件已注册。
- [ ] `fabric.mod.json` 的 `entrypoints` 与 Java 包路径一致。
- [ ] `runClient` 中物品可显示、可获取，`runServer` 不因客户端类崩溃。
