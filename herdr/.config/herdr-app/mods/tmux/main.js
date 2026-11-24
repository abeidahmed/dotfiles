// tmux's prefix key for Herdr, which has no key chords of its own.
//
// keys.json binds ctrl-space to `mod.open:tmux`: this opens as a small popup
// that takes the keyboard, and the next key runs its entry in PREFIX below,
// then closes it. Esc, a second ctrl-space or any unbound key closes it too.
// Names follow tmux's: a session is a Herdr space, a window is a tab.
//
// Resize keys repeat without the prefix for REPEAT_MS, like tmux's `bind -r`.
// `ctrl-space ctrl-space` sends ctrl-space to the program (tmux's send-prefix):
// keys.json routes it here as `tmux.send_prefix`, because the global
// ctrl-space binding would otherwise just close this popup.

import { View, div } from "gpui-kit";
import { h_flex } from "gpui-base";
import { run, props, closeOverlay, openOverlay, focused, panes, hc, nextCommand, theme, checking } from "herdr";

const REPEAT_MS = 500;

// The focused tab's panes, and the focused one's place among them.
function tabPanes() {
  const f = focused();
  const list = panes().filter((p) => p.tab === f?.tab);
  return { list, at: list.findIndex((p) => p.pane === f?.pane) };
}

function neighbour(step) {
  const { list, at } = tabPanes();
  if (at < 0 || list.length < 2) return null;
  return { pane: list[at].pane, other: list[(at + step + list.length) % list.length].pane };
}

// tmux's confirm-before: kill-pane and kill-window ask first.
function confirm(title, detail, name, args) {
  openOverlay({ mod: "confirm", kind: "dialog", width: 380, height: 150, props: { title, detail, command: { name, args } } });
}

const go = (name, args = {}) => () => run(name, args);
const resize = (direction, px) => Object.assign(go("pane.resize", { direction, px }), { repeat: true });

const PREFIX = {
  // windows (tabs)
  c: go("tab.new"),
  ",": go("tab.rename"),
  n: go("tab.next"),
  p: go("tab.prev"),
  "&": () => {
    const tab = focused()?.tab;
    if (tab) confirm("Kill window?", "Closes this tab and ends its terminals.", "tab.close", { id: tab, confirmed: true });
  },
  w: go("mod.open", { name: "picker" }),
  // sessions (spaces)
  $: go("space.rename"),
  "(": go("space.prev"),
  ")": go("space.next"),
  s: go("mod.open", { name: "picker" }),
  // panes
  "%": go("pane.split", { direction: "right" }),
  '"': go("pane.split", { direction: "down" }),
  z: go("pane.zoom"),
  x: () => {
    const pane = focused()?.pane;
    if (pane) confirm("Kill pane?", "Closes this pane and ends its terminal.", "pane.close", { pane });
  },
  o: () => {
    const n = neighbour(1);
    if (n) run("pane.focus", { pane: n.other });
  },
  "{": () => {
    const n = neighbour(-1);
    if (n) run("pane.swap", { pane: n.pane, target: n.other });
  },
  "}": () => {
    const n = neighbour(1);
    if (n) run("pane.swap", { pane: n.pane, target: n.other });
  },
  up: go("pane.go", { direction: "up" }),
  down: go("pane.go", { direction: "down" }),
  left: go("pane.go", { direction: "left" }),
  right: go("pane.go", { direction: "right" }),
  "ctrl-up": resize("up", 20),
  "ctrl-down": resize("down", 20),
  "ctrl-left": resize("left", 20),
  "ctrl-right": resize("right", 20),
  "alt-up": resize("up", 100),
  "alt-down": resize("down", 100),
  "alt-left": resize("left", 100),
  "alt-right": resize("right", 100),
  // misc
  "?": go("app.help"),
  ":": go("app.palette"),
};
// base-index 1: prefix 1 is the first tab, prefix 0 the tenth.
for (let i = 1; i <= 9; i++) PREFIX[String(i)] = go("tab.select", { index: i });
PREFIX["0"] = go("tab.select", { index: 10 });

// A typed character ("%", "{", "$") when no modifier but shift is held, else
// the chord as keys.json spells it ("ctrl-up", "escape").
function keyOf(e) {
  const m = e.modifiers;
  if (e.key_char && !m.control && !m.alt && !m.platform) return e.key_char;
  return e.keystroke;
}

export default class Prefix extends View {
  init(_props, cx) {
    this.repeating = false;
    this.generation = 0;
    this.handle = cx.focus_handle();
    this.handle.focus();
    if (checking()) return;
    cx.spawn(async (cx) => {
      for (;;) {
        if ((await nextCommand()) !== "send_prefix") continue;
        const terminal = focused()?.terminal;
        this.close();
        if (terminal) hc(["keys", terminal, "ctrl+space"]);
      }
    });
  }

  close() {
    closeOverlay(props().overlay);
  }

  key(e, cx) {
    cx.stop_propagation();
    const entry = PREFIX[keyOf(e)];
    // A key that isn't a repeat key ends repeat mode, as in tmux.
    if (!entry || (this.repeating && !entry.repeat)) return this.close();
    if (!entry.repeat) {
      this.close();
      return entry();
    }
    entry();
    this.repeating = true;
    const generation = ++this.generation;
    cx.timer.after(REPEAT_MS, () => {
      if (generation === this.generation) this.close();
    });
    cx.notify();
  }

  render(_cx) {
    const t = theme();
    return h_flex()
      .id("tmux-prefix")
      .track_focus(this.handle)
      .on_key_down((e, cx) => this.key(e, cx))
      .size_full()
      .items_center()
      .justify_center()
      .gap(8)
      .rounded(17)
      .border_1()
      .border_color(t.border)
      .bg(t.popover)
      .text_size(12)
      .child(div().text_color(t.accent).font_semibold().child("C-Space"))
      .child(div().text_color(t.muted).child(this.repeating ? "resize…" : "waiting for key…"));
  }
}
