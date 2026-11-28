import re
import sys

path = sys.argv[1]
src = open(path, encoding="utf-8").read().splitlines()

depth = 0
in_block_comment = False
for number, line in enumerate(src, start=1):
    cleaned = line
    if in_block_comment:
        if "*/" in cleaned:
            cleaned = cleaned.split("*/", 1)[1]
            in_block_comment = False
        else:
            continue
    cleaned = re.sub(r"/\*.*?\*/", "", cleaned)
    if "/*" in cleaned:
        cleaned = cleaned.split("/*", 1)[0]
        in_block_comment = True
    cleaned = re.sub(r"//.*$", "", cleaned)
    cleaned = re.sub(r"'(?:\\.|[^'\\])*'", "''", cleaned)
    cleaned = re.sub(r'"(?:\\.|[^"\\])*"', '""', cleaned)

    before = depth
    depth += cleaned.count("{") - cleaned.count("}")
    if before == depth and ("{" in cleaned or "}" in cleaned):
        print(f"{number:3} balanced  | {line}")
    elif "{" in cleaned or "}" in cleaned:
        print(f"{number:3} {before}->{depth} | {line}")
print("final depth:", depth)
