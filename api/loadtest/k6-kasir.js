// Load test PiposmartPro: alur kasir laundry (login -> daftar transaksi ->
// buat transaksi -> bayar). JANGAN dijalankan ke production: skrip ini
// membuat transaksi sungguhan. Pakai staging dengan data sebesar produksi.
//
// Contoh:
//   k6 run -e BASE_URL=https://staging-api.example.com/api/v1 \
//          -e ACCOUNTS=accounts.csv -e PROFILE=full k6-kasir.js
//
// PROFILE: smoke (5 VU), mid (sampai 1000), full (500 -> 5000 VU).
import http from 'k6/http';
import { check, sleep, group } from 'k6';
import { Trend, Counter, Rate } from 'k6/metrics';
import { SharedArray } from 'k6/data';
import exec from 'k6/execution';

const BASE = (__ENV.BASE_URL || 'http://localhost:8080/api/v1').replace(/\/$/, '');
const PROFILE = __ENV.PROFILE || 'smoke';
const FAKE_XFF = __ENV.FAKE_XFF === '1'; // hanya berguna jika staging memercayai proxy

// accounts.csv: email,password  (satu akun owner/kasir per baris)
const accounts = new SharedArray('accounts', () =>
  open(__ENV.ACCOUNTS || './accounts.csv')
    .split('\n')
    .map((l) => l.trim())
    .filter((l) => l && !l.startsWith('email'))
    .map((l) => {
      const [email, password] = l.split(',');
      return { email: email.trim(), password: (password || '').trim() };
    }),
);

const tLogin = new Trend('t_login', true);
const tList = new Trend('t_list_transaksi', true);
const tCreate = new Trend('t_buat_transaksi', true);
const tPay = new Trend('t_bayar', true);
const flowOK = new Rate('flow_ok');
const rateLimited = new Counter('rate_limited_429');

const stagesByProfile = {
  smoke: [{ duration: '30s', target: 5 }, { duration: '30s', target: 5 }],
  mid: [
    { duration: '2m', target: 500 },
    { duration: '5m', target: 1000 },
    { duration: '1m', target: 0 },
  ],
  full: [
    { duration: '3m', target: 500 },
    { duration: '5m', target: 500 },
    { duration: '3m', target: 1500 },
    { duration: '5m', target: 1500 },
    { duration: '3m', target: 3000 },
    { duration: '5m', target: 3000 },
    { duration: '3m', target: 5000 },
    { duration: '10m', target: 5000 },
    { duration: '3m', target: 0 },
  ],
};

