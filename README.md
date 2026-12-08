# RustDesk 1.5.3 端口预测补丁 — GitHub Actions 构建包装仓库

这是一个**构建包装仓库**：它本身不含 RustDesk 源码，只放一个 workflow 和补丁文件。
CI 运行时会克隆官方 `rustdesk/rustdesk` 的 `1.5.3` tag 源码，把 `patch/` 下的补丁文件
按相对路径覆盖进去，然后按官方 `flutter-build.yml`（1.5.3）的流程构建
**Windows x86_64** 与 **macOS arm64** 客户端，产物通过 Actions artifacts 下载。
（官方流程里的签名、公证、发布 release 步骤已去掉，所以产物是**未签名**的：
Windows 可能弹 SmartScreen，macOS 需要右键打开或在「系统设置 → 隐私与安全性」里放行。）

## 补丁内容

一句话：
1. **完整 NAT 打洞增强**：
   - 零配置默认开启 `enable-udp-punch`、`enable-ipv6-punch`、`enable-webrtc`、`enable-port-prediction`（自建 hbbs 同样生效，仅显式设为 `'N'` 才关闭）；
   - **未连接态 UDP 打洞 + 双向端口预测 + 动态锁端口**：控制端与被控端在打洞握手期间保持 `UdpSocket` 未连接，使用 `send_to` 分批向预测端口（`+1..+128` 与 `-1..-16`）发送真正的 `PUNCH_PROBE` 包，并用 `recv_from` 接收对端任意映射端口发来的合法探测/回包，锁定真实对端端口后再 `connect()` 交给 `KcpStream`，完整支持 **Cone ↔ Cone**、**Cone ↔ Symmetric（双向）** 与 **顺序分配 Symmetric ↔ Symmetric**；
   - 放宽双端对称 NAT 场景的打洞超时窗口（默认 5 秒），避免过早回落中继。
2. **CrossDesk 风格桌面 UI**：
   - 清爽冰蓝浅色 / 深石板暗色主题 + 科技蓝主色（`#2563EB`）；
   - 主页采用 CrossDesk 经典的「左本机桌面 + 右远程连接」双栏布局；
   - 新增「桌面墙（DeskHub）」多设备网格卡片视图，支持在线状态徽章与一键连接/文件传输/终端。

补丁文件在 `patch/` 下：

- `patch/src/common.rs`（`punch_udp_predicted` 未连接态双向预测打洞、NAT 步长采样、默认开关）
- `patch/src/client.rs`（控制端未连接态预测打洞、超时放宽）
- `patch/src/rendezvous_mediator.rs`（被控端对称闸门放行、未连接态反向预测监听）
- `patch/libs/base/src/config/keys.rs`（选项键登记）
- `patch/flutter/lib/common.dart` & `patch/flutter/lib/desktop/pages/uu_home_page.dart`（CrossDesk 主题配色与桌面墙布局）

设计与实测方法见主文档 `DESIGN.md` §6（在交付方的工作区 `rustdesk-poc/` 下）。

## 怎么触发构建

- **push 到 `main` 分支自动触发**；或
- 仓库 **Actions** 页 → 选择 “Build RustDesk 1.5.3 (port-prediction)” → **Run workflow** 手动触发。

两个 job 并行跑：`build-windows`（windows-2022）和 `build-macos`（macos-15），
另有一个前置的 `generate-bridge` job 生成 flutter-rust-bridge 文件（改编自官方 bridge.yml）。

## 产物在哪下载

构建完成后进入该次 workflow run 页面，底部 **Artifacts** 区下载：

- `rustdesk-port-prediction-windows-x86_64` — 内含
  `rustdesk-1.5.3-x86_64.exe`（自解压便携/安装版）和 `rustdesk-1.5.3-x86_64.msi`
- `rustdesk-port-prediction-macos-aarch64` — 内含 `rustdesk-1.5.3-aarch64.dmg`（未签名；
  盘内除 `RustDesk.app` 外还有 `first-run.command` 一键修复脚本和 `说明.txt`）

## 安装与启用（零配置）

两端都装带补丁的版本即可，**不需要改任何配置文件**：四个打洞开关
（`enable-udp-punch`、`enable-ipv6-punch`、`enable-webrtc`、`enable-port-prediction`）
默认全开。只有想关掉某项的人，才需要在本地配置 `RustDesk_local.toml` 里把对应项
显式设为 `'N'` 并重启 RustDesk。

**macOS 安装**（包未签名，首次打开要多走一步）：

1. 把 `RustDesk.app` 拖到「应用程序」；
2. 双击 dmg 里的 **`first-run.command`**（它会去隔离标记、统一临时签名并打开应用；
   若双击被 Gatekeeper 拦下，改用右键 →「打开」）；
3. 按提示去「系统设置 → 隐私与安全性」给 RustDesk 开启**屏幕录制**和**辅助功能**
   授权，然后彻底退出 RustDesk 再重开一次。

细节（含日志判读点）见主说明 `README-BUILD.md`（在交付方工作区 `rustdesk-poc/` 下），
这里不重复。

## 已知限制

- **喷洒步长固定为 1**：精确步长字段在 hbb_common 子模块的 proto 里，包装构建用的是
  官方 stock 子模块、传不过去，控制端回退步长 1 喷洒——正好覆盖实测到的 +1 顺序
  分配 NAT；步长不是 1 的 NAT 预测会不准。
- **对称 ↔ 对称仍可能失败**：本阶段只有控制端单向喷洒，被控端反向喷洒（双端对撞）
  是第二阶段，未包含；两端都是严格对称/过滤型 NAT 时仍可能回落中继。
- 与自建 hbbs 配合时 stock hbbs 行为不变，无需改服务端。
