"""Static audit for the Dart sources - run before every push.

    python3 tool/static_audit.py app ""

Exit code 0 means clean; 1 means at least one real problem.

WHY THIS EXISTS
Two consecutive releases shipped a token declared on AppSizes while call sites
asked AppSpacing for it (toolTileGap, then toolTilePadV/toolTileArtGap/
toolTileNameGap). The second time happened because the replacement audit never
actually implemented the Class.member check - it only appeared to.

CHANGELOG

v2 (current)
  + [1] Class.member resolution IMPLEMENTED. Resolves every AppClass.member
        against the class the member is declared on, and names the real owner
        when it is wrong.
  + static METHODS count as members (AppMotion.resolve was falsely flagged).
  + ${...} interpolation masked as spaces. Emitting the literal characters
        injected an unmatched brace, inflating bracket depth and producing
        false UNCLOSED reports on every file with an interpolation.
  + generated .g.dart files skipped; build_runner formatting is not ours.
  + duplicate NAMES are a warning, not a failure: AppRadius.thumbWell (a
        radius) and AppSizes.thumbWell (a box) are different concepts that
        share a word and are both used correctly.

PROVEN BY INJECTION, not by assertion:
  * rename toolTilePadV          -> 3 INVALID, each with file:line
  * move toolTilePadV to AppSizes -> 3 INVALID, each saying "declared on
                                     AppSizes" - the exact defect
A checker that only ever prints clean has not been tested.

"""
import re
import sys
import pathlib
import collections


def lex(src):
    """Mask strings and comments, preserving length and newlines.

    Handles adjacent string literals, raw strings, triple-quoted strings,
    nested block comments, and ${...} interpolation spanning newlines — the
    last of which v1 got wrong, producing false positives on
    app_bottom_nav_test.dart.
    """
    i, n, out = 0, len(src), []
    depth_stack = []            # interpolation brace depth
    while i < n:
        c = src[i]
        if c == '/' and i + 1 < n and src[i + 1] == '/':
            while i < n and src[i] != '\n':
                out.append(' ')
                i += 1
            continue
        if c == '/' and i + 1 < n and src[i + 1] == '*':
            d = 1
            out.append('  ')
            i += 2
            while i < n and d:
                if src[i:i + 2] == '/*':
                    d += 1
                    out.append('  ')
                    i += 2
                elif src[i:i + 2] == '*/':
                    d -= 1
                    out.append('  ')
                    i += 2
                else:
                    out.append('\n' if src[i] == '\n' else ' ')
                    i += 1
            continue
        if c in 'rR' and i + 1 < n and src[i + 1] in '\'"':
            out.append(' ')
            i += 1
            c = src[i]
        if c in '\'"':
            q = c
            tri = src[i:i + 3] == q * 3
            if tri:
                out.extend('   ')
                i += 3
            else:
                out.append(' ')
                i += 1
            while i < n:
                if src[i] == '\\':
                    out.extend('  ')
                    i += 2
                    continue
                if tri and src[i:i + 3] == q * 3:
                    i += 3
                    out.extend('   ')
                    break
                if not tri and src[i] == q:
                    out.append(' ')
                    i += 1
                    break
                # interpolation: emit braces so depth tracking stays sane
                if src[i] == '$' and i + 1 < n and src[i + 1] == '{':
                    # Mask as SPACES, not as the literal '${'. Emitting the real
                    # characters put a '{' into `out` with no matching '}', which
                    # inflated bracket depth and produced false UNCLOSED reports
                    # on every file containing an interpolation.
                    out.extend('  ')
                    i += 2
                    d = 1
                    while i < n and d:
                        if src[i] == '{':
                            d += 1
                            out.append(' ')
                        elif src[i] == '}':
                            d -= 1
                            out.append(' ')
                        else:
                            out.append('\n' if src[i] == '\n' else ' ')
                        i += 1
                    continue
                out.append('\n' if src[i] == '\n' else ' ')
                i += 1
            continue
        out.append(c)
        i += 1
    return ''.join(out)


