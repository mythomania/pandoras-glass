// Runs inside KWin (5.24 and later), once for each request of lua/wayland/scripted.lua: lua/linux/kwin_desktop.lua puts `const asked = {pid, id, to, request}` before it, and takes the answer over D-Bus. Only windows of the process
// `pid` are told about or moved.
(function () {
	// KWin 5 has other names for the same, and numbers desktops and screens.
	const isNew = typeof workspace.windowList === "function";
	const windows = (isNew ? workspace.windowList() : workspace.clientList()).filter(w => w.pid === asked.pid && w.normalWindow);
	const box = r => ({x: r.x, y: r.y, w: r.width, h: r.height});
	const idOf = w => String(isNew ? w.internalId : w.windowId || w.internalId);
	const nameOf = d => isNew ? d.name : workspace.desktopName(d);
	const desktops = () => isNew ? Array.from(workspace.desktops) : Array.from({length: workspace.desktops}, (_, i) => i + 1);
	const areaOf = (what, screen) => workspace.clientArea(what, screen, workspace.currentDesktop);
	const screens = isNew ? Array.from(workspace.screens) : Array.from({length: workspace.numScreens}, (_, i) => i);
	const screenOf = w => isNew ? w.output : w.screen;
	const screenName = s => isNew ? s.name : String(s);
	const visible = () => isNew && workspace.currentDesktopForScreen ? screens.map(s => nameOf(workspace.currentDesktopForScreen(s))) : [nameOf(workspace.currentDesktop)];

	// KWin doesn't tell scripts whether a window is maximized.
	function isFull(w) {
		if (w.fullScreen) return true;
		const frame = w.frameGeometry, area = areaOf(KWin.MaximizeArea, screenOf(w));
		return frame.x === area.x && frame.y === area.y && frame.width === area.width && frame.height === area.height;
	}

	const active = () => isNew ? workspace.activeWindow : workspace.activeClient;
	const activate = w => {
		if (isNew) workspace.activeWindow = w;
		else workspace.activeClient = w;
	};
	const isShown = w => !w.minimized && (w.onAllDesktops || (isNew ? w.desktops.includes(workspace.currentDesktop) : w.desktop === workspace.currentDesktop));
	const topShown = () => (isNew ? workspace.stackingOrder : workspace.clientList()).filter(w => w.normalWindow && isShown(w)).pop() ?? null;

	const does = {
		look: () => ({
			screens: screens.map(s => Object.assign(box(isNew ? s.geometry : areaOf(KWin.ScreenArea, s)), {
				name: screenName(s), about: isNew ? [s.manufacturer, s.model, s.serialNumber].filter(Boolean).join(" ") : "", work: box(areaOf(KWin.MaximizeArea, s)), is_active: workspace.activeScreen === s})),
			visible: visible(),
			windows: windows.map(w => Object.assign(box(w.clientGeometry), {
				id: idOf(w), title: w.caption, at: screenName(screenOf(w)), workspace: w.onAllDesktops ? null : nameOf(isNew ? w.desktops[0] : w.desktop), floats: !w.tile, is_sticky: w.onAllDesktops, is_full: isFull(w)}))
		}),
		put: ({id, to}) => {
			const w = windows.find(w => idOf(w) === id);
			if (!w) return {problem: "the window isn't there"};
			const wasActive = active() === w;
			if (to.is_sticky) w.onAllDesktops = true;
			else if (to.workspace) {
				let to_desktop = desktops().find(d => nameOf(d) === to.workspace);
				if (!to_desktop) {
					workspace.createDesktop(desktops().length, to.workspace);
					to_desktop = desktops().find(d => nameOf(d) === to.workspace);
				}
				if (to_desktop && isNew) w.desktops = [to_desktop];
				else if (to_desktop) w.desktop = to_desktop;
			}
			if (to.box) {
				if (w.tile) w.tile = null;
				// Around the content is what KWin decorates it with.
				const frame = w.frameGeometry, own = w.clientGeometry;
				w.frameGeometry = {x: to.box.x - (own.x - frame.x), y: to.box.y - (own.y - frame.y), width: to.box.w + frame.width - own.width, height: to.box.h + frame.height - own.height};
			}
			// KWin would leave the keyboard with it where nobody sees it.
			if (wasActive && !isShown(w)) activate(topShown());
			return {};
		},
		focus: ({id}) => {
			const w = windows.find(w => idOf(w) === id);
			if (!w) return {problem: "the window isn't there"};
			if (!w.onAllDesktops) workspace.currentDesktop = isNew ? w.desktops[0] : w.desktop;
			activate(w);
			return {};
		}
	};

	let answer;
	try {
		answer = does[asked.request.do](asked.request);
	} catch (problem) {
		answer = {problem: String(problem)};
	}
	callDBus(asked.to, "/", "everything.Placing", "Answer", asked.id, JSON.stringify(answer));
})();
