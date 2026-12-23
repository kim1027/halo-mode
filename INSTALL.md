# 安装或更新 halo-mode（写给 AI agent）

用户让你「按这个文件安装 halo-mode」时，照下面的步骤做。已经装过的也走同一流程，会更新到最新版。
某一步失败就把原始报错告诉用户并停下，不要换别的方式绕过。

## 1. 安装 skill

用户没说装到项目里，就装到用户级：

```bash
npx -y skills add kim1027/halo-mode -g -a claude-code codex -y
```

用户还用别的 agent 时，把它加到 `-a` 后面，取值见 [README](README.md) 的表。

没有 `npx`（桌面端启动的 shell 可能没加载用户的 profile，先用 `zsh -lic 'command -v npx'` 确认）时，用 git 装：

```bash
[ -d ~/.local/share/halo-mode ] && git -C ~/.local/share/halo-mode pull --ff-only || git clone https://github.com/kim1027/halo-mode.git ~/.local/share/halo-mode
mkdir -p ~/.agents/skills ~/.claude/skills
[ -e ~/.agents/skills/halo-mode ] || ln -s ~/.local/share/halo-mode/skills/halo-mode ~/.agents/skills/halo-mode
[ -e ~/.claude/skills/halo-mode ] || ln -s ../../.agents/skills/halo-mode ~/.claude/skills/halo-mode
```

完成标准：`~/.agents/skills/halo-mode/SKILL.md` 存在。

## 2. 安装私钥

只有用户给了私钥文件路径时才做，没给就跳过，并告诉用户以后可以用 `/halo-mode setup <私钥文件路径>` 补装。

```bash
bash ~/.agents/skills/halo-mode/scripts/gb-mr.sh setup <私钥文件路径>
```

- 只传路径，不读取、不打印私钥内容。用户直接贴了内容时，请他存成文件后再给路径。
- 没有 `glab` 时脚本会用 Homebrew 自动安装，可能要一两分钟，命令超时设长一些。

完成标准：输出包含「私钥已保存」和「glab 已就绪」。

## 3. 告诉用户

- 装到了哪里，私钥是否装好。
- 重开一个会话后可以用 `/halo-mode gb-mr <MR 链接>` 合并 MR（Codex 是 `$halo-mode gb-mr <MR 链接>`）。
- 私钥装好后，提醒用户自己删掉下载的私钥文件，不要替他删。
