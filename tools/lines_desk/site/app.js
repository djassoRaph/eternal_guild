// The lines desk. The game's picture with its talk window rebuilt on top of it: the words in the window can be typed
// over. Beside it, the whole conversation as a manuscript, with everybody's corrections under the lines.
"use strict";

const app = document.getElementById("app");
const sayBox = document.getElementById("say");

/** h("button.quiet", {onclick}, "Leave"): an element. Text is always set as text, never as HTML. */
function h(tag, props, ...kids) {
	const [name, ...classes] = tag.split(".");
	const el = document.createElement(name || "div");
	if (classes.length) el.className = classes.join(" ");
	for (const [k, v] of Object.entries(props || {})) {
		if (v === null || v === undefined || v === false) continue;
		if (k.startsWith("on")) el.addEventListener(k.slice(2), v);
		else if (k === "css") for (const [p, x] of Object.entries(v)) el.style.setProperty(p, x);
		else if (k in el && k !== "list") el[k] = v;
		else el.setAttribute(k, v === true ? "" : v);
	}
	el.append(...kids.flat(Infinity).filter((x) => x !== null && x !== undefined && x !== false && x !== ""));
	return el;
}

/** A picture of the game. The same element is used again at every redraw, so nothing blinks. */
const pictures = new Map();
function image(place, name, cls = "") {
	const key = `${place}/${name}`;
	if (!pictures.has(key)) pictures.set(key, h("img" + cls, { src: `api.php?do=img&name=${name}`, alt: "" }));
	return pictures.get(key);
}

async function call(what, body) {
	let res;
	try {
		res = await fetch(`api.php?do=${what}`, body
			? { method: "POST", headers: { "Content-Type": "application/json", "X-Lines-Desk": "1" }, body: JSON.stringify(body) }
			: {});
	} catch {
		throw Object.assign(new Error("No connection. Your text is still here: try again in a moment."), { code: 0 });
	}
	const data = await res.json().catch(() => ({ error: "The server answered something strange. Try again in a minute." }));
	if (!res.ok) throw Object.assign(new Error(data.error || "That didn't work."), { code: res.status });
	return data;
}

let sayTimer;
function say(text, bad = false) {
	sayBox.textContent = text;
	sayBox.className = bad ? "on bad" : "on";
	clearTimeout(sayTimer);
	sayTimer = setTimeout(() => { sayBox.className = ""; }, bad ? 7000 : 3500);
}

// ── What we know ─────────────────────────────────────────────────────────────

let me = null;
let content = null;
let marks = { suggestions: [], notes: [] };
let drafts = {};            // line id -> {text, note}: what this person is typing; kept in this browser until sent
const at = { person: null, talk: null, row: null, inbox: false };
const rowsOf = new Map();   // talk id -> its rows in order, each with its part
const where = new Map();    // line id -> {person, talk, row}

try { drafts = JSON.parse(localStorage.getItem("lines-desk-drafts") || "{}") || {}; } catch { drafts = {}; }
function keepDrafts() {
	try { localStorage.setItem("lines-desk-drafts", JSON.stringify(drafts)); } catch { /* a private window: they live as long as the page */ }
}

function index() {
	for (const person of content.people) {
		for (const talk of person.talks) {
			const rows = talk.parts.flatMap((part, p) => part.rows.map((row) => Object.assign(row, { part: p })));
			rowsOf.set(talk.id, rows);
			rows.forEach((row) => where.set(row.id, { person, talk, row }));
		}
	}
}

const draftText = (row) => (drafts[row.id] ? drafts[row.id].text : row.text);
const changed = (row) => draftText(row).trim() !== row.text;
const marksFor = (id) => marks.suggestions.filter((s) => s.line === id);
/** {the place} -> Hollow Ford, for the picture. */
const filled = (text) => text.replace(/\{([^}]*)\}/g, (all, k) => content.slots[k] ?? all);
const slotsIn = (text) => [...text.matchAll(/\{([^}]*)\}/g)].map((m) => m[1]).filter((k) => k in content.slots);

