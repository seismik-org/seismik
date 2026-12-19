import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { addBusinessDays, bogotaDate, businessDaysUntil } from "./festivos.mjs";
import * as mail from "./pqrs-mail.mjs";
import {
  CAPACITY, DATA_REQUESTS, RADICADO_RE, SERVICES, STATES, TYPES, attachments, clean, fileResponse,
  issueKey, json, labelsFor, readJSON, trackingUrl, validate,
} from "./pqrs.mjs";
import * as store from "./pqrs-store.mjs";

export const ADMIN_HOST = "admin.seismik.org";
const API = process.env.PQRS_ADMIN_API || "https://internal.api.seismik.org";
const ADMIN_COOKIE = "__Host-Seismik-Admin";
const UPLOAD_BODY = 29 * 1024 * 1024;
const ADMIN_FILE_MAX = 10 * 1024 * 1024;
const ADMIN_FILES_MAX = 5;
const ADMIN_TOTAL_MAX = 20 * 1024 * 1024;
const EXTENSION = { consulta_datos: 5, reclamo_datos: 8 };

const ROOT = new URL("../pqrs/admin/", import.meta.url);
const STATIC = {
  "/pqrs/": ["index.html", "text/html; charset=utf-8"],
  "/pqrs/admin.js": ["admin.js", "text/javascript; charset=utf-8"],
  "/pqrs/admin.css": ["admin.css", "text/css; charset=utf-8"],
};
const CONTENT = Object.fromEntries(Object.entries(STATIC).map(([path, [name, type]]) => {
  const body = readFileSync(fileURLToPath(new URL(name, ROOT)));
  return [path, { body, type, etag: `"${createHash("sha256").update(body).digest("hex").slice(0, 32)}"` }];
}));
const PAGE_HEADERS = {
  "Strict-Transport-Security": "max-age=31536000; includeSubDomains; preload",
  "X-Content-Type-Options": "nosniff", "X-Frame-Options": "DENY", "Referrer-Policy": "no-referrer",
  "Cross-Origin-Opener-Policy": "same-origin", "X-Robots-Tag": "noindex, nofollow",
  "Permissions-Policy": "camera=(), microphone=(), geolocation=(), payment=(), usb=()",
  "Content-Security-Policy": "default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data: blob: https://seismik.org; connect-src 'self'; object-src 'none'; base-uri 'none'; form-action 'self'; frame-ancestors 'none'",
};

export function isAdminPqrs(hostname, pathname) {
  return hostname === ADMIN_HOST && (pathname === "/pqrs" || pathname.startsWith("/pqrs/") || pathname.startsWith("/v1/pqrs/"));
}

const cookieValue = (header, name) => {
  for (const part of (header || "").split(";")) {
    const [k, ...v] = part.trim().split("=");
    if (k === name) return v.join("=");
  }
  return "";
};

async function whoami(request, env) {
  const session = cookieValue(request.headers.get("cookie"), ADMIN_COOKIE);
  if (!session) return { status: 401 };
  const res = await (env?.originFetch ?? fetch)(`${API}/v1/admin/me`, {
    signal: AbortSignal.timeout(10000),
    headers: {
      Cookie: `${ADMIN_COOKIE}=${session}`, "X-Seismik-Origin-Auth": env?.EDGE_ORIGIN_SECRET || "",
      "X-Seismik-Admin-Host": ADMIN_HOST, ...(request.headers.get("CF-Connecting-IP") ? { "CF-Connecting-IP": request.headers.get("CF-Connecting-IP") } : {}),
      "User-Agent": request.headers.get("user-agent") || "",
    },
  });
  if (!res.ok) return { status: res.status };
  const me = await res.json();
  return { email: String(me.email || ""), readonly: Boolean(me.readonly) };
}

const today = () => bogotaDate();
const semaforo = c => {
  if (["respondida", "cerrada"].includes(c.estado)) return { dias: null, nivel: "listo" };
  const dias = businessDaysUntil(today(), c.vence);
  return { dias, nivel: dias < 0 ? "vencido" : dias <= 2 ? "urgente" : dias <= 5 ? "pronto" : "bien" };
};

