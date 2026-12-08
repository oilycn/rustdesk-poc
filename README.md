# RustDesk 1.5.3 端口预测补丁 — GitHub Actions 构建包装仓库

这是一个**构建包装仓库**：它本身不含 RustDesk 源码，只放一个 workflow 和补丁文件。
CI 运行时会克隆官方 `rustdesk/rustdesk` 的 `1.5.3` tag 源码，把 `patch/` 下的补丁文件
按相对路径覆盖进去，然后按官方 `flutter-build.yml`（1.5.3）的流程构建
**Windows x86_64** 与 **macOS arm64** 客户端，产物通过 Actions artifacts 下载。
（官方流程里的签名、公证、发布 release 步骤已去掉，所以产物是**未签名**的：
Windows 可能弹 SmartScreen，macOS 需要右键打开或在「系统设置 → 隐私与安全性」里放行。）

## 补丁内容

一句话：给 RustDesk 加对称 NAT **端口预测打洞**——被控端为对称 NAT 时不再直接放弃
打洞改走中继，控制端按预测步长向对端 NAT 端口喷洒 UDP 探测包，并放宽对称场景的
连接超时。本构建为**零配置版**：`enable-port-prediction` 以及 UDP 打洞 / IPv6 打洞 /
WebRTC 三个传输开关**默认全部开启**（含自建服务器场景），装上即生效；只有显式在
配置里设为 `'N'` 才关闭。补丁文件在 `patch/` 下，共 4 个：

- `patch/src/common.rs`（NAT 端口步长采样）
- `patch/src/client.rs`（预测端口喷洒、超时放宽）
- `patch/src/rendezvous_mediator.rs`（对称闸门放行）
- `patch/libs/base/src/config/keys.rs`（选项键登记）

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
