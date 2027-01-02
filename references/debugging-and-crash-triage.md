# 崩溃日志排查

这个文件用于在模组启动失败或运行时崩溃时，按堆栈特征快速分类问题，并给出对应的排查步骤，避免在没读日志的情况下盲目改代码。

## 1. 先定位日志

| 文件 | 内容 | 优先看什么 |
|---|---|---|
| `crash-reports/crash-YYYY-MM-DD_HH.MM.SS-client.txt` | 客户端致命崩溃 | 顶部 `Description` 与 `Stacktrace` 第一段 |
| `crash-reports/crash-YYYY-MM-DD_HH.MM.SS-server.txt` | 专用服务端崩溃 | 同上 |
| `logs/latest.log` | 最近一次运行日志 | 从下往上找 `ERROR` / `FATAL` |
| `logs/debug.log` | 详细日志 | mixin 与类加载细节 |
| `logs/network.log` | 网络相关（部分环境） | payload 解码异常 |

阅读顺序：先看 crash-report 的 `Description`，再看 `Stacktrace` 中**第一个属于自己模组的帧**。不要从堆栈底部开始改代码。

## 2. 五类问题速查表

| 类别 | 典型异常 | 关键特征 | 优先怀疑 |
|---|---|---|---|
| Mixin 错误 | `MixinApplyError` / `Critical injection failure` | 目标是方法名、描述符或注入点 | 方法签名、混淆映射、mixin 配置 |
| 注册表缺失 | `NoSuchElementException` / `IllegalStateException` | 某个 ResourceLocation 查不到 | 注册未接线、ID 拼错、加载顺序 |
| 网络解码失败 | `DecoderException` / `IndexOutOfBoundsException` | payload 编解码阶段 | 字段顺序、注册方向、版本不一致 |
| 客户端/服务端混用 | `NoClassDefFoundError` / `ClassNotFoundException` | 专用服务端启动即崩 | common 代码引用客户端类 |
| 版本不匹配 | `NoSuchMethodError` / `NoSuchFieldError` / `UnsupportedClassVersionError` | 链接期错误 | 依赖版本、Java 版本、映射空间 |

## 3. Mixin 错误

### 典型堆栈特征

```text
org.spongepowered.asm.mixin.transformer.throwables.MixinTransformerError
Caused by: org.spongepowered.asm.mixin.injection.throwables.InvalidInjectionException:
  Critical injection failure: @Inject annotation on onTick could not find any targets matching tick
```

或：

```text
MixinApplyError: Injection point not found for method ...
```

### 排查步骤

1. 读 `Critical injection failure` 中的目标方法名，确认它是**映射空间中的名字**。Yarn 项目的 `tick`，Mojang 映射下可能是 `tick`。
2. 检查 `mixins.json` 的 `compatibilityLevel` 是否与 Java 版本一致（Java 21 用 `JAVA_21`）。
3. 检查 mixin 类是否在正确的 `mixins` / `client` / `server` 数组中。客户端 mixin 放进 `server` 数组会导致专用服务端崩溃。
4. 检查 `@Inject(method = "...")` 的描述符是否包含参数。方法重载时必须写完整描述符。
5. 检查 `defaultRequire` 设置。多个 mod 注入同一方法时，某处注入失败会被设为非致命，掩盖真实问题。
6. 对比 `dev` 与 `production` 环境：只在生产环境失败通常意味着依赖了开发环境才存在的类。

## 4. 注册表缺失

### 典型堆栈特征

```text
java.util.NoSuchElementException: No value present
  at java.base/java.util.Optional.get(Optional.java:...) 
  at com.example.mymod.blocks.ModBlocks.EXAMPLE_BLOCK (ModBlocks.java:...)
```

或：

```text
net.minecraft.core.Registry$ResourceKey ... not present in registry minecraft:block
```

### 排查步骤

1. 检查 `DeferredRegister` 是否调用了 `register(modEventBus)`。漏接线是最常见原因。
2. 检查 `get()` 的调用时机。在静态字段初始化早期调用会拿到尚未注册的对象。
3. 检查注册名的命名空间与路径：`example_mod:example_block` 与实际资源路径是否一致。
4. 检查 DataGen 产出的 blockstate / loot table 文件是否使用了同名 ID。
5. 检查加载顺序：若依赖其他模组的对象，确认元数据中的 `dependencies` 声明了 `ordering`。
6. 检查是否混用了两个注册容器（例如同时创建了两个 `DeferredRegister.Items`）。

## 5. 网络解码失败

### 典型堆栈特征

```text
io.netty.handler.codec.DecoderException
Caused by: java.lang.IndexOutOfBoundsException: readerIndex ...
  at net.minecraft.network.codec.StreamCodec$CompositeCodec.decode(...)
```

或日志中出现：

```text
Unknown custom payload type example_mod:my_data
```

### 排查步骤

