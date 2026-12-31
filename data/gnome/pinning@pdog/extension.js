// Pins windows to the screen in GNOME, which has no way for programs to ask for that. A window says where it wants to be in its tag (xdg-toplevel-tag), as "pinned " and JSON:
// window.window_role' Pinned (lua/window/window_role.lua) with a width and height, as lua/wayland/toplevel_tag_pinning.lua writes it.
//
// It also tells programs where their ordinary windows are, and puts them somewhere else when they ask: lua/linux/gnome_desktop.lua, for having them back after a new start. The questions and answers are those of
// lua/wayland/desktop_script_positions.lua. Whoever asks is only told titles of windows of its own process, and moves only those.
// While this runs, somebody has the name BUS_NAME on the session bus: by that, programs know beforehand that it's there.
//
// Only what GNOME Shell and Mutter have for extensions is used, but for Main.layoutManager._trackedActors: which other panels keep room free. Without it, only GNOME's own panel is known.
import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import Meta from 'gi://Meta';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const BUS_NAME = 'pdog.Pinning';
const PREFIX = 'pinned ';
const PLACING_PATH = '/pdog/Placing';
const PLACING = '<node><interface name="pdog.Placing"><method name="Ask"><arg type="s" direction="in"/><arg type="s" direction="out"/></method></interface></node>';
// What was restored on a workspace that is still empty keeps it from being removed for so long (ms).
const ALIVE_MS = 3000;

function read(window) {
	const tag = window.get_tag?.();
	if (!tag?.startsWith(PREFIX) || window.get_client_type() !== Meta.WindowClientType.WAYLAND || window.get_sandboxed_app_id()) return null;
	try {
		return JSON.parse(tag.slice(PREFIX.length));
	} catch (problem) {
		console.warn(`${BUS_NAME}: a tag that can't be read: ${problem.message}`);
		return null;
	}
}

const isAbove = where => where.level === 'above windows' || where.level === 'above all';

// At which edge a room of its own can be, as in places.kept_edge.
function keptEdge({edges}) {
	const across = edges.left === edges.right, down = edges.top === edges.bottom;
	if (across && !down) return edges.top ? 'top' : 'bottom';
	if (down && !across) return edges.left ? 'left' : 'right';
	return null;
}

// Takes what lies between rect and the edge of the monitor away from area.
function shrink(area, monitor, rect, edge) {
	const right = area.x + area.width, bottom = area.y + area.height;
	if (edge === 'top') area.y = Math.max(area.y, rect.y + rect.height);
	else if (edge === 'left') area.x = Math.max(area.x, rect.x + rect.width);
	area.width = (edge === 'right' ? Math.min(right, rect.x) : right) - area.x;
	area.height = (edge === 'bottom' ? Math.min(bottom, rect.y) : bottom) - area.y;
}

class Placing {
	constructor() {
		// By window that hasn't been shown yet, as on another workspace: where it goes then. Mutter chooses a place when it first shows a window, whatever it had before.
		this.waiting = new Map();
		this.object = Gio.DBusExportedObject.wrapJSObject(PLACING, this);
		this.object.export(Gio.DBus.session, PLACING_PATH);
	}

	destroy() {
		this.object.unexport();
		for (const window of this.waiting.keys()) window.disconnectObject(this);
		this.waiting.clear();
	}

	// Moves it now, and again once it's shown if it isn't yet.
	move(window, box) {
		window.move_resize_frame(false, box.x, box.y, box.w, box.h);
		if (window.mapped) return;
		if (!this.waiting.has(window)) {
			const over = () => {
				window.disconnectObject(this);
				this.waiting.delete(window);
			};
			window.connectObject('shown', () => {
				const {x, y, w, h} = this.waiting.get(window);
				over();
				window.move_resize_frame(false, x, y, w, h);
			}, 'unmanaging', over, this);
		}
		this.waiting.set(window, box);
	}

	AskAsync([request], invocation) {
		const answer = said => invocation.return_value(new GLib.Variant('(s)', [JSON.stringify(said)]));
		Gio.DBus.session.call('org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus', 'GetConnectionUnixProcessID', new GLib.Variant('(s)', [invocation.get_sender()]), null, Gio.DBusCallFlags.NONE, -1, null, (bus, done) => {
			try {
				const [pid] = bus.call_finish(done).deepUnpack(), asked = JSON.parse(request);
				answer({look: () => this.look(pid), put: () => this.put(pid, asked), focus: () => this.focus(pid, asked), hide: () => this.hide(pid), show: () => this.show(pid, asked)}[asked.do]());
			} catch (problem) {
				answer({problem: String(problem)});
			}
		});
	}