/** The line and its replies, as the window shows them together. */
function moment(row) {
	const rows = rowsOf.get(at.talk.id);
	const i = rows.indexOf(row);
	let first = -1;   // the first reply of the group
	let line = row;
	if (row.kind === "reply") {
		first = i;
		for (let k = i - 1; k >= 0 && rows[k].part === row.part && rows[k].depth >= row.depth; k--) {
			if (rows[k].depth > row.depth) continue;
			if (rows[k].kind === "reply") { first = k; continue; }
			line = rows[k];
			break;
		}
	} else {
		// Lines that stand in for each other ("by day", "in the evening") share the replies after the last of them.
		let k = i + 1;
		while (k < rows.length && rows[k].part === row.part && rows[k].kind === "line" && rows[k].depth === row.depth
			&& row.when && rows[k].when && rows[k].when !== row.when) k++;
		if (k < rows.length && rows[k].part === row.part && rows[k].kind === "reply" && rows[k].depth === row.depth) first = k;
	}
	const replies = [];
	for (let k = first; k >= 0 && k < rows.length && rows[k].part === row.part && rows[k].depth >= row.depth; k++) {
		if (rows[k].depth > row.depth) continue;
		if (rows[k].kind !== "reply") break;
		replies.push(rows[k]);
	}
	return { line, replies };
}

// ── The door ─────────────────────────────────────────────────────────────────

function door(error = "", name = "") {
	// An invitation link carries the word after the #, which never reaches the server's logs.
	const given = door.word ?? (new URLSearchParams(location.hash.slice(1)).get("word") || "");
	door.word = given;
	if (location.hash) history.replaceState(null, "", location.pathname);
	const nameField = h("input", { name: "name", maxLength: 40, autocomplete: "given-name", value: name, required: true, placeholder: "Your name", "aria-label": "Your name" });
	const wordField = given ? null : h("input", { name: "word", type: "password", autocomplete: "off", required: true, placeholder: "The word at the door", "aria-label": "The word at the door" });
	const form = h("form.column", {
		onsubmit: async (e) => {
			e.preventDefault();
			try {
				me = await call("join", { name: nameField.value, word: given || wordField.value });
				await enter();
			} catch (err) {
				if (err.code === 403) door.word = "";
				door(err.message, nameField.value);
			}
		},
	},
	h("p.who", {}, "The Bartender"),
	h("p.said", {}, error || (given ? "Evening. What do I call you?" : "Evening. Your name, and the word at the door?")),
	nameField, wordField, h("button.go", {}, "Come in"));
	app.replaceChildren(h("main.door", {},
		h("div.stage", {}, h("img.scene", { src: "gate.webp", alt: "" }),
			h("div.box", {}, h("div.frame", {}, h("img", { src: "gate_face.webp", alt: "" })), form)),
		h("div.welcome", {}, h("h1", {}, "Eternal Guild"),
			h("p", {}, "The people in this tavern need better lines. Read what they say in the game, and write how you'd say it."))));
	(nameField.value ? wordField || nameField : nameField).focus();
}

async function enter() {
	[content, marks] = await Promise.all([call("content"), call("marks")]);
	index();
	const start = content.people[0];
	go(start, start.talks[0], rowsOf.get(start.talks[0].id)[0]);
}

// ── Moving about ─────────────────────────────────────────────────────────────

function go(person, talk, row, focus = false) {
	Object.assign(at, { person, talk, row, inbox: false });
	draw();
	if (focus) {
		const field = document.querySelector(".box textarea");
		if (field) { field.focus({ preventScroll: true }); field.setSelectionRange(field.value.length, field.value.length); }
		if (matchMedia("(max-width: 900px)").matches) document.querySelector(".stage").scrollIntoView({ block: "start", behavior: "smooth" });
	}
}
const goTalk = (person, talk) => go(person, talk, rowsOf.get(talk.id)[0]);

function next() {
	const rows = rowsOf.get(at.talk.id);
	const i = rows.indexOf(at.row);
	if (i + 1 < rows.length) return go(at.person, at.talk, rows[i + 1], true);
	const talks = at.person.talks;
	const t = talks.indexOf(at.talk);
	if (t + 1 < talks.length) return goTalk(at.person, talks[t + 1]);
	const people = content.people;
	const p = people[(people.indexOf(at.person) + 1) % people.length];
	goTalk(p, p.talks[0]);
}