1. 对比两端 payload 定义：字段顺序、类型、数量必须完全一致。
2. 检查 TYPE / ID 字符串是否一致，命名空间是否用了正确的 MODID。
3. 检查注册方向：C2S 包必须注册到 `playToServer` / `playC2S`，S2C 包注册到 `playToClient` / `playS2C`。
4. 检查编解码器类型是否匹配缓冲区：`ByteBuf` vs `RegistryByteBuf` 在需要注册表查找的字段上不能互换。
5. 检查客户端与服务端模组版本是否一致，协议版本字符串是否相同。
6. 检查负载大小：发往客户端 ≤ 1 MiB，发往服务端 < 32 KiB。
7. 检查接收端是否在网络线程直接操作世界（Fabric  receiver 调度到主线程）。

## 6. 客户端/服务端侧别混用

### 典型堆栈特征

```text
java.lang.NoClassDefFoundError: net/minecraft/client/MinecraftClient
  at com.example.mymod.common.MyMod.onInitialize(MyMod.java:...)
```

或专用服务端日志：

```text
java.lang.RuntimeException: Cannot load client-only class on dedicated server
```

### 排查步骤

1. 找到堆栈中引用客户端类的那一行，确认它所在源码集。
2. 把客户端类引用移到 client 源码集或 `ClientModInitializer` / `@EventBusSubscriber(Dist.CLIENT)`。
3. 检查 common 代码中是否有 `MinecraftClient.getInstance()` / `Minecraft.getInstance()` 调用。
4. 检查 mixin 配置：客户端 mixin 是否误放进 `mixins` 数组而不是 `client` 数组。
5. 检查资源引用：客户端纹理、字体、GUI 类不得在服务端初始化路径加载。
6. 用 `./gradlew runServer` 复现，确认专用服务端能启动到"完成"字样。

## 7. 版本不匹配

### 典型堆栈特征

```text
java.lang.NoSuchMethodError: 'net.minecraft.world.level.block.state.BlockBehaviour$Properties net.minecraft.world.level.block.state.BlockBehaviour$Properties.strength(float, float)'
```

```text
java.lang.UnsupportedClassVersionError: ... has been compiled by a more recent version of the Java Runtime (class file version 65.0)
```

或用错映射时的表现：

```text
java.lang.ClassNotFoundException: net.minecraft.util.Identifier   (在 Mojang 映射项目中)
```

### 排查步骤

1. `NoSuchMethodError` / `NoSuchFieldError`：说明编译期与运行期 API 不一致。核对 `gradle.properties` 的 `minecraft_version` 与依赖版本。
2. `UnsupportedClassVersionError`：检查 Java toolchain。MC 1.12.2 / 1.16.5 需要 Java 8，1.18–1.20.4 需要 Java 17，1.20.5+ 需要 Java 21。
3. `ClassNotFoundException` 且类名属于另一映射空间：确认项目 mappings 设置，全局替换，不要局部混用。
4. 检查元数据中的依赖版本区间是否排除了当前加载器版本。
5. 检查是否把 Forge 1.20.1 的依赖写进 NeoForge 项目（或反之）。
6. 清理构建缓存后重新构建：`./gradlew clean build --refresh-dependencies`。

### 7.1 低版本特有签名

| 日志 / 编译特征 | 含义 | 处理 |
|---|---|---|
| `invalid source release: 17`（或 21） | 项目 toolchain 高于版本代要求 | 1.12.2 / 1.16.5 用 Java 8，1.18–1.20.4 用 17，1.20.5+ 用 21 |
| `package net.minecraft.world.level does not exist`（1.16.5 工程） | 用了 1.17+ 包名 | 改 `net.minecraft.block.*` / `net.minecraft.item.*` / `net.minecraft.world.World` |
| `cannot find symbol: DeferredRegister`（1.12.2 工程） | 用了 1.13+ API | 改 `RegistryEvent.Register` + `setRegistryName` |
| `NoSuchFieldError: Item$Properties.tab`（1.19.3+） | 标签页写法过时 | 改用创造模式标签页事件 |
| `InvalidInjectionException` + `compatibilityLevel` 报错 | mixin 级别与 Java 不符 | 1.16.5 用 `JAVA_8`，1.18+ 用 `JAVA_17`，1.21+ 用 `JAVA_21` |
| 启动器提示 `Mod file ... missing mods.toml` / 模组列表空白 | 元数据文件名或路径不对 | 1.12.2 用 `mcmod.info`；1.13–1.20.6 用 `META-INF/mods.toml`；NeoForge 20.5+ 用 `META-INF/neoforge.mods.toml` |

## 8. 通用排查清单

- [ ] 记录完整的异常首行与第一个自己模组的堆栈帧。
- [ ] 确认异常发生在启动、世界加载、还是具体交互时。
- [ ] 确认是否为 multi-loader 项目，问题只出现在其中一个平台。
- [ ] 用最小复现：暂时禁用其他模组，只保留本模组与依赖。
- [ ] 每次只改一个变量，改完重新构建并读日志验证。
- [ ] 修复后同时跑 `runClient` 与 `runServer`（如适用）。
