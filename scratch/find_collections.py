import os
import re

collections = set()
pattern = re.compile(r'\.collection\([\'"]([^\'"]+)[\'"]')

for root, dirs, files in os.walk('lib'):
    for file in files:
        if file.endswith('.dart'):
            filepath = os.path.join(root, file)
            with open(filepath, 'r', encoding='utf-8', errors='ignore') as f:
                content = f.read()
                matches = pattern.findall(content)
                for m in matches:
                    collections.add(m)

print(f"Total discovered collections: {len(collections)}")
for c in sorted(collections):
    print(f" - {c}")
