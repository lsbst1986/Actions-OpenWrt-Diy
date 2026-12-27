#!/bin/bash
#
# Copyright (c) 2019-2020 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part2.sh
# Description: OpenWrt DIY script part 2 (After Update feeds)
#

# Modify default IP
#sed -i 's/192.168.1.1/192.168.1.2/g' package/base-files/files/bin/config_generate

# Maofan 默认主题、AdGuard Home 1.0.2 + LuCI 总开关、移除 autoreboot
python3 - <<'PY'
from pathlib import Path
import shutil

def replace_once(path, old, new):
    p = Path(path)
    s = p.read_text()
    count = s.count(old)
    if count != 1:
        raise SystemExit(f"ERROR: {path}: expected one match, got {count}: {old!r}")
    p.write_text(s.replace(old, new))

# Maofan：在 99-default-settings 中明确设置默认主题。
# 该脚本晚于 30_* 主题 uci-defaults 执行，避免 Design 等主题覆盖。
defaults = Path("package/lean/default-settings/files/zzz-default-settings")
s = defaults.read_text()
marker = "\nexit 0\n"
if s.count(marker) != 1:
    raise SystemExit("ERROR: zzz-default-settings exit marker is not unique")
if "uci set luci.main.mediaurlbase='/luci-static/maofan'" in s:
    raise SystemExit("ERROR: Maofan default theme setting already exists")
s = s.replace(
    marker,
    "\n# Set Maofan as the default LuCI theme after theme initialization\n"
    "uci set luci.main.mediaurlbase='/luci-static/maofan'\n"
    "uci commit luci\n" + marker
)
defaults.write_text(s)

# AdGuard Home 1.0.2：使用 LEDE 当前 Go 1.27.4 工具链。
agh_mk = Path("feeds/packages/net/adguardhome/Makefile")
replace_once(agh_mk, "PKG_VERSION:=0.107.79", "PKG_VERSION:=1.0.2")
replace_once(agh_mk, "$(GO_PKG)/internal/version.version=v$(PKG_VERSION)",
             "$(GO_PKG)/internal/version.version=$(PKG_VERSION)")
replace_once(agh_mk, "PKG_HASH:=5f4fa119f24ea741bb8cecfa74203165fe6b86b904cef05ff429fb227b07d425",
             "PKG_HASH:=9d50be5eec8527b6fe4cdb62f7e9a7329964698625056688cb2ab5daab6cc29b")
replace_once(agh_mk, "HASH:=30184c157d4aefe5371b575a43c0ab5a7314aef039a820cc421ea67bab994ce8",
             "HASH:=aac615d53d86b821038937614b1746193fb1e7a92eb1a11943580476d9a16c92")

# 核心 UCI 配置默认关闭。
agh_config = Path("feeds/packages/net/adguardhome/files/adguardhome.config")
replace_once(agh_config, "config adguardhome 'config'\n",
             "config adguardhome 'config'\n\toption enabled '0'\n")

# init 服务增加与 LuCI 对应的 enabled 门控；未设置时默认关闭。
agh_init = Path("feeds/packages/net/adguardhome/files/adguardhome.init")
replace_once(agh_init, "\tlocal gc maxprocs memlimit\n",
             "\tlocal enabled gc maxprocs memlimit\n")
replace_once(
    agh_init,
    """\tuci_validate_section 'adguardhome' 'adguardhome' "$config_name" \\
\t\t'gc:uinteger:0' \\
""",
    """\tuci_validate_section 'adguardhome' 'adguardhome' "$config_name" \\
\t\t'enabled:bool:0' \\
\t\t'gc:uinteger:0' \\
"""
)
replace_once(
    agh_init,
    """\t\t'work_dir:string:/var/lib/adguardhome'

\t# Compatibility with older configs""",
    """\t\t'work_dir:string:/var/lib/adguardhome'

\t[ "$enabled" -eq "1" ] || return 1

\t# Compatibility with older configs"""
)

# 当前 LEDE LuCI 页面已具备完整配置界面，只补上 ImmortalWrt 的总开关。
agh_js = Path("feeds/luci/applications/luci-app-adguardhome/htdocs/luci-static/resources/view/adguardhome/config.js")
replace_once(
    agh_js,
    "\t\tconst configFileOpt = mainSect.taboption(\n",
    """\t\tconst enabledOpt = mainSect.taboption(
\t\t\t'general',
\t\t\tform.Flag,
\t\t\t'enabled',
\t\t\t_('Enable'),
\t\t);

\t\tconst configFileOpt = mainSect.taboption(
"""
)

# 删除 autoreboot LuCI 应用目录；其 zh_Hans 翻译子包由该目录生成，一并移除。
autoreboot = Path("feeds/luci/applications/luci-app-autoreboot")
if not (autoreboot / "Makefile").is_file():
    raise SystemExit("ERROR: luci-app-autoreboot source directory not found")
shutil.rmtree(autoreboot)

# feeds install -a 已在 package/feeds/luci 下建立链接，源目录删除后同步清理悬空链接。
feed_link = Path("package/feeds/luci/luci-app-autoreboot")
if feed_link.is_symlink() or feed_link.is_file():
    feed_link.unlink()
elif feed_link.is_dir():
    shutil.rmtree(feed_link)

print("Applied: AGH 1.0.2 + enabled switch; Maofan default theme; autoreboot removed.")
PY

sed -i 's/^KERNEL_PATCHVER:=.*/KERNEL_PATCHVER:=7.3/' target/linux/x86/Makefile
#sed -i 's/KERNEL_PATCHVER:=5.15/KERNEL_PATCHVER:=6.1/g' target/linux/x86/Makefile
#sed -i "s/.*PKG_VERSION:=.*/PKG_VERSION:=4.3.9_v1.2.14/" package/lean/qBittorrent-static/Makefile
#sed -i "s/.*PKG_VERSION:=.*/PKG_VERSION:=5.0.0-stable/" package/libs/wolfssl/Makefile
# welcome test
