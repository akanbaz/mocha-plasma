const p = workspace.cursorPos;
const o = workspace.screenAt(p);
const a = o ? workspace.clientArea(KWin.MaximizeArea, o, workspace.currentDesktop) : null;
print("MOCHACURSOR " + Math.round(p.x) + " " + Math.round(p.y) + " " +
      (a ? [a.x, a.y, a.width, a.height].map(Math.round).join(" ") : "0 0 1920 1080"));
