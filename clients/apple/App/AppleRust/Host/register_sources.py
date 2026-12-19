#!/usr/bin/env python3
"""Deterministically register the Apple Rust host, shared Preview views, and localization resources.

Run this after adding or removing files under App/AppleRust, App/ParkRewriteShell.swift,
Preview/Features, or Localization directories. It only registers files that currently exist,
and it writes the PARK_RUST_03..08 compilation conditions for entry types that exist.
"""
from __future__ import annotations

import hashlib
import re
import sys
from pathlib import Path

APPLE = Path(__file__).resolve().parents[3]
PROJECT = APPLE / "Park.xcodeproj" / "project.pbxproj"
I18N_FOLDER = "../../assets/i18n"
FOLDER_RESOURCES = ("Preview/Features/Gallery/DemoAssets", "Preview/Features/Playback/Samples")
MODULES = (
    (3, "ParkRustSearch"),
    (4, "ParkRustDetail"),
    (5, "ParkRustPlayback"),
    (6, "ParkRustHistory"),
    (7, "ParkRustNovel"),
    (8, "ParkRustGallery"),
)
MANAGED_PREFIXES = ("App/AppleRust/", "Preview/Features/")
MANAGED_EXACT = ("App/ParkRewriteShell.swift", I18N_FOLDER, *FOLDER_RESOURCES)


def sha_id(kind: str, relative: str) -> str:
    return hashlib.sha1(f"park-rust:{kind}:{relative}".encode("utf8")).hexdigest()[:24].upper()


def quote(value: str) -> str:
    if re.fullmatch(r"[A-Za-z0-9_./-]+", value):
        return value
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def relative(path: Path) -> str:
    return path.relative_to(APPLE).as_posix()


def is_managed_path(path: str) -> bool:
    return path in MANAGED_EXACT or any(path.startswith(prefix) for prefix in MANAGED_PREFIXES)


def find_objects(text: str):
    objects = []
    for match in re.finditer(r"([0-9A-F]{24}) = \{", text):
        start = match.start()
        index = match.end() - 1
        depth = 0
        while index < len(text):
            if text[index] == "{":
                depth += 1
            elif text[index] == "}":
                depth -= 1
                if depth == 0:
                    break
            index += 1
        if depth != 0:
            raise SystemExit("project.pbxproj 对象花括号不平衡")
        end = index + 1
        if text[end : end + 1] == ";":
            end += 1
        objects.append((match.group(1), start, end, text[start:end]))
    return objects


def object_isa(body: str) -> str:
    match = re.search(r"\bisa = ([A-Za-z]+);", body)
    return match.group(1) if match else ""


def file_ref_path(body: str):
    match = re.search(r'\bpath = (?:"([^"]+)"|([^;\s]+));', body)
    if not match:
        return None
    return match.group(1) if match.group(1) is not None else match.group(2)


def rewrite_list(body: str, key: str, transform) -> str:
    match = re.search(rf"\b{key} = \(([^)]*)\)", body, re.S)
    if not match:
        raise SystemExit(f"project.pbxproj 缺少列表 {key}")
    ids = [item for item in re.split(r"[,\s]+", match.group(1)) if item]
    ids = transform(ids)
    replacement = f"{key} = ({', '.join(ids)})"
    return body[: match.start()] + replacement + body[match.end() :]


def detect_modules() -> list[str]:
    root = APPLE / "App" / "AppleRust"
    if not root.is_dir():
        return []
    chunks = []
    for path in sorted(root.rglob("*.swift")):
        parts = path.relative_to(root).parts
        if parts and parts[0] == "Host":
            continue
        chunks.append(path.read_text(encoding="utf8"))
    all_text = "\n".join(chunks)
    conditions = []
    for number, entry in MODULES:
        if re.search(rf"\b(?:enum|struct|class|actor)\s+{entry}\b", all_text):
            conditions.append(f"PARK_RUST_{number:02d}")
    return conditions


def desired_sources() -> list[str]:
    paths = set()
    apple_rust = APPLE / "App" / "AppleRust"
    if apple_rust.is_dir():
        for path in apple_rust.rglob("*.swift"):
            paths.add(relative(path))
    shell = APPLE / "App" / "ParkRewriteShell.swift"
    if shell.is_file():
        paths.add(relative(shell))
    preview = APPLE / "Preview" / "Features"
    if not preview.is_dir():
        raise SystemExit("缺少 Preview/Features，无法注册共享视图")
    for path in preview.rglob("*.swift"):
        paths.add(relative(path))
    return sorted(paths)


def localization_files() -> list[Path]:
    files = []
    for base in (APPLE / "Preview" / "Features", APPLE / "App" / "AppleRust"):
        if not base.is_dir():
            continue
        for path in base.rglob("*.json"):
            if path.parent.name == "Localization":
                files.append(path)
    return sorted(files, key=relative)


def desired_resources() -> tuple[list[str], list[str]]:
    i18n = APPLE.parent.parent / "assets" / "i18n"
    if not i18n.is_dir():
        raise SystemExit("缺少 assets/i18n，无法注册共享词表")
    folder = [I18N_FOLDER] + [item for item in FOLDER_RESOURCES if (APPLE / item).is_dir()]
    files = [relative(path) for path in localization_files()]
    names = {}
    for item in files:
        name = Path(item).name
        if name in names:
            raise SystemExit(f"本地化文件名冲突：{names[name]} 与 {item}")
        names[name] = item
    return folder, files


