// ctrl-k: vim-tmux-navigator for Herdr. Moves to the pane above, except in a
// pane running Vim or Neovim, which gets ctrl-k itself to move between its own
// splits; Neovim hands the move back at its last split (nvim keymaps.lua).
//
// Herdr bindings can't ask which program has focus, so keys.json binds ctrl-k
// to `mod.open:tmux-nav-up`: a 1px popup that closes itself, then acts.
// Mods can't import from each other, so tmux-nav-{left,down,up,right} repeat this.

import { View, div } from "gpui-kit";
import { run, props, closeOverlay, focused, panes, hc, checking } from "herdr";

export default class Navigate extends View {
  init() {
    if (checking()) return;
    closeOverlay(props().overlay);
    const f = focused();
    const program = panes().find((p) => p.pane === f?.pane)?.program?.key;
    if (f?.terminal && (program === "nvim" || program === "vim")) hc(["keys", f.terminal, "ctrl+k"]);
    else run("pane.go", { direction: "up" });
  }

  render() {
    return div();
  }
}
