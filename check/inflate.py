import sys,zlib,struct
i,o=sys.stdin.buffer,sys.stdout.buffer
while True:
    h=i.read(5)
    if len(h)<5: break
    n,m=struct.unpack('<IB',h); d=i.read(n)
    r=zlib.decompress(d,-15 if m==1 else 47)
    open(sys.argv[1],'wb').write(r); o.write(b'%d\n'%len(r)); o.flush()