def class_members(paths):
    """Map ClassName -> set(static member names), declared per class block."""
    members = collections.defaultdict(set)
    owners = collections.defaultdict(set)   # member -> classes declaring it
    for p in paths:
        src = p.read_text()
        m = lex(src)
        for mm in re.finditer(r'^abstract final class (\w+)\s*\{', m, re.M):
            name = mm.group(1)
            # brace-match the class body
            start = m.index('{', mm.end() - 1)
            d = 0
            for k in range(start, len(m)):
                if m[k] == '{':
                    d += 1
                elif m[k] == '}':
                    d -= 1
                    if d == 0:
                        end = k
                        break
            body = src[start:end]
            # static const fields
            for d2 in re.finditer(
                    r'static const [\w<>?, ]+?\s(\w+)\s*[=;]', body):
                members[name].add(d2.group(1))
                owners[d2.group(1)].add(name)
            # static METHODS and non-const static fields (e.g. AppMotion.resolve)
            for d2 in re.finditer(
                    r'static\s+(?:[\w<>?, ]+?)\s(\w+)\s*\(', body):
                members[name].add(d2.group(1))
                owners[d2.group(1)].add(name)
            for d2 in re.finditer(
                    r'static\s+(?:final|const)?\s*[\w<>?, ]+?\s(\w+)\s*=', body):
                members[name].add(d2.group(1))
                owners[d2.group(1)].add(name)
    return members, owners


TOKEN_CLASSES = ('AppColors', 'AppSpacing', 'AppSizes', 'AppRadius',
                 'AppTypography', 'AppBreakpoints', 'AppMotion')


def check_member_resolution(root, theme_files):
    members, owners = class_members(theme_files)
    problems = []
    for p in sorted(root.rglob('*.dart')):
        for ln, line in enumerate(p.read_text().splitlines(), 1):
            code = line.split('//')[0]
            for mm in re.finditer(
                    r'\b(' + '|'.join(TOKEN_CLASSES) + r')\.(\w+)', code):
                cls, mem = mm.group(1), mm.group(2)
                declared = members.get(cls, set())
                if mem in declared:
                    continue
                actual = sorted(owners.get(mem, []))
                problems.append(
                    (p, ln, '%s.%s' % (cls, mem),
                     'declared on %s' % (', '.join(actual) if actual else 'NO CLASS')))
    return problems, members


NO_CONST = {
    'Container', 'Semantics', 'InkWell', 'GestureDetector', 'Builder',
    'LayoutBuilder', 'StatefulBuilder', 'AnimatedBuilder', 'FutureBuilder',
    'StreamBuilder', 'ValueListenableBuilder', 'ListenableBuilder', 'Focus',
    'MouseRegion', 'NotificationListener', 'TextField', 'TextFormField',
    'ListView', 'Scrollbar', 'IconButton', 'OutlinedButton', 'ElevatedButton',
    'FilledButton', 'TextButton', 'Scaffold', 'AppBar', 'CustomScrollView',
    'MediaQuery', 'Navigator', 'Overlay', 'Image', 'AssetImage',
    'StringBuffer', 'StateError', 'TabController', 'PageController',
    'ScrollController', 'TextEditingController', 'AnimatedContainer',
    'AnimatedOpacity', 'AnimatedSwitcher', 'AnimatedPadding',
}
ARITY = {'testWidgets': 2, 'test': 2, 'group': 2}
CTRL = re.compile(r'\b(if|while|for|switch|catch)\s*$')


def pair_map(m):
    st, mt = [], {}
    for i, ch in enumerate(m):
        if ch in '([{':
            st.append(i)
        elif ch in ')]}':
            if st:
                mt[i] = st.pop()
    return mt


