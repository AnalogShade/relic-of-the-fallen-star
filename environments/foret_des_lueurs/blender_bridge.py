import sys, json
sys.path.insert(0, r'C:\Users\Utilisateur\.codex\mcp\blender_mcp\mcp')
from blmcp.tools_helpers.connection import send_code
code = sys.stdin.read() if len(sys.argv)<2 else open(sys.argv[1],encoding='utf-8-sig').read()
print(json.dumps(send_code(code,False),ensure_ascii=True))
