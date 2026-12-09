# ai-switch

**在 Apple Silicon Mac 上让 ComfyUI 和 oMLX 二选一运行，避免两边一起抢统一内存。**

英文说明见文末 [English](#english)。

---

## 解决什么问题

ComfyUI 加载一个视频/图像大模型会占掉 50–70GB 统一内存，oMLX 加载 35B 级模型也要 60GB 以上。在 64GB / 96GB 的 Mac 上两者同时开着，后启动的那个一定会报这种错：

```
Model 'Qwen4-35B-A3B-oQ8e-mtp' (60.68GB) does not fit under the dynamic memory ceiling (14.34GB).
Close other apps to free RAM ... or use a smaller model.
```

报错不会告诉你是谁占了内存。手动去找进程、确认它是不是在跑任务、再决定怎么停，很费时间。

`ai-switch` 把这件事做成一条命令：**启动一个之前，先把另一个干净地关掉**（先中断任务 → 卸载模型 → 再退进程，而不是直接 `kill -9` 丢工作）。

## 安装

```bash
git clone https://github.com/wanggang9018-wq/ai-switch.git
cd ai-switch
./install.sh          # 安装到 ~/bin/ai-switch 并写入 PATH
```

或者不安装，直接跑：

```bash
chmod +x ai-switch && ./ai-switch status
```

## 用法

```bash
ai-switch omlx      # 停 ComfyUI（中断任务、卸模型），启动 oMLX 服务
ai-switch comfy     # 停 oMLX，启动 ComfyUI
ai-switch status    # 谁在跑、各占多少内存
ai-switch stop      # 两个都停
```

会中断任务时会先问你一句，加 `-y` 跳过：

```bash
ai-switch omlx -y
```

`status` 输出示例：

```
ComfyUI : running (pid 65952)
oMLX    : not running
RAM: free 20.0GB | compressed 2.6GB | wired 6.5GB
```

两个同时在跑时会直接告警：

```
WARNING: both are running; run 'ai-switch comfy' or 'ai-switch omlx'
```

## 配置

全部用环境变量覆盖，写进 `~/.zshrc` 即可：

| 变量 | 默认值 | 说明 |
|---|---|---|
| `COMFY_DIR` | `~/ComfyUI` | ComfyUI 代码目录（含 `main.py`） |
| `COMFY_PY` | 自动探测 | 运行 ComfyUI 的 python，优先找 `*/envs/comfyui/bin/python` |
| `COMFY_PORT` | `8188` | ComfyUI 端口 |
| `OMLX_CLI` | 自动探测 | `omlx-cli` 路径，默认查 `/Applications/oMLX.app/Contents/MacOS/omlx-cli` |
| `OMLX_PORT` | `8000` | oMLX 服务端口 |
| `LOG_DIR` | `~/Library/Logs/ai-switch` | ComfyUI 日志位置 |

例如：

```bash
export COMFY_DIR="$HOME/Documents/ComfyUI"
export COMFY_PY="$HOME/miniforge3/envs/comfyui/bin/python"
```

## 原理

- **识别靠端口，不靠进程名**：用 `lsof -iTCP:<port> -sTCP:LISTEN` 找到真正在监听的进程，避免同名 helper 误判。
- **停 ComfyUI**：先 `POST /interrupt` 中断当前任务，再 `POST /free {"unload_models":true,"free_memory":true}` 让它卸载模型，最后 `SIGTERM` 退出；端口没释放才升级到 `SIGKILL`。
- **停 oMLX**：先 `omlx-cli stop`；如果 oMLX 桌面端把服务重新拉起来，会再 quit 一次 App。这是已知行为，脚本里已处理。
- **内存读数**：解析 `vm_stat`（Apple Silicon 页大小 16KB），输出空闲 / 压缩 / wired 三项，用来验证切换是否真的释放了内存。

## 注意

- 只处理 ComfyUI 与 oMLX 这两个后端；不清理缓存、不动其他应用。
- 如果 ComfyUI 是由别的工具（例如 opencode、脚本、IDE）自动拉起的，`ai-switch` 拦不住它 —— 开工前先跑一次 `ai-switch omlx` 或 `ai-switch comfy`。
- 中断任务意味着 ComfyUI 队列里未完成的出片会丢，脚本默认会二次确认。

## License

MIT，见 [LICENSE](LICENSE)。

---

## English

**Run exactly one of ComfyUI / oMLX on an Apple Silicon Mac, so they stop fighting over unified memory.**

ComfyUI and oMLX each want tens of gigabytes of unified memory. On a 64–96 GB Mac they cannot coexist: whichever starts second fails with a memory-guard error (`does not fit under the dynamic memory ceiling ...`), without telling you who is holding the memory.

`ai-switch` enforces the invariant with one command. Before starting one backend it *gracefully* stops the other: interrupt the running job, unload models, then terminate the process.

```bash
./install.sh            # installs to ~/bin/ai-switch and adds ~/bin to PATH
ai-switch omlx          # stop ComfyUI, start the oMLX server
ai-switch comfy         # stop oMLX, start ComfyUI
ai-switch status        # what runs, and how much RAM is in use
ai-switch stop          # stop both
ai-switch omlx -y       # skip the confirmation prompt
```

Configuration via environment variables: `COMFY_DIR`, `COMFY_PY`, `COMFY_PORT` (8188), `OMLX_CLI`, `OMLX_PORT` (8000), `LOG_DIR`.

It detects the live process by listening port (`lsof`), stops ComfyUI through its own `/interrupt` and `/free` endpoints before signalling it, and reports free / compressed / wired memory from `vm_stat` so you can verify that memory was actually released.

Caveat: backends launched by other tools (an IDE, a script, opencode) are outside its reach — run `ai-switch omlx|comfy` before a work session.

MIT licensed.
