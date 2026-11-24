// ctrl-l: vim-tmux-navigator for Herdr. Moves to the pane to the right, except in a
// pane running Vim or Neovim, which gets ctrl-l itself to move between its own
// splits; Neovim hands the move back at its last split (nvim keymaps.lua).
//
// Herdr bindings can't ask which program has focus, so keys.json binds ctrl-l
// to `mod.open:tmux-nav-right`: a 1px popup that closes itself, then acts.
// Mods can't import from each other, so tmux-nav-{left,down,up,right} repeat this.

import { View, div } from "gpui-kit";
import { run, props, closeOverlay, focused, panes, hc, checking } from "herdr";

export default class Navigate extends View {
  init() {
    if (checking()) return;
    closeOverlay(props().overlay);
    const f = focused();
    const program = panes().find((p) => p.pane === f?.pane)?.program?.key;
    if (f?.terminal && (program === "nvim" || program === "vim")) hc(["keys", f.terminal, "ctrl+l"]);
    else run("pane.go", { direction: "right" });
  }

  render() {
    return div();
  }
}
