#!/usr/bin/env bash
# Meter.net World Ping Test TUI. Requires Python 3, curses and Playwright Chromium.
set -euo pipefail
exec "${PYTHON:-python3}" - "$@" <<'PY'
import argparse, csv, curses, json, locale, math, os, tempfile, re, sys, time, unicodedata, multiprocessing, signal, traceback
from datetime import datetime
from pathlib import Path

URL = 'https://www.meter.net/tools/world-ping-test/'
FIELDS = ['id','location','gps','distance','hosting','min_ms','avg_ms','max_ms','values_ms','status','host','port','sample_count']
READ = r'''() => {
  const t = document.getElementById('content-detailed');
  const s = typeof stVars !== 'undefined' ? stVars : {};
  const servers = s.servers || [];
  const rows = t ? Array.from(t.rows).filter(r => r.cells.length >= 9 &&
      /^#\d+$/.test(r.cells[0].textContent.trim()) && /^p_value_\d+_min$/.test(r.cells[5].id)).map(r => {
    const i = Number(r.cells[5].id.match(/\d+/)[0]);
    const srv = servers[i] || {};
    const test = (s.wpt_pingtest || [])[i];
    let status = 'WAIT';
    if (test && i < (s.wpt_counter || 0)) status = test.getStartTime() > 0 ? 'RUN' : 'END';
    return {cells:Array.from(r.cells).slice(0,9).map(c => c.textContent.trim()),
      host:srv.hostname || null, port:srv.port_https || null, phase:status};
  }) : [];
  return {rows, expected:servers.length || rows.length, running:s.wpt_inprogress === true,
    tests:s.wpt_test_counter || 0, started:s.wpt_counter || 0, active:s.wpt_simul || 0};
}'''

def num(s):
    m = re.fullmatch(r'\s*(\d+(?:\.\d+)?)\s*(?:ms)?\s*',str(s),re.I)
    return float(m.group(1)) if m else None

def parse(raw, final=False, stopped=False):
    rows=[]
    for item in raw:
        c=item['cells']
        if len(c)<9: continue
        a,b,d=map(num,c[5:8]); samples=[num(x) for x in c[8].split(',') if num(x) is not None]
        phase=item.get('phase','WAIT')
        status='OK' if len(samples)>=10 and all(v is not None for v in (a,b,d)) else ('PART' if samples else 'FAIL') if final or phase=='END' else phase
        if stopped and status in ('PART','FAIL') and phase!='END': status='PART' if samples else 'SKIP'
        rows.append(dict(zip(FIELDS,[c[0],c[1],c[2],c[3],c[4],a,b,d,c[8],status,item.get('host'),item.get('port'),len(samples)])))
    return rows

def shortloc(r):
    m=re.search(r'\(([A-Z]{2})\)\s*/\s*(.*)',r['location'])
    return f'{m[1]}: {m[2]}' if m else r['location']

def snapshot(phase, rows=None, **kw):
    return dict(phase=phase,rows=rows or [],expected=0,started=0,active=0,elapsed=0,message='') | kw