	// From back to front.
	windows() { return global.get_window_actors().map(actor => actor.meta_window).filter(window => window.get_window_type() === Meta.WindowType.NORMAL); }

	own(pid, id) {
		const window = this.windows().find(one => one.get_pid() === pid && String(one.get_id()) === id);
		if (!window) throw new Error("the window isn't there");
		return window;
	}

	// By number: which outputs a screen has.
	connectors() {
		const names = new Map();
		for (const screen of global.backend.get_monitor_manager().get_logical_monitors?.() ?? []) {
			const [first] = screen.get_monitors();
			if (first) names.set(screen.get_number(), {name: first.get_connector(), about: [first.get_vendor(), first.get_product(), first.get_serial()].filter(Boolean).join(' ')});
		}
		return index => names.get(index) ?? {name: String(index), about: ''};
	}

	look(pid) {
		const manager = global.workspace_manager, now = manager.get_active_workspace(), of = this.connectors(), box = r => ({x: r.x, y: r.y, w: r.width, h: r.height});
		return {
			screens: Main.layoutManager.monitors.map((one, i) => ({...box(one), ...of(i), work: box(now.get_work_area_for_monitor(i)), is_active: i === global.display.get_current_monitor()})),
			visible: [String(now.index())],
			windows: this.windows().map(window => {
				const isOwn = window.get_pid() === pid, workspace = window.get_workspace(), isSticky = window.is_on_all_workspaces();
				return {...(this.waiting.get(window) ?? box(window.get_frame_rect())), id: String(window.get_id()), title: isOwn ? window.get_title() ?? '' : '', tag: isOwn ? window.get_tag?.() ?? null : null, is_own: isOwn,
					is_visible: !window.minimized && (isSticky || workspace === now), at: of(window.get_monitor()).name, workspace: isSticky || !workspace ? null : String(workspace.index()), floats: true, is_sticky: isSticky,
					is_full: window.is_fullscreen() || window.maximized_horizontally || window.maximized_vertically};
			})
		};
	}

	put(pid, {id, to}) {
		const window = this.own(pid, id);
		if (to.is_sticky) window.stick();
		else if (to.workspace) {
			// Workspaces have no names here that a person gave them, and come and go with their windows.
			const manager = global.workspace_manager, index = Math.min(Number(to.workspace) || 0, 35);
			while (manager.n_workspaces <= index) manager.append_new_workspace(false, global.get_current_time());
			for (let i = 0; i <= index; i++) Main.wm.keepWorkspaceAlive?.(manager.get_workspace_by_index(i), ALIVE_MS);
			window.change_workspace(manager.get_workspace_by_index(index));
		}
		if (to.box) this.move(window, to.box);
		return {};
	}

	focus(pid, {id}) {
		Main.activateWindow(this.own(pid, id));
		return {};
	}

	// last: the one with the keyboard, else the frontmost.
	hide(pid) {
		const list = this.windows().filter(window => window.get_pid() === pid && !window.minimized), used = global.display.focus_window;
		for (const window of list) window.minimize();
		const last = used && list.includes(used) ? used : list.at(-1);
		return {hidden: {ids: list.map(window => String(window.get_id())), last: last ? String(last.get_id()) : null}};
	}

	show(pid, {hidden}) {
		const all = this.windows().filter(window => window.get_pid() === pid), of = id => all.find(window => String(window.get_id()) === id);
		for (const id of hidden.ids) of(id)?.unminimize();
		const last = hidden.last && of(hidden.last);
		if (last && (last.is_on_all_workspaces() || last.get_workspace() === global.workspace_manager.get_active_workspace())) last.activate(global.get_current_time());
		return {};
	}
}

class Pinning {
	constructor() {
		// By window, in the order in which they keep room free: { where, monitor, room, asked }. room: the invisible actor by which the shell knows of it
		this.all = new Map();
		// Those that asked for nothing (yet): their signals
		this.watched = new Map();
		this.before = null;
		// Whose first size is just being asked for
		this.first = null;
		const relayout = () => this.queueLayout();
		global.display.connectObject('window-created', (_, window) => this.watch(window),
			'notify::focus-window', () => this.focusChanged(), 'in-fullscreen-changed', () => this.restack(), 'workareas-changed', relayout, this);
		Main.layoutManager.connectObject('monitors-changed', relayout, this);
		for (const actor of global.get_window_actors()) this.watch(actor.meta_window);
		this.owner = Gio.bus_own_name(Gio.BusType.SESSION, BUS_NAME, Gio.BusNameOwnerFlags.NONE, null, null, null);
	}

	destroy() {
		Gio.bus_unown_name(this.owner);
		global.display.disconnectObject(this);
		Main.layoutManager.disconnectObject(this);
		if (this.later) GLib.source_remove(this.later);
		for (const window of [...this.all.keys()]) this.release(window);
		for (const [window, signals] of this.watched) signals.forEach(id => window.disconnect(id));
		this.watched.clear();
	}

