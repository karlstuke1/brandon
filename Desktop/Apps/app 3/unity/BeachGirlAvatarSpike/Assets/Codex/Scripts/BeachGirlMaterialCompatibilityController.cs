using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace Codex.BeachGirlSpike
{
    public sealed class BeachGirlMaterialCompatibilityController : MonoBehaviour
    {
        private static readonly string[] BaseMapProperties = { "_BaseMap", "_MainTex", "_BaseColorMap" };
        private static readonly string[] BaseColorProperties = { "_BaseColor", "_Color", "_Tint" };
        private static readonly string[] NormalMapProperties = { "_BumpMap", "_NormalMap" };
        private static readonly string[] MaskMapProperties = { "_MaskMap", "_MetallicGlossMap", "_OcclusionMap" };
        private static readonly string[] SmoothnessProperties = { "_Smoothness", "_Glossiness" };
        private static readonly string[] MetallicProperties = { "_Metallic" };
        private static readonly string[] AlphaClipProperties = { "_AlphaClip", "_UseAlphaClip", "_AlphaClipping" };
        private static readonly string[] AlphaCutoffProperties = { "_Cutoff", "_AlphaCutoff" };
        private static readonly string[] CullProperties = { "_Cull", "_CullMode" };

        private readonly List<Material> generatedMaterials = new();
        private BeachGirlRigResolver rigResolver;

        public void Configure(BeachGirlRigResolver resolver)
        {
            rigResolver = resolver;
            ApplyMaterials();
        }

        private void ApplyMaterials()
        {
            if (rigResolver?.AvatarRoot == null)
            {
                return;
            }

            var fallbackShader = ResolveFallbackShader();
            if (fallbackShader == null)
            {
                return;
            }

            foreach (var renderer in rigResolver.AvatarRoot.GetComponentsInChildren<Renderer>(true))
            {
                var sourceMaterials = renderer.sharedMaterials;
                var nextMaterials = new Material[sourceMaterials.Length];
                var didReplaceAny = false;
                var isHairRenderer = false;

                for (var index = 0; index < sourceMaterials.Length; index += 1)
                {
                    var sourceMaterial = sourceMaterials[index];
                    if (sourceMaterial == null)
                    {
                        nextMaterials[index] = null;
                        continue;
                    }

                    if (ShouldKeepVendorLolaMaterial(sourceMaterial))
                    {
                        nextMaterials[index] = sourceMaterial;
                        if (IsHairMaterial(sourceMaterial))
                        {
                            isHairRenderer = true;
                        }

                        continue;
                    }

                    var needsConversion = ShouldConvert(sourceMaterial);
                    var tunedMaterial = needsConversion
                        ? ConvertMaterial(sourceMaterial, fallbackShader)
                        : new Material(sourceMaterial);

                    generatedMaterials.Add(tunedMaterial);
                    if (needsConversion || IsCodexGeneratedMaterial(sourceMaterial))
                    {
                        TuneMaterial(tunedMaterial);
                    }
                    else
                    {
                        TuneVendorMaterial(tunedMaterial);
                    }
                    nextMaterials[index] = tunedMaterial;
                    didReplaceAny = true;

                    if (IsHairMaterial(tunedMaterial))
                    {
                        isHairRenderer = true;
                    }
                }

                if (didReplaceAny)
                {
                    renderer.sharedMaterials = nextMaterials;
                }

                if (isHairRenderer)
                {
                    renderer.shadowCastingMode = ShadowCastingMode.Off;
                    renderer.receiveShadows = false;
                }
            }
        }

        private static bool ShouldKeepVendorLolaMaterial(Material material)
        {
            if (material == null || IsCodexGeneratedMaterial(material))
            {
                return false;
            }

            var name = material.name ?? string.Empty;
            return name.Contains("MAT_LOLA_", System.StringComparison.OrdinalIgnoreCase);
        }

        private Material ConvertMaterial(Material source, Shader fallbackShader)
        {
            var converted = new Material(fallbackShader)
            {
                name = $"{source.name}_Fallback"
            };

            converted.color = FirstColor(source, BaseColorProperties, Color.white);

            var baseMap = FirstTexture(source, BaseMapProperties);
            if (baseMap != null && converted.HasProperty("_MainTex"))
            {
                converted.SetTexture("_MainTex", baseMap);
            }

            if (baseMap != null && converted.HasProperty("_BaseMap"))
            {
                converted.SetTexture("_BaseMap", baseMap);
            }

            var normalMap = FirstTexture(source, NormalMapProperties);
            if (normalMap != null && converted.HasProperty("_BumpMap"))
            {
                converted.EnableKeyword("_NORMALMAP");
                converted.SetTexture("_BumpMap", normalMap);
            }

            var maskMap = FirstTexture(source, MaskMapProperties);
            if (maskMap != null && converted.HasProperty("_MetallicGlossMap"))
            {
                converted.EnableKeyword("_METALLICGLOSSMAP");
                converted.SetTexture("_MetallicGlossMap", maskMap);
            }

            if (converted.HasProperty("_Glossiness"))
            {
                converted.SetFloat("_Glossiness", FirstFloat(source, SmoothnessProperties, 0.28f));
            }

            if (converted.HasProperty("_Smoothness"))
            {
                converted.SetFloat("_Smoothness", FirstFloat(source, SmoothnessProperties, 0.28f));
            }

            if (converted.HasProperty("_Metallic"))
            {
                converted.SetFloat("_Metallic", FirstFloat(source, MetallicProperties, 0f));
            }

            if (converted.HasProperty("_Cutoff"))
            {
                converted.SetFloat("_Cutoff", FirstFloat(source, AlphaCutoffProperties, 0.22f));
            }

            if (converted.HasProperty("_Cull"))
            {
                converted.SetFloat("_Cull", 0f);
            }

            if (converted.HasProperty("_OcclusionStrength"))
            {
                converted.SetFloat("_OcclusionStrength", 0.18f);
            }

            if (converted.HasProperty("_AlphaClip"))
            {
                var alphaClip = FirstFloat(source, AlphaClipProperties, 0f) > 0.5f;
                converted.SetFloat("_AlphaClip", alphaClip ? 1f : 0f);
            }

            var sourceUsesAlphaClip = FirstFloat(source, AlphaClipProperties, 0f) > 0.5f;
            if (sourceUsesAlphaClip || IsHairMaterial(source))
            {
                ConfigureAsCutout(converted);
                if (converted.HasProperty("_Cutoff"))
                {
                    converted.SetFloat(
                        "_Cutoff",
                        Mathf.Clamp(FirstFloat(source, AlphaCutoffProperties, 0.24f), 0.16f, 0.32f)
                    );
                }
            }

            return converted;
        }

        private static bool ShouldConvert(Material material)
        {
            if (material == null)
            {
                return false;
            }

            var shader = material.shader;
            if (shader == null)
            {
                return true;
            }

            var shaderName = shader.name ?? string.Empty;
            return shaderName.Contains("Hidden/InternalErrorShader")
                || shaderName.Contains("Shader Graphs/IDA_")
                || shaderName.Contains("HDRP/")
                || shaderName.Contains("HDRenderPipeline")
                || shaderName.Contains("ERROR");
        }

        private void TuneMaterial(Material material)
        {
            if (material == null)
            {
                return;
            }

            if (IsSkinMaterial(material))
            {
                if (material.HasProperty("_BumpScale"))
                {
                    material.SetFloat("_BumpScale", 0.24f);
                }

                if (material.HasProperty("_OcclusionStrength"))
                {
                    material.SetFloat("_OcclusionStrength", 0.04f);
                }

                if (material.HasProperty("_Glossiness"))
                {
                    material.SetFloat("_Glossiness", Mathf.Clamp(material.GetFloat("_Glossiness"), 0.24f, 0.32f));
                }

                if (material.HasProperty("_GlossMapScale"))
                {
                    material.SetFloat("_GlossMapScale", 0.28f);
                }

                if (material.HasProperty("_Metallic"))
                {
                    material.SetFloat("_Metallic", 0f);
                }

                if (material.HasProperty("_Color"))
                {
                    var baseColor = material.GetColor("_Color");
                    var warmed = new Color(
                        Mathf.Clamp01(baseColor.r * 1.04f),
                        Mathf.Clamp01(baseColor.g * 1.03f),
                        Mathf.Clamp01(baseColor.b * 1.02f),
                        baseColor.a
                    );
                    material.SetColor("_Color", warmed);
                }

                DisableEmission(material);
            }

            if (IsHairMaterial(material))
            {
                ConfigureAsCutout(material);

                if (material.HasProperty("_BumpScale"))
                {
                    material.SetFloat("_BumpScale", 0.12f);
                }

                if (material.HasProperty("_OcclusionStrength"))
                {
                    material.SetFloat("_OcclusionStrength", 0.02f);
                }

                if (material.HasProperty("_Glossiness"))
                {
                    material.SetFloat("_Glossiness", 0.26f);
                }

                if (material.HasProperty("_Metallic"))
                {
                    material.SetFloat("_Metallic", 0f);
                }

                if (material.HasProperty("_Cutoff"))
                {
                    material.SetFloat("_Cutoff", 0.20f);
                }

                DisableEmission(material);

                if (material.HasProperty("_Cull"))
                {
                    material.SetFloat("_Cull", 0f);
                }
            }

            if (IsEyeMaterial(material))
            {
                if (material.HasProperty("_BumpScale"))
                {
                    material.SetFloat("_BumpScale", 0.10f);
                }

                if (material.HasProperty("_OcclusionStrength"))
                {
                    material.SetFloat("_OcclusionStrength", 0f);
                }

                if (material.HasProperty("_Glossiness"))
                {
                    material.SetFloat("_Glossiness", Mathf.Clamp(material.GetFloat("_Glossiness"), 0.52f, 0.72f));
                }

                if (material.HasProperty("_GlossMapScale"))
                {
                    material.SetFloat("_GlossMapScale", 0.72f);
                }

                if (material.HasProperty("_Metallic"))
                {
                    material.SetFloat("_Metallic", 0f);
                }

                if (material.HasProperty("_Color"))
                {
                    var baseColor = material.GetColor("_Color");
                    material.SetColor("_Color", new Color(
                        Mathf.Clamp01(baseColor.r * 1.02f),
                        Mathf.Clamp01(baseColor.g * 1.02f),
                        Mathf.Clamp01(baseColor.b * 1.03f),
                        baseColor.a
                    ));
                }

                DisableEmission(material);
            }
        }

        private void TuneVendorMaterial(Material material)
        {
            if (material == null)
            {
                return;
            }

            if (IsSkinMaterial(material))
            {
                if (material.HasProperty("_OcclusionStrength"))
                {
                    material.SetFloat("_OcclusionStrength", Mathf.Min(material.GetFloat("_OcclusionStrength"), 0.18f));
                }

                if (material.HasProperty("_Glossiness"))
                {
                    material.SetFloat("_Glossiness", Mathf.Clamp(material.GetFloat("_Glossiness"), 0.28f, 0.42f));
                }

                if (material.HasProperty("_Smoothness"))
                {
                    material.SetFloat("_Smoothness", Mathf.Clamp(material.GetFloat("_Smoothness"), 0.28f, 0.42f));
                }

                if (material.HasProperty("_GlossMapScale"))
                {
                    material.SetFloat("_GlossMapScale", Mathf.Clamp(material.GetFloat("_GlossMapScale"), 0.32f, 0.58f));
                }

                if (material.HasProperty("_Color"))
                {
                    var baseColor = material.GetColor("_Color");
                    material.SetColor("_Color", new Color(
                        Mathf.Clamp01(baseColor.r * 1.03f),
                        Mathf.Clamp01(baseColor.g * 1.02f),
                        Mathf.Clamp01(baseColor.b * 1.01f),
                        baseColor.a
                    ));
                }
            }

            if (IsHairMaterial(material))
            {
                if (material.HasProperty("_OcclusionStrength"))
                {
                    material.SetFloat("_OcclusionStrength", Mathf.Min(material.GetFloat("_OcclusionStrength"), 0.10f));
                }

                if (material.HasProperty("_Glossiness"))
                {
                    material.SetFloat("_Glossiness", Mathf.Clamp(material.GetFloat("_Glossiness"), 0.30f, 0.48f));
                }

                if (material.HasProperty("_Smoothness"))
                {
                    material.SetFloat("_Smoothness", Mathf.Clamp(material.GetFloat("_Smoothness"), 0.32f, 0.50f));
                }
            }

            if (IsEyeMaterial(material))
            {
                if (material.HasProperty("_OcclusionStrength"))
                {
                    material.SetFloat("_OcclusionStrength", 0f);
                }

                if (material.HasProperty("_Glossiness"))
                {
                    material.SetFloat("_Glossiness", Mathf.Max(material.GetFloat("_Glossiness"), 0.66f));
                }

                if (material.HasProperty("_Smoothness"))
                {
                    material.SetFloat("_Smoothness", Mathf.Max(material.GetFloat("_Smoothness"), 0.68f));
                }
            }

            DisableEmission(material);

            if (IsLashMaterial(material) || IsHairMaterial(material))
            {
                if (material.HasProperty("_Cull"))
                {
                    material.SetFloat("_Cull", 0f);
                }
            }
        }

        private static bool IsSkinMaterial(Material material)
        {
            var name = material.name ?? string.Empty;
            return name.Contains("MAT_BG_HEAD", System.StringComparison.OrdinalIgnoreCase)
                || name.Contains("MAT_BG_BODY", System.StringComparison.OrdinalIgnoreCase)
                || name.Contains("MAT_LOLA_HEAD", System.StringComparison.OrdinalIgnoreCase)
                || name.Contains("MAT_LOLA_BODY", System.StringComparison.OrdinalIgnoreCase)
                || name.Contains("HEAD", System.StringComparison.OrdinalIgnoreCase)
                || name.Contains("BODY", System.StringComparison.OrdinalIgnoreCase);
        }

        private static bool IsHairMaterial(Material material)
        {
            var name = material.name ?? string.Empty;
            return name.Contains("HAIR", System.StringComparison.OrdinalIgnoreCase);
        }

        private static bool IsEyeMaterial(Material material)
        {
            var name = material.name ?? string.Empty;
            return name.Contains("EYE", System.StringComparison.OrdinalIgnoreCase)
                || name.Contains("IRIS", System.StringComparison.OrdinalIgnoreCase)
                || name.Contains("PUPIL", System.StringComparison.OrdinalIgnoreCase);
        }

        private static bool IsLashMaterial(Material material)
        {
            var name = material.name ?? string.Empty;
            return name.Contains("LASH", System.StringComparison.OrdinalIgnoreCase);
        }

        private static bool IsCodexGeneratedMaterial(Material material)
        {
            var name = material.name ?? string.Empty;
            return name.Contains("_App", System.StringComparison.OrdinalIgnoreCase)
                || name.Contains("_Fallback", System.StringComparison.OrdinalIgnoreCase);
        }

        private static Shader ResolveFallbackShader()
        {
            return Shader.Find("Universal Render Pipeline/Lit")
                ?? Shader.Find("Universal Render Pipeline/Simple Lit")
                ?? Shader.Find("Standard")
                ?? Shader.Find("Diffuse");
        }

        private static void ConfigureAsCutout(Material material)
        {
            material.SetOverrideTag("RenderType", "TransparentCutout");

            if (material.HasProperty("_Mode"))
            {
                material.SetFloat("_Mode", 1f);
            }

            if (material.HasProperty("_SrcBlend"))
            {
                material.SetInt("_SrcBlend", (int)BlendMode.One);
            }

            if (material.HasProperty("_DstBlend"))
            {
                material.SetInt("_DstBlend", (int)BlendMode.Zero);
            }

            if (material.HasProperty("_ZWrite"))
            {
                material.SetInt("_ZWrite", 1);
            }

            material.DisableKeyword("_ALPHABLEND_ON");
            material.DisableKeyword("_ALPHAPREMULTIPLY_ON");
            material.EnableKeyword("_ALPHATEST_ON");
            material.renderQueue = (int)RenderQueue.AlphaTest;
        }

        private static void DisableEmission(Material material)
        {
            if (material.HasProperty("_EmissionColor"))
            {
                material.SetColor("_EmissionColor", Color.black);
            }

            material.DisableKeyword("_EMISSION");
        }

        private static Texture FirstTexture(Material material, IEnumerable<string> propertyNames)
        {
            foreach (var propertyName in propertyNames)
            {
                if (material.HasProperty(propertyName))
                {
                    var texture = material.GetTexture(propertyName);
                    if (texture != null)
                    {
                        return texture;
                    }
                }
            }

            return null;
        }

        private static Color FirstColor(Material material, IEnumerable<string> propertyNames, Color fallback)
        {
            foreach (var propertyName in propertyNames)
            {
                if (material.HasProperty(propertyName))
                {
                    return material.GetColor(propertyName);
                }
            }

            return fallback;
        }

        private static float FirstFloat(Material material, IEnumerable<string> propertyNames, float fallback)
        {
            foreach (var propertyName in propertyNames)
            {
                if (material.HasProperty(propertyName))
                {
                    return material.GetFloat(propertyName);
                }
            }

            return fallback;
        }

        private void OnDestroy()
        {
            foreach (var material in generatedMaterials)
            {
                if (material != null)
                {
                    Destroy(material);
                }
            }

            generatedMaterials.Clear();
        }
    }
}