async function write(what, body, done) {
	try {
		marks = await call(what, body);
		if (done) say(done);
		draw();
		return true;
	} catch (err) {
		if (err.code === 401) { me = null; door("I've lost your name. Tell me again?"); return false; }
		say(err.message, true);
		return false;
	}
}

async function send() {
	const row = at.row;
	const draft = drafts[row.id];
	if (!draft || !changed(row)) return;
	if (send.busy) return;
	send.busy = true;
	const kept = { ...draft };
	delete drafts[row.id];
	if (await write("suggest", { line: row.id, text: kept.text, note: kept.note || "" }, "Sent. It's under the line now.")) keepDrafts();
	else { drafts[row.id] = kept; if (me) draw(); }
	send.busy = false;
}

// ── The picture ──────────────────────────────────────────────────────────────

/** A field that looks like the game's own text and grows with it. */
function field(row) {
	const el = h("textarea.said", {
		value: draftText(row), rows: 1, maxLength: 400, spellcheck: true, lang: "en",
		"aria-label": row.kind === "reply" ? "Rewrite this answer" : "Rewrite this line",
		oninput: () => {
			const text = el.value.replace(/\n/g, " ");
			if (text !== el.value) el.value = text;
			drafts[row.id] = { ...(drafts[row.id] || {}), text };
			if (!changed(row) && !drafts[row.id].note) delete drafts[row.id];
			keepDrafts();
			grow(el);
			strip();
		},
		onkeydown: (e) => {
			if (e.key !== "Enter" || e.isComposing) return;
			e.preventDefault();
			if (changed(row)) send(); else next();
		},
	});
	if (row.see) el.classList.add("see");
	return el;
}
function grow(el) { el.style.height = "0"; el.style.height = el.scrollHeight + "px"; }

function picture() {
	const { person, talk, row } = at;
	const { line, replies } = moment(row);
	const name = talk.shown_as || person.name;
	const said = line === row ? field(row)
		: h("button.said" + (line.see ? ".see" : ""), { onclick: () => go(person, talk, line, true), title: "Rewrite this line" }, filled(draftText(line)));
	return h("div.stage", {},
		image("stage", "scene_" + talk.scene, ".scene"),
		h("div.box", {},
			h("div.frame", {}, person.face ? image("stage", "face_" + person.id)
				: h("span.plate", { css: { background: person.colour } }, person.initials)),
			h("div.column", {},
				h("p.who", {}, name), said,
				replies.length ? h("div.replies", {}, replies.map((r) => (r === row ? h("div.reply.on", {}, field(r))
					: h("button.reply", { onclick: () => go(person, talk, r, true) }, filled(draftText(r)))))) : null),
			h("button.next", { onclick: next, "aria-label": "Next line", title: "Next line" })));
}

/** Under the picture: what changed, why, and what others wrote for this line. */
function strip() {
	const el = document.querySelector(".strip");
	const { row } = at;
	const list = marksFor(row.id);
	const draft = drafts[row.id];
	const parts = [];
	if (changed(row)) {
		const text = draftText(row).trim();
		const lost = slotsIn(row.text).filter((k) => !slotsIn(text).includes(k));
		const same = list.some((s) => s.status !== "no" && s.text === text);
		let warn = "";
		if (lost.length) warn = `The game writes ${lost.map((k) => `{${k}}`).join(" and ")} in for you. Keep it in your line, or say below why it should go.`;
		else if (text.length > content.limit) warn = `${text.length} characters. Past ${content.limit}, a line gets long for the game's window.`;
		const why = el.querySelector("input.why") || h("input.why", {
			maxLength: 500, placeholder: "Why? You can leave this empty.", "aria-label": "Why this is better",
			oninput: (e) => { drafts[at.row.id] = { ...drafts[at.row.id], note: e.target.value }; keepDrafts(); },
			onkeydown: (e) => { if (e.key === "Enter" && !e.isComposing) send(); },
		});
		if (document.activeElement !== why) why.value = draft?.note || "";
		parts.push(h("p.was", {}, "Now in the game: ", h("del", {}, row.text)), warn && h("p.warn", {}, warn), why,
			h("div.do", {}, h("button.go", { onclick: send, disabled: !text || same }, same ? "Already suggested" : "Send my version"),
				h("button.quiet", { onclick: () => { delete drafts[row.id]; keepDrafts(); draw(); } }, "Put the line back")));
	} else {
		const slots = slotsIn(row.text);
		parts.push(h("p.hint", {}, row.kind === "reply" ? "This is an answer the player can pick. Type over it in the window." : "Click the words in the window and type how you'd say it."),
			slots.length ? h("p.hint", {}, `The game fills in ${slots.map((k) => `{${k}}`).join(" and ")}, for example “${content.slots[slots[0]]}”.`) : null);
	}
	if (list.length) parts.push(h("ul.ideas", {}, list.map((s) => idea(s, true))));
	el.replaceChildren(...parts.filter(Boolean));
}

