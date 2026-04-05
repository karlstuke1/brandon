#if UNITY_EDITOR
using System.IO;
using System.Text;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace Codex.BeachGirlSpike.Editor
{
    public static class LolaDiagnostics
    {
        private const string OutputPath = "/tmp/lola-diagnostics.txt";
        private const string VendorURPPackagePath = "Assets/Ida Faber/Shaders/URP_KPOP_Lola.unitypackage";

        [MenuItem("Codex/Beach Girl Spike/Import Lola Vendor URP Package")]
        public static void ImportLolaVendorURPPackage()
        {
            if (!File.Exists(VendorURPPackagePath))
            {
                throw new FileNotFoundException($"Missing vendor URP package at {VendorURPPackagePath}");
            }

            AssetDatabase.ImportPackage(VendorURPPackagePath, false);
            AssetDatabase.SaveAssets();
            AssetDatabase.Refresh();
            Debug.Log("Imported Lola vendor URP package.");
        }

        [MenuItem("Codex/Beach Girl Spike/Dump Lola Diagnostics")]
        public static void DumpLolaDiagnostics()
        {
            var builder = new StringBuilder();
            DumpModelAsset(BeachGirlSpikeDefaults.PreferredPrefabPath, builder);
            DumpModelAsset("Assets/Ida Faber/KPOP Lola/Prefabs/SK_LOLA_PERFORMANCE Red.prefab", builder);
            DumpModelAsset("Assets/Ida Faber/KPOP Lola/Prefabs/SK_LOLA_AllPartsTogether Variant.prefab", builder);
            DumpModelAsset("Assets/Lola/Mesh/FBX/SepatedMesh/SK_LOLA_HEAD.fbx", builder);
            DumpModelAsset("Assets/Lola/Mesh/FBX/SepatedMesh/SK_LOLA_HAIR.fbx", builder);
            DumpModelAsset("Assets/Lola/Mesh/FBX/SepatedMesh/SK_LOLA_HAIR_BRAID.fbx", builder);

            File.WriteAllText(OutputPath, builder.ToString());
            Debug.Log($"Wrote Lola diagnostics to {OutputPath}");
        }

        [MenuItem("Codex/Beach Girl Spike/Dump Prepared Stage Diagnostics")]
        public static void DumpPreparedStageDiagnostics()
        {
            BeachGirlSpikeBootstrap.PrepareProvidedScene();
            var scene = EditorSceneManager.OpenScene(BeachGirlSpikeDefaults.PreferredScenePath, OpenSceneMode.Single);
            var builder = new StringBuilder();
            builder.AppendLine($"=== STAGE {scene.path} ===");

            foreach (var root in scene.GetRootGameObjects())
            {
                builder.AppendLine($"root={root.name} active={root.activeSelf}");
            }

            foreach (var animator in Resources.FindObjectsOfTypeAll<Animator>())
            {
                if (animator == null || animator.gameObject.scene.path != scene.path)
                {
                    continue;
                }

                if (!animator.gameObject.name.StartsWith("SK_LOLA_", System.StringComparison.OrdinalIgnoreCase))
                {
                    continue;
                }

                builder.AppendLine($"avatar={animator.gameObject.name} active={animator.gameObject.activeInHierarchy}");
                var avatarBounds = BeachGirlRigResolver.CalculateBounds(animator.transform);
                builder.AppendLine(
                    $"  avatarBounds center={avatarBounds.center} size={avatarBounds.size} min={avatarBounds.min} max={avatarBounds.max}"
                );
                foreach (var renderer in animator.GetComponentsInChildren<Renderer>(true))
                {
                    builder.AppendLine(
                        $"  renderer={renderer.gameObject.name} activeSelf={renderer.gameObject.activeSelf} activeInHierarchy={renderer.gameObject.activeInHierarchy} boundsMin={renderer.bounds.min} boundsMax={renderer.bounds.max}"
                    );
                }
            }

            File.WriteAllText(OutputPath, builder.ToString());
            Debug.Log($"Wrote prepared stage diagnostics to {OutputPath}");
        }

        private static void DumpModelAsset(string assetPath, StringBuilder builder)
        {
            builder.AppendLine($"=== MODEL {assetPath} ===");

            var prefab = AssetDatabase.LoadAssetAtPath<GameObject>(assetPath);
            if (prefab == null)
            {
                builder.AppendLine("missing prefab");
                builder.AppendLine();
                return;
            }

            var importer = AssetImporter.GetAtPath(assetPath) as ModelImporter;
            if (importer != null)
            {
                builder.AppendLine($"materialImportMode={importer.materialImportMode}");
                builder.AppendLine($"materialLocation={importer.materialLocation}");
                builder.AppendLine($"materialName={importer.materialName}");
                builder.AppendLine($"materialSearch={importer.materialSearch}");
                builder.AppendLine($"importBlendShapes={importer.importBlendShapes}");
                builder.AppendLine($"animationType={importer.animationType}");
            }

            builder.AppendLine("-- subassets --");
            foreach (var asset in AssetDatabase.LoadAllAssetsAtPath(assetPath))
            {
                if (asset == null)
                {
                    continue;
                }

                builder.AppendLine($"{asset.GetType().Name}: {asset.name}");
            }

            builder.AppendLine("-- renderers --");
            foreach (var renderer in prefab.GetComponentsInChildren<Renderer>(true))
            {
                builder.AppendLine($"renderer={BuildPath(renderer.transform)} type={renderer.GetType().Name}");
                var materials = renderer.sharedMaterials;
                for (var index = 0; index < materials.Length; index += 1)
                {
                    DumpMaterial(materials[index], index, builder);
                }

                if (renderer is SkinnedMeshRenderer skinned && skinned.sharedMesh != null)
                {
                    builder.AppendLine(
                        $"mesh={skinned.sharedMesh.name} blendShapeCount={skinned.sharedMesh.blendShapeCount}"
                    );

                    for (var blendIndex = 0; blendIndex < skinned.sharedMesh.blendShapeCount; blendIndex += 1)
                    {
                        builder.AppendLine(
                            $"  blendShape[{blendIndex}]={skinned.sharedMesh.GetBlendShapeName(blendIndex)}"
                        );
                    }
                }
            }

            builder.AppendLine();
        }

        private static void DumpMaterial(Material material, int index, StringBuilder builder)
        {
            if (material == null)
            {
                builder.AppendLine($"  material[{index}]=<null>");
                return;
            }

            builder.AppendLine(
                $"  material[{index}]={material.name} shader={(material.shader != null ? material.shader.name : "<null>")}"
            );
            DumpTexture(material, "_BaseMap", builder);
            DumpTexture(material, "_MainTex", builder);
            DumpTexture(material, "_BumpMap", builder);
            DumpTexture(material, "_MaskMap", builder);
            DumpTexture(material, "_MetallicGlossMap", builder);

            if (material.HasProperty("_Color"))
            {
                builder.AppendLine($"    _Color={material.GetColor("_Color")}");
            }

            if (material.HasProperty("_BaseColor"))
            {
                builder.AppendLine($"    _BaseColor={material.GetColor("_BaseColor")}");
            }

            if (material.HasProperty("_Surface"))
            {
                builder.AppendLine($"    _Surface={material.GetFloat("_Surface")}");
            }

            if (material.HasProperty("_AlphaClip"))
            {
                builder.AppendLine($"    _AlphaClip={material.GetFloat("_AlphaClip")}");
            }

            if (material.HasProperty("_Cutoff"))
            {
                builder.AppendLine($"    _Cutoff={material.GetFloat("_Cutoff")}");
            }
        }

        private static void DumpTexture(Material material, string propertyName, StringBuilder builder)
        {
            if (!material.HasProperty(propertyName))
            {
                return;
            }

            var texture = material.GetTexture(propertyName);
            builder.AppendLine($"    {propertyName}={(texture != null ? texture.name : "<null>")}");
        }

        private static string BuildPath(Transform transform)
        {
            if (transform == null)
            {
                return "<null>";
            }

            var path = transform.name;
            while (transform.parent != null)
            {
                transform = transform.parent;
                path = $"{transform.name}/{path}";
            }

            return path;
        }
    }
}
#endif
