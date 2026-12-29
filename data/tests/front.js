// Stands in front of a program of ours as `tailscale serve PORT` does, with a certificate of its own, on this machine only.
// What it changes in a request is what Tailscale 1.106.7 and Go 1.27.4 do (ipn/ipnlocal/serve.go, net/http/httputil/reverseproxy.go):
// Host and Origin stay as the browser sent them, what others said about where it came from goes, and its own names are added.
// Pages come over HTTP/2 there, a WebSocket over HTTP/1.1, as Go offers none over HTTP/2.
//
//   const front = await stand(name, to); to(): the port to hand on to, asked for each request
//   front.port, front.pin: the SHA-256 of its public key in base64, by which Chromium can be told to trust it
//   front.seen: { version, method, path, headers (as handed on, names in small letters), status, cookies (those set over HTTP/2) } of each request
//   front.host: what is sent as Host instead of the browser's, if it's set
import crypto from "node:crypto";
import http from "node:http";
import http2 from "node:http2";
import net from "node:net";
import tls from "node:tls";

// DER, as X.690 has it.
const der = (tag, ...parts) => {
	const body = Buffer.concat(parts.map((part) => Buffer.from(part))), n = body.length;
	return Buffer.concat([Buffer.from([tag, ...n < 128 ? [n] : n < 256 ? [0x81, n] : [0x82, n >> 8, n & 255]]), body]);
};
const list = (...parts) => der(0x30, ...parts), id = (...bytes) => der(6, bytes);

/** A certificate for one name, signed by itself, for a day (RFC 5280). */
function certificate(name) {
	const { publicKey, privateKey } = crypto.generateKeyPairSync("ec", { namedCurve: "P-256" });
	const key = publicKey.export({ type: "spki", format: "der" });
	const ecdsa = list(id(0x2A, 0x86, 0x48, 0xCE, 0x3D, 4, 3, 2)), who = list(der(0x31, list(id(0x55, 4, 3), der(12, Buffer.from(name)))));
	const time = (hours) => der(0x17, Buffer.from(new Date(Date.now() + hours * 3600000).toISOString().replace(/[-:T]/g, "").slice(2, 14) + "Z"));
	const names = list(id(0x55, 0x1D, 0x11), der(4, list(der(0x82, Buffer.from(name)))));
	const signed = list(der(0xA0, der(2, [2])), der(2, [1]), ecdsa, who, list(time(-1), time(23)), who, key, der(0xA3, list(names)));
	const all = list(signed, ecdsa, der(3, [0], crypto.sign("sha256", signed, privateKey)));
	return { cert: `-----BEGIN CERTIFICATE-----\n${all.toString("base64").match(/.{1,64}/g).join("\n")}\n-----END CERTIFICATE-----\n`,
		key: privateKey.export({ type: "pkcs8", format: "pem" }), pin: crypto.createHash("sha256").update(key).digest("base64") };
}

// Only for one connection (RFC 9110, section 7.6.1).
const HOPS = ["connection", "proxy-connection", "keep-alive", "te", "trailer", "transfer-encoding", "upgrade", "proxy-authenticate", "proxy-authorization"];

const join = (one, other) => {
	one.pipe(other).pipe(one);
	for (const [a, b] of [[one, other], [other, one]]) { a.on("error", () => b.destroy()); a.on("close", () => b.destroy()); }
};

export async function stand(name, to) {
	const { cert, key, pin } = certificate(name), seen = [], front = { pin, seen, host: null };
	const handed_on = (request) => {
		const headers = {}, upgrade = request.headers.upgrade, host = request.headers[":authority"] ?? request.headers.host;
		for (const [one, value] of Object.entries(request.headers)) {
			if (!one.startsWith(":") && !HOPS.includes(one) && !/^(x-)?forwarded/.test(one) && !/^tailscale[-_]/.test(one)) headers[one] = value;
		}
		Object.assign(headers, { host: front.host ?? host, "x-forwarded-host": host, "x-forwarded-proto": "https", "x-forwarded-for": "100.101.102.103",
			"tailscale-user-login": "somebody@example.com", "tailscale-user-name": "=?utf-8?q?S=C3=B6mebody?=", "tailscale-user-profile-pic": "https://example.com/picture",
			"tailscale-headers-info": "https://tailscale.com/s/serve-headers" });
		if (upgrade) Object.assign(headers, { connection: "Upgrade", upgrade });
		// Go's own client asks for this if nobody did.
		else headers["accept-encoding"] ??= "gzip";
		const one = { version: request.httpVersion, method: request.method, path: request.url, headers, status: 0, cookies: [] };
		seen.push(one);
		return one;
	};
	const answer = (request, response) => {
		const one = handed_on(request);
		const further = http.request({ host: "127.0.0.1", port: to(), method: one.method, path: one.path, headers: one.headers, agent: false }, (got) => {
			one.status = got.statusCode;
			one.cookies = got.headers["set-cookie"] ?? [];
			const headers = Object.fromEntries(Object.entries(got.headers).filter(([header]) => !HOPS.includes(header)));
			response.writeHead(got.statusCode, headers);
			got.pipe(response);
		});
		further.on("error", () => { response.writeHead(502); response.end(); });
		request.pipe(further);
	};
	const pages = http2.createSecureServer({ cert, key }, answer);
	// One request for each connection, taken apart here: what Bun's own server writes after an upgrade never leaves it.
	const others = tls.createServer({ cert, key }, (socket) => {
		let said = Buffer.alloc(0);
		const hear = (bytes) => {
			said = Buffer.concat([said, bytes]);
			const end = said.indexOf("\r\n\r\n");
			if (end < 0) return;
			socket.off("data", hear);
			const [first, ...lines] = said.toString("latin1", 0, end).split("\r\n"), [method, url, version] = first.split(" ");
			const headers = Object.fromEntries(lines.map((line) => [line.slice(0, line.indexOf(":")).toLowerCase(), line.slice(line.indexOf(":") + 1).trim()]));
			const one = handed_on({ method, url, httpVersion: version.slice(5), headers }), further = net.connect(to(), "127.0.0.1");
			further.write(`${method} ${url} HTTP/1.1\r\n${Object.entries(one.headers).map(([header, value]) => `${header}: ${value}\r\n`).join("")}\r\n`);
			further.write(said.subarray(end + 4));
			further.once("data", (got) => { one.status = +got.toString("latin1", 9, 12); });
			join(socket, further);
		};
		socket.on("data", hear);
		socket.on("error", () => {});
	});
	const listen = (server) => new Promise((good, bad) => {
		server.once("error", bad);
		server.listen(0, "127.0.0.1", () => good(server.address().port));
	});
	const ports = [await listen(pages), await listen(others)];
	// Bun has no server for both. Which one a browser wants is in the first thing that it says: the list of protocols (RFC 7301).
	front.port = await listen(net.createServer((socket) => {
		let said = Buffer.alloc(0);
		const hear = (bytes) => {
			said = Buffer.concat([said, bytes]);
			if (said.length < 5 || said.length < 5 + said.readUInt16BE(3)) return;
			socket.off("data", hear);
			const further = net.connect(said.includes("\x02h2\x08http/1.1") ? ports[0] : ports[1], "127.0.0.1");
			further.write(said);
			join(socket, further);
		};
		socket.on("data", hear);
		socket.on("error", () => {});
	}));
	return front;
}