/** One suggestion, with what this person may do with it. */
function idea(s, full) {
	const owner = me.role === "owner";
	const acts = [];
	if (full) {
		const there = where.get(s.line);
		if (there && s.text !== draftText(there.row)) acts.push(h("button.link", { onclick: () => { drafts[s.line] = { text: s.text }; go(there.person, there.talk, there.row, true); } }, "See it in the window"));
		if (owner && s.status !== "chosen") acts.push(h("button.link.yes", { onclick: () => write("decide", { id: s.id, status: "chosen" }, "Chosen for the game.") }, "Choose it"));
		if (owner && s.status === "open") acts.push(h("button.link", { onclick: () => write("decide", { id: s.id, status: "no" }, "Set aside.") }, "Not this one"));
		if (owner && s.status !== "open") acts.push(h("button.link", { onclick: () => write("decide", { id: s.id, status: "open" }, "Open again.") }, "Think again"));
		if (s.mine && s.status !== "chosen") acts.push(h("button.link", { onclick: () => write("remove", { what: "suggestion", id: s.id }, "Taken back.") }, "Take it back"));
	}
	return h("li.idea." + s.status, {}, h("ins", {}, s.text), h("span.by", {}, s.mine ? "you" : s.by, s.status === "chosen" ? ", chosen for the game" : s.status === "no" ? ", set aside" : ""),
		full && s.note ? h("p.reason", {}, s.note) : null, acts.length ? h("span.acts", {}, acts) : null);
}

// ── The manuscript ───────────────────────────────────────────────────────────

function script() {
	const { person, talk } = at;
	return h("section.sheet", {}, h("h2", {}, person.name), h("p.about", {}, person.about),
		person.talks.map((t) => {
			const open = t === talk;
			const n = marks.suggestions.filter((s) => s.talk === t.id).length;
			return h("div.talk" + (open ? ".open" : ""), {},
				h("h3", {}, h("button", { onclick: () => goTalk(person, t), "aria-expanded": String(open) }, t.name, n ? h("span.count", { title: `${n} suggested` }, String(n)) : null)),
				open ? [h("p.when", {}, t.when), t.parts.map((part) => [part.label ? h("h4", {}, part.label) : null, lines(part)]), whole(t)] : null);
		}));
}

function lines(part) {
	let when = "";
	return h("ol", {}, part.rows.map((row) => {
		const cue = row.when && row.when !== when ? h("span.cue", {}, row.when) : null;
		when = row.when;
		const shown = draftText(row);
		return h(`li.row.${row.kind}${row.see ? ".see" : ""}${row === at.row ? ".on" : ""}`, { css: { "--in": row.depth } }, cue,
			h("button", { onclick: () => go(at.person, at.talk, row, true), "aria-current": row === at.row ? "true" : null }, changed(row) ? h("ins.draft", {}, shown) : row.text),
			marksFor(row.id).length ? h("ul", {}, marksFor(row.id).map((s) => idea(s, false))) : null);
	}));
}

/** What people think of a whole scene. */
function whole(talk) {
	const notes = marks.notes.filter((n) => n.talk === talk.id);
	const area = h("textarea", { rows: 2, maxLength: 1500, placeholder: "Something about the whole scene?", "aria-label": "A note about the whole scene" });
	return h("div.whole", {},
		notes.map((n) => h("blockquote", {}, h("p", {}, n.text), h("span.by", {}, n.mine ? "you" : n.by),
			n.mine || me.role === "owner" ? h("button.link", { onclick: () => write("remove", { what: "note", id: n.id }, "Taken back.") }, "Take it back") : null)),
		area, h("button.go", { onclick: async () => { const text = area.value; if (text.trim() && !(await write("note", { talk: talk.id, text }, "Note added."))) area.value = text; } }, "Add my note"));
}

