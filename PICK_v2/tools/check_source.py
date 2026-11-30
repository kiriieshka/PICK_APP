"""Lightweight delimiter/import check. NOT a Dart parser or compiler."""
from pathlib import Path
import re, sys
root=Path(__file__).resolve().parents[1]
errors=[]
for file in root.rglob('*.dart'):
    text=file.read_text(); stack=[]; i=0; pairs={')':'(',']':'[','}':'{'}
    # Strings are skipped, including interpolation bodies; this is intentionally conservative.
    while i<len(text):
        ch=text[i]
        if text.startswith('//',i):
            n=text.find('\n',i); i=len(text) if n<0 else n+1; continue
        if text.startswith('/*',i):
            n=text.find('*/',i+2); i=len(text) if n<0 else n+2; continue
        if ch in "\"'":
            quote=ch;i+=1
            while i<len(text):
                if text[i]=='\\':i+=2;continue
                if text.startswith('${',i):
                    # Skip interpolation expression with nested braces and quoted literals.
                    i+=2;depth=1
                    while i<len(text) and depth:
                        if text[i] in "\"'":
                            q=text[i];i+=1
                            while i<len(text) and text[i]!=q:
                                i+=2 if text[i]=='\\' else 1
                            i+=1;continue
                        if text[i]=='{':depth+=1
                        elif text[i]=='}':depth-=1
                        i+=1
                    continue
                if text[i]==quote:i+=1;break
                i+=1
            continue
        if ch in '([{':stack.append((ch,i))
        elif ch in pairs:
            if not stack or stack[-1][0]!=pairs[ch]:errors.append(f'{file.relative_to(root)}:{text.count(chr(10),0,i)+1}: unexpected {ch}; stack {stack[-3:]}');break
            stack.pop()
        i+=1
    else:
        if stack:errors.append(f'{file.relative_to(root)}: unclosed {stack[-5:]}')
    for name in re.findall(r"import '([^']+)'",text):
        if not name.startswith(('package:','dart:')) and not (file.parent/name).exists():errors.append(f'{file}: missing import {name}')
print('\n'.join(errors) if errors else 'Delimiter and local import checks passed (not compilation).')
sys.exit(bool(errors))