def register() -> tuple[int, int, list[str]]:
    sources = desired_sources()
    folders, resources = desired_resources()
    conditions = detect_modules()
    text = PROJECT.read_text(encoding="utf8")

    objects = find_objects(text)
    by_id = {oid: body for oid, _, _, body in objects}
    remove_ids = set()
    for oid, _, _, body in objects:
        if object_isa(body) == "PBXFileReference":
            path = file_ref_path(body)
            if path is not None and is_managed_path(path):
                remove_ids.add(oid)
    for oid, _, _, body in objects:
        if object_isa(body) == "PBXBuildFile":
            match = re.search(r"\bfileRef = ([0-9A-F]{24});", body)
            if match and match.group(1) in remove_ids:
                remove_ids.add(oid)
    remove_lines = []
    for oid, start, end, body in objects:
        if oid in remove_ids:
            line_start = text.rfind("\n", 0, start) + 1
            line_end = text.find("\n", end)
            if line_end == -1:
                line_end = len(text)
            else:
                line_end += 1
            remove_lines.append((line_start, line_end))
    for line_start, line_end in sorted(remove_lines, reverse=True):
        text = text[:line_start] + text[line_end:]

    objects = find_objects(text)
    by_id = {oid: body for oid, _, _, body in objects}
    main_match = re.search(r"\bmainGroup = ([0-9A-F]{24});", text)
    if not main_match:
        raise SystemExit("project.pbxproj 缺少 mainGroup")
    main_id = main_match.group(1)
    source_phase_id = next((oid for oid, _, _, body in objects if object_isa(body) == "PBXSourcesBuildPhase"), None)
    resource_phase_id = next((oid for oid, _, _, body in objects if object_isa(body) == "PBXResourcesBuildPhase"), None)
    if not source_phase_id or not resource_phase_id:
        raise SystemExit("project.pbxproj 缺少构建阶段")
    configs = {
        name: oid for oid, _, _, body in objects
        if object_isa(body) == "XCBuildConfiguration" and "baseConfigurationReference" in body
        for name in ("Debug", "Release") if f"name = {name};" in body
    }
    if len(configs) != 2:
        raise SystemExit("缺少目标 Debug 或 Release 配置")

    existing_ids = set(by_id) - remove_ids
    new_objects = []
    source_refs = []
    source_builds = []
    for rel in sources:
        ref_id = sha_id("file", rel)
        build_id = sha_id("build", rel)
        if ref_id in existing_ids or build_id in existing_ids:
            raise SystemExit(f"工程对象 ID 冲突：{rel}")
        existing_ids.update((ref_id, build_id))
        source_refs.append(ref_id)
        source_builds.append(build_id)
        new_objects.append(
            f"        {ref_id} = {{ isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {quote(rel)}; sourceTree = \"<group>\"; }};"
        )
        new_objects.append(f"        {build_id} = {{ isa = PBXBuildFile; fileRef = {ref_id}; }};")
    resource_refs = []
    resource_builds = []
    for rel in folders + resources:
        ref_id = sha_id("file", rel)
        build_id = sha_id("build", rel)
        if ref_id in existing_ids or build_id in existing_ids:
            raise SystemExit(f"工程对象 ID 冲突：{rel}")
        existing_ids.update((ref_id, build_id))
        resource_refs.append(ref_id)
        resource_builds.append(build_id)
        file_type = "folder" if rel in folders else "text.json"
        new_objects.append(
            f"        {ref_id} = {{ isa = PBXFileReference; lastKnownFileType = {file_type}; path = {quote(rel)}; sourceTree = \"<group>\"; }};"
        )
        new_objects.append(f"        {build_id} = {{ isa = PBXBuildFile; fileRef = {ref_id}; }};")

    def update_object(oid: str, transform) -> None:
        nonlocal text
        for candidate, start, end, body in find_objects(text):
            if candidate == oid:
                replacement = transform(body)
                text = text[:start] + replacement + text[end:]
                return
        raise SystemExit(f"找不到工程对象 {oid}")

    update_object(
        main_id,
        lambda body: rewrite_list(
            body,
            "children",
            lambda ids: [item for item in ids if item not in remove_ids] + source_refs + resource_refs,
        ),
    )
    update_object(
        source_phase_id,
        lambda body: rewrite_list(
            body,
            "files",
            lambda ids: [item for item in ids if item not in remove_ids] + source_builds,
        ),
    )
    update_object(
        resource_phase_id,
        lambda body: rewrite_list(
            body,
            "files",
            lambda ids: [item for item in ids if item not in remove_ids] + resource_builds,
        ),
    )

    def update_conditions(body: str, name: str) -> str:
        match = re.search(r"buildSettings = \{([^}]*)\};", body)
        if not match:
            raise SystemExit("目标 Debug 配置缺少 buildSettings")
        settings = match.group(1).strip()
        settings = re.sub(
            r'SWIFT_ACTIVE_COMPILATION_CONDITIONS = (?:"[^"]*"|[^;]*);\s*',
            "",
            settings,
        ).strip()
        condition_value = " ".join(["$(inherited)", *(["DEBUG"] if name == "Debug" else []), *conditions])
        addition = f'SWIFT_ACTIVE_COMPILATION_CONDITIONS = "{condition_value}";'
        merged = f"{settings} {addition}".strip()
        return body[: match.start()] + f"buildSettings = {{ {merged} }};" + body[match.end() :]

    for name, oid in configs.items():
        update_object(oid, lambda body: update_conditions(body, name))

    anchor = "\n    };\n    rootObject = "
    index = text.find(anchor)
    if index == -1:
        raise SystemExit("project.pbxproj 缺少 objects 结束标记")
    text = text[:index] + "\n" + "\n".join(new_objects) + text[index:]

    with PROJECT.open("w", encoding="utf8", newline="\n") as handle:
        handle.write(text)
    return len(sources), len(folders) + len(resources), conditions


def main() -> int:
    sources, resources, conditions = register()
    print(
        f"registered sources={sources} resources={resources} conditions={' '.join(conditions)}",
        flush=True,
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
