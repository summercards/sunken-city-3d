"""Run the authoring script through the already connected local Blender MCP."""
from pathlib import Path
import subprocess
import sys

here = Path(__file__).resolve().parent
script = here/'author.py'
modules = ('plan','geometry','forms','layout','details','exterior','furniture','plants')
code = f"""import sys
for name in {modules!r}:
    sys.modules.pop(name, None)
path={str(script)!r}
exec(compile(open(path, encoding='utf-8').read(), path, 'exec'), {{'__file__': path}})
"""
subprocess.run([sys.executable,str(here.parent/'tunnel_floor_01/mcp.py'),code],check=True)
