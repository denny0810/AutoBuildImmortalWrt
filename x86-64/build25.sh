#!/bin/bash
# Log file for debugging
# 第三方apk: 通过 shell/custom-package-link.sh 的 "包名 || 下载链接" 清单集成
#   - 逐条 wget 到 packages/ 目录, 左侧包名收集进 PKG_NAMES
#   - 由 make image 以 --allow-untrusted 安装 (依赖 imm25.config 关闭 CONFIG_SIGNATURE_CHECK)
#   - 任一侧缺失/下载失败: 告警并跳过该条, 不中断构建
# 官方 feed 包(如 wsdd2, curl)仍直接写进下方 PACKAGES 列表, 不走链接清单
LOGFILE="/tmp/uci-defaults-log.txt"
echo "Starting 99-custom.sh at $(date)" >> $LOGFILE
echo "编译固件大小为: $PROFILE MB"
echo "Include Docker: $INCLUDE_DOCKER"

echo "Create pppoe-settings"
mkdir -p  /home/build/immortalwrt/files/etc/config

# 创建pppoe配置文件 yml传入环境变量ENABLE_PPPOE等 写入配置文件 供99-custom.sh读取
cat << EOF > /home/build/immortalwrt/files/etc/config/pppoe-settings
enable_pppoe=${ENABLE_PPPOE}
pppoe_account=${PPPOE_ACCOUNT}
pppoe_password=${PPPOE_PASSWORD}
EOF

echo "cat pppoe-settings"
cat /home/build/immortalwrt/files/etc/config/pppoe-settings

