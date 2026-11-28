#!/usr/bin/env python3
"""Remove the A23D diagnostic timer, keep everything else."""
QML = '/usr/share/lomiri/qml/OrientedShell.qml'
t = open(QML).read()
start = t.find('    // A23 diagnostics: print only when something changes')
end = t.find('    property bool orientationLocked: OrientationLock.enabled')
if start < 0 or end < 0:
    print('diagnostics already gone' if 'A23D' not in t else 'anchors missing')
    raise SystemExit
open(QML, 'w').write(t[:start] + t[end:])
print('diagnostics removed, A23D left:', t[:start].count('A23D') + t[end:].count('A23D'))
