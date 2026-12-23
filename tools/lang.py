# 查漏：代码里的中文有没有写英文（assets/en.json）。用法：python3 tools/lang.py
import json,re,os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'))
D=json.load(open('assets/en.json'))['strings']
K=[]
def scan(s,i):
    j=i+1;key='';n=0
    while True:
        c=s[j]
        if c=='"': return key,j+1
        if s.startswith('\\(',j):
            d=1;k=j+2
            while d:
                if s[k]=='"': _,k=scan(s,k); continue
                d+=(s[k]=='(')-(s[k]==')'); k+=1
            key+='{%d}'%n;n+=1;j=k;continue
        if c=='\\': key+={'n':'\n','"':'"','\\':'\\','t':'\t'}[s[j+1]]; j+=2; continue
        key+=c;j+=1
for f in sorted(x for x in os.listdir('.') if x.endswith('.swift')):
    for l in open(f):
        l=re.sub(r'(^|\s)//.*$','',l)
        i=0
        while '"' in l[i:]:
            i=l.index('"',i); k,i=scan(l,i)
            if re.search('[\u4e00-\u9fff]',k) and k!='中文': K.append(k)
K+=['小键盘 %d'%i for i in range(10)]
K=list(dict.fromkeys(K))
print('没有英文:',json.dumps([k for k in K if k not in D],ensure_ascii=False))
print('已不用:',[k for k in D if k not in K])
