import zipfile, re, sys

JAR = "/opt/mc/minecraft.jar"
z = zipfile.ZipFile(JAR)

# 找出所有含 viewDistance 的类
hits = []
for n in z.namelist():
    if not n.endswith(".class"):
        continue
    d = z.read(n)
    if b"viewDistance" in d:
        hits.append(n)

print("CLASSES_WITH_viewDistance:", hits)

for n in hits:
    d = z.read(n)
    strs = [x.decode("latin1") for x in re.findall(rb"[ -~]{4,32}", d)]
    print("=====", n)
    for t in strs:
        print("  ", repr(t))
