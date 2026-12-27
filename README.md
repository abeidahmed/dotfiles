# Personal Dotfiles

Feel free to borrow whatever you like.

## Installation

First, you need to install the `stow` package.

```bash
sudo apt install stow
```

After installing, clone this repo and `cd` into it. Execute `./install.sh` after that.

```bash
./install.sh              # stow every package
./install.sh vim tmux     # stow only the named packages
./clean.sh                # unstow everything again
```

A package whose target already exists in `$HOME` as a real file is reported and
skipped; move that file aside and re-run.

## Coding agents in tmux

A second tmux status row shows which Claude Code and Codex sessions need you
(`!`), are done (`✓`), working (`●`) or idle (`○`). It is fed by hooks, which
have to be added to both agents once per machine:

```bash
agent-status install
```

It needs `jq`, and the popups need `fzf` 0.66 or newer.

Codex also asks you to trust them: run `/hooks` in it.

| Key         | Action                                           |
| ----------- | ------------------------------------------------ |
| `C-Space g` | go to the waiting agents, one after another      |
| `C-Space a` | list all agents                                  |
| `C-Space W` | go to a branch's worktree, creating it if needed |

## License

[MIT License](https://opensource.org/licenses/MIT)