def worker(args, out, cancel):
    def send(phase, rows=None, **kw): out.put(snapshot(phase,rows,**kw))
    rows=[]; state={}; start=time.monotonic(); terminal_sent=False
    def publish(phase, message='', final=False):
        nonlocal terminal_sent
        if final: terminal_sent=True
        send(phase,parse(state.get('rows',[]),final,phase=='STOPPED'),expected=state.get('expected',0),started=state.get('started',0),active=0 if final else state.get('active',0),elapsed=time.monotonic()-start,message=message)
    try:
        from playwright.sync_api import sync_playwright
        send('LOADING',message='Starting Chromium / loading Meter.net')
        with sync_playwright() as pw:
            browser=pw.chromium.launch(headless=True,executable_path=args.browser_executable,args=['--no-proxy-server'])
            try:
                page=browser.new_page(locale='en-US')
                if args.demo_html:
                    # Do not run saved scripts or contact any remote servers in demo mode.
                    from html.parser import HTMLParser
                    class Strip(HTMLParser):
                        def __init__(self): super().__init__(convert_charrefs=False); self.parts=[]; self.skip=False
                        def handle_starttag(self,tag,attrs):
                            if tag=='script': self.skip=True
                            elif not self.skip: self.parts.append(self.get_starttag_text())
                        def handle_startendtag(self,tag,attrs):
                            if not self.skip: self.parts.append(self.get_starttag_text())
                        def handle_endtag(self,tag):
                            if tag=='script': self.skip=False
                            elif not self.skip: self.parts.append(f'</{tag}>')
                        def handle_data(self,data):
                            if not self.skip: self.parts.append(data)
                        def handle_entityref(self,n): self.handle_data('&'+n+';')
                        def handle_charref(self,n): self.handle_data('&#'+n+';')
                    p=Strip(); p.feed(Path(args.demo_html).read_text(encoding='utf-8')); page.route('**/*',lambda route:route.abort()); page.set_content(''.join(p.parts),wait_until='domcontentloaded')
                    full=page.evaluate(READ); raw=full['rows']; start=time.monotonic()
                    if not raw: raise RuntimeError('No compatible rows in saved HTML')
                    while not cancel.is_set():
                        elapsed=time.monotonic()-start; current=[]; started=active=0
                        for i,item in enumerate(raw):
                            n=max(0,min(10,int((elapsed-i*0.12)*6)))
                            c=item['cells'][:]; vals=[num(x) for x in c[8].split(',') if num(x) is not None][:n]
                            if n: started+=1
                            if 0<n<10: active+=1
                            c[5:9]=[str(min(vals)),str(math.floor(sum(vals)/len(vals)+0.5)),str(max(vals)),','.join(str(int(x)) for x in vals)] if vals else ['-','-','-','']
                            current.append(dict(item,cells=c,phase='END' if n==10 else 'RUN' if n else 'WAIT'))
                        done=elapsed >= (len(raw)-1)*0.12+10/6
                        state=dict(rows=current,expected=len(raw),started=started,active=active)
                        publish('DONE' if done else 'DEMO','Offline replay (not live measurements)',done)
                        if done: return
                        cancel.wait(args.refresh)
                    publish('STOPPED','Demo stopped',True); return
                response=page.goto(URL,wait_until='domcontentloaded',timeout=30000)
                if response and response.status>=400: raise RuntimeError(f'HTTP {response.status}')
                page.locator('#ping_test_btn').wait_for(state='visible',timeout=30000)
                # The site supports START even before the asynchronously loaded list exists.
                if cancel.is_set(): publish('STOPPED','Stopped before start',True); return
                page.locator('#ping_test_btn').click(timeout=10000)
                start=time.monotonic(); observed=False
                while not cancel.is_set():
                    state=page.evaluate(READ)
                    observed=observed or state['running'] or state['tests']>0
                    if observed and state['tests']>0 and not state['running'] and state['rows']:
                        publish('DONE','Site finished',True); return
                    if time.monotonic()-start>=args.timeout:
                        publish('TIMEOUT','Measurement deadline reached',True); return
                    publish('RUNNING' if observed else 'LOADING','Measuring via official WebSocket test' if observed else 'Waiting for server list')
                    page.wait_for_timeout(int(args.refresh*1000))
                publish('STOPPED','Stopped by user',True)
            finally:
                try: browser.close()
                except Exception: traceback.print_exc()
    except Exception as e:
        traceback.print_exc()
        if not terminal_sent:
            publish('ERROR',str(e).replace('\n',' ')[:350],True)

class AtomicSnapshot:
    def __init__(self,path): self.path=Path(path)
    def put(self,data):
        tmp=self.path.with_suffix('.tmp')
        tmp.write_text(json.dumps(data,ensure_ascii=False),encoding='utf-8')
        os.replace(tmp,self.path)

def scan_process(args, path, cancel):
    # Separate process/session per scan: driver errors cannot corrupt curses.
    os.setsid()
    with open(args.log, 'a', encoding='utf-8', buffering=1) as log:
        os.dup2(log.fileno(), 1); os.dup2(log.fileno(), 2)
        print(f'[{datetime.now().isoformat(timespec="seconds")}] scan pid={os.getpid()} start',file=sys.stderr,flush=True)
        try: worker(args,AtomicSnapshot(path),cancel)
        finally: print(f'[{datetime.now().isoformat(timespec="seconds")}] scan exit',file=sys.stderr,flush=True)

def kill_scan(proc):
    if not proc.is_alive(): return
    try:
        if os.getpgid(proc.pid)==proc.pid: os.killpg(proc.pid,signal.SIGTERM)
        else: proc.terminate()
    except ProcessLookupError: pass
    proc.join(timeout=2)
    # Also remove remaining descendants in the isolated process group.
    try:
        if proc.is_alive() and os.getpgid(proc.pid)!=proc.pid: proc.kill()
        else: os.killpg(proc.pid,signal.SIGKILL)
    except ProcessLookupError: pass
    proc.join(timeout=2)