const summary = c => ({
  radicado: c.radicado, tipo: c.tipo, tipo_texto: TYPES[c.tipo]?.label || c.tipo, servicio: c.servicio,
  servicio_texto: SERVICES[c.servicio] || c.servicio, asunto: c.asunto, nombre: c.nombre, correo: c.correo,
  estado: c.estado, estado_texto: STATES[c.estado] || c.estado, fecha: c.fecha, vence: c.vence,
  creada: c.creada, actualizada: c.actualizada, pendiente_revision: Boolean(c.pendiente_revision),
  canal: c.canal || "web", ...semaforo(c),
});

function detail(c, messages) {
  const { clave_hash, claves, ...rest } = c;
  return {
    ...rest, ...summary(c), derecho_texto: c.derecho ? DATA_REQUESTS[c.derecho] : "", calidad_texto: CAPACITY[c.calidad] || c.calidad,
    plazo_dias: TYPES[c.tipo]?.days, ley: TYPES[c.tipo]?.law,
    prorroga_maxima: addBusinessDays(c.vence_inicial || c.vence, EXTENSION[c.tipo] ?? TYPES[c.tipo]?.days ?? 15),
    tiene_enlace: Boolean(clave_hash || claves?.length), mensajes: messages,
  };
}

const KINDS = {
  respuesta: { estado: "respondida", email: "respuesta", detalle: "Respondimos la solicitud" },
  solicitud_info: { estado: "requiere_informacion", email: "solicitud_info", detalle: "Pedimos más información" },
  prorroga: { estado: "en_tramite", email: "prorroga", detalle: "Ampliamos el plazo de respuesta" },
  mensaje: { estado: null, email: "mensaje", detalle: "Te enviamos un mensaje" },
  cierre: { estado: "cerrada", email: "cierre", detalle: "Cerramos la solicitud" },
  nota_interna: { estado: null, email: null, detalle: "Nota interna" },
};

async function postMessage(request, radicado, admin) {
  let data;
  try { data = await readJSON(request, UPLOAD_BODY); } catch (e) { return json({ ok: false, error: e.status === 413 ? "grande" : "formato" }, e.status || 400); }
  const kind = clean(data.tipo, 20);
  if (!Object.hasOwn(KINDS, kind)) return json({ ok: false, error: "tipo" }, 400);
  const texto = clean(data.texto, 20000, true);
  if (texto.length < 2) return json({ ok: false, error: "texto" }, 400);
  const files = attachments(data.adjuntos, ADMIN_FILES_MAX, ADMIN_FILE_MAX);
  if (!files || files.reduce((n, f) => n + f.tamano, 0) > ADMIN_TOTAL_MAX) return json({ ok: false, error: "adjuntos" }, 400);
  const c = await store.getCase(radicado);
  if (!c) return json({ ok: false, error: "no-encontrado" }, 404);

  const now = new Date().toISOString();
  const spec = KINDS[kind];
  const estadoPedido = clean(data.estado, 30);
  let estado = Object.hasOwn(STATES, estadoPedido) ? estadoPedido : spec.estado;
  if (!estado) estado = c.estado === "radicada" && kind !== "nota_interna" ? "en_tramite" : c.estado;
  const patch = { estado, actualizada: now };
  if (kind !== "nota_interna") patch.pendiente_revision = false;
  if (kind === "prorroga") {
    const vence = clean(data.vence, 10);
    const max = addBusinessDays(c.vence_inicial || c.vence, EXTENSION[c.tipo] ?? TYPES[c.tipo]?.days ?? 15);
    if (!/^\d{4}-\d{2}-\d{2}$/.test(vence) || vence <= c.vence || vence > max) return json({ ok: false, error: "fecha", maximo: max }, 400);
    if (c.vence < today()) return json({ ok: false, error: "vencido" }, 409);
    patch.vence = vence;
  }
  const nota = clean(data.nota_publica, 300);
  if (data.nota_publica !== undefined) patch.nota_publica = nota;

  const saved = await store.storeAttachments(radicado, files);
  const visible = kind !== "nota_interna";
  const mid = await store.addMessage(radicado, { tipo: kind, autor: visible ? "seismik" : "interno", autor_email: admin.email, texto, adjuntos: saved, fecha: now, visible, estado });
  await store.updateCase(radicado, patch, { estado, fecha: now, detalle: `${spec.detalle} (${admin.email})`, detalle_publico: visible ? spec.detalle : null, interno: !visible });

  let enviado = null;
  if (spec.email && data.notificar !== false) {
    try {
      const key = await issueKey(radicado, c);
      const message = mail.mensajeCiudadano({ ...c, ...patch }, spec.email, texto, trackingUrl(radicado, key),
        { estado: STATES[estado], vence: patch.vence, adjuntos: saved.length });
      enviado = await store.sendMail({
        to: [c.correo], reply_to: store.replyTo(), ...message,
        attachments: files.map((f, i) => ({ filename: saved[i].nombre, content: f.bytes.toString("base64") })),
        tags: [{ name: "pqrs", value: kind }],
      });
      await store.updateCase(radicado, { actualizada: new Date().toISOString() }, { estado, fecha: new Date().toISOString(), detalle: `Correo enviado a ${c.correo} desde pqrs@seismik.org`, interno: true });
    } catch (e) {
      console.error("PQRS correo", e.message);
      return json({ ok: false, error: "correo", guardado: mid }, 502);
    }
  }
  return json({ ok: true, id: mid, estado, enviado: Boolean(enviado) });
}

