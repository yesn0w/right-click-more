#!/usr/bin/env python3
"""Generate the local Xcode project using Python's standard library only."""
import hashlib
from pathlib import Path
from xml.sax.saxutils import escape
import json

ROOT = Path(__file__).resolve().parents[1]
PROJECT = ROOT / "RightClickMore.xcodeproj"
objects = {}

def uid(name):
    return hashlib.sha1(name.encode()).hexdigest()[:24].upper()

def add(identifier, isa, **fields):
    key = uid(identifier)
    objects[key] = {"isa": isa, **fields}
    return key

def ref(path, kind):
    return add("file:" + path, "PBXFileReference", lastKnownFileType=kind, path=path, sourceTree="<group>")

def build_file(name, reference, **fields):
    return add("build:" + name, "PBXBuildFile", fileRef=reference, **fields)

def configs(name, settings):
    refs = []
    for mode in ("Debug", "Release"):
        values = dict(settings)
        values.update({
            "SWIFT_OPTIMIZATION_LEVEL": "-Onone" if mode == "Debug" else "-O",
            "DEBUG_INFORMATION_FORMAT": "dwarf" if mode == "Debug" else "dwarf-with-dsym",
        })
        if mode == "Debug":
            values["ENABLE_TESTABILITY"] = "YES"
            values["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = "DEBUG"
        refs.append(add(name + mode, "XCBuildConfiguration", name=mode, buildSettings=values))
    return add(name + ":configs", "XCConfigurationList", buildConfigurations=refs,
               defaultConfigurationIsVisible=0, defaultConfigurationName="Debug")

project_id = uid("project")
target_ids = {name: uid("target:" + name) for name in ("Core", "Finder", "App", "Tests")}
products = {
    "Core": add("product:Core", "PBXFileReference", explicitFileType="archive.ar",
                path="libRightClickMoreCore.a", sourceTree="BUILT_PRODUCTS_DIR"),
    "Finder": add("product:Finder", "PBXFileReference", explicitFileType="wrapper.app-extension",
                  path="RightClickMoreFinder.appex", sourceTree="BUILT_PRODUCTS_DIR"),
    "App": add("product:App", "PBXFileReference", explicitFileType="wrapper.application",
               path="Right Click More.app", sourceTree="BUILT_PRODUCTS_DIR"),
    "Tests": add("product:Tests", "PBXFileReference", explicitFileType="wrapper.cfbundle",
                 path="RightClickMoreCoreTests.xctest", sourceTree="BUILT_PRODUCTS_DIR"),
}
source_paths = {
    "Core": sorted(ROOT.glob("Sources/RightClickMoreCore/*.swift")),
    "Finder": sorted(ROOT.glob("FinderExtension/*.swift")),
    "App": sorted(ROOT.glob("App/*.swift")),
    "Tests": sorted(ROOT.glob("Tests/RightClickMoreCoreTests/*.swift")),
}
source_groups = []
phases = {}
for target, paths in source_paths.items():
    references = [ref(str(path.relative_to(ROOT)), "sourcecode.swift") for path in paths]
    source_groups.append(add("group:" + target, "PBXGroup", name=target, children=references, sourceTree="<group>"))
    source_files = [build_file(target + ":" + str(path.relative_to(ROOT)), reference)
                    for path, reference in zip(paths, references)]
    phases[target] = [add(target + ":sources", "PBXSourcesBuildPhase", buildActionMask=2147483647,
                          files=source_files, runOnlyForDeploymentPostprocessing=0)]
    linked = [] if target == "Core" else [build_file(target + ":core", products["Core"])]
    phases[target].append(add(target + ":frameworks", "PBXFrameworksBuildPhase", buildActionMask=2147483647,
                             files=linked, runOnlyForDeploymentPostprocessing=0))

assets = ref("App/Assets.xcassets", "folder.assetcatalog")
blank_documents = ref("Sources/RightClickMoreCore/Resources/BlankDocuments", "folder")
english_strings = ref("Sources/RightClickMoreCore/Resources/en.lproj", "folder")
phases["Finder"].append(add("Finder:resources", "PBXResourcesBuildPhase", buildActionMask=2147483647,
                            files=[build_file("finder-english", english_strings)], runOnlyForDeploymentPostprocessing=0))
phases["App"].append(add("App:resources", "PBXResourcesBuildPhase", buildActionMask=2147483647,
                         files=[build_file("app-english", english_strings), build_file("app-assets", assets),
                                build_file("blank-documents", blank_documents)],
                         runOnlyForDeploymentPostprocessing=0))
phases["Tests"].append(add("Tests:resources", "PBXResourcesBuildPhase", buildActionMask=2147483647,
                           files=[build_file("test-english", english_strings), build_file("test-blank-documents", blank_documents)],
                           runOnlyForDeploymentPostprocessing=0))
phases["App"].append(add("App:embed", "PBXCopyFilesBuildPhase", buildActionMask=2147483647, dstPath="",
                         dstSubfolderSpec=13, name="Embed Finder Extension",
                         files=[build_file("embed-extension", products["Finder"],
                                           settings={"ATTRIBUTES": ["CodeSignOnCopy", "RemoveHeadersOnCopy"]})],
                         runOnlyForDeploymentPostprocessing=0))
config_refs = [ref(path, "text.plist.entitlements" if path.endswith(".entitlements") else "text.plist.xml")
               for path in ("Config/App-Info.plist", "Config/Finder-Info.plist",
                            "Config/App.entitlements", "Config/Finder.entitlements")]
config_group = add("group:config", "PBXGroup", name="Configuration",
                   children=config_refs + [assets, blank_documents, english_strings], sourceTree="<group>")
product_group = add("group:products", "PBXGroup", name="Products", children=list(products.values()), sourceTree="<group>")
main_group = add("group:main", "PBXGroup", children=source_groups + [config_group, product_group], sourceTree="<group>")

common = {
    "SDKROOT": "macosx",
    "MACOSX_DEPLOYMENT_TARGET": "15.5",
    "SWIFT_VERSION": "5.0",
    "CLANG_ENABLE_MODULES": "YES",
    "SWIFT_INCLUDE_PATHS": ["$(inherited)", "$(BUILT_PRODUCTS_DIR)"],
    "SUPPORTED_PLATFORMS": "macosx",
    "ONLY_ACTIVE_ARCH": "YES",
    "ENABLE_DEBUG_DYLIB": "NO",
    "ENABLE_PREVIEWS": "NO",
    "COPY_PHASE_STRIP": "NO",
}
signed = {
    "CODE_SIGN_STYLE": "Manual",
    "CODE_SIGN_IDENTITY": "Apple Development: 东旭 张 (XDHFKZ3NWR)",
    "DEVELOPMENT_TEAM": "K6927C9BS8",
    "ENABLE_HARDENED_RUNTIME": "YES",
    "PROVISIONING_PROFILE_SPECIFIER": "",
}
names = {"Core": "RightClickMoreCore", "Finder": "RightClickMoreFinder",
         "App": "RightClickMoreApp", "Tests": "RightClickMoreCoreTests"}
types = {"Core": "com.apple.product-type.library.static", "Finder": "com.apple.product-type.app-extension",
         "App": "com.apple.product-type.application", "Tests": "com.apple.product-type.bundle.unit-test"}

def dependency(owner, other):
    proxy = add(owner + ":proxy:" + other, "PBXContainerItemProxy", containerPortal=project_id, proxyType=1,
                remoteGlobalIDString=target_ids[other], remoteInfo=names[other])
    return add(owner + ":dep:" + other, "PBXTargetDependency", target=target_ids[other], targetProxy=proxy)

for target in names:
    settings = dict(common)
    settings["PRODUCT_NAME"] = names[target]
    settings["PRODUCT_MODULE_NAME"] = names[target]
    if target == "Core":
        settings.update({"CODE_SIGNING_ALLOWED": "NO", "DEFINES_MODULE": "YES",
                         "APPLICATION_EXTENSION_API_ONLY": "YES", "SKIP_INSTALL": "YES",
                         "SWIFT_INSTALL_OBJC_HEADER": "NO"})
    else:
        settings.update(signed)
        settings["PRODUCT_BUNDLE_IDENTIFIER"] = {
            "App": "com.yesn0w.rightclickmore",
            "Finder": "com.yesn0w.rightclickmore.finder",
            "Tests": "com.yesn0w.rightclickmore.tests"
        }[target]
        settings["LD_RUNPATH_SEARCH_PATHS"] = ["$(inherited)", "@executable_path/../Frameworks"]
    if target == "App":
        settings.update({"PRODUCT_NAME": "Right Click More", "INFOPLIST_FILE": "Config/App-Info.plist",
                         "CODE_SIGN_ENTITLEMENTS": "Config/App.entitlements",
                         "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                         "COMBINE_HIDPI_IMAGES": "YES"})
    if target == "Finder":
        settings.update({"INFOPLIST_FILE": "Config/Finder-Info.plist",
                         "CODE_SIGN_ENTITLEMENTS": "Config/Finder.entitlements",
                         "APPLICATION_EXTENSION_API_ONLY": "YES", "SKIP_INSTALL": "YES"})
    if target == "Tests":
        settings.update({"GENERATE_INFOPLIST_FILE": "YES", "ENABLE_HARDENED_RUNTIME": "NO",
                         "SKIP_INSTALL": "YES"})
    dependencies = []
    if target != "Core": dependencies.append(dependency(target, "Core"))
    if target == "App": dependencies.append(dependency(target, "Finder"))
    key = add("target:" + target, "PBXNativeTarget", buildConfigurationList=configs(target, settings),
              buildPhases=phases[target], buildRules=[], dependencies=dependencies, name=names[target],
              productName=settings["PRODUCT_NAME"], productReference=products[target], productType=types[target])
    assert key == target_ids[target]

add("project", "PBXProject",
    attributes={"BuildIndependentTargetsInParallel": "YES", "LastUpgradeCheck": "1640"},
    buildConfigurationList=configs("Project", common), compatibilityVersion="Xcode 14.0",
    developmentRegion="en", hasScannedForEncodings=0, knownRegions=["zh-Hans", "en", "Base"],
    mainGroup=main_group, productRefGroup=product_group, projectDirPath="", projectRoot="",
    targets=[target_ids[k] for k in ("App", "Finder", "Core", "Tests")])

def serialize(value, depth=0):
    indent = "\t" * depth
    if isinstance(value, dict):
        return "{\n" + "".join("\t" * (depth + 1) + json.dumps(k, ensure_ascii=False) + " = " +
                               serialize(v, depth + 1) + ";\n" for k, v in value.items()) + indent + "}"
    if isinstance(value, list):
        return "(\n" + "".join("\t" * (depth + 1) + serialize(v, depth + 1) + ",\n" for v in value) + indent + ")"
    if isinstance(value, int): return str(value)
    return json.dumps(value, ensure_ascii=False)

PROJECT.mkdir(exist_ok=True)
(PROJECT / "project.pbxproj").write_text("// !$*UTF8*$!\n" + serialize({
    "archiveVersion": 1, "classes": {}, "objectVersion": 56, "objects": objects, "rootObject": project_id
}) + "\n")

def reference(target, filename):
    return (f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target_ids[target]}" '
            f'BuildableName="{escape(filename)}" BlueprintName="{names[target]}" '
            'ReferencedContainer="container:RightClickMore.xcodeproj"/>')

scheme_dir = PROJECT / "xcshareddata" / "xcschemes"
scheme_dir.mkdir(parents=True, exist_ok=True)
scheme = f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1640" version="1.3">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>
<BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{reference("App", "Right Click More.app")}</BuildActionEntry>
</BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES">
<Testables><TestableReference skipped="NO">{reference("Tests", "RightClickMoreCoreTests.xctest")}</TestableReference></Testables>
</TestAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES">
<BuildableProductRunnable runnableDebuggingMode="0">{reference("App", "Right Click More.app")}</BuildableProductRunnable>
</LaunchAction>
<ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES">
<BuildableProductRunnable runnableDebuggingMode="0">{reference("App", "Right Click More.app")}</BuildableProductRunnable>
</ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
'''
(scheme_dir / "RightClickMore.xcscheme").write_text(scheme)
print("Generated RightClickMore.xcodeproj with App, Finder, Core and Tests targets.")
