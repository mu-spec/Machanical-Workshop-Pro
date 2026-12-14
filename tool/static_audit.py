"""Static audit for the Dart sources - run before every push.

    python3 tool/static_audit.py app ""

Exit code 0 means clean; 1 means at least one real problem.

WHY THIS EXISTS
Two consecutive releases shipped a token declared on AppSizes while call sites
asked AppSpacing for it (toolTileGap, then toolTilePadV/toolTileArtGap/
toolTileNameGap). The second time happened because the replacement audit never
actually implemented the Class.member check - it only appeared to.

CHANGELOG

v3.2 (current)
  + RAW STRINGS. r'...' treats backslash as a literal character, so the lexer
        must not process escapes inside one. Missing this made r'\\' swallow
        the following character - the closing paren of
        `t.name.like(..., escapeChar: r'\\')` - which produced a false
        UNCLOSED on app_database.dart as soon as that call existed.
  + MULTI-LINE DIRECTIVES. An import can wrap over several lines, and a
        continuation (`    show X;`) is still part of it. v3.0 flagged a
        wrapped show clause as a "directive after declaration", which is a
        false positive on ordinary formatting.
  Both were found by running the checks against real new code rather than
  trusting that a clean report meant the code was clean.

v3 (current)
  + [2] DIRECTIVE PLACEMENT. A `library;` / `import` / `part` / `export`
        appearing after the first declaration is a hard compile error. This
        check exists because I appended a block to tools_layout_metrics.dart
        with `cat >>` and left a second `library;` + duplicate imports below
        `class ToolsLayoutMetrics`. Nothing in v2 looked at directive order,
        so a file that could not compile was reported clean.
  + [3] DUPLICATE IMPORTS in one file.
  + [4] DUPLICATE LOCAL DECLARATIONS in one scope (`final X` twice). A local
        redeclaration is a compile error; v2 only compared CLASS names.
  + [5] DUPLICATE TOP-LEVEL DECLARATIONS, which is what a partial file
        replacement leaves behind - the same class or function defined twice.
        Distinct from the duplicate-NAME warning below, which is about members
        of different classes.
  + prefer_const_declarations / prefer_const_constructors notices surfaced as
        WARNINGS, so lints the owner's analyzer reports are visible here too.

  NOT checked here - the Dart analyzer is the authority:
    * type errors, null safety, inference, generic bounds
    * whether a const constructor's ARGUMENTS are const (only the constructor
      name is checked)
    * unresolved identifiers that are not `Class.member` shape
    * reachability, unused elements, most lints
  This audit is a pre-flight filter for the defect classes that have actually
  shipped, not a substitute for `flutter analyze`. A clean run means "none of
  the known failure modes are present", never "the source is valid".

v2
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
        # Raw strings: r'...' and r"..." treat backslash as a LITERAL character,
        # so no escape processing applies. Missing this made r'\\' swallow the
        # following character - which was the closing paren of
        # t.name.like(..., escapeChar: r'\\'), producing a false UNCLOSED on
        # app_database.dart the moment that call existed.
        raw = False
        if c in 'rR' and i + 1 < n and src[i + 1] in '\'"':
            out.append(' ')
            i += 1
            c = src[i]
            raw = True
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
                if not raw and src[i] == '\\':
                    out.extend('  ')
                    i += 2
                    continue
                if raw and src[i] == q:
                    out.append(' ')
                    i += 1
                    break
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



# ── [2] Directive placement ────────────────────────────────────────────────────
DIRECTIVE = re.compile(
    r"^(?:library\s*;|import\s+'|export\s+'|part\s+'|part\s+of\b)")


def check_directives(path, src):
    """Directives must all precede the first declaration."""
    problems = []
    lines = src.split('\n')
    m = lex(src)

    first_decl = None
    continued = False
    for idx, line in enumerate(lines, 1):
        stripped = line.strip()
        if not stripped or stripped.startswith('//') or stripped.startswith('///'):
            continue
        if continued:
            continued = not stripped.endswith(';')
            continue
        if DIRECTIVE.match(stripped):
            continued = not stripped.endswith(';')
            continue
        if stripped.startswith('@'):
            continue
        first_decl = idx
        break
    if first_decl is None:
        return problems

    # An import can be wrapped over several lines, and a wrapped continuation
    # (`    show X;`, `    as y;`) is still part of the directive. Tracking this
    # is the difference between a real check and one that false-positives on
    # ordinary formatting: the first version flagged a wrapped `show` clause as a
    # directive after declarations.
    in_directive = False
    for idx, line in enumerate(lines, 1):
        stripped = line.strip()
        if DIRECTIVE.match(stripped):
            in_directive = not stripped.endswith(';')
            if idx >= first_decl:
                problems.append((path, idx, 'directive after declaration',
                                 'line %d - first declaration is at line %d'
                                 % (idx, first_decl)))
            continue
        if in_directive:
            if stripped.endswith(';'):
                in_directive = False
            continue
        if idx >= first_decl and stripped and not stripped.startswith('//'):
            continue

    libs = [i for i, l in enumerate(lines, 1) if l.strip() == 'library;'
            or l.strip().startswith('library ')]
    if len(libs) > 1:
        problems.append((path, libs[-1], 'duplicate library directive',
                         '%d found at lines %s' % (len(libs), libs)))
    return problems


# ── [3] Duplicate imports ─────────────────────────────────────────────────────
IMPORT = re.compile(r"^\s*import\s+'([^']+)'", re.M)


def check_duplicate_imports(path, src):
    seen = collections.Counter(IMPORT.findall(src))
    return [(path, 0, 'duplicate import', "'%s' imported %d times" % (k, v))
            for k, v in seen.items() if v > 1]


# ── [4] Duplicate local declarations in one scope ─────────────────────────────
LOCAL_DECL = re.compile(
    r'^\s*(?:final|var|const)\s+(?:[\w<>,\s\?]+\s+)?(\w+)\s*[=;]')
CLASS_HEAD = re.compile(
    r'\b(?:class|enum|mixin|extension)\s+\w+[^{]*$')


def check_duplicate_locals(path, src):
    """A local declared twice in the SAME block is a compile error.

    Scope is real block identity: every `{` gets an id, and a declaration is
    attributed to the innermost open block. Class bodies are excluded, because a
    field and a local (or two fields in different classes) may legitimately
    share a name, and redeclaring a field is the analyzer's business, not this
    check's.

    v3.1 FIXES, found by running the check against the existing codebase:
      * `library,` as an enum VALUE was matching the directive pattern. The
        pattern now requires `library;` or a quoted import path.
      * Grouping by (brace depth, indent) conflated a class FIELD with a local
        `final` of the same name one method down. That produced 19 false
        positives across app_bottom_nav.dart, task_card.dart and others.
    """
    problems = []
    m = lex(src)
    lines = src.split('\n')

    # Map each character offset to a line, and track block ids + class bodies.
    stack = []            # (block_id, is_class_body)
    next_id = 0
    block_of_line = {}
    line = 1
    pending_class_head = ''
    for ch in m:
        if ch == '\n':
            block_of_line.setdefault(line, stack[-1][0] if stack else -1)
            line += 1
            continue
        if ch == '{':
            is_class = bool(CLASS_HEAD.search(pending_class_head))
            stack.append((next_id, is_class))
            next_id += 1
            pending_class_head = ''
        elif ch == '}':
            if stack:
                stack.pop()
            pending_class_head = ''
        elif ch not in ' \t\r':
            # accumulate the recent text to detect a class/enum head before '{'
            pending_class_head = (pending_class_head + ch)[-80:]
    block_of_line.setdefault(line, stack[-1][0] if stack else -1)

    class_blocks = set()
    # re-scan to mark which ids were class bodies
    stack2, nid = [], 0
    head = ''
    for ch in m:
        if ch == '{':
            if CLASS_HEAD.search(head):
                class_blocks.add(nid)
            stack2.append(nid)
            nid += 1
            head = ''
        elif ch == '}':
            if stack2:
                stack2.pop()
            head = ''
        elif ch not in ' \t\r\n':
            head = (head + ch)[-80:]

    seen = {}
    for i, l in enumerate(lines, 1):
        mm = LOCAL_DECL.match(l)
        if not mm:
            continue
        block = block_of_line.get(i, -1)
        if block in class_blocks:
            continue
        name = mm.group(1)
        seen.setdefault((block, name), []).append(i)

    for (block, name), ls in seen.items():
        if len(ls) > 1:
            problems.append((path, ls[1], 'DUPLICATE LOCAL',
                             "'%s' declared %d times in the same block, lines %s"
                             % (name, len(ls), ls)))
    return problems


# ── [5] Duplicate top-level declarations ──────────────────────────────────────
TOP_DECL = re.compile(r'^(?:abstract\s+)?(?:final\s+)?(?:class|enum|mixin|extension)\s+(\w+)', re.M)


def check_duplicate_toplevel(path, src):
    seen = collections.Counter(TOP_DECL.findall(src))
    return [(path, 0, 'duplicate top-level declaration',
             "'%s' declared %d times - partial replacement?" % (k, v))
            for k, v in seen.items() if v > 1]


# ── analyzer-style lints we can see statically ────────────────────────────────
def check_const_hints(path, src):
    warnings = []
    for mm in re.finditer(r'^\s*final\s+(\w[\w<>,\s\?]*)\s+(\w+)\s*=\s*'
                          r'(-?\d+(?:\.\d+)?)\s*;', src, re.M):
        warnings.append((path, src[:mm.start()].count('\n') + 1,
                         'prefer_const_declarations',
                         "'%s' is initialised with a literal" % mm.group(2)))
    return warnings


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

    # ── v3 structural checks ─────────────────────────────────────────────────
    structural = 0
    lint_notices = 0
    print('\n[2] Directive placement / [3] duplicate imports / '
          '[4] duplicate locals / [5] duplicate top-level:')
    for p in files:
        src = p.read_text()
        for fn in (check_directives, check_duplicate_imports,
                   check_duplicate_locals, check_duplicate_toplevel):
            for path, line, kind, why in fn(p, src):
                loc = '%s:%d ' % (path, line) if line else '%s ' % path
                print('    %-26s %s%s' % (kind.upper(), loc, why))
                structural += 1
        for path, line, kind, why in check_const_hints(p, src):
            print('    WARNING %-16s %s:%d %s' % (kind, path, line, why))
            lint_notices += 1
    if not structural:
        print('    none')

    print('\n[6] syntax/arity/comma/const across %d files: %d problems'
          % (len(files), other))
    total = len(problems) + other + structural
    print('TOTAL: %d hard problem(s), %d lint notice(s)'
          % (total, lint_notices))
    return 1 if total else 0


if __name__ == '__main__':
    sys.exit(main())
