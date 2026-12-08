#!/usr/bin/env python3
"""Deterministic generator for PitchCraft.xcodeproj + PitchCraft.xcscheme targeting Xcode 16.2 / iOS 18.2."""
import hashlib
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
XCODEPROJ = os.path.join(ROOT, "PitchCraft.xcodeproj")
SCHEMES_DIR = os.path.join(XCODEPROJ, "xcshareddata", "xcschemes")


def uid(seed: str) -> str:
    return hashlib.md5(seed.encode("utf-8")).hexdigest()[:24].upper()


APP_SOURCES = [
    "PitchCraft/App/PitchCraftApp.swift",
    "PitchCraft/Design/DesignTokens.swift",
    "PitchCraft/Design/AcousticComponents.swift",
    "PitchCraft/Audio/AcousticSynthEngine.swift",
    "PitchCraft/Audio/MicrophonePitchInput.swift",
    "PitchCraft/Audio/TouchRibbonInput.swift",
    "PitchCraft/Audio/DemoReplayInput.swift",
    "PitchCraft/Audio/HardwarePitchInput.swift",
    "PitchCraft/Audio/HapticResonanceEngine.swift",
    "PitchCraft/GameScene/AcousticPuzzleScene.swift",
    "PitchCraft/GameScene/PuzzleViewModel.swift",
    "PitchCraft/Views/CitadelHubView.swift",
    "PitchCraft/Views/PuzzlePlayView.swift",
    "PitchCraft/Views/ChapterCompleteSheet.swift",
    "PitchCraft/Views/CalibrationView.swift",
    "PitchCraft/Views/AcousticSandboxView.swift",
    "PitchCraft/Views/HardwareLabView.swift",
    "PitchCraft/Persistence/ProgressRecord.swift",
]

TEST_SOURCES = [
    "PitchCraftTests/PitchCraftTests.swift",
]


