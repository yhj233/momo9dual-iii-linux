#!/usr/bin/env python3
QML = '/usr/share/lomiri/qml/OrientedShell.qml'
t = open(QML).read()
old = """                        if (v > 0)
                            root.a23DbOrientation = v"""
new = """                        if (v > 0 && v !== root.a23DbOrientation) {
                            root.a23DbOrientation = v
                            console.log("A23ROT " + v)
                        }"""
if 'A23ROT' in t:
    print('already')
else:
    assert old in t
    open(QML,'w').write(t.replace(old,new,1))
    print('log added')
