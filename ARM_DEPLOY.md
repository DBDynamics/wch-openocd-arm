# WCH-OpenOCD ARM Linux 部署指南

本文档记录了在 ARM Linux (aarch64) 系统上编译和安装 WCH-OpenOCD 的详细步骤。

## 1. 系统要求

- **架构**: ARM64 (aarch64) / ARMv7 (需验证)
- **操作系统**: Ubuntu 20.04/22.04, Debian 11+, 或其他基于 Debian 的发行版
- **权限**: 需要 sudo 权限进行依赖安装和系统级安装

## 2. 安装依赖

编译 WCH-OpenOCD 需要安装构建工具和相关库（libusb, hidapi, jimtcl）。

```bash
sudo apt-get update
sudo apt-get install -y \
    build-essential \
    automake \
    autoconf \
    libtool \
    pkg-config \
    texinfo \
    libusb-1.0-0-dev \
    libhidapi-dev \
    libjim-dev \
    git
```

**注意**: 我们使用系统提供的 `libjim-dev`，因为它通常比源码中捆绑的版本更适配当前的 ARM 系统环境，但这也需要对源码进行微小的修改（见下文）。

## 3. 获取源码

```bash
git clone https://github.com/cjacker/wch-openocd.git
cd wch-openocd
# 初始化子模块（虽然我们将禁用部分子模块，但保持完整性是个好习惯，或者可以直接跳过此步）
git submodule update --init --recursive
```

## 4. 源码修正 (关键步骤)

由于系统安装的 `libjim` 版本较新（0.79+），其 `Jim_DictPairs` 函数签名与 OpenOCD 旧源码不兼容，会导致编译错误。此外，为了避免内部 `libjaylink` 子模块缺失文件的问题，我们将在配置中禁用它。

我们需要修改 `src/target/target.c` 文件。

**修改文件**: `src/target/target.c`
**定位**: 约第 5233 行，`target_jim_set_reg` 函数内。

**原代码**:
```c
	int tmp;
	Jim_Obj **dict = Jim_DictPairs(interp, argv[1], &tmp);

	if (!dict)
		return JIM_ERR;
```

**修改为**:
```c
	int tmp;
	Jim_Obj **dict;
	if (Jim_DictPairs(interp, argv[1], &dict, &tmp) != JIM_OK)
		return JIM_ERR;
```

## 5. 编译配置

我们需要运行 `./bootstrap` 生成配置脚本，然后运行 `./configure`。
注意：我们禁用了 `internal-libjaylink` (因源码不完整) 和 `ch347` (可选)，并启用了 `wlinke`。

```bash
./bootstrap
# 如果遇到 libtoolize 警告，通常可以忽略，或者使用 libtoolize --force

./configure \
    --prefix=/opt/wch-openocd \
    --enable-wlinke \
    --disable-ch347 \
    --disable-linuxgpiod \
    --disable-werror \
    --program-prefix=wch- \
    --disable-internal-libjaylink \
    --disable-jlink \
    --disable-internal-jimtcl
```

## 6. 编译与安装

```bash
make -j$(nproc)
sudo make install
```

安装完成后，可执行文件位于 `/opt/wch-openocd/bin/wch-openocd`。

## 7. 后续配置

### 设置 udev 规则 (免 sudo 使用 USB)

```bash
sudo cp contrib/60-openocd.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules
sudo udevadm trigger
```

### 环境变量 (可选)

将以下内容添加到 `~/.bashrc` 或 `/etc/profile`:

```bash
export PATH=/opt/wch-openocd/bin:$PATH
```

## 8. 验证安装

```bash
/opt/wch-openocd/bin/wch-openocd --version
```

## 9. 使用示例

连接 WCH-LinkE 并使用以下命令启动：

```bash
/opt/wch-openocd/bin/wch-openocd -f /opt/wch-openocd/share/openocd/scripts/target/wch-riscv.cfg
```