def build_pbxproj() -> str:
    project_id = uid("project")
    main_group_id = uid("mainGroup")
    products_group_id = uid("productsGroup")
    app_target_id = uid("appTarget")
    test_target_id = uid("testTarget")
    app_product_id = uid("appProduct")
    test_product_id = uid("testProduct")

    app_sources_phase = uid("appSourcesPhase")
    app_frameworks_phase = uid("appFrameworksPhase")
    app_resources_phase = uid("appResourcesPhase")

    test_sources_phase = uid("testSourcesPhase")
    test_frameworks_phase = uid("testFrameworksPhase")
    test_resources_phase = uid("testResourcesPhase")

    proj_cfg_list = uid("projCfgList")
    proj_dbg = uid("projDebug")
    proj_rel = uid("projRelease")

    app_cfg_list = uid("appCfgList")
    app_dbg = uid("appDebug")
    app_rel = uid("appRelease")

    test_cfg_list = uid("testCfgList")
    test_dbg = uid("testDebug")
    test_rel = uid("testRelease")

    pkg_ref_id = uid("pkgRefPitchCraftCore")
    pkg_prod_app_id = uid("pkgProdAppPitchCraftCore")
    pkg_prod_test_id = uid("pkgProdTestPitchCraftCore")
    pkg_bf_app_id = uid("pkgBfAppPitchCraftCore")
    pkg_bf_test_id = uid("pkgBfTestPitchCraftCore")

    target_dep_id = uid("testDependsOnApp")
    target_dep_proxy_id = uid("testDependsOnAppProxy")

    assets_ref_id = uid("assetsRef")
    assets_bf_id = uid("assetsBf")
    info_plist_ref_id = uid("infoPlistRef")

    app_group_id = uid("pitchCraftRootGroup")
    test_group_id = uid("pitchCraftTestsGroup")

    build_files = [
        f'\t\t{assets_bf_id} /* Assets.xcassets in Resources */ = {{isa = PBXBuildFile; fileRef = {assets_ref_id} /* Assets.xcassets */; }};',
        f'\t\t{pkg_bf_app_id} /* PitchCraftCore in Frameworks */ = {{isa = PBXBuildFile; productRef = {pkg_prod_app_id} /* PitchCraftCore */; }};',
        f'\t\t{pkg_bf_test_id} /* PitchCraftCore in Frameworks */ = {{isa = PBXBuildFile; productRef = {pkg_prod_test_id} /* PitchCraftCore */; }};',
    ]

    file_refs = [
        f'\t\t{app_product_id} /* PitchCraft.app */ = {{isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = PitchCraft.app; sourceTree = BUILT_PRODUCTS_DIR; }};',
        f'\t\t{test_product_id} /* PitchCraftTests.xctest */ = {{isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = PitchCraftTests.xctest; sourceTree = BUILT_PRODUCTS_DIR; }};',
        f'\t\t{assets_ref_id} /* Assets.xcassets */ = {{isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; }};',
        f'\t\t{info_plist_ref_id} /* Info.plist */ = {{isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; }};',
    ]

    app_source_bf_ids = []
    test_source_bf_ids = []

    subfolders = {}
    for rel in APP_SOURCES:
        parts = rel.split("/")
        folder = parts[1]  # App, Design, Audio, GameScene, Views, Persistence
        name = parts[2]
        f_id = uid("file:" + rel)
        bf_id = uid("bf:" + rel)
        app_source_bf_ids.append((bf_id, name))
        build_files.append(f'\t\t{bf_id} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {f_id} /* {name} */; }};')
        file_refs.append(f'\t\t{f_id} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = "<group>"; }};')
        subfolders.setdefault(folder, []).append((f_id, name))

    subfolders.setdefault("App", []).append((info_plist_ref_id, "Info.plist"))

    test_children = []
    for rel in TEST_SOURCES:
        name = os.path.basename(rel)
        f_id = uid("file:" + rel)
        bf_id = uid("bf:" + rel)
        test_source_bf_ids.append((bf_id, name))
        build_files.append(f'\t\t{bf_id} /* {name} in Sources */ = {{isa = PBXBuildFile; fileRef = {f_id} /* {name} */; }};')
        file_refs.append(f'\t\t{f_id} /* {name} */ = {{isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {name}; sourceTree = "<group>"; }};')
        test_children.append((f_id, name))

    group_defs = []
    app_group_children = []
    for folder_name in ["App", "Design", "Audio", "GameScene", "Views", "Persistence"]:
        g_id = uid("group:PitchCraft/" + folder_name)
        app_group_children.append((g_id, folder_name))
        children_lines = "\n".join(f"\t\t\t\t{cid} /* {cname} */," for cid, cname in subfolders.get(folder_name, []))
        group_defs.append(
            f"""\t\t{g_id} /* {folder_name} */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{children_lines}
\t\t\t);
\t\t\tpath = {folder_name};
\t\t\tsourceTree = "<group>";
\t\t}};"""
        )

    app_group_children.append((assets_ref_id, "Assets.xcassets"))
    app_children_lines = "\n".join(f"\t\t\t\t{cid} /* {cname} */," for cid, cname in app_group_children)
    group_defs.append(
        f"""\t\t{app_group_id} /* PitchCraft */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{app_children_lines}
\t\t\t);
\t\t\tpath = PitchCraft;
\t\t\tsourceTree = "<group>";
\t\t}};"""
    )

    test_children_lines = "\n".join(f"\t\t\t\t{cid} /* {cname} */," for cid, cname in test_children)
    group_defs.append(
        f"""\t\t{test_group_id} /* PitchCraftTests */ = {{
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
{test_children_lines}
\t\t\t);
\t\t\tpath = PitchCraftTests;
\t\t\tsourceTree = "<group>";
\t\t}};"""
    )

    pbx = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 60;
	objects = {{

/* Begin PBXBuildFile section */
{chr(10).join(build_files)}
/* End PBXBuildFile section */

/* Begin PBXContainerItemProxy section */
		{target_dep_proxy_id} /* PBXContainerItemProxy */ = {{
			isa = PBXContainerItemProxy;
			containerPortal = {project_id} /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = {app_target_id};
			remoteInfo = PitchCraft;
		}};
/* End PBXContainerItemProxy section */

/* Begin PBXFileReference section */
{chr(10).join(file_refs)}
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{app_frameworks_phase} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{pkg_bf_app_id} /* PitchCraftCore in Frameworks */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{test_frameworks_phase} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{pkg_bf_test_id} /* PitchCraftCore in Frameworks */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		{main_group_id} = {{
			isa = PBXGroup;
			children = (
				{app_group_id} /* PitchCraft */,
				{test_group_id} /* PitchCraftTests */,
				{products_group_id} /* Products */,
			);
			sourceTree = "<group>";
		}};
		{products_group_id} /* Products */ = {{
			isa = PBXGroup;
			children = (
				{app_product_id} /* PitchCraft.app */,
				{test_product_id} /* PitchCraftTests.xctest */,
			);
			name = Products;
			sourceTree = "<group>";
		}};
{chr(10).join(group_defs)}
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{app_target_id} /* PitchCraft */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {app_cfg_list} /* Build configuration list for PBXNativeTarget "PitchCraft" */;
			buildPhases = (
				{app_sources_phase} /* Sources */,
				{app_frameworks_phase} /* Frameworks */,
				{app_resources_phase} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = PitchCraft;
			packageProductDependencies = (
				{pkg_prod_app_id} /* PitchCraftCore */,
			);
			productName = PitchCraft;
			productReference = {app_product_id} /* PitchCraft.app */;
			productType = "com.apple.product-type.application";
		}};
		{test_target_id} /* PitchCraftTests */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {test_cfg_list} /* Build configuration list for PBXNativeTarget "PitchCraftTests" */;
			buildPhases = (
				{test_sources_phase} /* Sources */,
				{test_frameworks_phase} /* Frameworks */,
				{test_resources_phase} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
				{target_dep_id} /* PBXTargetDependency */,
			);
			name = PitchCraftTests;
			packageProductDependencies = (
				{pkg_prod_test_id} /* PitchCraftCore */,
			);
			productName = PitchCraftTests;
			productReference = {test_product_id} /* PitchCraftTests.xctest */;
			productType = "com.apple.product-type.bundle.unit-test";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{project_id} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1620;
				LastUpgradeCheck = 1620;
			}};
			buildConfigurationList = {proj_cfg_list} /* Build configuration list for PBXProject "PitchCraft" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = {main_group_id};
			packageReferences = (
				{pkg_ref_id} /* XCLocalSwiftPackageReference "PitchCraftCore" */,
			);
			productRefGroup = {products_group_id} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{app_target_id} /* PitchCraft */,
				{test_target_id} /* PitchCraftTests */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{app_resources_phase} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				{assets_bf_id} /* Assets.xcassets in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{test_resources_phase} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{app_sources_phase} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{chr(10).join(f"\t\t\t\t{bf} /* {name} in Sources */," for bf, name in app_source_bf_ids)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
		{test_sources_phase} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{chr(10).join(f"\t\t\t\t{bf} /* {name} in Sources */," for bf, name in test_source_bf_ids)}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin PBXTargetDependency section */
		{target_dep_id} /* PBXTargetDependency */ = {{
			isa = PBXTargetDependency;
			target = {app_target_id} /* PitchCraft */;
			targetProxy = {target_dep_proxy_id} /* PBXContainerItemProxy */;
		}};
