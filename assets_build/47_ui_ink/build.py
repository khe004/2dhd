import json,re,base64,subprocess
s=open('index.src.html').read()
d=json.load(open('/home/user/2dhd/demos/godot-cuihu/data/martial_meridians.json'))
D={'meridians':{m['meridian_id']:m for m in d['meridians']}}
s=s.replace('/*DATA*/',json.dumps(D,ensure_ascii=False)).replace('/*PTS*/',open('pts.json').read())
txt=''.join(sorted(set(s)|set(map(chr,range(32,127)))));open('t.txt','w').write(txt)
css=''
for f,n in[('MaShanZheng-Regular.ttf','MSZ'),('WenKai-Medium.ttf','WK')]:
    subprocess.run(['pyftsubset','f/'+f,'--text-file=t.txt','--flavor=woff2',f'--output-file={n}.woff2'],check=True)
    css+=f"@font-face{{font-family:{n};src:url(data:font/woff2;base64,{base64.b64encode(open(n+'.woff2','rb').read()).decode()})}}\n"
s=s.replace('/*FONTS*/',css)
import os,shutil
os.makedirs('site',exist_ok=True);open('site/index.html','w').write(s)
for f in set(re.findall(r'[\w]+\.webp',s))|{f's_{k}.webp' for k in['sit','ren','du','yang','yin','dai','chong']}:
    if os.path.exists(f): shutil.copy(f,'site/'+f)
