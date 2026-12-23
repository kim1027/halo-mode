# halo-mode

一个给 coding agent 用的统一工作入口 skill：复述目标、匹配 playbook（功能、缺陷、移植、重构、调研、提交与 MR）、按原则推进、真跑验证。

本仓库是 `halo-mode` 的唯一来源，只放通用流程。项目自己的东西放在各项目的**项目档案**里，skill 会先去读它。

| 路径 | 内容 |
| --- | --- |
| [`SKILL.md`](skills/halo-mode/SKILL.md) | 硬规则、原则、自主度、派子 agent 的方式、playbook 匹配表 |
| [`playbooks/`](skills/halo-mode/playbooks) | 每类任务的步骤和完成标准 |
| [`scripts/gb-mr.sh`](skills/halo-mode/scripts/gb-mr.sh) | `gb-mr` 指令用的脚本：私钥安装、token 加解密、调用 glab |
| [`worker.md`](skills/halo-mode/worker.md) | 子 agent 的规则与汇报格式 |
| [`agents/halo-agent.md`](skills/halo-mode/agents/halo-agent.md) | Claude Code 子 agent 定义，需要手动复制到 agents 目录 |
| [`profile-template.md`](skills/halo-mode/profile-template.md) | 项目档案模板 |

## 让 agent 帮你装

用 Claude Code、Codex 的桌面端，或者不想碰终端时，把这句话发给 agent。装过的再发一次就是更新：

> 按 https://raw.githubusercontent.com/kim1027/halo-mode/main/INSTALL.md 帮我安装 halo-mode，私钥在 ~/Downloads/gb-mr.pem

没有私钥就去掉后半句。这样装在用户级，只对自己生效；要让整个团队在某个项目里都能用，看下一节。

## 接入一个项目

在项目根目录：

1. 安装 skill。它会写进 `.agents/skills/halo-mode/`，来源和版本哈希记在 `skills-lock.json`，两者都提交到项目仓库，团队其他人拉代码就能用。

   ```bash
   npx skills add kim1027/halo-mode -p -a <你的 agent>
   ```

   `<你的 agent>` 按下表填，多个用空格隔开，如 `-a claude-code codex gemini-cli`。不在表里的，去掉 `-a`，由 CLI 自动检测或让你选。

   | agent | 填 |
   | --- | --- |
   | Claude Code | `claude-code` |
   | Codex | `codex` |
   | Gemini CLI | `gemini-cli` |
   | Antigravity | `antigravity` |
   | Cursor | `cursor` |
   | opencode | `opencode` |

   项目的 `.claude` 是指向 `.agents` 的软链时，不要写 `claude-code`，写 `codex` 即可：两个目录是同一个，不需要再为 Claude Code 建软链。

2. 只有 Claude Code 需要：复制子 agent 定义。其他 agent 跳过，skill 会改用通用子 agent，并让它先读 `worker.md`。

   ```bash
   mkdir -p .claude/agents && cp .agents/skills/halo-mode/agents/halo-agent.md .claude/agents/
   ```

3. 把 `profile-template.md` 复制成项目的 `docs/halo-mode.md` 并填好。
4. 在项目的 `AGENTS.md` / `CLAUDE.md` 里写明：哪些任务默认走 halo mode，以及项目档案的路径。不写就只在用户输入 `/halo-mode` 时进入。

   Gemini CLI 默认读 `GEMINI.md`，不读 `AGENTS.md`：在 `GEMINI.md` 里也写上这段，或在 `.gemini/settings.json` 里加上：

   ```json
   { "context": { "fileName": ["AGENTS.md", "GEMINI.md"] } }
   ```

只想自己用、不进项目仓库时，把第 1 步的 `-p` 换成 `-g`，第 2 步复制到 `~/.claude/agents/`。

## 合并 GitLab MR

依赖 [`glab`](https://gitlab.com/gitlab-org/cli)：没装时会自动用 Homebrew 安装，没有 Homebrew 的机器要自己先装好。Codex 里把 `/halo-mode` 换成 `$halo-mode`。

```text
/halo-mode setup ~/Downloads/gb-mr.pem    # 每台机器一次，私钥向管理员要
/halo-mode gb-mr <MR 链接>                 # 检查、审批、合并
```

不装私钥也能用，此时用的是本机 `glab` 自己的登录。检查规则见 [`playbooks/gb-mr.md`](skills/halo-mode/playbooks/gb-mr.md)。

管理员在本仓库根目录加密 token，GitLab 地址会一起加密：

```bash
bash skills/halo-mode/scripts/gb-mr.sh seal <GitLab 域名>
```

- 提交 `scripts/gb-mr.enc` 和 `scripts/gb-mr.pub`；私钥 `~/.config/halo-mode/gb-mr.pem` 私下分发，不要提交。
- 本仓库是公开的，私钥一旦泄露，任何人都能解出 token。只加密限定了项目范围、设了有效期的 bot token，不要用个人 token。
- token 到期：重新 `seal` 并推送，使用者更新 skill。
- 私钥泄露或有人离开：先在 GitLab 作废旧 token（git 历史里的旧密文仍能被旧私钥解开），再用新 token 执行 `seal <GitLab 域名> --new-key`，推送并重发私钥。

## 更新

```bash
npx skills update halo-mode -p   # 用户级安装的换成 -g
```

`halo-agent.md` 变了的话，重新执行上面第 2 步。

## 修改

- 通用流程只在本仓库改，不要改项目里安装出来的副本，下次更新会被覆盖。
- 只对某个项目成立的，写进那个项目的项目档案。本仓库是公开的，不要写入公司内部的地址、单号和业务信息。

## License

[Apache-2.0](LICENSE)