/* End PBXTargetDependency section */

/* Begin XCBuildConfiguration section */
		{proj_dbg} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				ENABLE_TESTABILITY = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 18.0;
				ONLY_ACTIVE_ARCH = YES;
				SDKROOT = iphoneos;
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
				SWIFT_STRICT_CONCURRENCY = complete;
				SWIFT_VERSION = 6.0;
			}};
			name = Debug;
		}};
		{proj_rel} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 18.0;
				SDKROOT = iphoneos;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_STRICT_CONCURRENCY = complete;
				SWIFT_VERSION = 6.0;
			}};
			name = Release;
		}};
		{app_dbg} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				DEVELOPMENT_ASSET_PATHS = "";
				ENABLE_PREVIEWS = YES;
				INFOPLIST_FILE = PitchCraft/App/Info.plist;
				IPHONEOS_DEPLOYMENT_TARGET = 18.0;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.pitchcraft.app;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SUPPORTS_MACCATALYST = NO;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 6.0;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Debug;
		}};
		{app_rel} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				DEVELOPMENT_ASSET_PATHS = "";
				ENABLE_PREVIEWS = YES;
				INFOPLIST_FILE = PitchCraft/App/Info.plist;
				IPHONEOS_DEPLOYMENT_TARGET = 18.0;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.pitchcraft.app;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SUPPORTS_MACCATALYST = NO;
				SWIFT_EMIT_LOC_STRINGS = YES;
				SWIFT_VERSION = 6.0;
				TARGETED_DEVICE_FAMILY = "1,2";
			}};
			name = Release;
		}};
		{test_dbg} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				BUNDLE_LOADER = "$(TEST_HOST)";
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 18.0;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
					"@loader_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.pitchcraft.app.tests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SWIFT_EMIT_LOC_STRINGS = NO;
				SWIFT_VERSION = 6.0;
				TARGETED_DEVICE_FAMILY = "1,2";
				TEST_HOST = "$(BUILT_PRODUCTS_DIR)/PitchCraft.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/PitchCraft";
			}};
			name = Debug;
		}};
		{test_rel} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				BUNDLE_LOADER = "$(TEST_HOST)";
				CODE_SIGN_STYLE = Automatic;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 18.0;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
					"@loader_path/Frameworks",
				);
				MARKETING_VERSION = 1.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.pitchcraft.app.tests;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SUPPORTED_PLATFORMS = "iphoneos iphonesimulator";
				SWIFT_EMIT_LOC_STRINGS = NO;
				SWIFT_VERSION = 6.0;
				TARGETED_DEVICE_FAMILY = "1,2";
				TEST_HOST = "$(BUILT_PRODUCTS_DIR)/PitchCraft.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/PitchCraft";
			}};
			name = Release;
		}};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{proj_cfg_list} /* Build configuration list for PBXProject "PitchCraft" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{proj_dbg} /* Debug */,
				{proj_rel} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{app_cfg_list} /* Build configuration list for PBXNativeTarget "PitchCraft" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{app_dbg} /* Debug */,
				{app_rel} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{test_cfg_list} /* Build configuration list for PBXNativeTarget "PitchCraftTests" */ = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{test_dbg} /* Debug */,
				{test_rel} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */

