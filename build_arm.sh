#!/bin/bash
set -e

# WCH-OpenOCD ARM Build Script
# 适用于 Ubuntu 20.04/22.04 on ARM64

INSTALL_PREFIX="/opt/wch-openocd"

echo "=== 1. 安装依赖 ==="
sudo apt-get update
sudo apt-get install -y build-essential automake autoconf libtool pkg-config texinfo libusb-1.0-0-dev libhidapi-dev libjim-dev git

echo "=== 2. 源码修正 (JimTcl 兼容性补丁) ==="
# 使用 sed 自动修补 src/target/target.c
TARGET_FILE="src/target/target.c"

# 检查是否已经修补过 (简单检查)
if grep -q "Jim_DictPairs(interp, argv\[1\], &dict, &tmp)" "$TARGET_FILE"; then
    echo "补丁似乎已应用，跳过。"
else
    echo "应用 Jim_DictPairs 补丁..."
    # 这是一个多行替换的 sed 技巧，或者我们可以简单地替换特定的两行
    # 原代码模式:
    # int tmp;
    # Jim_Obj **dict = Jim_DictPairs(interp, argv[1], &tmp);
    #
    # if (!dict)
    #    return JIM_ERR;
    
    # 替换为:
    # int tmp;
    # Jim_Obj **dict;
    # if (Jim_DictPairs(interp, argv[1], &dict, &tmp) != JIM_OK)
    #    return JIM_ERR;
    
    # 使用 perl 进行多行替换可能更稳健
    perl -i -0777 -pe 's/int tmp;\n\s+Jim_Obj \*\*dict = Jim_DictPairs\(interp, argv\[1\], &tmp\);\n\n\s+if \(!dict\)\n\s+return JIM_ERR;/int tmp;\n\tJim_Obj **dict;\n\tif (Jim_DictPairs(interp, argv[1], &dict, &tmp) != JIM_OK)\n\t\treturn JIM_ERR;/gs' "$TARGET_FILE"
    
    echo "补丁应用完成。"
fi

echo "=== 3. 生成配置 (Bootstrap) ==="
./bootstrap

echo "=== 4. 配置构建 (Configure) ==="
# 禁用 internal-libjaylink, jlink, ch347, internal-jimtcl
# 启用 wlinke
./configure \
    --prefix="$INSTALL_PREFIX" \
    --enable-wlinke \
    --disable-ch347 \
    --disable-linuxgpiod \
    --disable-werror \
    --program-prefix=wch- \
    --disable-internal-libjaylink \
    --disable-jlink \
    --disable-internal-jimtcl

echo "=== 5. 编译 (Make) ==="
make -j$(nproc)

echo "=== 6. 安装 (Install) ==="
if [ -w "$INSTALL_PREFIX" ] || [ ! -e "$INSTALL_PREFIX" ]; then
    make install
else
    echo "需要 sudo 权限安装到 $INSTALL_PREFIX"
    sudo make install
fi

echo "=== 7. 配置 Udev 规则 ==="
if [ -f "contrib/60-openocd.rules" ]; then
    sudo cp contrib/60-openocd.rules /etc/udev/rules.d/
    sudo udevadm control --reload-rules
    sudo udevadm trigger
    echo "Udev 规则已安装。"
else
    echo "警告: 找不到 contrib/60-openocd.rules"
fi

echo "=== 部署完成 ==="
echo "安装路径: $INSTALL_PREFIX"
echo "验证命令: $INSTALL_PREFIX/bin/wch-openocd --version"
