// The job panel, the agent's tablet, the talk with an AI client and the question to a buyer.
const panel = document.getElementById('panel')
const app = document.getElementById('app')
const S = { labels: {}, view: null, data: null, home: null, kind: 'buy', percent: 100, person: null, said: null, busy: false }

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue
    if (k === 'class') el.className = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) el.append(kid)
  return el
}

const NS = 'http://www.w3.org/2000/svg'
const PATHS = { home: 'M3 11l9-7 9 7M5.5 9.5V20h13V9.5M10 20v-6h4v6', close: 'M6 6l12 12M18 6L6 18' }
function icon(name) {
  const svg = document.createElementNS(NS, 'svg')
  svg.setAttribute('viewBox', '0 0 24 24')
  svg.setAttribute('aria-hidden', 'true')
  const path = document.createElementNS(NS, 'path')
  path.setAttribute('d', PATHS[name])
  svg.append(path)
  return svg
}

const list = (x) => (Array.isArray(x) ? x : []) // an empty Lua table can arrive as an object
const t = (key, ...args) => args.reduce((text, a) => text.replace('%s', () => a), S.labels[key] ?? key).replaceAll('%%', '%')
const money = (n) => '$' + Number(n || 0).toLocaleString('en-US')
const row = ([label, value]) => h('div', { class: 'mrow' }, h('span', {}, label), h('b', {}, value))

/* job panel */
function drawPanel(d) {
  panel.className = ['right', 'left', 'top-left', 'top'].includes(d.position) ? d.position : 'right'
  panel.replaceChildren(h('h1', {}, d.title), h('div', { class: 'status' }, d.status), ...list(d.rows).map(row),
    h('div', { class: 'hint' }, d.hint), h('div', { class: 'foot' }, ...d.foot.map(row)))
}

async function post(name, data = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data) })
    return (await res.json()) || { ok: false, err: 'err_generic' }
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}

function toast(text, good) {
  app.querySelector('.toast')?.remove()
  const el = h('div', { class: good ? 'toast good' : 'toast', role: 'alert' }, text)
  app.append(el)
  setTimeout(() => el.remove(), 4000)
}

const button = (cls, text, onclick, disabled, pressed) => h('button', { class: ('btn ' + cls).trim(), onclick, disabled: disabled || S.busy, 'aria-pressed': pressed === undefined ? null : String(pressed) }, text)

/* tablet */
async function act(name, data) {
  if (S.busy) return
  S.busy = true
  draw()
  const res = await post(name, data)
  const again = await post('tablet')
  S.busy = false
  if (again.ok) S.data = again
  draw()
  if (!res.ok || res.msg) toast(t(res.ok ? res.msg : res.err || 'err_generic', ...list(res.args)), res.ok)
}

function dealBox(o, d) {
  const people = list(d.people)
  const listed = o.status === 'listed'
  const kind = listed ? 'buy' : S.kind
  const full = kind === 'rent' ? o.rent : o.price
  const price = listed ? o.price : Math.floor(full * S.percent / 100)
  const share = Math.floor(price * (kind === 'rent' ? d.commission.rent : d.commission.sale) / 100)
  const fee = d.commission.max > 0 ? Math.min(share, d.commission.max) : share
  const set = (props) => () => { Object.assign(S, props); draw() }
  if (!people.some((p) => p.id === S.person)) S.person = people[0]?.id ?? null
  return h('div', { class: 'deal' },
    people.length ? h('div', { class: 'acts' }, people.map((p) => button('', p.name, set({ person: p.id }), false, p.id === S.person))) : h('small', {}, t('ui_no_people')),
    listed ? h('p', { class: 'help' }, t('ui_fixed')) : h('div', { class: 'acts' },
      button('', t('ui_sale'), set({ kind: 'buy' }), false, kind === 'buy'), button('', t('ui_rental'), set({ kind: 'rent' }), false, kind === 'rent'),
      h('div', { class: 'step' },
        h('button', { title: t('ui_less'), 'aria-label': t('ui_less'), disabled: S.percent <= d.range.min, onclick: set({ percent: S.percent - 1 }) }, '−'),
        h('b', {}, `${S.percent}% · ${money(price)}`),
        h('button', { title: t('ui_more'), 'aria-label': t('ui_more'), disabled: S.percent >= d.range.max, onclick: set({ percent: S.percent + 1 }) }, '+'))),
    h('small', {}, t('ui_commission', money(fee))),
    h('div', { class: 'acts' },
      button('', t('ui_show'), () => act('show', { target: S.person, home: o.id }), S.person === null),
      button('go', t('ui_offer', money(price)), () => act('offer', { target: S.person, home: o.id, kind, percent: S.percent }), S.person === null)))
}