# curses uses the actual terminal, not the shell heredoc feeding Python source.
def clean(s):
    return ''.join(c if c.isprintable() else ' ' for c in str(s))
def fit(s,w):
    s=clean(s); out=''; n=0
    for c in s:
        width=0 if unicodedata.combining(c) else 2 if unicodedata.east_asian_width(c) in 'WF' else 1
        if n+width>w: break
        out+=c; n+=width
    return out+' '*max(0,w-n)
def metric(v): return '--' if v is None else f'{v:g}'
def color(v): return 0 if v is None else 1 if v<100 else 2 if v<=250 else 3

def ui(stdscr,args):
    try: curses.curs_set(0)
    except curses.error: pass
    stdscr.keypad(True); stdscr.timeout(100)
    if curses.has_colors():
        curses.start_color()
        try: curses.use_default_colors(); bg=-1
        except curses.error: bg=curses.COLOR_BLACK
        for i,fg in enumerate([curses.COLOR_GREEN,curses.COLOR_YELLOW,curses.COLOR_RED,curses.COLOR_CYAN],1): curses.init_pair(i,fg,bg)
        for i,fg,bg2 in [(5,curses.COLOR_BLACK,curses.COLOR_GREEN),(6,curses.COLOR_BLACK,curses.COLOR_YELLOW),(7,curses.COLOR_WHITE,curses.COLOR_RED)]:
            curses.init_pair(i,fg,bg2)
    def attr(i): return curses.color_pair(i) if curses.has_colors() and i else 0
    # Draw within the active dashboard, including trailing spaces for color blocks.
    unicode_box=not args.ascii and 'UTF' in locale.getpreferredencoding(False).upper()
    tl,tr,bl,br,hbar,vbar,tee_l,tee_r,tee_t,tee_b,cross=(
        '┌┐└┘─│├┤┬┴┼' if unicode_box else '++++-|+++++')
    solid,empty=('█','░') if unicode_box else ('=','-')
    def put(y,x,s,a=0,width=None):
        h,w=stdscr.getmaxyx()
        if 0<=y<h and 0<=x<w-1:
            limit=w-x-1 if width is None else max(0,min(width,w-x-1))
            if not limit: return
            try: stdscr.addstr(y,x,fit(s,limit) if width is not None else fit(s,limit).rstrip(),a)
            except curses.error: pass
    border=attr(4)|curses.A_DIM
    def rule(y,x,w,left,right,joins=(),joint=None,label=''):
        if w<2: return
        line=[left]+[hbar]*(w-2)+[right]
        for j in joins:
            if 0<j<w-1: line[j]=joint or cross
        put(y,x,''.join(line),border,w)
        if label: put(y,x+2,' '+label+' ',attr(4)|curses.A_BOLD,min(w-4,len(label)+2))
    def sides(y,x,w):
        put(y,x,vbar,border,1); put(y,x+w-1,vbar,border,1)
    def band(y,x,w,text,a=0):
        sides(y,x,w); put(y,x+2,text,a,max(0,w-4))
    ctx=multiprocessing.get_context('fork')
    workdir=tempfile.TemporaryDirectory(prefix="meter-tui-"); path=Path(workdir.name)/"snapshot.json"
    cancel=None; proc=None; data=snapshot('IDLE'); seq=0; view='grid'; order='site'; selected=None; offset=0; note=''; auto_at=None; pending=False; auto_enabled=bool(args.interval); launched_at=0; stop_at=None; final_at=None; last_stamp=None
    def launch():
        nonlocal proc,cancel,data,seq,offset,selected,note,auto_at,pending,launched_at,stop_at,final_at,last_stamp
        if proc is not None:
            proc.join(); proc.close()
        path.unlink(missing_ok=True); cancel=ctx.Event(); seq+=1; data=snapshot('LOADING',message='Starting measurement'); offset=0; selected=None; note=''; auto_at=None; pending=False; stop_at=None; final_at=None; launched_at=time.monotonic(); last_stamp=None
        proc=ctx.Process(target=scan_process,args=(args,path,cancel)); proc.start()
    launch()
    terminal={'DONE','TIMEOUT','STOPPED','ERROR'}
    try:
        while True:
            changed=False
            try:
                stamp=path.stat().st_mtime_ns
                if stamp!=last_stamp:
                    data=json.loads(path.read_text(encoding='utf-8')); changed=True; last_stamp=stamp
            except FileNotFoundError: pass
            now=time.monotonic()
            if changed and data['phase'] in terminal and final_at is None:
                final_at=now
                if auto_enabled and data['phase'] in ('DONE','TIMEOUT','ERROR'):
                    auto_at=now+args.interval
            # Driver startup/navigation or shutdown can hang independently of the site timeout.
            if proc.is_alive() and (now-launched_at>args.timeout+90 or (stop_at is not None and now-stop_at>5) or (final_at is not None and now-final_at>8)):
                kill_scan(proc)
                if data['phase'] not in terminal:
                    data=dict(data,phase='STOPPED' if stop_at is not None else 'ERROR',active=0,message='Worker stopped' if stop_at is not None else 'Driver watchdog timeout; see log')
                final_at=now
                if auto_enabled and data['phase'] in ('DONE','TIMEOUT','ERROR') and auto_at is None: auto_at=now+args.interval
            if not proc.is_alive():
                # Read once after exit, in case the last snapshot arrived after the poll.
                if final_at is None:
                    try:
                        latest=json.loads(path.read_text(encoding='utf-8'))
                        if latest['phase'] in terminal:
                            data=latest; final_at=now
                            if auto_enabled and data['phase'] in ('DONE','TIMEOUT','ERROR'): auto_at=now+args.interval
                    except FileNotFoundError: pass
                if data['phase'] not in terminal:
                    data=dict(data,phase='STOPPED' if stop_at is not None else 'ERROR',active=0,message=f'Worker exited ({proc.exitcode}); see log')
                    if auto_enabled and data['phase']=='ERROR': auto_at=now+args.interval
                if pending or (auto_at is not None and now>=auto_at): launch()
            rows=list(data['rows']); key={'min':'min_ms','avg':'avg_ms','max':'max_ms'}.get(order)
            if key: rows.sort(key=lambda r:(r[key] is None,r[key] if r[key] is not None else math.inf))
            elif order=='city': rows.sort(key=lambda r:shortloc(r).casefold())
            ids=[r['id'] for r in rows]
            if selected not in ids: selected=ids[0] if ids else None
            idx=ids.index(selected) if selected in ids else 0
            h,w=stdscr.getmaxyx(); stdscr.erase()
            if h<18 or w<48:
                put(0,0,'Resize terminal (min 48x18); q quits')
                stdscr.refresh(); k=stdscr.getch()
                if k in (ord('q'),ord('Q'),27): break
                continue
            expected=data['expected'] or len(rows); ok=sum(r['status']=='OK' for r in rows); ended=sum(r['status'] in ('OK','PART','FAIL') for r in rows); failed=sum(r['status'] in ('PART','FAIL') for r in rows); samples=sum(r['sample_count'] for r in rows)
            # Keep cells compact even on extremely wide terminals. Use only as
            # many body rows as necessary; the details follow the final row.
            W=min(w-1,249 if view=='grid' else 124); X=(w-1-W)//2
            cols=max(1,min(8,(W-1)//30)) if view=='grid' else 1
            if view=='grid' and len(rows): cols=min(cols,len(rows))
            edges=[(i*(W-1))//cols for i in range(cols+1)]
            joins=edges[1:-1]
            top=8; capacity=max(1,h-top-8)
            pagecap=capacity*cols
            offset=min(offset,max(0,math.ceil(max(0,len(rows)-pagecap)/cols)*cols))
            if idx<offset: offset=(idx//cols)*cols
            if idx>=offset+pagecap: offset=(idx//cols-capacity+1)*cols
            visible=rows[offset:offset+pagecap]
            body=max(1,math.ceil(len(visible)/cols)); bottom=top+body
            phase=data['phase']; phase_attr=attr(1 if phase=='DONE' else 3 if phase in ('ERROR','TIMEOUT') else 4)|curses.A_BOLD
            rule(0,X,W,tl,tr,label='WORLD PING TEST / Meter.net')
            sides(1,X,W)
            status=f'{phase}  |  Run #{seq}'
            put(1,X+2,status,phase_attr,min(W-4,len(status)))
            elapsed=f'{data["elapsed"]:.1f}s  |  '+('AUTO' if auto_enabled else 'PAUSED' if args.interval else 'SINGLE')
            if W>len(status)+len(elapsed)+6: put(1,X+W-2-len(elapsed),elapsed,attr(4),len(elapsed))
            band(2,X,W,f'Complete {ended}/{expected}   OK {ok}   Fail/Partial {failed}   Active {data["active"]}')
            sides(3,X,W)
            summary=f' {samples}/{expected*10} samples  {ended*100//max(1,expected):3d}%'
            bw=max(5,min(56,W-len(summary)-6)); fill=min(bw,int(bw*ended/max(1,expected)))
            put(3,X+2,solid*fill,attr(1)|curses.A_BOLD,fill)
            put(3,X+2+fill,empty*(bw-fill),attr(4)|curses.A_DIM,bw-fill)
            put(3,X+2+bw,summary,attr(4),min(len(summary),W-bw-4))
            band(4,X,W,f'{view.upper()}  |  Sort: {order}  |  '+(f'Next scan in {max(0,math.ceil(auto_at-time.monotonic()))}s' if auto_at is not None else data['message']))
            rule(5,X,W,tee_l,tee_r,joins,tee_t)
            sides(6,X,W)
            if view=='grid':
                for col in range(cols):
                    x=X+edges[col]+1; cw=edges[col+1]-edges[col]-1
                    put(6,x,'  RTT  '+fit('LOCATION',max(1,cw-13))+' N/10 ',attr(4)|curses.A_BOLD,cw)
                for j in joins: put(6,X+j,vbar,border,1)
            else:
                put(6,X+1,'   MIN    AVG    MAX  N/10 STATE  LOCATION / PROVIDER',attr(4)|curses.A_BOLD,W-2)
            rule(7,X,W,tee_l,tee_r,joins,cross)
            for y in range(top,bottom):
                sides(y,X,W)
                for j in joins: put(y,X+j,vbar,border,1)
            if not visible: put(top,X+2,'Waiting for server list ...',attr(4),W-4)
            for j,r in enumerate(visible):
                y=top+j//cols; col=j%cols; x=X+edges[col]+1; cw=edges[col+1]-edges[col]-1
                sel=r['id']==selected; sa=curses.A_REVERSE if sel else 0
                v=r['min_ms']; n=r['sample_count']; st=r['status']; textloc=shortloc(r)
                if view=='grid':
                    suffix=f'{n:2}/10' if st in ('OK','RUN','PART') else st
                    ca=attr(color(v)+4)|curses.A_BOLD if v is not None else attr(3 if st=='FAIL' else 4)|curses.A_DIM
                    put(y,x,metric(v).rjust(5)+' ',ca,6)
                    put(y,x+6,('>' if sel else ' ')+textloc,sa,cw-12)
                    put(y,x+cw-6,suffix.rjust(5)+' ',sa|attr(3 if st=='FAIL' else 1 if st=='OK' else 0),6)
                else:
                    put(y,x,('>' if sel else ' ')+metric(v).rjust(5)+' ',attr(color(v))|sa|curses.A_BOLD,7)
                    put(y,x+7,f'{metric(r["avg_ms"]):>6} {metric(r["max_ms"]):>6} {n:2}/10 {st:5} ',sa,min(25,cw-7))
                    put(y,x+32,textloc+' | '+r['hosting'],sa,cw-32)
            rule(bottom,X,W,bl,br,joins,tee_b)
            # Independent details and footer panels are directly below results.
            d=bottom+1
            page_label=f'SELECTED  {idx+1}/{len(rows)}' if rows else 'SELECTED'
            rule(d,X,W,tl,tr,label=page_label)
            if rows:
                r=rows[idx]
                band(d+1,X,W,f'{r["id"]} {r["location"]} | {r["hosting"]}',attr(4)|curses.A_BOLD)
                band(d+2,X,W,f'Host: {r["host"] or "-"}:{r["port"] or "-"}  |  Min/Avg/Max: {metric(r["min_ms"])}/{metric(r["avg_ms"])}/{metric(r["max_ms"])} ms')
                band(d+3,X,W,f'Samples ({r["sample_count"]}/10): {r["values_ms"] or "--"}')
            else:
                band(d+1,X,W,'No server selected'); band(d+2,X,W,''); band(d+3,X,W,'')
            rule(d+4,X,W,bl,br)
            # Keep keys directly beneath the dashboard, not at the bottom of an
            # oversized terminal. Split the footer on narrow screens.
            put(d+5,X,'Tab View | o Sort | r Restart | x Stop | s CSV | q Quit',attr(4)|curses.A_BOLD,W)
            tail=note or f'Arrows/PgUp/PgDn Move | Showing {offset+1 if rows else 0}-{offset+len(visible)}/{len(rows)} | RTT: <100 / 100-250 / >250 ms'
            put(d+6,X,tail,0,W)
            stdscr.refresh(); k=stdscr.getch()
            if 65<=k<=90: k+=32
            if k in (ord('q'),27): break
            if k==ord('r'):
                auto_enabled=bool(args.interval)
                if proc.is_alive(): pending=True; cancel.set(); stop_at=time.monotonic(); note='Restart requested...'
                else: launch()
            elif k==ord('x'): auto_enabled=False; pending=False; auto_at=None; cancel.set(); stop_at=time.monotonic(); note='Stopped / auto paused; r resumes'
            elif k==9: view='detail' if view=='grid' else 'grid'; offset=0
            elif k==ord('o'):
                orders=['site','min','avg','max','city']; order=orders[(orders.index(order)+1)%len(orders)]; offset=0
            elif k==ord('s'):
                if not rows: note='No results to save yet'
                else:
                    try:
                        csv_path=Path(args.output_dir)/('world-ping-'+datetime.now().strftime('%Y%m%d-%H%M%S-%f')+'.csv'); csv_path.parent.mkdir(parents=True,exist_ok=True)
                        with csv_path.open('w',encoding='utf-8',newline='') as f:
                            wr=csv.DictWriter(f,fieldnames=FIELDS); wr.writeheader(); wr.writerows(rows)
                        note=f'Saved {len(rows)} rows: {csv_path}'
                    except OSError as e: note=f'Save error: {e}'
            elif rows:
                delta={curses.KEY_UP:-cols,curses.KEY_DOWN:cols,curses.KEY_LEFT:-1,curses.KEY_RIGHT:1,curses.KEY_PPAGE:-pagecap,curses.KEY_NPAGE:pagecap}.get(k)
                if delta is not None: selected=ids[max(0,min(len(ids)-1,idx+delta))]
                elif k==curses.KEY_HOME: selected=ids[0]
                elif k==curses.KEY_END: selected=ids[-1]
    finally:
        if proc is not None:
            cancel.set(); deadline=time.monotonic()+5
            while proc.is_alive() and time.monotonic()<deadline:
                proc.join(timeout=0.1)
            if proc.is_alive(): kill_scan(proc)
            proc.join(timeout=1)
            if not proc.is_alive(): proc.close()
        workdir.cleanup()

def main():
    p=argparse.ArgumentParser(description='Interactive Meter.net World Ping Test (curses TUI)')
    p.add_argument('--timeout',type=int,default=300,help='measurement deadline, seconds')
    p.add_argument('--refresh',type=float,default=0.25,help='snapshot interval, seconds (0.1 to 5)')
    p.add_argument('--interval',type=int,default=0,help='repeat after completion, seconds (0 disables, minimum 30)')
    p.add_argument('--output-dir',default='.',help='CSV save directory')
    p.add_argument('--browser-executable',help='system Chromium path')
    p.add_argument('--demo-html',help='offline animated replay from saved page.html, no remote requests')
    p.add_argument('--log',default='world-ping-tui.log',help='Playwright diagnostic log (append)')
    p.add_argument('--ascii',action='store_true',help='use ASCII borders instead of Unicode')
    p.add_argument('--self-test',action='store_true',help='offline parser checks')
    args=p.parse_args()
    if args.timeout<10 or not 0.1<=args.refresh<=5 or (args.interval!=0 and args.interval<30): p.error('timeout >= 10, refresh 0.1..5, interval 0 or >=30 required')
    if args.self_test:
        raw=[dict(cells=['#1','Japan (JP) / Tokyo','35 139','10 km','Linode','2 ms','7 ms','14 ms','3,13,3,14,3,2,11,3,14,3'],phase='END')]
        r=parse(raw)[0]; assert r['status']=='OK' and r['min_ms']==2 and r['sample_count']==10 and shortloc(r)=='JP: Tokyo'; assert color(100)==2 and color(250)==2 and color(251)==3
        print('Parser and RTT color checks passed'); return 0
    try:
        Path(args.log).parent.mkdir(parents=True,exist_ok=True)
        with open(args.log,'a',encoding='utf-8'): pass
    except OSError as e: p.error(f'Cannot open log: {e}')
    if not sys.stdout.isatty(): p.error('TUI needs an interactive terminal (TTY); do not redirect stdout')
    try:
        fd=os.open('/dev/tty',os.O_RDONLY); os.dup2(fd,0); os.close(fd)
    except OSError as e: p.error(f'Cannot open controlling terminal: {e}')
    try: curses.wrapper(ui,args)
    except KeyboardInterrupt: pass
    return 0
if __name__=='__main__': sys.exit(main())
PY
