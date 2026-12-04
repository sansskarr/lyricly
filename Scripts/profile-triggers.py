import re, sys
from collections import Counter
WAIT = re.compile(r'mach_msg|__workq_kernreturn|kevent|__psynch|semaphore_wait|__ulock_wait|__semwait|start_wqthread$|_pthread_wqthread$|__select|__read_nocancel|dispatch_sig_thread|nanosleep|__sigsuspend')
KEYS = [('run loop observers (CA commit)', r'__CFRunLoopDoObservers'), ('run loop timers', r'__CFRunLoopDoTimers'), ('run loop blocks', r'__CFRunLoopDoBlocks'),
        ('run loop source0', r'__CFRunLoopDoSource0'), ('run loop source1', r'__CFRunLoopDoSource1'), ('main queue', r'_dispatch_main_queue'),
        ('swift task', r'completeTaskWithClosure|runJobInEstablishedExecutorContext'), ('dispatch queue', r'_dispatch_lane|_dispatch_workloop|_dispatch_root_queue|_dispatch_client_callout')]
def analyse(path):
    lines = open(path).read().split('\n')
    start = next(i for i, l in enumerate(lines) if l.startswith('Call graph:'))
    end = next(i for i, l in enumerate(lines) if i > start and l.startswith('Total number in stack'))
    nodes = []
    for l in lines[start + 1:end]:
        m = re.match(r'^([\s+!:|]*)(\d+) (.*?)(?:  \(in ([^)]+)\))?(?: \+ .*)?$', l)
        if m: nodes.append((len(m.group(1)), int(m.group(2)), m.group(3)))
    per = max(n[1] for n in nodes if 'Thread_' in n[2])
    groups = Counter(); stack = []
    for i, (d, n, name) in enumerate(nodes):
        while stack and stack[-1][0] >= d: stack.pop()
        stack.append((d, name))
        j = i + 1
        while j < len(nodes) and nodes[j][0] > d: j += 1
        sub = nodes[i + 1:j]
        kids = sum(x[1] for x in sub if x[0] == min(y[0] for y in sub)) if sub else 0
        self_n = n - kids
        if self_n <= 0 or WAIT.search(name) or 'Thread_' in name: continue
        head = next((x[1] for x in stack if 'Thread_' in x[1]), '?')
        thread = 'main' if 'Main Thread' in head or 'main-thread' in head else (re.search(r'DispatchQueue_\d+: (\S+)', head).group(1) if 'DispatchQueue' in head else 'worker thread')
        path_ = ' > '.join(x[1] for x in stack)
        key = next((label for label, k in KEYS if re.search(k, path_)), 'other')
        detail = ''
        if key.startswith('run loop observers'):
            detail = ' / ' + ('canvas closures' if 'CanvasDisplayList' in path_ else 'SwiftUI graph' if 'GraphHost' in path_ or 'ViewGraph' in path_ or 'AG::' in path_ else 'RenderBox' if 'RBLayer' in path_ or 'RB::' in path_ else 'CoreAnimation other')
        elif key == 'run loop timers':
            detail = ' / ' + ('LyricPlayer' if 'LyricPlayer' in path_ else 'SwiftUI' if 'SwiftUI' in path_ or 'AG::' in path_ or 'GraphHost' in path_ else 'other')
        groups[f"{thread[:42]} · {key}{detail}"] += self_n
    print(f"\n{path.split('/')[-1]}: busy {sum(groups.values()) * 100 / per:.0f}% of a core")
    for k, v in groups.most_common(16): print(f"  {v * 100 / per:5.1f}%  {k}")
for p in sys.argv[1:]: analyse(p)