export const options = {
  scenarios: {
    kasir: {
      executor: 'ramping-vus',
      startVUs: 0,
      stages: stagesByProfile[PROFILE] || stagesByProfile.smoke,
      gracefulRampDown: '30s',
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    t_list_transaksi: ['p(95)<800'],
    t_buat_transaksi: ['p(95)<1500'],
    t_bayar: ['p(95)<1500'],
    flow_ok: ['rate>0.98'],
  },
};

// State per VU (tiap VU punya runtime JS sendiri).
let session = null; // { token, outletId }
let ctx = null; // { customerId, productId, methodId }

function headers(extra) {
  const h = { 'Content-Type': 'application/json' };
  if (session && session.token) h.Authorization = `Bearer ${session.token}`;
  if (FAKE_XFF) {
    h['X-Forwarded-For'] = `10.${(exec.vu.idInTest >> 8) & 255}.${exec.vu.idInTest & 255}.${(__ITER % 250) + 1}`;
  }
  return Object.assign(h, extra || {});
}

function asList(data) {
  if (Array.isArray(data)) return data;
  if (data && typeof data === 'object') {
    for (const k of ['list', 'items', 'data', 'rows']) {
      if (Array.isArray(data[k])) return data[k];
    }
  }
  return [];
}

function login() {
  const acc = accounts[(exec.vu.idInTest - 1) % accounts.length];
  const res = http.post(
    `${BASE}/auth/login`,
    JSON.stringify({ email: acc.email, password: acc.password }),
    { headers: headers(), tags: { name: 'login' } },
  );
  tLogin.add(res.timings.duration);
  if (res.status === 429) {
    rateLimited.add(1);
    return false;
  }
  if (res.status !== 200) return false;
  const body = res.json();
  const d = body.data || body;
  if (!d.access_token) return false;
  session = { token: d.access_token, outletId: d.outlet_id };
  return true;
}

function loadContext() {
  const cust = http.get(`${BASE}/pelanggan`, { headers: headers(), tags: { name: 'ctx_customers' } });
  const lay = http.get(`${BASE}/layanan`, { headers: headers(), tags: { name: 'ctx_services' } });
  const pay = http.get(`${BASE}/payment-methods`, { headers: headers(), tags: { name: 'ctx_methods' } });
  const customers = asList(cust.status === 200 ? cust.json().data : null);
  const services = asList(lay.status === 200 ? lay.json().data : null);
  const methods = asList(pay.status === 200 ? pay.json().data : null);
  let productId = null;
  for (const s of services) {
    if (s.products && s.products.length) {
      productId = s.products[0].id;
      break;
    }
  }
  if (!customers.length || !productId || !methods.length) return false;
  const kat = (m) => `${m.kategori || m.Kategori || ''}${m.nama || m.Nama || ''}`;
  const cash = methods.find((m) => /cash|tunai/i.test(kat(m))) || methods[0];
  ctx = { customerId: customers[0].id || customers[0].ID, productId, methodId: cash.id || cash.ID };
  return true;
}

function uuid() {
  return 'xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx'.replace(/[xy]/g, (c) => {
    const r = (Math.random() * 16) | 0;
    return (c === 'x' ? r : (r & 0x3) | 0x8).toString(16);
  });
}

export default function () {
  // 1. Sesi + konteks (sekali per VU; login ulang bila 401)
  if (!session) {
    if (!login()) {
      flowOK.add(false);
      sleep(10 + Math.random() * 20); // beri jeda bila kena rate limit
      return;
    }
  }
  if (!ctx && !loadContext()) {
    flowOK.add(false);
    sleep(10);
    return;
  }

  let ok = true;

  // 2. Daftar transaksi (dipanggil kasir setiap membuka layar status)
  group('daftar transaksi', () => {
    const r = http.get(`${BASE}/transactions?page=1&limit=20`, { headers: headers(), tags: { name: 'list_transaksi' } });
    tList.add(r.timings.duration);
    if (r.status === 401) session = null;
    ok = check(r, { 'list 200': (x) => x.status === 200 }) && ok;
  });
  if (!session) {
    flowOK.add(false);
    return;
  }
  sleep(2 + Math.random() * 4);

  // 3. Buat transaksi (belum lunas)
  let trxId = null;
  let total = 0;
  group('buat transaksi', () => {
    const payload = {
      pelanggan_id: ctx.customerId,
      status_pembayaran: 'Belum Lunas',
      dp_amount: 0,
      catatan: 'k6 loadtest',
      details: [{ product_id: ctx.productId, qty: 1 + Math.floor(Math.random() * 5) }],
      items: [],
    };
    const r = http.post(`${BASE}/transactions`, JSON.stringify(payload), {
      headers: headers(),
      tags: { name: 'buat_transaksi' },
    });
    tCreate.add(r.timings.duration);
    const good = check(r, { 'create 200/201': (x) => x.status === 200 || x.status === 201 });
    ok = good && ok;
    if (good) {
      const t = (r.json().data || {}).transaction || {};
      trxId = t.id;
      total = t.total_akhir || t.total || 0;
    }
  });
  if (!trxId) {
    flowOK.add(false);
    sleep(3);
    return;
  }
  sleep(3 + Math.random() * 6);

  // 4. Bayar (pelunasan) dengan Idempotency-Key, seperti app
  group('bayar', () => {
    const r = http.post(
      `${BASE}/transactions/payment?id=${encodeURIComponent(trxId)}`,
      JSON.stringify({ amount: total, method_id: ctx.methodId }),
      { headers: headers({ 'Idempotency-Key': uuid() }), tags: { name: 'bayar' } },
    );
    tPay.add(r.timings.duration);
    ok = check(r, { 'bayar 200': (x) => x.status === 200 }) && ok;
  });

  flowOK.add(ok);
  sleep(5 + Math.random() * 10);
}
