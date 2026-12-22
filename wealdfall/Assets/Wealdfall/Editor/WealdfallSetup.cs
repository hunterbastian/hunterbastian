using System.IO;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.SceneManagement;
using UnityEngine;

namespace Wealdfall.EditorTools
{
    /// <summary>Sets the project up the first time it is opened. Everything here can be run again from the Wealdfall menu.</summary>
    [InitializeOnLoad]
    static class WealdfallSetup
    {
        const string Scene = "Assets/Wealdfall/March.unity", Id = "com.wealdfall.game";
        static WealdfallSetup() { EditorApplication.delayCall += () => { if (!EditorApplication.isPlayingOrWillChangePlaymode && !File.Exists(Scene)) Setup(); }; }

        [MenuItem("Wealdfall/Set up project")]
        static void Setup()
        {
            // the lighting is tuned for linear colour; in gamma everything comes out washed and flat
            PlayerSettings.colorSpace = ColorSpace.Linear; PlayerSettings.productName = "Wealdfall"; PlayerSettings.runInBackground = true;
            PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft; PlayerSettings.SetApplicationIdentifier(NamedBuildTarget.iOS, Id); PlayerSettings.SetApplicationIdentifier(NamedBuildTarget.Standalone, Id);
            OldInput();
            if (!File.Exists(Scene)) { var s = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single); EditorSceneManager.SaveScene(s, Scene); }
            EditorBuildSettings.scenes = new[] { new EditorBuildSettingsScene(Scene, true) }; AssetDatabase.SaveAssets();
            Debug.Log("Wealdfall is set up. Press Play: the whole march is built when the game starts.");
        }

        /// <summary>The game reads keys through the classic Input class.</summary>
        static void OldInput()
        {
            var all = AssetDatabase.LoadAllAssetsAtPath("ProjectSettings/ProjectSettings.asset"); if (all.Length == 0) return; var o = new SerializedObject(all[0]); var p = o.FindProperty("activeInputHandler");
            if (p == null || p.intValue != 1) return; p.intValue = 2; o.ApplyModifiedProperties(); Debug.LogWarning("Wealdfall: turned on the classic input manager. Restart the Editor once for it to take effect.");
        }

        [MenuItem("Wealdfall/Build for Mac")]
        static void Mac() => Build(BuildTarget.StandaloneOSX, "Builds/Mac/Wealdfall.app");
        [MenuItem("Wealdfall/Build Xcode project for iPhone")]
        static void Phone() => Build(BuildTarget.iOS, "Builds/iPhone");
        static void Build(BuildTarget target, string to)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(to)); var r = BuildPipeline.BuildPlayer(new[] { Scene }, to, target, BuildOptions.None);
            if (r.summary.result == UnityEditor.Build.Reporting.BuildResult.Succeeded) EditorUtility.RevealInFinder(to); else Debug.LogError("Wealdfall: the build did not finish. If the platform is missing, add it in Unity Hub under Installs.");
        }

        /// <summary>Clears the saved game, for trying the opening again.</summary>
        [MenuItem("Wealdfall/Forget my saved game")]
        static void Forget() { if (EditorUtility.DisplayDialog("Forget the saved game?", "Your walkers, levels and settings on this machine will be lost.", "Forget it", "Keep it")) PlayerPrefs.DeleteAll(); }

#if UNITY_IOS
        /// <summary>iPhones refuse local connections unless the app says why it wants them.</summary>
        [UnityEditor.Callbacks.PostProcessBuild]
        static void Plist(BuildTarget target, string at)
        {
            if (target != BuildTarget.iOS) return; string f = Path.Combine(at, "Info.plist"); var p = new UnityEditor.iOS.Xcode.PlistDocument(); p.ReadFromFile(f);
            p.root.SetString("NSLocalNetworkUsageDescription", "Wealdfall uses your local network to join marches hosted nearby."); p.WriteToFile(f);
        }
#endif
    }
}