/* Begin XCLocalSwiftPackageReference section */
		{pkg_ref_id} /* XCLocalSwiftPackageReference "PitchCraftCore" */ = {{
			isa = XCLocalSwiftPackageReference;
			relativePath = PitchCraftCore;
		}};
/* End XCLocalSwiftPackageReference section */

/* Begin XCSwiftPackageProductDependency section */
		{pkg_prod_app_id} /* PitchCraftCore */ = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_ref_id} /* XCLocalSwiftPackageReference "PitchCraftCore" */;
			productName = PitchCraftCore;
		}};
		{pkg_prod_test_id} /* PitchCraftCore */ = {{
			isa = XCSwiftPackageProductDependency;
			package = {pkg_ref_id} /* XCLocalSwiftPackageReference "PitchCraftCore" */;
			productName = PitchCraftCore;
		}};
/* End XCSwiftPackageProductDependency section */
	}};
	rootObject = {project_id} /* Project object */;
}}
"""
    return pbx, app_target_id, test_target_id


def build_scheme(app_target_id: str, test_target_id: str) -> str:
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1620"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES"
      buildArchitectures = "Automatic">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{app_target_id}"
               BuildableName = "PitchCraft.app"
               BlueprintName = "PitchCraft"
               ReferencedContainer = "container:PitchCraft.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      shouldAutocreateTestPlan = "YES">
      <Testables>
         <TestableReference
            skipped = "NO"
            parallelizable = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{test_target_id}"
               BuildableName = "PitchCraftTests.xctest"
               BlueprintName = "PitchCraftTests"
               ReferencedContainer = "container:PitchCraft.xcodeproj">
            </BuildableReference>
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{app_target_id}"
            BuildableName = "PitchCraft.app"
            BlueprintName = "PitchCraft"
            ReferencedContainer = "container:PitchCraft.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{app_target_id}"
            BuildableName = "PitchCraft.app"
            BlueprintName = "PitchCraft"
            ReferencedContainer = "container:PitchCraft.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


def main() -> None:
    os.makedirs(SCHEMES_DIR, exist_ok=True)
    pbx, app_id, test_id = build_pbxproj()
    with open(os.path.join(XCODEPROJ, "project.pbxproj"), "w", encoding="utf-8") as f:
        f.write(pbx)
    with open(os.path.join(SCHEMES_DIR, "PitchCraft.xcscheme"), "w", encoding="utf-8") as f:
        f.write(build_scheme(app_id, test_id))
    print(f"Generated {XCODEPROJ} cleanly.")


if __name__ == "__main__":
    main()