async function postState(request, radicado, admin) {
  let data;
  try { data = await readJSON(request); } catch (e) { return json({ ok: false, error: "formato" }, e.status || 400); }
  const estado = clean(data.estado, 30);
  if (!Object.hasOwn(STATES, estado)) return json({ ok: false, error: "estado" }, 400);
  const c = await store.getCase(radicado);
  if (!c) return json({ ok: false, error: "no-encontrado" }, 404);
  const now = new Date().toISOString();
  const patch = { estado, actualizada: now, pendiente_revision: false };
  if (data.nota_publica !== undefined) patch.nota_publica = clean(data.nota_publica, 300);
  await store.updateCase(radicado, patch, { estado, fecha: now, detalle: `Estado: ${STATES[estado]} (${admin.email})`, detalle_publico: `Estado: ${STATES[estado]}` });
  return json({ ok: true });
}

async function newLink(radicado, admin) {
  const c = await store.getCase(radicado);
  if (!c) return json({ ok: false, error: "no-encontrado" }, 404);
  const key = await issueKey(radicado, c, true);
  await store.updateCase(radicado, { actualizada: new Date().toISOString() }, { estado: c.estado, fecha: new Date().toISOString(), detalle: `Enlace de seguimiento reenviado (${admin.email})`, interno: true });
  await store.sendMail({ to: [c.correo], reply_to: store.replyTo(), ...mail.enlaceCiudadano(c, trackingUrl(radicado, key)), tags: [{ name: "pqrs", value: "enlace" }] });
  return json({ ok: true });
}

async function manual(request, admin) {
  let data;
  try { data = await readJSON(request, UPLOAD_BODY); } catch (e) { return json({ ok: false, error: "formato" }, e.status || 400); }
  const r = validate(data);
  const canal = ["correo", "whatsapp", "instagram", "telefono", "presencial", "otro"].includes(data.canal) ? data.canal : "otro";
  if (!r) return json({ ok: false, error: "campos" }, 400);
  const fechaRecibida = /^\d{4}-\d{2}-\d{2}$/.test(data.recibida || "") && data.recibida <= today() ? data.recibida : today();
  const files = attachments(data.adjuntos, ADMIN_FILES_MAX, ADMIN_FILE_MAX);
  if (!files) return json({ ok: false, error: "adjuntos" }, 400);
  const now = new Date().toISOString();
  const key = store.newKey();
  Object.assign(r, { creada: now, actualizada: now, fecha: fechaRecibida, estado: "radicada", canal, claves: [store.hash(key)], pais: "", nota_publica: "",
    autorizacion: { aceptada: false, fecha: now, politica: "Radicada por el equipo a partir de un canal distinto de la web" }, radicado_por: admin.email });
  r.vence = addBusinessDays(r.fecha, TYPES[r.tipo].days);
  r.vence_inicial = r.vence;
  const { randomInt } = await import("node:crypto");
  const A = "0123456789ABCDEFGHJKMNPQRSTVWXYZ";
  for (let i = 0; i < 3; i++) {
    r.radicado = `PQRS-${r.fecha.replaceAll("-", "")}-${Array.from({ length: 6 }, () => A[randomInt(A.length)]).join("")}`;
    try {
      await store.createCase(r.radicado, { ...r, historial: [{ estado: "radicada", fecha: now, detalle: `Radicada por ${admin.email} (canal: ${canal})`, detalle_publico: "Solicitud radicada por nuestro equipo" }] });
      break;
    } catch (e) { if (e.status !== 409 || i === 2) throw e; }
  }
  const saved = await store.storeAttachments(r.radicado, files);
  await store.addMessage(r.radicado, { tipo: "radicacion", autor: "ciudadano", texto: r.descripcion, adjuntos: saved, fecha: now, visible: true });
  if (data.notificar !== false) {
    try { await store.sendMail({ to: [r.correo], reply_to: store.replyTo(), ...mail.radicadaCiudadano(r, trackingUrl(r.radicado, key), labelsFor(r)), tags: [{ name: "pqrs", value: "radicada" }] }); }
    catch (e) { console.error("PQRS correo", e.message); }
  }
  return json({ ok: true, radicado: r.radicado, vence: r.vence });
}

