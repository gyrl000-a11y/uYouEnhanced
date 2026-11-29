#!/usr/bin/env python3
"""Report which Logos hooks no longer match the YouTube build being patched.

Usage: check-hooks.py <Payload/YouTube.app> <source files...>

Collects the Objective-C class and selector names compiled into the app's binaries
(main executable, frameworks, dylibs) and checks every `%hook Class` block and every
hooked method in the given .x/.xm sources against them. A hook whose class or selector
is missing will silently do nothing at runtime, so this is the first place to look when
a feature stops working on a newer YouTube version.

Informational only: always exits 0. Writes a Markdown report to $GITHUB_STEP_SUMMARY
when that variable is set.
"""
import difflib
import os
import re
import sys

# Classes from Apple frameworks: they are not in the app binary, so they cannot be checked here.
SYSTEM_PREFIXES = ("UI", "NS", "SK", "AV", "CA", "CL", "_UI", "MK", "PH", "LA", "WK")
IDENT = re.compile(rb"[A-Za-z_$][A-Za-z0-9_$:.]{2,}")
# Methods inherited from UIKit/NSObject: hooking them on a YouTube class works even when the
# class doesn't override them, so their absence from the app binary means nothing.
INHERITED_SELECTORS = {
    "init", "initWithFrame:", "initWithCoder:", "dealloc", "description", "load",
    "layoutSubviews", "didMoveToWindow", "didMoveToSuperview", "willMoveToWindow:", "willMoveToSuperview:",
    "setHidden:", "setFrame:", "setBounds:", "setAlpha:", "setBackgroundColor:", "backgroundColor",
    "setTintColor:", "tintColor", "traitCollectionDidChange:", "sizeThatFits:", "drawRect:",
    "viewDidLoad", "viewWillAppear:", "viewDidAppear:", "viewWillDisappear:", "viewDidDisappear:",
    "viewDidLayoutSubviews", "viewWillLayoutSubviews", "loadView", "supportedInterfaceOrientations",
    "preferredInterfaceOrientationForPresentation", "prefersHomeIndicatorAutoHidden", "prefersStatusBarHidden",
    "preferredStatusBarStyle", "setTextColor:", "setText:", "setImage:forState:", "setTitleColor:forState:",
}


def is_macho(path):
    try:
        with open(path, "rb") as f:
            magic = f.read(4)
    except OSError:
        return False
    return magic in (b"\xcf\xfa\xed\xfe", b"\xfe\xed\xfa\xcf", b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca")


def binary_symbols(app):
    names = set()
    for root, _dirs, files in os.walk(app):
        for name in files:
            path = os.path.join(root, name)
            if os.path.islink(path) or not is_macho(path):
                continue
            with open(path, "rb") as f:
                data = f.read()
            # Class names and selectors are NUL-terminated C strings in __objc_classname /
            # __objc_methname, so every identifier-looking run is a candidate.
            for match in IDENT.finditer(data):
                names.add(match.group().decode("ascii", "ignore"))
    return names


HOOK_RE = re.compile(r"^\s*%hook\s+([A-Za-z_][A-Za-z0-9_]*)")
END_RE = re.compile(r"^\s*%end\b")
NEW_RE = re.compile(r"^\s*%new\b")
METHOD_RE = re.compile(r"^\s*[-+]\s*\(")


def selector_of(decl):
    """'- (void)foo:(int)a bar:(id)b {' -> 'foo:bar:'"""
    decl = decl.split("{", 1)[0]
    decl = re.sub(r"^\s*[-+]\s*\([^)]*\)", "", decl, count=1)
    # Drop parameter types: (int) / (NSArray <X *> *) etc.
    depth, cleaned = 0, []
    for ch in decl:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
        elif depth == 0:
            cleaned.append(ch)
    decl = "".join(cleaned)
    parts = re.findall(r"([A-Za-z_][A-Za-z0-9_]*)\s*:", decl)
    if parts:
        return "".join(p + ":" for p in parts)
    m = re.match(r"\s*([A-Za-z_][A-Za-z0-9_]*)", decl)
    return m.group(1) if m else None


def source_hooks(paths):
    hooks = []  # (file, line, class, selector-or-None)
    for path in paths:
        with open(path, encoding="utf-8", errors="ignore") as f:
            lines = f.readlines()
        current, skip_next, in_comment = None, False, False
        for lineno, line in enumerate(lines, 1):
            stripped = line.strip()
            if in_comment:
                if "*/" in stripped:
                    in_comment = False
                continue
            if stripped.startswith("/*") and "*/" not in stripped:
                in_comment = True
                continue
            if stripped.startswith("//"):
                continue
            m = HOOK_RE.match(line)
            if m:
                current = m.group(1)
                hooks.append((path, lineno, current, None))
                continue
            if current is None:
                continue
            if END_RE.match(line):
                current = None
                continue
            if NEW_RE.match(line):
                skip_next = True  # %new adds a method, nothing to match
                continue
            if METHOD_RE.match(line):
                if skip_next:
                    skip_next = False
                    continue
                sel = selector_of(stripped)
                if sel:
                    hooks.append((path, lineno, current, sel))
    return hooks


CLASS_NAME = re.compile(r"^[A-Z][A-Za-z0-9_]{3,}$")


def similar_classes(name, class_names, limit=4):
    """Likely new names for a renamed class (same 2-letter prefix, similar spelling)."""
    pool = [c for c in class_names if c[:2] == name[:2] and c != name]
    return difflib.get_close_matches(name, pool, n=limit, cutoff=0.72)


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 0
    app, sources = sys.argv[1], sys.argv[2:]
    symbols = binary_symbols(app)
    if not symbols:
        print(f"check-hooks: no Mach-O binaries found under {app}")
        return 0

    missing_classes, missing_selectors, checked = {}, [], 0
    for path, lineno, cls, sel in source_hooks(sources):
        if cls.startswith(SYSTEM_PREFIXES):
            continue
        if sel is None:
            checked += 1
            if cls not in symbols:
                missing_classes.setdefault(cls, []).append(f"{path}:{lineno}")
            continue
        if cls in missing_classes or cls not in symbols or sel in INHERITED_SELECTORS:
            continue  # already reported via the class, or an inherited UIKit method
        checked += 1
        if sel not in symbols:
            missing_selectors.append((cls, sel, f"{path}:{lineno}"))

    out = ["## Hook check against this YouTube build", ""]
    out.append(f"Checked {checked} hooked classes/methods from {len(sources)} source files.")
    out.append("")
    if not missing_classes and not missing_selectors:
        out.append("All hooked classes and methods were found in the app binary.")
    if missing_classes:
        out.append(f"### Classes not found ({len(missing_classes)})")
        out.append("These hooks do nothing on this YouTube version (class renamed or removed):")
        out.append("")
        class_names = [n for n in symbols if CLASS_NAME.match(n)]
        for cls, where in sorted(missing_classes.items()):
            hints = similar_classes(cls, class_names)
            hint = f" (similar: {', '.join('`%s`' % h for h in hints)})" if hints else ""
            out.append(f"- `{cls}` — {', '.join(where)}{hint}")
        out.append("")
    if missing_selectors:
        out.append(f"### Methods not found ({len(missing_selectors)})")
        out.append("The class exists but this method name is not in the binary:")
        out.append("")
        for cls, sel, where in missing_selectors:
            out.append(f"- `-[{cls} {sel}]` — {where}")
        out.append("")
    out.append("_Names are matched against strings in the app's binaries, so a hit does not prove "
               "the method signature is unchanged, and hooks on classes from injected tweaks may show as missing._")
    report = "\n".join(out)
    print(report)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(report + "\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
