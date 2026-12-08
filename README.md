# dsh-codex-windows-hide

在 Windows 上隐藏 **DSH Codex 子代理**弹出的黑色控制台窗口。

每调用一次 Codex，DSH 都会 `spawn` 一个 `codex app-server --stdio` 子进程。Node 在 Windows 上默认给子进程分配可见控制台窗口，于是黑框一闪一闪。本插件在 profile 启动早期给 `child_process.spawn/spawnSync` 打补丁，对匹配的命令强制加上 `windowsHide: true`，黑框消失。

## 安装

在 DSH 中安装此 bundle（任选其一）：

```bash
# 设置 → 插件 → 安装，填入 GitHub 源
github:a853154634/dsh-codex-windows-hide#v0.1.0
```

或发布到 npm 后按包名安装：

```bash
dsh plugin install dsh-codex-windows-hide@0.1.0
```

安装后在 **设置 → 插件** 里可以看到 `dsh-codex-windows-hide`，并能切换开关。

## 配置

| 配置项 | 类型 | 默认值 | 说明 |
| --- | --- | --- | --- |
| `enabled` | boolean | `true` | 是否启用补丁。关闭后等价于未安装。 |
| `targetCommands` | string[] | `["codex"]` | 只对 `命令 + ' ' + 参数` 中包含这些关键字（不区分大小写）的调用应用补丁。 |

想让别的 CLI 也不弹窗（例如 `claude`、`gemini`），把关键字加进 `targetCommands` 即可。

## 行为说明

- 仅在 Windows（`process.platform === 'win32'`）生效，其他平台是 no-op。
- 幂等：重复 apply 不会叠加包装。
- 不匹配的命令完全透传，原始 `spawn`/`spawnSync` 签名与重载行为不变。
- 关闭插件后需要重启 DSH 才能完全恢复未打补丁的 `child_process`（因为补丁是进程级的）。

## 开发

```bash
npm install
npm run build     # tsc → lib/
npm pack          # 生成 tgz
```

## License

MIT