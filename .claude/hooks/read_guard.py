# PreToolUse hook on Read and Bash / PowerShell: blocks reading a text file over 10 KB in more than MAX_LINES lines.
# The shell part covers the common commands (cat, type, Get-Content, less, more); it is a reminder, not a wall.
import json, os, re, sys

LIMIT = 10 * 1024  # bytes
MAX_LINES = 300
SKIP = ('.png', '.jpg', '.jpeg', '.gif', '.bmp', '.webp', '.pdf', '.ipynb')  # handled by Read itself
TEXT = ('.ms', '.mcr', '.py', '.md', '.json', '.txt', '.log', '.ps1')
READERS = r'(?:cat|bat|less|more|type|gc|get-content)'
WORD = re.compile(r'"[^"]*"|\'[^\']*\'|[^\s"\']+')


def too_big(path):
    return os.path.isfile(path) and os.path.getsize(path) > LIMIT


def local_path(path, cwd):
    drive = re.match(r'^/([a-zA-Z])/', path)  # Git Bash form
    if drive:
        path = f'{drive.group(1)}:/{path[3:]}'
    return os.path.join(cwd, os.path.expanduser(path))


def shell_file(command, cwd):  # first big text file dumped whole, or None
    if '<<' in command:  # a heredoc writes a file
        return None
    for part in re.split(r'&&|\|\||[;\n]', command):
        if '|' in part:  # piped on: filtered or counted, only the result is read
            continue
        words = [w.strip('"\'') for w in WORD.findall(part)]
        if not words:
            continue
        if words[0] == 'cd' and len(words) > 1:
            cwd = local_path(words[1], cwd)
            continue
        if '>' in part or not re.fullmatch(READERS, words[0], re.I):
            continue
        if re.search(r'-(totalcount|tail|head|first)\b', part, re.I):
            continue
        for word in words[1:]:
            path = local_path(word, cwd)
            if path.lower().endswith(TEXT) and too_big(path):
                return path
    return None


data = json.load(sys.stdin)
args = data.get('tool_input', {})
if data.get('tool_name') == 'Read':
    path = args.get('file_path', '')
    small = 0 < int(args.get('limit') or 0) <= MAX_LINES
    blocked = None if small or path.lower().endswith(SKIP) or not too_big(path) else path
else:
    blocked = shell_file(args.get('command', ''), data.get('cwd') or os.getcwd())
if blocked:
    size = os.path.getsize(blocked) // 1024
    sys.stderr.write(f'{os.path.basename(blocked)} is {size} KB: grep -n for what you need, then Read with offset and limit (at most {MAX_LINES} lines).\n')
    sys.exit(2)
