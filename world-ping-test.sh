#!/usr/bin/env bash
# Meter.net classic world ping test CLI. Requires Python 3 + Playwright Chromium.
set -euo pipefail
PYTHON="${PYTHON:-python3}"
exec "$PYTHON" - "$@" <<'PY'
import argparse, csv, json, re, sys, time
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import urlsplit

URL = 'https://www.meter.net/tools/world-ping-test/'
FIELDS = ['id','location','gps','distance','hosting','min_ms','avg_ms','max_ms','values_ms','status','host','port','sample_count']

def number(s):
    m = re.fullmatch(r'\s*(\d+(?:[.,]\d+)?)\s*(?:ms)?\s*', s, re.I)
    return float(m.group(1).replace(',', '.')) if m else None

def parse_rows(raw):
    result = []
    for index, cells in enumerate(raw, 1):
        if len(cells) < 9 or not cells[1].strip():
            continue
        if cells[1].strip().lower() == 'location':
            continue
        identifier = cells[0].strip() or str(index)
        a, b, c = map(number, cells[5:8])
        samples = [v for v in cells[8].split(',') if number(v) is not None]
        status = 'ok' if len(samples) == 10 and all(v is not None for v in (a,b,c)) else ('partial' if samples or any(v is not None for v in (a,b,c)) else 'no_result')
        result.append(dict(zip(FIELDS,[identifier,cells[1],cells[2],cells[3],cells[4],a,b,c,cells[8],status,cells[9] if len(cells)>9 else None,cells[10] if len(cells)>10 else None,len(samples)])))
    return result

# The live page replaces all table children, including its original header.
READ_TABLE = r'''() => {
  const t = document.getElementById('content-detailed');
  if (!t) return [];
  const servers = typeof stVars !== 'undefined' ? stVars['servers'] || [] : [];
  return Array.from(t.rows).filter(r =>
    r.cells.length >= 9 && /^#\d+$/.test(r.cells[0].textContent.trim()) &&
    /^p_value_\d+_min$/.test(r.cells[5].id)
  ).map(r => {
    const index = Number(r.cells[5].id.match(/\d+/)[0]);
    const srv = servers[index] || {};
    return [...Array.from(r.cells).slice(0,9).map(c => c.textContent.trim()),
      srv.hostname || null, srv.port_https || null];
  });
}'''
READ_STATE = r'''() => {
  if (typeof stVars === 'undefined') return null;
  const s = stVars;
  if (typeof s.wpt_inprogress !== 'boolean') return null;
  return {running:s.wpt_inprogress, tests:s.wpt_test_counter || 0,
    expected:(s.servers || []).length, started:s.wpt_counter || 0,
    active:s.wpt_simul || 0};
}'''

def print_result(rows, fmt, meta):
    if fmt == 'json':
        print(json.dumps(dict(meta, results=rows), ensure_ascii=False, indent=2))
    elif fmt in ('csv','tsv'):
        w = csv.DictWriter(sys.stdout, fieldnames=FIELDS, delimiter=',' if fmt == 'csv' else '\t', lineterminator='\n')
        w.writeheader(); w.writerows(rows)
    else:
        keys = ['id','location','hosting','min_ms','avg_ms','max_ms','status','host','sample_count']
        headings = ['#','Location','Hosting','Min (ms)','Avg (ms)','Max (ms)','Status','Host','Samples']
        def val(v): return '-' if v is None else str(v)
        data = [[val(r[k]) for k in keys] for r in rows]
        widths = [max(len(h), *(len(r[i]) for r in data)) if data else len(h) for i,h in enumerate(headings)]
        def line(r): return '  '.join(s.rjust(w) if i in (3,4,5) else s.ljust(w) for i,(s,w) in enumerate(zip(r,widths)))
        print(line(headings)); print(line(['-'*w for w in widths]))
        for r in data: print(line(r))

