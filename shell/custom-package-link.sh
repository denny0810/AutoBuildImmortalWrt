#!/bin/bash
# ============ 第三方 apk 清单: 包名 || 下载链接 (x86_64 / 25.12 系列) ============
# 用途: build25.sh 打包时读取本文件, 逐条 wget 到 /home/build/immortalwrt/packages/,
#       再由 ImageBuilder 的 make image 以 --allow-untrusted 安装。
# 格式: 每行一条记录, 以 " || " 分隔, 左侧包名、右侧链接:
#     <包名> || <下载链接>
#   - 包名 = OpenWrt 包名(如 luci-theme-lusion / lucky / luci-app-lucky), 是 make image 安装时
#     用的 apk 内部 name 字段, 不是文件名, 需查发行方仓库的 Makefile 确认
#   - 链接 = 该 apk 的 http/https 下载地址(带版本号)
#   - 包名或链接任一侧缺失/格式错, build25.sh 打印 ⚠️ 并跳过该行(不中断构建)
# 空行与 # 开头行自动忽略。
# 前提: x86-64/imm25.config 已关闭 CONFIG_SIGNATURE_CHECK (本地散装 apk 免验签)。
# 升级说明: 出厂为快照版, 用户要在线升级某插件, 需自行导入发行方 feed+公钥(有公钥者, 如 lucky)。
# 注意: 链接带版本号, 发行方发新版后旧链接可能 404, 需同步更新本文件。

# ---- Lusion 毛玻璃主题 (all 架构, 包名来自 cheneylaw/luci-theme-lusion 的 PKG_NAME) ----
luci-theme-lusion || https://github.com/cheneylaw/luci-theme-lusion/releases/download/v0.2.24/luci-theme-lusion-0.2.24-r1.apk

# ---- Lucky xiaojv_waf 变体 (gdy666), 包名来自 apk 内部 name 字段 ----
lucky || https://release.66666.host/v3.8.1/apk/xiaojv_waf/x86_64/lucky-3.8.1-r1.apk
luci-app-lucky || https://release.66666.host/v3.8.1/apk/luci-app-lucky-3.0.0-r31.apk
luci-i18n-lucky-zh-cn || https://release.66666.host/v3.8.1/apk/luci-i18n-lucky-zh-cn-0.261104.04254.apk
