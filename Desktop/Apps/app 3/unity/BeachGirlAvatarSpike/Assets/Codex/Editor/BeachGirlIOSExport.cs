#if UNITY_EDITOR
using System;
using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;

namespace Codex.BeachGirlSpike.Editor
{
    public static class BeachGirlIOSExport
    {
        private const string OutputPathArgument = "-codexBuildOutputPath";
        private const string SimulatorArgument = "-codexBuildForSimulator";

        [MenuItem("Codex/Beach Girl Spike/Build iOS Export")]
        public static void BuildFromMenu()
        {
            BuildExport(GetDefaultOutputPath());
        }

        public static void BuildFromCommandLine()
        {
            var outputPath = GetCommandLineArgumentValue(OutputPathArgument);
            if (string.IsNullOrWhiteSpace(outputPath))
            {
                outputPath = GetDefaultOutputPath();
            }

            BuildExport(outputPath, HasCommandLineFlag(SimulatorArgument));
        }

        private static void BuildExport(string outputPath, bool buildForSimulator = false)
        {
            outputPath = Path.GetFullPath(outputPath);
            Directory.CreateDirectory(outputPath);

            // Ensure the spike scene contains bridge components and preferred avatar prefab.
            BeachGirlSpikeBootstrap.PrepareProvidedScene();

            var previousSdkVersion = PlayerSettings.iOS.sdkVersion;
            var previousSimulatorArchitecture = PlayerSettings.iOS.simulatorSdkArchitecture;
            var previousBuildConfig = EditorUserBuildSettings.iOSXcodeBuildConfig;

            if (EditorUserBuildSettings.activeBuildTarget != BuildTarget.iOS)
            {
                EditorUserBuildSettings.SwitchActiveBuildTarget(BuildTargetGroup.iOS, BuildTarget.iOS);
            }

            try
            {
                if (buildForSimulator)
                {
                    PlayerSettings.iOS.sdkVersion = iOSSdkVersion.SimulatorSDK;
                    PlayerSettings.iOS.simulatorSdkArchitecture = AppleMobileArchitectureSimulator.ARM64;
                    EditorUserBuildSettings.iOSXcodeBuildConfig = XcodeBuildConfig.Debug;
                }
                else
                {
                    PlayerSettings.iOS.sdkVersion = iOSSdkVersion.DeviceSDK;
                    EditorUserBuildSettings.iOSXcodeBuildConfig = XcodeBuildConfig.Release;
                }

                var buildOptions = new BuildPlayerOptions
                {
                    scenes = new[] { BeachGirlSpikeDefaults.PreferredScenePath },
                    locationPathName = outputPath,
                    target = BuildTarget.iOS,
                    options = BuildOptions.None
                };

                var report = BuildPipeline.BuildPlayer(buildOptions);
                if (report.summary.result != BuildResult.Succeeded)
                {
                    throw new Exception($"iOS export failed: {report.summary.result} ({report.summary.totalErrors} errors).");
                }
            }
            finally
            {
                PlayerSettings.iOS.sdkVersion = previousSdkVersion;
                PlayerSettings.iOS.simulatorSdkArchitecture = previousSimulatorArchitecture;
                EditorUserBuildSettings.iOSXcodeBuildConfig = previousBuildConfig;
            }

            Debug.Log($"Beach Girl iOS export succeeded at: {outputPath}");
        }

        private static string GetDefaultOutputPath()
        {
            return Path.Combine(Application.dataPath, "..", "Builds", "iOS");
        }

        private static string GetCommandLineArgumentValue(string name)
        {
            var args = Environment.GetCommandLineArgs();
            for (var index = 0; index < args.Length - 1; index += 1)
            {
                if (string.Equals(args[index], name, StringComparison.Ordinal))
                {
                    return args[index + 1];
                }
            }

            return string.Empty;
        }

        private static bool HasCommandLineFlag(string name)
        {
            var args = Environment.GetCommandLineArgs();
            for (var index = 0; index < args.Length; index += 1)
            {
                if (string.Equals(args[index], name, StringComparison.Ordinal))
                {
                    return true;
                }
            }

            return false;
        }
    }
}
#endif