def main():
    p = argparse.ArgumentParser(description='Run the actual Meter.net classic World Ping Test from Linux.')
    p.add_argument('--format', choices=['table','csv','tsv','json'], default='table')
    p.add_argument('--sort', choices=['min','site'], default='min')
    p.add_argument('--timeout', type=int, default=180, help='maximum measurement wait in seconds (default 180)')
    p.add_argument('--settle', type=int, default=25, help='quiet period in seconds after a result update (default 25)')
    p.add_argument('--endpoints', metavar='FILE', help='write observed WebSocket endpoint origins and frame counts as JSON')
    p.add_argument('--debug-dir', default='meter-ping-debug', help='directory for diagnostic files when results are missing')
    p.add_argument('--browser-executable', help='optional system Chromium executable path')
    p.add_argument('--headed', action='store_true', help='show Chromium (requires display)')
    p.add_argument('--self-test', action='store_true', help='offline parser and output smoke test')
    p.add_argument('--from-tables', metavar='FILE', help='recover saved tables.json without making network requests')
    args = p.parse_args()
    if args.timeout < 10 or args.settle < 2: p.error('timeout must be >=10 and settle >=2')
    if args.from_tables:
        if args.endpoints: p.error('--endpoints is only available for live measurements')
        try:
            tables = json.loads(Path(args.from_tables).read_text(encoding='utf-8'))
            rows = [r for table in tables for r in parse_rows([c for c in table if len(c)>=9 and re.fullmatch(r'#\d+', c[0])])]
        except (OSError, ValueError, TypeError, IndexError) as e:
            print(f'Cannot recover saved table: {e}', file=sys.stderr); return 1
        if not rows: print('No data rows found', file=sys.stderr); return 1
        if args.sort=='min': rows.sort(key=lambda r:(r['min_ms'] is None,r['min_ms'] or 0))
        ok = sum(r['status']=='ok' for r in rows)
        print_result(rows,args.format,{'source':'saved table','complete':ok==len(rows),'server_count':len(rows),'successful_count':ok})
        print(f'Recovered {ok}/{len(rows)} complete rows from {args.from_tables}',file=sys.stderr)
        return 0 if ok==len(rows) else 2
    if args.self_test:
        rows = parse_rows([['#1','Japan / Tokyo','35 139','0 km','Example','1.5 ms','2 ms','3 ms','1.5,2,3,2,2,2,2,2,2,2'],['#2','Test','0 0','1 km','Example','- ms','- ms','- ms','']])
        assert len(rows)==2 and rows[0]['min_ms']==1.5 and rows[1]['status']=='no_result'
        assert number('1,5 ms')==1.5 and number('-- ms') is None
        print_result(rows,args.format,{'complete':False,'source':'offline fixture'})
        return 0
    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        print('Install Playwright: python3 -m pip install playwright && python3 -m playwright install chromium',file=sys.stderr)
        return 1
    def log(s): print(s, file=sys.stderr, flush=True)
    endpoints = {}
    last_activity = time.monotonic()
    rows = []; complete = False; stop_reason = 'timeout'
    events = []
    started_at = datetime.now(timezone.utc).isoformat()
    try:
        with sync_playwright() as pw:
            browser = pw.chromium.launch(headless=not args.headed, executable_path=args.browser_executable, args=['--no-proxy-server'])
            try:
                page = browser.new_page(locale='en-US')
                page.on('pageerror', lambda e: events.append('JS error: '+str(e)))
                page.on('console', lambda m: events.append('Console '+m.type+': '+m.text) if m.type in ('error','warning') else None)
                page.on('requestfailed', lambda r: events.append('Request failed: '+r.url+' '+str(r.failure)))
                page.on('response', lambda r: events.append('HTTP '+str(r.status)+' '+r.url) if r.status >= 400 else None)
                def observe(ws):
                    nonlocal last_activity
                    u = urlsplit(ws.url)
                    # Do not save credentials, paths, query strings or message payloads.
                    key = f'{u.scheme}://{u.hostname if ":" not in (u.hostname or "") else "["+u.hostname+"]"}'
                    if u.port: key += f':{u.port}'
                    rec = endpoints.setdefault(key, {'origin':key,'host':u.hostname,'port':u.port or (443 if u.scheme=='wss' else 80),'connections':0,'sent':0,'received':0,'errors':0})
                    rec['connections'] += 1
                    last_activity = time.monotonic()
                    def event(k):
                        nonlocal last_activity
                        rec[k] += 1; last_activity = time.monotonic()
                    ws.on('framesent', lambda _: event('sent'))
                    ws.on('framereceived', lambda _: event('received'))
                    ws.on('socketerror', lambda _: event('errors'))
                page.on('websocket', observe)
                log('Loading '+URL)
                response = page.goto(URL, wait_until='domcontentloaded', timeout=60000)
                log(f'HTTP {response.status if response else "unknown"}; page: {page.title()}')
                start = page.locator('#ping_test_btn')
                start.wait_for(state='visible',timeout=45000)
                page.wait_for_function('() => typeof stVars !== "undefined" && stVars.servers && stVars.servers.length > 0 && !!document.querySelector("#content-detailed td[id$=_min]")', timeout=45000)
                log('Clicking START (server list loaded)')
                start.click(timeout=15000)
                log('Waiting for server rows and WebSocket results')
                began = changed = last_activity = time.monotonic()
                prev = None; last_report = None
                while True:
                    raw = page.evaluate(READ_TABLE)
                    if raw is not None:
                        current = parse_rows(raw)
                        if current: rows = current
                    now = time.monotonic()
                    signature = json.dumps(rows, ensure_ascii=False, sort_keys=True)
                    if signature != prev: changed = now; prev = signature
                    ok = sum(r['status']=='ok' for r in rows)
                    state = page.evaluate(READ_STATE)
                    if (ok,len(rows),len(endpoints)) != last_report:
                        log(f'Results: {ok}/{len(rows)}; WebSocket origins: {len(endpoints)}'); last_report = (ok,len(rows),len(endpoints))
                    # Use the site's own completion signal, not the first RTT or a fixed delay.
                    if state and state['tests'] > 0 and not state['running'] and rows:
                        complete = ok == len(rows) == state['expected'] and state['started'] == state['expected']
                        stop_reason = 'site_finished' if complete else 'site_finished_with_missing_samples'
                        break
                    if state is None and rows and ok == len(rows) and now-max(changed,last_activity) >= args.settle:
                        complete = True; stop_reason = 'settled_all_rows'; break
                    if now-began >= args.timeout: break
                    page.wait_for_timeout(1000)
            finally:
                if not complete:
                    try:
                        d = Path(args.debug_dir); d.mkdir(parents=True, exist_ok=True)
                        (d/'events.log').write_text('\n'.join(events)+'\n', encoding='utf-8')
                        (d/'page.html').write_text(page.content(), encoding='utf-8')
                        (d/'body.txt').write_text(page.locator('body').inner_text(timeout=5000), encoding='utf-8')
                        (d/'tables.json').write_text(json.dumps(page.evaluate("() => Array.from(document.querySelectorAll('table'), t => Array.from(t.rows, r => Array.from(r.cells,c=>c.textContent.trim())))"),ensure_ascii=False,indent=2), encoding='utf-8')
                        (d/'endpoints.json').write_text(json.dumps(list(endpoints.values()),indent=2),encoding='utf-8')
                        page.screenshot(path=str(d/'page.png'), timeout=5000)
                        log(f'Diagnostics saved to {d}/')
                    except Exception as e: log(f'Diagnostic capture error: {e}')
                browser.close()
    except Exception as e:
        log(f'ERROR: {e}')
        stop_reason = 'error'
    if args.endpoints:
        try:
            Path(args.endpoints).write_text(json.dumps(sorted(endpoints.values(),key=lambda r:r['origin']),ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
            log(f'Observed WebSocket origins: {len(endpoints)} -> {args.endpoints}')
        except OSError as e:
            log(f'ERROR: cannot write endpoints: {e}'); stop_reason='error'; complete=False
    if not rows:
        log('No server rows obtained.'); return 1
    if args.sort=='min': rows.sort(key=lambda r:(r['min_ms'] is None,r['min_ms'] if r['min_ms'] is not None else float('inf')))
    ok = sum(r['status']=='ok' for r in rows)
    meta = {'source':URL,'method':'Meter.net browser test','started_at_utc':started_at,'finished_at_utc':datetime.now(timezone.utc).isoformat(),'complete':complete,'stop_reason':stop_reason,'server_count':len(rows),'successful_count':ok}
    print_result(rows,args.format,meta)
    log(f'Finished: {ok}/{len(rows)}; {stop_reason}.')
    if not ok or stop_reason=='error': return 1
    return 0 if complete else 2

if __name__=='__main__': sys.exit(main())
PY
