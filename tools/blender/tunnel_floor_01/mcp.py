import json
from pathlib import Path
import socket
import sys


if len(sys.argv)>1:
    code=sys.argv[1]
else:
    script=Path(__file__).with_name('assemble.py').resolve()
    code=("import sys\nfor name in ('plan','forms','structure','furnish'):\n    sys.modules.pop(name, None)\n"
          f"exec(compile(open({str(script)!r}).read(), {str(script)!r}, 'exec'), {{'__file__': {str(script)!r}}})")
with socket.create_connection(('127.0.0.1',9876),timeout=5) as conn:
    conn.settimeout(240)
    conn.sendall(json.dumps({'type':'execute_code','params':{'code':code}}).encode())
    response=bytearray()
    while chunk:=conn.recv(65536):
        response.extend(chunk)
        try:
            result=json.loads(response)
        except ValueError:
            continue
        if result['status']!='success':
            raise SystemExit(result['message'])
        print(result['result']['result'])
        break
    else:
        raise SystemExit('Blender MCP disconnected before completing the request')