	watch(window) {
		if (window.get_client_type() !== Meta.WindowClientType.WAYLAND || this.watched.has(window)) return;
		this.watched.set(window, [
			window.connect('notify::tag', () => this.told(window)),
			window.connect('shown', () => {
				const one = this.all.get(window);
				if (!one) return;
				one.asked = null;
				this.queueLayout();
				this.takeKeyboard(window);
			}),
			window.connect('unmanaging', () => {
				this.watched.get(window)?.forEach(id => window.disconnect(id));
				this.watched.delete(window);
				this.forget(window);
			}),
		]);
		// Its first size, before it has drawn anything. Before GNOME 51 it comes with 'shown', and one sees it change.
		if (GObject.signal_lookup('configure', Meta.Window)) {
			this.watched.get(window).push(window.connect('configure', (_, config) => {
				if (!config.get_is_initial() || !this.all.has(window)) return;
				this.first = {window, config};
				try { this.layout(); } finally { this.first = null; }
			}));
		}
		this.told(window);
	}

	told(window) {
		const where = read(window);
		const old = this.all.get(window);
		if (!where) return old && this.release(window);
		const index = global.backend.get_monitor_manager().get_monitor_for_connector(where.screen ?? '');
		const monitor = old && old.where.screen === where.screen ? old.monitor : index >= 0 ? index : global.display.get_current_monitor();
		this.all.set(window, {where, monitor, room: old?.room ?? null, asked: null});
		window.hide_from_window_list();
		window.stick();
		// A click gives the keyboard to everything but a dock. Neither is kept off the room that others keep free, nor is it in the overview.
		window.set_type(isAbove(where) && where.keyboard === 'never' ? Meta.WindowType.DOCK : Meta.WindowType.DESKTOP);
		this.queueLayout();
		if (old && old.where.keyboard !== where.keyboard) this.takeKeyboard(window);
	}

	takeKeyboard(window) {
		if (this.all.get(window)?.where.keyboard === 'all') window.focus(global.get_current_time());
	}

	restack() {
		for (const [window, {where, monitor}] of this.all) {
			// Mutter has no place for it in its stack before.
			if (!window.mapped) continue;
			const covered = where.level === 'above windows' && Main.layoutManager.monitors[monitor]?.inFullscreen;
			const above = isAbove(where) && !covered && (where.level === 'above all' || where.keyboard !== 'never');
			if (above && !window.is_above()) window.make_above();
			else if (!above && window.is_above()) window.unmake_above();
			if (where.level === 'behind windows') window.raise();
		}
		for (const [window, {where}] of this.all) if (where.level === 'behind all' && window.mapped) window.lower();
	}

	focusChanged() {
		const now = global.display.focus_window;
		// A popup or a dialog of a window has the keyboard as it does.
		const ours = window => {
			for (let w = now; w; w = w.get_transient_for()) if (w === window) return true;
			return false;
		};
		for (const [window, {where}] of this.all) {
			if (where.keyboard === 'all' && now && !ours(window)) return window.focus(global.get_current_time());
			if (where.keyboard === 'never' && now === window) {
				const back = this.before;
				if (back && back.get_workspace() && !back.minimized) back.focus(global.get_current_time());
				return;
			}
		}
		if (now) this.setBefore(now);
	}

	// Who gets the keyboard back from something that never has it.
	setBefore(window) {
		this.before?.disconnectObject?.(this);
		this.before = window;
		window.connectObject('unmanaging', () => { if (this.before === window) this.before = null; }, this);
	}

	queueLayout() {
		this.later ||= GLib.idle_add(GLib.PRIORITY_DEFAULT, () => {
			this.later = 0;
			this.restack();
			this.layout();
			return GLib.SOURCE_REMOVE;
		});
	}

	// What GNOME's panel and those of other extensions keep free.
	othersRooms(monitor) {
		const mine = new Set([...this.all.values()].map(one => one.room));
		const tracked = Main.layoutManager._trackedActors?.filter(one => one.affectsStruts).map(one => one.actor) ?? [Main.layoutManager.panelBox];
		const rooms = [];
		for (const actor of tracked) {
			if (mine.has(actor) || !actor.visible) continue;
			const [x, y] = actor.get_transformed_position(), [width, height] = actor.get_transformed_size();
			if (!(width > 0 && height > 0) || x >= monitor.x + monitor.width || x + width <= monitor.x || y >= monitor.y + monitor.height || y + height <= monitor.y) continue;
			const wide = width >= height;
			const edge = wide ? (y <= monitor.y ? 'top' : y + height >= monitor.y + monitor.height ? 'bottom' : null) : (x <= monitor.x ? 'left' : x + width >= monitor.x + monitor.width ? 'right' : null);
			if (edge) rooms.push({rect: {x, y, width, height}, edge});
		}
		return rooms;
	}

