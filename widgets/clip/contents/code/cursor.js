// Answers "x y areaX areaY areaW areaH": the pointer and the usable area of its screen.
// reply() is defined by kwin-ask.py, which prints the answer.
const p = workspace.cursorPos;
const o = workspace.screenAt(p) || workspace.activeScreen;
const a = o ? workspace.clientArea(KWin.MaximizeArea, o, workspace.currentDesktop) : null;
reply(Math.round(p.x) + " " + Math.round(p.y) + " " +
      (a ? [a.x, a.y, a.width, a.height].map(Math.round).join(" ") : "0 0 0 0"));