function serveStatic(request, pathname) {
  const path = pathname === "/pqrs" ? "/pqrs/" : pathname;
  if (pathname === "/pqrs") return new Response(null, { status: 308, headers: { Location: "/pqrs/" } });
  const file = CONTENT[path];
  if (!file) return new Response("No encontrado", { status: 404, headers: { ...PAGE_HEADERS, "Content-Type": "text/plain; charset=utf-8" } });
  const h = new Headers({ ...PAGE_HEADERS, "Content-Type": file.type, ETag: file.etag, "Cache-Control": "no-cache" });
  if ((request.headers.get("If-None-Match") || "") === file.etag) return new Response(null, { status: 304, headers: h });
  return new Response(request.method === "HEAD" ? null : file.body, { headers: h });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const { pathname } = url;
    if (!pathname.startsWith("/v1/pqrs/")) {
      if (!["GET", "HEAD"].includes(request.method)) return new Response(null, { status: 405 });
      return serveStatic(request, pathname);
    }
    const write = !["GET", "HEAD"].includes(request.method);
    if (write && (request.headers.get("origin") !== `https://${ADMIN_HOST}` || request.headers.get("x-seismik-admin") !== "1")) {
      return json({ ok: false, error: "origen" }, 403);
    }
    let admin;
    try { admin = await whoami(request, env); } catch (e) { console.error("PQRS admin auth", e.message); return json({ ok: false, error: "auth" }, 502); }
    if (!admin.email) return json({ ok: false, error: admin.status === 428 ? "mfa" : "sesion" }, admin.status === 403 ? 403 : 401);
    if (write && admin.readonly) return json({ ok: false, error: "solo-lectura" }, 403);

    try {
      if (pathname === "/v1/pqrs/me") return json({ ok: true, ...admin, tipos: TYPES, servicios: SERVICES, estados: STATES, derechos: DATA_REQUESTS });
      if (pathname === "/v1/pqrs/casos" && !write) return json({ ok: true, hoy: today(), casos: (await store.listCases()).map(summary) });
      if (pathname === "/v1/pqrs/manual" && write) return manual(request, admin);
      const m = /^\/v1\/pqrs\/casos\/([^/]+)(?:\/([a-z]+)(?:\/([\w-]+))?)?$/.exec(pathname);
      if (!m || !RADICADO_RE.test(m[1])) return json({ ok: false, error: "no-encontrado" }, 404);
      const [, radicado, action, id] = m;
      if (!action && !write) {
        const c = await store.getCase(radicado);
        return c ? json({ ok: true, caso: detail(c, await store.listMessages(radicado)) }) : json({ ok: false, error: "no-encontrado" }, 404);
      }
      if (action === "mensajes" && write) return postMessage(request, radicado, admin);
      if (action === "estado" && write) return postState(request, radicado, admin);
      if (action === "enlace" && write) return newLink(radicado, admin);
      if (action === "adjuntos" && id && !write) {
        const file = (await store.listMessages(radicado)).flatMap(x => x.adjuntos || []).find(a => a.id === id);
        return file ? fileResponse(file, await store.getObject(file.path)) : json({ ok: false, error: "no-encontrado" }, 404);
      }
      return json({ ok: false, error: "no-encontrado" }, 404);
    } catch (e) {
      console.error("PQRS admin", e.message);
      return json({ ok: false, error: "servidor" }, 502);
    }
  },
};
