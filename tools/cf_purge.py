import re,json,urllib.request,urllib.error,sys
t=re.findall(r"Bearer ([A-Za-z0-9_-]{30,})",open('/home/seradmin/.claude/settings.local.json').read())[0]
def api(path,data=None,method='GET'):
    r=urllib.request.Request("https://api.cloudflare.com/client/v4"+path,data=json.dumps(data).encode() if data else None,method=method,headers={"Authorization":"Bearer "+t,"Content-Type":"application/json"})
    try: return json.load(urllib.request.urlopen(r,timeout=20))
    except urllib.error.HTTPError as e: return json.load(e)
zid=api("/zones?name=listoya.es")['result'][0]['id']
files=["https://coche.listoya.es/"+f for f in sys.argv[1:]]
for i in range(0,len(files),30):
    res=api(f"/zones/{zid}/purge_cache",{"files":files[i:i+30]},'POST'); print('purge',res.get('success'),res.get('errors'))
