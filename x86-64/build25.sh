#!/bin/bash
# Log file for debugging
# 第三方apk: 通过 shell/custom-package-link.sh 的链接清单集成
#   - 每行一个下载链接(可选 || 包名), 逐行 wget 到 packages/ 目录
#   - 写了包名则直接用; 没写则用 apk query 自动识别包内元数据
#   - 由 make image 以 --allow-untrusted 安装 (依赖 imm25.config 关闭 CONFIG_SIGNATURE_CHECK)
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

# ============= 同步第三方apk链接清单 (custom-package-link.sh) ============
# 不再依赖 wukongdaily/apk 定制feed 或 apk-custom-packages.sh
# 逐行读取 shell/custom-package-link.sh: wget 到 packages/ 目录, 并收集包名
PKG_NAMES=""
echo "🔄 正在同步第三方apk链接清单..."
mkdir -p /home/build/immortalwrt/packages
LINK_FILE=shell/custom-package-link.sh
while IFS= read -r line || [ -n "$line" ]; do
    # 去掉首尾空白
    line="$(echo "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    # 跳过空行与注释行
    if [ -z "$line" ] || [[ "$line" == \#* ]]; then
        continue
    fi
    # 拆分 链接 || 包名: 取第一个 token 为链接(只按空格/制表符分隔, 不吞 ||)
    url="$(echo "$line" | awk '{print $1}')"
    if [[ "$url" != http* ]]; then
        echo "⚠️ 忽略非链接行: $line"
        continue
    fi
    echo "⬇️ 下载: $url"
    if ! wget -nv "$url" -P /home/build/immortalwrt/packages/; then
        echo "❌ 下载失败: $url"
        exit 1
    fi
    # 取刚下载的 apk 文件名(最后一段)
    apk_file="/home/build/immortalwrt/packages/$(basename "$url")"
    # 解析 ||  后的包名 (若行内含 ||), 显式指定则跳过自动识别
    explicit_names=""
    if echo "$line" | grep -q "||"; then
        explicit_names="$(echo "$line" | sed 's/.*||//')"
    fi
    if [ -n "$explicit_names" ]; then
        # 显式指定包名, 直接采用
        echo "   使用显式包名: $explicit_names"
        PKG_NAMES="$PKG_NAMES $explicit_names"
    else
        # 自动识别: 先 apk add --allow-untrusted 把 apk 装进 apk 的已安装 DB,
        # 再 apk query -f '%{name}' 读真实包名 (apk-tools 3 的 query 只能查已装 DB)。
        # ImageBuilder 容器是一次性环境, 装进 DB 不影响最终 make image 产物。
        # 取 "安装前已装包名列表" 与 "安装后已装包名列表" 的差, 即刚装的那个包名。
        #
        # 关键修正: grep -c 在计数为 0 时会 exit 1, 若接 `|| echo 0` 会产生 "0\n0" 多行输出,
        # 再传给 `[ ... -gt ... ]` 报 "integer expression expected"。
        # 改用 `wc -l` (总是输出一个数, 即使 0 也 exit 0), 并把空白全部剥掉, 保证变量是单一数字。
        before_names="$(apk query -q -f '%{name}' --no-network 2>/dev/null | grep -v '^$' || true)"
        # --force-non-repository: apk-tools 3 默认把参数当"包名去索引找", 不加会把本地 apk 文件路径
        # 误解为仓库里的包名, 报 "package not found"。加了才把本地 .apk 当散装文件直接安装。
        # 同时把 stderr 留出来, apk add 失败时能看到真实报错(UNTRUSTED / missing dep / not found)。
        apk_add_err="$(apk add --allow-untrusted --force-non-repository --no-network "$apk_file" 2>&1 >/dev/null)"
        after_names="$(apk query -q -f '%{name}' --no-network 2>/dev/null | grep -v '^$' || true)"
        before_count="$(echo "$before_names" | wc -l | tr -d '[:space:]')"
        after_count="$(echo "$after_names" | wc -l | tr -d '[:space:]')"
        if [ -n "$before_count" ] && [ -n "$after_count" ] && [ "$after_count" -gt "$before_count" ]; then
            # 新装包 = 安装后比安装前多出来的那个 (apk query 按名字排序, 取最后一行)
            auto_name="$(echo "$after_names" | tail -n 1)"
            echo "   自动识别包名(apk 元数据): $auto_name (before=$before_count after=$after_count)"
            PKG_NAMES="$PKG_NAMES $auto_name"
        else
            echo "   ⚠️ 无法自动识别包名 (before=$before_count after=$after_count, apk add 未生效)"
            [ -n "$apk_add_err" ] && echo "     apk add 报错: $apk_add_err"
            echo "     可在此行追加 '|| 包名' 手动指定: $url"
        fi
    fi
done < "$LINK_FILE"

# 去空白并去重
PKG_NAMES="$(echo $PKG_NAMES | tr ' ' '\n' | sort -u | tr '\n' ' ')"

echo "✅ 第三方apk已下载至packages目录, 自动收集包名: $PKG_NAMES"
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
# Lusion 毛玻璃主题: 由上方 custom-package-link.sh 的 lusion 纯链接行自动识别包名并加入 PKG_NAMES,
# 无需在此硬编码。如要固定包名, 把链接行改成 "...apk || luci-theme-lusion" 即可。
# PACKAGES="$PACKAGES luci-theme-lusion"
# PACKAGES="$PACKAGES openssh-sftp-server"

# ======== shell/custom-package-link.sh 自动收集的第三方apk包名 =======
# 纯链接行: apk query 自动识别; 显式 '|| 包名' 行: 直接采用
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
