#!/bin/bash
# ============ 第三方 apk 下载链接清单 (x86_64 / 25.12 系列) ============
# 用途: build25.sh 打包时读取本文件, 逐个 wget 到 /home/build/immortalwrt/packages/,
#       再由 ImageBuilder 的 make image 以 --allow-untrusted 安装。
# 格式: 每行一个链接, 可选追加包名:
#     <下载链接>                      # 纯链接: build25.sh 用 apk query 自动识别包名
#     <下载链接> || <包名1> [包名2]   # 显式指定: 跳过自动识别, 直接用这里写的包名
#   空行与 # 开头行自动忽略。
# 前提: x86-64/imm25.config 已关闭 CONFIG_SIGNATURE_CHECK (本地散装 apk 免验签)。
# 注意: 链接带版本号, 发行方发新版后旧链接可能 404, 需同步更新本文件。

# ---- Lusion 毛玻璃主题 (all 架构, 不写包名, 自动识别为 luci-theme-lusion) ----
https://github.com/cheneylaw/luci-theme-lusion/releases/download/v0.2.24/luci-theme-lusion-0.2.24-r1.apk

# ---- Lucky xiaojv_waf 变体 (gdy666), 显式写包名, 不依赖自动识别 ----
https://release.66666.host/v3.8.1/apk/xiaojv_waf/x86_64/lucky-3.8.1-r1.apk || lucky
https://release.66666.host/v3.8.1/apk/luci-app-lucky-3.0.0-r31.apk || luci-app-lucky
https://release.66666.host/v3.8.1/apk/luci-i18n-lucky-zh-cn-0.261104.04254.apk || luci-i18n-lucky-zh-cn
