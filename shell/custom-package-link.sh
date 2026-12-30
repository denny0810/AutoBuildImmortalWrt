#!/bin/bash
# ============ 第三方 apk 下载链接清单 (x86_64 / 25.12 系列) ============
# 用途: build25.sh 打包时读取本文件, 逐行 wget 到 /home/build/immortalwrt/packages/
#       再由 ImageBuilder 的 make image 以 --allow-untrusted 方式安装。
# 格式: 每行一个 https 链接 (以 http 开头, 行内可加注释), 空行与 # 开头行自动忽略。
# 前提: x86-64/imm25.config 已关闭 CONFIG_SIGNATURE_CHECK (本地散装 apk 免验签)。
# 注意: 链接带版本号, 发行方发新版后旧链接可能 404, 需同步更新本文件及 build25.sh 的 PACKAGES。

# ---- Lusion 毛玻璃主题 (all 架构, 对应 build25.sh 中的 PACKAGES "luci-theme-lusion") ----
https://github.com/cheneylaw/luci-theme-lusion/releases/download/v0.2.24/luci-theme-lusion-0.2.24-r1.apk

# ---- Lucky xiaojv_waf 变体 (gdy666, 对应 build25.sh 中 CUSTOM_PACKAGES 含 xiaojv_waf 时) ----
# xiaojv_waf 专属 lucky 二进制 + 两个 luci 插件 (x86_64)
https://release.66666.host/v3.8.1/apk/xiaojv_waf/x86_64/lucky-3.8.1-r1.apk
https://release.66666.host/v3.8.1/apk/luci-app-lucky-3.0.0-r31.apk
https://release.66666.host/v3.8.1/apk/luci-i18n-lucky-zh-cn-0.261104.04254.apk
