"""Run the embedded portal with a local SQLite adapter, without AWS credentials."""
import pathlib, textwrap, sqlite3, threading, json, urllib.request, sys, tempfile
from http.server import ThreadingHTTPServer
src = pathlib.Path(__file__).with_name('portal.yaml').read_text()
src = textwrap.dedent(src.split("app.py <<'PY'\n")[1].split('\n            PY\n')[0])
compile(src,'app.py','exec')
tmp=tempfile.TemporaryDirectory()
class Cursor(sqlite3.Cursor):
    def execute(self,statement,args=()):
        return super().execute(statement.replace('%s','?'),args)
class Connection(sqlite3.Connection):
    def cursor(self):
        return super().cursor(Cursor)
    def __exit__(self,*args):
        super().__exit__(*args)
        self.close()
def local():
    return sqlite3.connect(tmp.name+'/fest.db',factory=Connection,isolation_level=None)
src=src.replace("open('instance').read()", "'practice'").replace('import pymysql','').replace("open('zone').read()","'LOCAL'").replace('with database() as db:\n    db.cursor()', 'database=local\nwith database() as db:\n    db.cursor()')
src=src.split("ThreadingHTTPServer((''")[0].replace('UC01 • AWS Mumbai','OFFLINE PRACTICE').replace('MySQL connected','SQLite connected')
exec(src)
test='--test' in sys.argv
if not test:
    print('Offline practice only. Open http://127.0.0.1:8080',flush=True)
    ThreadingHTTPServer(('127.0.0.1',8080),App).serve_forever()
import io
class Request:
    def __init__(self,raw):
        self.raw=raw
        self.response=io.BytesIO()
    def makefile(self,*args):return io.BytesIO(self.raw)
    def sendall(self,data):self.response.write(data)
def call(path,post=False,status=200):
    method='POST' if post else 'GET'
    req=Request(f'{method} {path} HTTP/1.0\r\n\r\n'.encode())
    App(req,('127.0.0.1',1),None)
    header,body=req.response.getvalue().split(b'\r\n\r\n',1)
    assert int(header.split()[1])==status
    return body
page_test=call('/')
assert b'Campus Pulse' in page_test and b'Test Load Balancing' in page_test
assert b'__PAGE_NODE__' not in page_test
for _ in range(10):
    data=json.loads(call('/counts'))
    assert data['node'].encode() in page_test and data['count']==[0,0,0]
assert call('/health')==b'ok'
assert json.loads(call('/counts'))['count']==[0,0,0]
assert len({json.loads(call('/join/'+str(i),True))['ticket'] for i in (0,1,2,2)})==4
assert json.loads(call('/counts'))['count']==[1,1,2]
call('/join/9',True,400)
assert call('/preview')==b'preview'
print('PASS | local SQLite | page, health, 4 unique passes, counts, invalid event, preview')