/** Raphael's pile: everything nobody has answered yet, and the rest after it. */
function inbox() {
	const piles = [["open", "Waiting for you"], ["chosen", "Chosen for the game"], ["no", "Set aside"]];
	return h("section.sheet.inbox", {}, h("h2", {}, "Suggestions"),
		marks.suggestions.length ? null : h("p.about", {}, "Nobody has written anything yet. Send somebody the invitation link."),
		marks.suggestions.some((s) => s.status === "chosen") ? h("a.go", { href: "api.php?do=chosen", download: "" }, "Download the chosen lines") : null,
		piles.map(([status, title]) => {
			const list = marks.suggestions.filter((s) => s.status === status);
			return list.length ? h("div.pile", {}, h("h3", {}, title, h("span.count", {}, String(list.length))), list.map((s) => {
				const there = where.get(s.line);
				return h("div.case", {}, h("p.from", {}, there ? `${there.person.name}: ${there.talk.name}` : "This line has changed in the game since"),
					h("del", {}, s.original), h("ul.ideas", {}, idea(s, true)));
			})) : null;
		}));
}

// ── The page ─────────────────────────────────────────────────────────────────

function draw() {
	const sheet = document.querySelector(".sheet");
	const same = sheet && draw.talk === at.talk && draw.inbox === at.inbox;
	const scroll = same ? sheet.scrollTop : 0;
	const castScroll = document.querySelector(".cast")?.scrollLeft || 0;
	const waiting = marks.suggestions.filter((s) => s.status === "open").length;
	app.replaceChildren(
		h("header", {}, h("h1", {}, "Eternal Guild"),
			me.role === "owner" ? h("button.quiet", { onclick: () => { at.inbox = !at.inbox; draw(); } }, at.inbox ? "Back to the script" : "Suggestions", !at.inbox && waiting ? h("span.count", {}, String(waiting)) : null) : null,
			h("span.me", {}, me.name),
			h("button.quiet", { onclick: async () => { await call("leave", {}).catch(() => {}); me = null; door.word = undefined; door(); } }, "Leave")),
		h("div.desk", {},
			h("nav.cast", { "aria-label": "Who's talking" }, content.people.map((p) => {
				const n = marks.suggestions.filter((s) => p.talks.some((t) => t.id === s.talk)).length;
				return h("button" + (p === at.person ? ".on" : ""), { onclick: () => goTalk(p, p.talks[0]), "aria-current": p === at.person ? "true" : null },
					p.face ? image("cast", "face_" + p.id) : h("span.plate", { css: { background: p.colour } }, p.initials),
					h("span", {}, p.name), n ? h("span.count", { title: `${n} suggested` }, String(n)) : null);
			})),
			h("main", {}, picture(), h("div.strip", {})),
			at.inbox ? inbox() : script()));
	strip();
	document.querySelectorAll(".box textarea").forEach(grow);
	document.querySelector(".cast").scrollLeft = castScroll;
	const now = document.querySelector(".sheet");
	now.scrollTop = scroll;
	draw.talk = at.talk;
	draw.inbox = at.inbox;
	const on = now.querySelector(".row.on");
	if (on && now.scrollHeight > now.clientHeight) {
		const a = on.getBoundingClientRect(), b = now.getBoundingClientRect();
		if (a.top < b.top + 8 || a.bottom > b.bottom - 8) now.scrollTop += a.top - b.top - b.height / 3;
	}
}

addEventListener("resize", () => document.querySelectorAll(".box textarea").forEach(grow));
document.fonts?.ready.then(() => document.querySelectorAll(".box textarea").forEach(grow));
// What others wrote meanwhile, when this person comes back to the page and isn't in the middle of typing.
document.addEventListener("visibilitychange", async () => {
	if (document.hidden || !me || !content || /^(TEXTAREA|INPUT)$/.test(document.activeElement?.tagName)) return;
	marks = await call("marks").catch(() => marks);
	if (me) draw();
});

(async () => {
	try { me = await call("me"); await enter(); } catch (err) { door(err.code === 401 ? "" : err.message); }
})();