function tabletView(d) {
  const requests = list(d.requests)
  const homes = list(d.homes).slice().sort((a, b) => (b.id === d.home) - (a.id === d.home) || a.price - b.price)
  return [h('h2', {}, t('ui_requests')),
    requests.length ? requests.map((r) => h('div', { class: r.mine ? 'card on' : 'card' }, h('div', { class: 'top' }, h('div', { class: 'name' }, r.client, h('small', {}, r.name)),
      r.mine ? [h('span', { class: 'chip' }, t('ui_yours')), button('', t('ui_drop'), () => act('drop'))] : button('go', t('ui_accept'), () => act('accept', { id: r.id })))))
      : h('p', { class: 'help' }, t('ui_no_requests')),
    h('h2', {}, t('ui_homes')), h('p', { class: 'help' }, t('ui_homes_help')),
    homes.map((o) => h('div', { class: o.id === S.home ? 'card on' : 'card' },
      h('div', { class: 'top' },
        h('div', { class: 'name' }, o.name, h('small', {}, [t('class_' + o.class), t('ui_garage', o.garage), t('ui_storage', o.weight)].join(' · '))),
        o.status === 'listed' ? h('span', { class: 'chip' }, t('ui_by_owner')) : null,
        h('div', { class: 'price' }, money(o.price), o.rent ? h('small', {}, t('ui_a_week', money(o.rent))) : null),
        button('', t(o.id === S.home ? 'ui_less' : 'ui_choose'), () => { S.home = o.id === S.home ? null : o.id; S.percent = 100; draw() })),
      o.id === S.home ? dealBox(o, d) : null))]
}

/* AI client */
async function say(name, data) {
  if (S.busy) return
  S.busy = true
  draw()
  const res = await post(name, data)
  S.busy = false
  if (res.done) return post('close')
  if (!res.ok) { draw(); return toast(t(res.err || 'err_generic')) }
  S.data = res
  S.said = res.said || null
  draw()
}

const SHOW = { garage: (v) => t('ui_garage', v), storage: (v) => t('ui_storage', v), price: money, rent: (v) => t('ui_a_week', money(v)) }
function talkView(d) {
  const said = S.said ? h('p', { class: 'help' }, t(S.said)) : null
  if (d.kind === 'offer') {
    return [said, h('p', { class: 'say' }, t('client_mood_' + d.mood)), h('p', { class: 'help' }, t('ui_tries', d.tries)),
      h('div', { class: 'acts wide' }, list(d.offers).map((o) => button('go', `${money(o.price)} (${o.percent}%)`, () => say('quote', { percent: o.percent }))))]
  }
  return [said, h('p', { class: 'say' }, t('client_ask_' + d.kind)),
    h('div', { class: 'acts wide' }, list(d.options).map((v, i) => button('', SHOW[d.kind](v), () => say('reply', { n: d.n, choice: i + 1 })))),
    h('small', {}, t('ui_question', d.n, d.of))]
}

/* question to a buyer */
function askView(d) {
  const text = d.kind === 'show' ? t('ask_show', d.agent, d.home) : t(d.deal === 'rent' ? 'ask_rent' : 'ask_buy', d.agent, d.home, money(d.price))
  return [h('p', { class: 'say' }, text), d.kind === 'show' ? null : h('p', { class: 'help' }, t('ask_note')),
    h('div', { class: 'acts wide' }, button('go', t(d.kind === 'show' ? 'ask_go' : d.deal === 'rent' ? 'ask_yes_rent' : 'ask_yes_buy'), () => post('answer', { yes: true })), button('stop', t('ask_no'), () => post('answer', { yes: false }))),
    d.mortgage ? [h('p', { class: 'help plan' }, t('ask_mortgage', money(d.mortgage.deposit), d.mortgage.missed)),
      h('div', { class: 'acts wide' }, list(d.mortgage.terms).map((m, i) => button('', t('ask_term', m.weeks, money(m.weekly)), () => post('answer', { yes: true, term: i + 1 }))))] : null]
}

const VIEWS = { tablet: [tabletView, () => t('ui_title')], talk: [talkView, (d) => d.client], ask: [askView, () => t('ask_title')] }
function draw() {
  if (!S.view) return
  const [view, title] = VIEWS[S.view]
  const close = t('ui_close')
  const scroll = app.querySelector('.view')?.scrollTop || 0
  app.className = S.view
  app.replaceChildren(h('div', { class: 'head' }, h('div', { class: 'logo' }, icon('home')), h('h1', {}, title(S.data)),
    h('button', { class: 'x', title: close, 'aria-label': close, onclick: () => post('close') }, icon('close'))),
  h('div', { class: 'view' }, view(S.data)))
  app.querySelector('.view').scrollTop = scroll
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'hide') panel.hidden = true
  if (data.action === 'panel') { drawPanel(data); panel.hidden = false }
  if (data.action === 'close') { app.hidden = true; S.view = null }
  if (data.action === 'open') {
    Object.assign(S, { labels: data.labels, view: data.view, data: data.data, said: null, busy: false, home: data.data.home ?? null, percent: 100, person: null })
    draw()
    app.querySelector('.view').scrollTop = 0
    app.hidden = false
  }
})
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !app.hidden) post('close') })