# ============= 同步第三方apk清单 (custom-package-link.sh) ============
# 格式: 包名 || 下载链接 (左侧包名, 右侧链接, 中间 " || " 分隔)
# 逐条: 校验两侧 -> wget 到 packages/ -> 包名收集进 PKG_NAMES
# 任一侧缺失/链接非http/下载失败, 只告警并跳过该条, 不中断构建
PKG_NAMES=""
echo "🔄 正在同步第三方apk清单..."
mkdir -p /home/build/immortalwrt/packages
LINK_FILE=shell/custom-package-link.sh
while IFS= read -r raw || [ -n "$raw" ]; do
    # 去掉首尾空白
    line="$(echo "$raw" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    # 跳过空行与注释行
    if [ -z "$line" ] || [[ "$line" == \#* ]]; then
        continue
    fi
    # 按 " || " 切成 包名(左) 与 链接(右)
    pkg="$(echo "$line" | awk -F ' *\\|\\| ' '{print $1}' | sed 's/^ *//;s/ *$//')"
    url="$(echo "$line" | awk -F ' *\\|\\| ' '{print $2}' | sed 's/^ *//;s/ *$//')"
    if [ -z "$pkg" ]; then
        echo "   ⚠️ 缺包名(左侧), 跳过: $line"
        continue
    fi
    if [ -z "$url" ] || [[ "$url" != http* ]]; then
        echo "   ⚠️ 缺链接或链接非http, 跳过: $line"
        continue
    fi
    echo "⬇️ 下载 [$pkg]: $url"
    if ! wget -nv "$url" -P /home/build/immortalwrt/packages/; then
        echo "   ⚠️ 下载失败, 跳过: $url"
        continue
    fi
    PKG_NAMES="$PKG_NAMES $pkg"
done < "$LINK_FILE"

# 去空白并去重
PKG_NAMES="$(echo $PKG_NAMES | tr ' ' '\n' | grep -v '^$' | sort -u | tr '\n' ' ')"

echo "✅ 第三方apk已下载至packages目录, 收集包名: $PKG_NAMES"
ls -lah /home/build/immortalwrt/packages/


# 输出调试信息
echo "$(date '+%Y-%m-%d %H:%M:%S') - 开始构建固件..."

# ============= imm仓库内的插件==============
# 定义所需安装的包列表 下列插件你都可以自行删减
PACKAGES=""
PACKAGES="$PACKAGES curl"
PACKAGES="$PACKAGES luci-i18n-diskman-zh-cn"
PACKAGES="$PACKAGES luci-i18n-firewall-zh-cn"
PACKAGES="$PACKAGES luci-i18n-autoreboot-zh-cn"
PACKAGES="$PACKAGES luci-i18n-timewol-zh-cn"
PACKAGES="$PACKAGES luci-i18n-samba4-zh-cn"
PACKAGES="$PACKAGES luci-i18n-filemanager-zh-cn"
PACKAGES="$PACKAGES luci-theme-argon"
PACKAGES="$PACKAGES luci-app-argon-config"
PACKAGES="$PACKAGES luci-i18n-argon-config-zh-cn"
PACKAGES="$PACKAGES luci-i18n-package-manager-zh-cn"
PACKAGES="$PACKAGES luci-i18n-ttyd-zh-cn"
# PACKAGES="$PACKAGES luci-i18n-openvpn-zh-cn"
# WSD2/LLMNR 服务(Netgear wsdd2), 官方feed包, 让设备在Windows网络发现中可见
# 无LuCI界面, 通过 /etc/config/wsdd2 + /etc/init.d/wsdd2 配置
PACKAGES="$PACKAGES wsdd2"
# Lusion / lucky 等第三方 apk: 包名由上方 custom-package-link.sh 的 "包名 || 链接" 行收集进 PKG_NAMES,
# 下方统一合并, 无需在此硬编码
# PACKAGES="$PACKAGES openssh-sftp-server"

# ======== shell/custom-package-link.sh 收集的第三方apk包名 (左侧 "包名" 字段) =======
PACKAGES="$PACKAGES $PKG_NAMES"


# 判断是否需要编译 Docker 插件
if [ "$INCLUDE_DOCKER" = "yes" ]; then
    PACKAGES="$PACKAGES luci-i18n-dockerman-zh-cn"
    echo "Adding package: luci-i18n-dockerman-zh-cn"
fi

# 若构建openclash 则添加内核
if echo "$PACKAGES" | grep -q "luci-app-openclash"; then
    echo "✅ 已选择 luci-app-openclash，添加 openclash core"
    mkdir -p files/etc/openclash/core
    # Download clash_meta
    META_URL="https://raw.githubusercontent.com/vernesong/OpenClash/core/master/meta/clash-linux-amd64-v1.tar.gz"
    wget -qO- $META_URL | tar xOvz > files/etc/openclash/core/clash_meta
    chmod +x files/etc/openclash/core/clash_meta
    # Download GeoIP and GeoSite
    wget -q https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geoip.dat -O files/etc/openclash/GeoIP.dat
    wget -q https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geosite.dat -O files/etc/openclash/GeoSite.dat
    # Download latest openclash Client
    URL=$(curl -s https://api.github.com/repos/vernesong/OpenClash/releases/latest \
      | grep "browser_download_url.*apk" \
      | head -n1 \
      | cut -d '"' -f 4)
    echo "OpenClash latest apk: $URL"
    wget "$URL" -P /home/build/immortalwrt/packages/
else
    echo "⚪️ 未选择 luci-app-openclash"
fi

if echo "$PACKAGES" | grep -q "luci-app-ssr-plus"; then
    echo "✅ 已选择 luci-app-ssr-plus，添加 mihomo core"
    mkdir -p files/usr/bin
    # Download mihomo
    MIHOMO_URL="https://github.com/MetaCubeX/mihomo/releases/download/v1.19.24/mihomo-linux-amd64-compatible-v1.19.24.gz"
    mkdir -p files/usr/bin
    wget -qO- "$MIHOMO_URL" | gzip -dc > files/usr/bin/mihomo
    chmod +x files/usr/bin/mihomo
    echo "✅ 已下载 mihomo core"
    ls -lah files/usr/bin
else
    echo "⚪️ 未选择 luci-app-ssr-plus"
fi

# 构建镜像
echo "$(date '+%Y-%m-%d %H:%M:%S') - Building image with the following packages:"
echo "$PACKAGES"

make image PROFILE="generic" PACKAGES="$PACKAGES" FILES="/home/build/immortalwrt/files" ROOTFS_PARTSIZE=$PROFILE

if [ $? -ne 0 ]; then
    echo "$(date '+%Y-%m-%d %H:%M:%S') - Error: Build failed!"
    exit 1
fi

echo "$(date '+%Y-%m-%d %H:%M:%S') - Build completed successfully."
