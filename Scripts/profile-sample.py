"""Turns a `sample` report into CPU attribution: where busy (non-waiting) samples fall, all threads."""
import re, sys
from collections import Counter
WAIT = re.compile(r'mach_msg|__workq_kernreturn|kevent|__psynch|semaphore_wait|__ulock_wait|__semwait|start_wqthread|_pthread_wqthread|__select|__read_nocancel|dispatch_sig_thread|nanosleep|__sigsuspend')
lines = open(sys.argv[1]).read().split('\n')
start = next(i for i, l in enumerate(lines) if l.startswith('Call graph:'))
end = next(i for i, l in enumerate(lines) if i > start and l.startswith('Total number in stack'))
nodes = []  # (depth, count, name, lib)
for l in lines[start + 1:end]:
    m = re.match(r'^([\s+!:|]*)(\d+) (.*?)(?:  \(in ([^)]+)\))?(?: \+ .*)?$', l)
    if m: nodes.append([len(m.group(1)), int(m.group(2)), m.group(3), m.group(4) or '?'])
total_per_thread = max(n[1] for n in nodes if 'Thread_' in n[2])
bylib, marks = Counter(), Counter()
MARK = [('canvas closures (Lyricly drawing code)', r'CanvasDisplayList\.updateValue'),
        ('RenderBox display (rasterise/encode)', r'RBLayer display|RB::DisplayList::render\('),
        ('SwiftUI view graph update', r'GraphHost\.flushTransactions|ViewGraph.*updateOutputs|AG::Graph::UpdateStack::update|ViewRendererHost.*render'),
        ('CoreAnimation commit', r'CA::Transaction::commit'),
        ('timers and snapshot hand-off', r'LyricPlayer\.(scheduleTimer|startPresentationClock|refreshSpotify)|LyricSnapshotStore'),
        ('Spotify read (AppleScript)', r'readCurrentTrackSynchronously'),
        ('text layout / CoreText', r'CTLine|CTFont|TextLayout|NSLayoutManager|CoreText')]
stack = []
busy = 0
lyr = Counter()
for i, (d, n, name, lib) in enumerate(nodes):
    while stack and stack[-1][0] >= d: stack.pop()
    stack.append((d, name, lib))
    kids = 0
    j = i + 1
    while j < len(nodes) and nodes[j][0] > d:
        if nodes[j][0] == min(x[0] for x in nodes[i + 1:j + 1]): pass
        j += 1
    # direct children are the nodes at the smallest depth greater than d before the subtree ends
    sub = nodes[i + 1:j]
    if sub:
        cd = min(x[0] for x in sub)
        kids = sum(x[1] for x in sub if x[0] == cd)
    self_n = n - kids
    if self_n <= 0 or WAIT.search(name) or 'Thread_' in name: continue
    busy += self_n
    bylib[lib] += self_n
    path = ' > '.join(x[1] for x in stack)
    for label, pattern in MARK:
        if re.search(pattern, path): marks[label] += self_n
    own = [x[1] for x in stack if x[2] == 'Lyricly' and 'Lyricly_main' not in x[1] and 'thunk' not in x[1]]
    if own: lyr[own[-1][:90]] += self_n
print(f"samples per thread: {total_per_thread}; busy samples (all threads): {busy} = {busy * 100 / total_per_thread:.0f}% of one core")
print("\nbusy time by library (self):")
for lib, n in bylib.most_common(12): print(f"  {n * 100 / total_per_thread:5.1f}%  {lib}")
print("\nbusy time under (inclusive, overlapping):")
for label, n in marks.most_common(): print(f"  {n * 100 / total_per_thread:5.1f}%  {label}")
print("\ninnermost Lyricly function on the stack:")
for name, n in lyr.most_common(12): print(f"  {n * 100 / total_per_thread:5.1f}%  {name}")
