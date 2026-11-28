import zipfile, re, sys

jar = '/opt/mc/minecraft.jar'
z = zipfile.ZipFile(jar)

hits = []
for n in z.namelist():
    if not n.endswith('.class'):
        continue
    d = z.read(n)
    if b'fullscreen' in d.lower():
        hits.append(n)
print('classes containing "fullscreen":', hits[:8])

d = z.read('net/minecraft/client/Minecraft.class')
keys = ('fullscreen', '854', '480', 'options', 'window')
for s in re.findall(rb'[\x20-\x7e]{3,40}', d):
    t = s.decode()
    if any(k in t.lower() for k in keys):
        print('CONST:', t)