def main():
    root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else '.')
    only = sys.argv[2] if len(sys.argv) > 2 else ''
    theme = sorted(pathlib.Path(root).glob('lib/core/theme/*.dart')) + \
        sorted(pathlib.Path(root).glob('lib/core/constants/*.dart'))

    members, owners = class_members(theme)
    print('classes parsed: %d' % len(members))
    for c in sorted(members):
        print('  %-16s %d members' % (c, len(members[c])))

    problems, _ = check_member_resolution(root, theme)
    dupes = [(k, v) for k, v in owners.items() if len(v) > 1]
    print('\n[1] Class.member resolution: %d INVALID (must be 0); %d duplicate-name warning(s)'
          % (len(problems), len(dupes)))
    for p, ln, ref, why in problems:
        print('    INVALID %s:%d  %s -> %s' % (p, ln, ref, why))
    for k, v in dupes:
        # A duplicate NAME across classes is legal Dart and not automatically a
        # defect: AppRadius.thumbWell (10dp corner radius) and AppSizes.thumbWell
        # (42dp box) are two different concepts that share a word, and both are
        # used correctly in project_tile.dart. What actually protects us is the
        # resolution check above, which catches a call site naming the wrong
        # class. So this is a WARNING and does not fail the audit.
        print('    WARNING duplicate name %s on %s (verify each call site)'
              % (k, sorted(v)))

    # Generated code is produced by build_runner, not authored here, and its
    # formatting is not ours to satisfy.
    files = [p for p in root.rglob('*.dart')
             if only in str(p) and not p.name.endswith('.g.dart')]
    other = 0
    for p in files:
        src = p.read_text()
        m = lex(src)
        mt = pair_map(m)

        d = 0
        for i, ch in enumerate(m):
            if ch in '([{':
                d += 1
            elif ch in ')]}':
                d -= 1
                if d < 0:
                    print('    BRACKET %s:%d' % (p, src[:i].count('\n') + 1))
                    other += 1
                    d = 0
        if d:
            print('    UNCLOSED %s' % p)
            other += 1

        for name, want in ARITY.items():
            for mm in re.finditer(r'(?<![\w.])' + name + r'\s*\(', m):
                oi = mm.end() - 1
                depth, args, start = 0, [], oi
                for k in range(oi, len(m)):
                    ch = m[k]
                    if ch in '([{':
                        depth += 1
                    elif ch in ')]}':
                        depth -= 1
                        if depth == 0:
                            args.append((start + 1, k))
                            break
                    elif ch == ',' and depth == 1:
                        args.append((start + 1, k))
                        start = k
                lead = 0
                for a, b in args:
                    seg = src[a:b].strip()
                    if re.fullmatch(r"'(?:[^'\\]|\\.)*'|\"(?:[^\"\\]|\\.)*\"",
                                    seg, re.S):
                        lead += 1
                    else:
                        break
                if lead > want:
                    print('    ARITY %s:%d %s %d leading strings (max %d)'
                          % (p, src[:mm.start()].count('\n') + 1, name, lead, want))
                    other += 1

        for close, oi in sorted(mt.items()):
            if m[close] != ')' or '\n' not in m[oi:close]:
                continue
            if CTRL.search(m[:oi].rstrip()) or m[:oi].rstrip().endswith('=>'):
                continue
            j = close - 1
            while j > oi and m[j] in ' \t\n':
                j -= 1
            if m[j] in '}])' or m[j] == '(' or m[j] == ',':
                continue
            print('    COMMA %s:%d' % (p, src[:close].count('\n') + 1))
            other += 1

        for mm in re.finditer(r'const\s+([A-Z]\w*)\s*\(', src):
            if mm.group(1) in NO_CONST:
                print('    CONST %s:%d %s has no const constructor'
                      % (p, src[:mm.start()].count('\n') + 1, mm.group(1)))
                other += 1

    print('\n[2-5] syntax/arity/comma/const across %d files: %d problems'
          % (len(files), other))
    total = len(problems) + other
    print('TOTAL: %d' % total)
    return 1 if total else 0


if __name__ == '__main__':
    sys.exit(main())