	layout() {
		const areas = new Map();
		const areaOf = index => {
			const monitor = Main.layoutManager.monitors[index];
			if (!areas.has(index)) {
				const area = {x: monitor.x, y: monitor.y, width: monitor.width, height: monitor.height};
				for (const {rect, edge} of this.othersRooms(monitor)) shrink(area, monitor, rect, edge);
				areas.set(index, area);
			}
			return areas.get(index);
		};
		const place = (window, one) => {
			const {where} = one;
			// The numbers of the screens change when one goes.
			const named = where.screen ? global.backend.get_monitor_manager().get_monitor_for_connector(where.screen) : -1;
			if (named >= 0) one.monitor = named;
			if (!Main.layoutManager.monitors[one.monitor]) one.monitor = Main.layoutManager.primaryIndex;
			const monitor = Main.layoutManager.monitors[one.monitor];
			if (!monitor) return;
			const area = areaOf(one.monitor), {edges, gaps} = where;
			const within = where.room.is === 'ignores' ? monitor : area;
			const along = (from, length, first, last, gapFirst, gapLast, wanted) => {
				if (first && last) return [from + gapFirst, Math.max(1, length - gapFirst - gapLast)];
				if (first) return [from + gapFirst, wanted];
				if (last) return [from + length - gapLast - wanted, wanted];
				return [from + Math.floor((length - wanted) / 2), wanted];
			};
			const [x, width] = along(within.x, within.width, edges.left, edges.right, gaps.left, gaps.right, where.width);
			const [y, height] = along(within.y, within.height, edges.top, edges.bottom, gaps.top, gaps.bottom, where.height);
			const asked = `${x} ${y} ${width} ${height}`, now = window.get_frame_rect();
			if (this.first?.window === window) {
				// Not set_rect: from here, its rectangle arrives with other numbers in it (gjs of GNOME 51).
				this.first.config.set_position(x, y);
				this.first.config.set_size(width, height);
			} else if (!window.mapped) one.asked = null;
			else if (one.asked !== asked || now.x !== x || now.y !== y) {
				one.asked = asked;
				window.move_resize_frame(false, x, y, width, height);
			}
			const edge = where.room.is === 'keeps free' ? keptEdge(where) : null;
			if (!edge) return this.dropRoom(one);
			const thick = (where.room.size ?? (edge === 'top' || edge === 'bottom' ? height : width)) + gaps[edge];
			const room = {x: monitor.x, y: monitor.y, width: monitor.width, height: monitor.height};
			if (edge === 'top') room.height = area.y + thick - monitor.y;
			else if (edge === 'left') room.width = area.x + thick - monitor.x;
			else if (edge === 'bottom') { room.y = area.y + area.height - thick; room.height = monitor.y + monitor.height - room.y; }
			else { room.x = area.x + area.width - thick; room.width = monitor.x + monitor.width - room.x; }
			this.keepRoom(one, room);
			shrink(area, monitor, room, edge);
		};
		for (const [window, one] of this.all) if (one.where.room.is === 'keeps free') place(window, one);
		for (const [window, one] of this.all) if (one.where.room.is !== 'keeps free') place(window, one);
	}

	keepRoom(one, {x, y, width, height}) {
		if (!one.room) {
			one.room = new Clutter.Actor({reactive: false});
			Main.layoutManager.addChrome(one.room, {affectsStruts: true});
		}
		if (one.room.x === x && one.room.y === y && one.room.width === width && one.room.height === height) return;
		one.room.set_position(x, y);
		one.room.set_size(width, height);
	}

	dropRoom(one) {
		if (!one.room) return;
		Main.layoutManager.removeChrome(one.room);
		one.room.destroy();
		one.room = null;
	}

	forget(window) {
		const one = this.all.get(window);
		if (!one) return;
		this.dropRoom(one);
		this.all.delete(window);
		this.queueLayout();
	}

	// An ordinary window again.
	release(window) {
		this.forget(window);
		if (window.is_above()) window.unmake_above();
		window.set_type(Meta.WindowType.NORMAL);
		window.unstick();
		window.show_in_window_list?.();
	}
}

export default class PinningExtension extends Extension {
	enable() {
		this.placing = new Placing();
		// Its name on the bus says that all of this is there.
		this.pinning = new Pinning();
	}

	disable() {
		this.pinning?.destroy();
		this.pinning = null;
		this.placing?.destroy();
		this.placing = null;
	}
}
