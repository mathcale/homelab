// Create or update Uptime Kuma monitors and the "homelab" status page from monitors.json.
// Runs inside the uptimekuma LXC. Login is read from stdin (line 1 username, line 2 password), never stored:
//   ssh -t root@pve.home.lan 'read -r -p "Username: " u; read -rs -p "Password: " p; echo; printf "%s\n%s\n" "$u" "$p" | pct exec 110 -- node /root/sync-monitors.js /root/monitors.json'
const fs = require("fs");
const { io } = require("/opt/uptime-kuma/node_modules/socket.io-client");

const spec = JSON.parse(fs.readFileSync(process.argv[2] || "monitors.json", "utf8"));
const [username, password] = fs.readFileSync(0, "utf8").split("\n");

const DEFAULTS = {
  interval: 60, retryInterval: 60, resendInterval: 0, maxretries: 2, timeout: 48,
  active: true, upsideDown: false, ignoreTls: false, expiryNotification: false,
  method: "GET", body: null, headers: null, authMethod: null,
  accepted_statuscodes: ["200-299", "300-399", "401", "403"], // reachable is enough; many apps answer 401 without login
  notificationIDList: {}, maxredirects: 10, dns_resolve_type: "A", dns_resolve_server: "192.168.1.1",
  kafkaProducerBrokers: [], kafkaProducerSaslOptions: {}, conditions: [],
  packetSize: 56, description: null, parent: null, httpBodyEncoding: "json",
};

const socket = io("http://127.0.0.1:3001", { transports: ["websocket"], reconnection: false });
const call = (ev, ...args) => new Promise((res) => socket.emit(ev, ...args, res));
let monitorList = null;
socket.on("monitorList", (l) => { monitorList = l; });

async function waitList() {
  for (let i = 0; i < 50 && !monitorList; i++) await new Promise((r) => setTimeout(r, 200));
  return monitorList || {};
}

socket.on("connect", async () => {
  try {
    const login = await call("login", { username, password, token: "" });
    if (!login.ok) throw new Error("login failed: " + login.msg);
    const existing = Object.values(await waitList());
    const byName = new Map(existing.map((m) => [m.name, m]));
    const groups = new Map();

    for (const m of spec.monitors) {
      const body = { ...DEFAULTS, ...m };
      delete body.area;
      const cur = byName.get(m.name);
      let id;
      if (cur) {
        const r = await call("editMonitor", { ...cur, ...body, id: cur.id });
        if (!r.ok) throw new Error(`edit ${m.name}: ${r.msg}`);
        id = cur.id;
        console.log("updated", m.name);
      } else {
        const r = await call("add", body);
        if (!r.ok) throw new Error(`add ${m.name}: ${r.msg}`);
        id = r.monitorID;
        console.log("added", m.name);
      }
      if (!groups.has(m.area)) groups.set(m.area, []);
      groups.get(m.area).push({ id });
    }

    const page = spec.statusPage;
    const add = await call("addStatusPage", page.title, page.slug);
    if (!add.ok && !/already|exist|taken|unique/i.test(add.msg || "")) throw new Error("addStatusPage: " + add.msg);
    const config = {
      slug: page.slug, title: page.title, description: page.description || "",
      icon: "/icon.svg", theme: "auto", published: true, showTags: false,
      domainNameList: [], customCSS: "", footerText: null, showPoweredBy: false,
      analyticsId: null, analyticsScriptUrl: null, analyticsType: null,
      showOnlyLastHeartbeat: false, showCertificateExpiry: false, autoRefreshInterval: 300,
    };
    const publicGroupList = [...groups].map(([name, monitorList]) => ({ name, monitorList }));
    const save = await call("saveStatusPage", page.slug, config, "/icon.svg", publicGroupList);
    if (!save.ok) throw new Error("saveStatusPage: " + save.msg);
    console.log(`status page /status/${page.slug}:`, publicGroupList.map((g) => `${g.name}=${g.monitorList.length}`).join(" "));
    process.exit(0);
  } catch (e) {
    console.error(e.message);
    process.exit(1);
  }
});
socket.on("connect_error", (e) => { console.error("connect:", e.message); process.exit(1); });
