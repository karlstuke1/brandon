using System;
using System.Collections.Generic;
using System.Text;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class FaceBlendShapeDriver : MonoBehaviour
    {
        private enum FacialRendererRole
        {
            Head,
            Lashes,
            Teeth
        }

        private const float BlinkSquintScale = 0.16f;
        private const float BlinkCheekSquintScale = 0.06f;
        private const float MinimumCoverageRatio = 0.4f;
        private const int MinimumFaceCoverage = 6;
        private const int ExpectedVisemeCount = 15;

        private readonly struct BlendShapeBinding
        {
            public BlendShapeBinding(SkinnedMeshRenderer renderer, int index, FacialRendererRole role)
            {
                Renderer = renderer;
                Index = index;
                Role = role;
            }

            public SkinnedMeshRenderer Renderer { get; }
            public int Index { get; }
            public FacialRendererRole Role { get; }
        }

        private readonly struct RendererCoverage
        {
            public RendererCoverage(SkinnedMeshRenderer renderer, int coverage, int priority)
            {
                Renderer = renderer;
                Coverage = coverage;
                Priority = priority;
            }

            public SkinnedMeshRenderer Renderer { get; }
            public int Coverage { get; }
            public int Priority { get; }
        }

        [SerializeField] private FaceBlendShapeMap map;
        [SerializeField] private FaceSpeechProfile speechProfile;
        [SerializeField] private Transform jawTransform;
        [SerializeField] private float faceSmoothing = 14f;
        [SerializeField] private float jawFallbackAngle = 10f;

        private readonly Dictionary<FaceBlendShapeChannel, List<BlendShapeBinding>> bindings = new();
        private readonly float[] currentWeights = new float[FaceBlendShapeChannels.Count];
        private readonly float[] targetWeights = new float[FaceBlendShapeChannels.Count];
        private readonly float[] speechWeights = new float[FaceBlendShapeChannels.Count];
        private readonly float[] expressionWeights = new float[FaceBlendShapeChannels.Count];
        private readonly float[] proceduralWeights = new float[FaceBlendShapeChannels.Count];
        private readonly float[] speechShapePose = new float[FaceBlendShapeChannels.Count];
        private readonly float[] speechVisemes = new float[ExpectedVisemeCount];

        private SkinnedMeshRenderer[] configuredRenderers = Array.Empty<SkinnedMeshRenderer>();
        private float blinkLeft;
        private float blinkRight;
        private float speechJawOpen;
        private float speechEnergy;
        private bool useSpeechShapePose;
        private Quaternion jawBaseLocalRotation;
        private bool jawFallbackEnabled;

        public void Configure(
            FaceBlendShapeMap configuredMap,
            Transform configuredJaw,
            FaceSpeechProfile configuredSpeechProfile,
            SkinnedMeshRenderer[] renderers)
        {
            map = configuredMap != null ? configuredMap : FaceBlendShapeMap.CreateDefault();
            jawTransform = configuredJaw;
            speechProfile = configuredSpeechProfile != null ? configuredSpeechProfile : FaceSpeechProfile.CreateDefault();
            configuredRenderers = renderers ?? Array.Empty<SkinnedMeshRenderer>();
            CacheBindings();
        }

        public void SetSpeech(float[] visemes, float jawOpen, float energy)
        {
            useSpeechShapePose = false;
            Array.Clear(speechVisemes, 0, speechVisemes.Length);
            if (visemes != null)
            {
                Array.Copy(visemes, speechVisemes, Mathf.Min(visemes.Length, speechVisemes.Length));
            }

            speechJawOpen = Mathf.Clamp01(jawOpen);
            speechEnergy = Mathf.Clamp01(energy);
        }

        public void SetSpeechShapePose(float[] channelWeights, float energy)
        {
            useSpeechShapePose = true;
            Array.Clear(speechShapePose, 0, speechShapePose.Length);
            if (channelWeights != null)
            {
                Array.Copy(channelWeights, speechShapePose, Mathf.Min(channelWeights.Length, speechShapePose.Length));
            }

            speechEnergy = Mathf.Clamp01(energy);
            speechJawOpen = speechShapePose[(int)FaceBlendShapeChannel.JawOpen];
        }

        public void SetExpressionWeight(FaceBlendShapeChannel channel, float weight)
        {
            expressionWeights[(int)channel] = Mathf.Clamp01(weight);
        }

        public void ClearExpressionWeights()
        {
            Array.Clear(expressionWeights, 0, expressionWeights.Length);
        }

        public void SetProceduralWeight(FaceBlendShapeChannel channel, float weight)
        {
            proceduralWeights[(int)channel] = Mathf.Clamp01(weight);
        }

        public void ClearProceduralWeights()
        {
            Array.Clear(proceduralWeights, 0, proceduralWeights.Length);
        }

        public void SetBlink(float leftWeight, float rightWeight)
        {
            blinkLeft = Mathf.Clamp01(leftWeight);
            blinkRight = Mathf.Clamp01(rightWeight);
        }

        public void ResetNeutral()
        {
            ClearSpeechPose();
        }

        public void ClearSpeechPose()
        {
            Array.Clear(speechVisemes, 0, speechVisemes.Length);
            Array.Clear(speechShapePose, 0, speechShapePose.Length);
            speechJawOpen = 0f;
            speechEnergy = 0f;
            useSpeechShapePose = false;
        }

        private void Awake()
        {
            if (map == null)
            {
                map = FaceBlendShapeMap.CreateDefault();
            }

            if (speechProfile == null)
            {
                speechProfile = FaceSpeechProfile.CreateDefault();
            }
        }

        private void LateUpdate()
        {
            if (map == null)
            {
                return;
            }

            ComposeTargets();

            var blend = 1f - Mathf.Exp(-faceSmoothing * Time.deltaTime);
            foreach (var channel in FaceBlendShapeChannels.All)
            {
                var index = (int)channel;
                currentWeights[index] = Mathf.Lerp(currentWeights[index], targetWeights[index], blend);
            }

            ApplyBlendShapes();
            ApplyJawFallback();
        }

        private void CacheBindings()
        {
            bindings.Clear();
            Array.Clear(currentWeights, 0, currentWeights.Length);
            Array.Clear(targetWeights, 0, targetWeights.Length);

            if (jawTransform != null)
            {
                jawBaseLocalRotation = jawTransform.localRotation;
            }

            if (map == null)
            {
                return;
            }

            var renderers = SelectFacialRenderers(configuredRenderers);
            foreach (var definition in map.Channels)
            {
                if (string.IsNullOrWhiteSpace(definition.blendShapeName))
                {
                    continue;
                }

                var channelBindings = new List<BlendShapeBinding>();
                foreach (var renderer in renderers)
                {
                    var mesh = renderer.sharedMesh;
                    if (mesh == null)
                    {
                        continue;
                    }

                    var index = FindBlendShapeIndex(mesh, definition.blendShapeName);
                    if (index >= 0)
                    {
                        channelBindings.Add(new BlendShapeBinding(renderer, index, GetRendererRole(renderer)));
                    }
                }

                if (channelBindings.Count > 0)
                {
                    bindings[definition.channel] = channelBindings;
                }
            }

            jawFallbackEnabled = jawTransform != null && !bindings.ContainsKey(FaceBlendShapeChannel.JawOpen);
            LogBindingSummary(renderers);
        }

        private SkinnedMeshRenderer[] SelectFacialRenderers(SkinnedMeshRenderer[] renderers)
        {
            if (map == null || renderers == null || renderers.Length == 0)
            {
                return Array.Empty<SkinnedMeshRenderer>();
            }

            var scoredRenderers = new List<RendererCoverage>();
            foreach (var renderer in renderers)
            {
                if (renderer == null ||
                    !renderer.enabled ||
                    !renderer.gameObject.activeInHierarchy ||
                    renderer.sharedMesh == null ||
                    renderer.sharedMesh.blendShapeCount == 0)
                {
                    continue;
                }

                var coverage = CountMatchingBlendShapes(renderer);
                if (coverage <= 0)
                {
                    continue;
                }

                scoredRenderers.Add(new RendererCoverage(renderer, coverage, ScoreRendererPriority(renderer)));
            }

            if (scoredRenderers.Count == 0)
            {
                return Array.Empty<SkinnedMeshRenderer>();
            }

            var maxCoverage = 0;
            foreach (var scoredRenderer in scoredRenderers)
            {
                maxCoverage = Mathf.Max(maxCoverage, scoredRenderer.Coverage);
            }

            var minimumCoverage = Mathf.Max(MinimumFaceCoverage, Mathf.CeilToInt(maxCoverage * MinimumCoverageRatio));
            var filtered = new List<RendererCoverage>();
            foreach (var scoredRenderer in scoredRenderers)
            {
                if (scoredRenderer.Coverage >= minimumCoverage || scoredRenderer.Priority > 0)
                {
                    filtered.Add(scoredRenderer);
                }
            }

            var hasPriorityRenderer = false;
            foreach (var scoredRenderer in filtered)
            {
                if (scoredRenderer.Priority > 0)
                {
                    hasPriorityRenderer = true;
                    break;
                }
            }

            var selected = new List<SkinnedMeshRenderer>();
            foreach (var scoredRenderer in filtered)
            {
                if (!hasPriorityRenderer || scoredRenderer.Priority > 0)
                {
                    selected.Add(scoredRenderer.Renderer);
                }
            }

            return selected.Count > 0 ? selected.ToArray() : renderers;
        }

        private int CountMatchingBlendShapes(SkinnedMeshRenderer renderer)
        {
            var mesh = renderer.sharedMesh;
            if (mesh == null)
            {
                return 0;
            }

            var count = 0;
            foreach (var definition in map.Channels)
            {
                if (!string.IsNullOrWhiteSpace(definition.blendShapeName) &&
                    FindBlendShapeIndex(mesh, definition.blendShapeName) >= 0)
                {
                    count++;
                }
            }

            return count;
        }

        private static int ScoreRendererPriority(SkinnedMeshRenderer renderer)
        {
            var score = 0;
            var path = GetHierarchyPath(renderer.transform);
            if (ContainsToken(path, "head") || ContainsToken(path, "face"))
            {
                score += 4;
            }

            if (ContainsToken(path, "lash"))
            {
                score += 3;
            }

            if (ContainsToken(path, "teeth") || ContainsToken(path, "tooth"))
            {
                score += 3;
            }

            if (ContainsToken(path, "eye"))
            {
                score -= 2;
            }

            return score;
        }

        private static FacialRendererRole GetRendererRole(SkinnedMeshRenderer renderer)
        {
            var path = GetHierarchyPath(renderer.transform);
            if (ContainsToken(path, "lash"))
            {
                return FacialRendererRole.Lashes;
            }

            if (ContainsToken(path, "teeth") || ContainsToken(path, "tooth"))
            {
                return FacialRendererRole.Teeth;
            }

            return FacialRendererRole.Head;
        }

        private static bool ContainsToken(string value, string token)
        {
            return value.IndexOf(token, StringComparison.OrdinalIgnoreCase) >= 0;
        }

        private static string GetHierarchyPath(Transform transform)
        {
            if (transform == null)
            {
                return string.Empty;
            }

            var path = transform.name;
            var current = transform.parent;
            while (current != null)
            {
                path = current.name + "/" + path;
                current = current.parent;
            }

            return path;
        }

        private static int FindBlendShapeIndex(Mesh mesh, string requestedName)
        {
            if (mesh == null || string.IsNullOrWhiteSpace(requestedName))
            {
                return -1;
            }

            var directIndex = mesh.GetBlendShapeIndex(requestedName);
            if (directIndex >= 0)
            {
                return directIndex;
            }

            var normalizedRequested = NormalizeBlendShapeName(requestedName);
            if (string.IsNullOrEmpty(normalizedRequested))
            {
                return -1;
            }

            for (var index = 0; index < mesh.blendShapeCount; index += 1)
            {
                var candidateName = mesh.GetBlendShapeName(index);
                if (string.Equals(
                        NormalizeBlendShapeName(candidateName),
                        normalizedRequested,
                        StringComparison.Ordinal))
                {
                    return index;
                }
            }

            return -1;
        }

        private static string NormalizeBlendShapeName(string value)
        {
            if (string.IsNullOrWhiteSpace(value))
            {
                return string.Empty;
            }

            var builder = new StringBuilder(value.Length);
            foreach (var character in value)
            {
                if (char.IsLetterOrDigit(character))
                {
                    builder.Append(char.ToLowerInvariant(character));
                }
            }

            return builder.ToString();
        }

        private void LogBindingSummary(SkinnedMeshRenderer[] renderers)
        {
            var jawBound = bindings.ContainsKey(FaceBlendShapeChannel.JawOpen);
            var blinkLeftBound = bindings.ContainsKey(FaceBlendShapeChannel.BlinkLeft);
            var blinkRightBound = bindings.ContainsKey(FaceBlendShapeChannel.BlinkRight);
            var smileLeftBound = bindings.ContainsKey(FaceBlendShapeChannel.MouthSmileLeft);
            var smileRightBound = bindings.ContainsKey(FaceBlendShapeChannel.MouthSmileRight);

            Debug.Log(
                $"FaceBlendShapeDriver.CacheBindings renderers={renderers.Length} channels={bindings.Count} " +
                $"jaw={jawBound} blinkL={blinkLeftBound} blinkR={blinkRightBound} " +
                $"smileL={smileLeftBound} smileR={smileRightBound} jawFallback={jawFallbackEnabled}"
            );
        }

        private void ComposeTargets()
        {
            Array.Clear(targetWeights, 0, targetWeights.Length);
            Array.Clear(speechWeights, 0, speechWeights.Length);

            if (useSpeechShapePose)
            {
                ComposeDirectSpeechPose();
            }
            else
            {
                ComposeVisemeSpeechPose();
            }

            ApplyLayer(targetWeights, speechWeights);
            ApplyLayer(targetWeights, expressionWeights);
            ApplyLayer(targetWeights, proceduralWeights);
            ApplyBlinkDecorators();
        }

        private void ComposeDirectSpeechPose()
        {
            Array.Copy(speechShapePose, speechWeights, speechWeights.Length);
            speechWeights[(int)FaceBlendShapeChannel.JawOpen] =
                Mathf.Max(speechWeights[(int)FaceBlendShapeChannel.JawOpen], speechJawOpen);

            EnhanceSpeechPresence();
        }

        private void ComposeVisemeSpeechPose()
        {
            var pp = SampleViseme(1);
            var ff = SampleViseme(2);
            var th = SampleViseme(3);
            var dd = SampleViseme(4);
            var kk = SampleViseme(5);
            var ch = SampleViseme(6);
            var ss = SampleViseme(7);
            var nn = SampleViseme(8);
            var rr = SampleViseme(9);
            var aa = SampleViseme(10);
            var e = SampleViseme(11);
            var ih = SampleViseme(12);
            var oh = SampleViseme(13);
            var ou = SampleViseme(14);

            var open = Mathf.Clamp01(aa + e * 0.55f + ih * 0.42f + th * 0.18f + dd * 0.16f + kk * 0.08f);
            var funnel = Mathf.Clamp01(ff * 0.7f + th * 0.3f + oh * 0.35f + rr * 0.12f);
            var pucker = Mathf.Clamp01(ou + oh * 0.35f + rr * 0.14f);
            var close = Mathf.Clamp01(pp * 1.05f + nn * 0.2f);
            var stretch = Mathf.Clamp01(ss * 0.78f + ch * 0.55f + e * 0.38f + ih * 0.28f);
            var press = Mathf.Clamp01(pp * 0.82f + ff * 0.18f);
            var smile = Mathf.Clamp01(e * 0.08f + ih * 0.06f + speechEnergy * 0.08f);
            var shrugUpper = Mathf.Clamp01(open * 0.18f + ih * 0.12f);
            var shrugLower = Mathf.Clamp01(open * 0.14f + dd * 0.08f);
            var jawOpen = Mathf.Clamp01(Mathf.Max(speechJawOpen, open));
            var upperUp = Mathf.Clamp01(e * 0.26f + ih * 0.22f + smile * 0.18f);
            var lowerDown = Mathf.Clamp01(open * 0.42f + aa * 0.28f);
            var rollUpper = Mathf.Clamp01(close * 0.26f + press * 0.18f);
            var rollLower = Mathf.Clamp01(close * 0.18f + press * 0.22f);
            var cheekPuff = Mathf.Clamp01(pucker * 0.52f + funnel * 0.28f);
            var cheekSquint = Mathf.Clamp01(smile * 0.24f + speechEnergy * 0.08f);
            var jawForward = Mathf.Clamp01(th * 0.32f + ff * 0.18f + rr * 0.14f);
            var dimple = Mathf.Clamp01(smile * 0.55f);

            SetSymmetricSpeech(FaceBlendShapeChannel.JawOpen, jawOpen);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthClose, close);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthFunnel, funnel);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthPucker, pucker);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthSmileLeft, smile);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthSmileRight, smile);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthStretchLeft, stretch);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthStretchRight, stretch);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthPressLeft, press);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthPressRight, press);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthShrugUpper, shrugUpper);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthShrugLower, shrugLower);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthUpperUpLeft, upperUp);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthUpperUpRight, upperUp);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthLowerDownLeft, lowerDown);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthLowerDownRight, lowerDown);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthRollUpper, rollUpper);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthRollLower, rollLower);
            SetSymmetricSpeech(FaceBlendShapeChannel.CheekPuff, cheekPuff);
            SetSymmetricSpeech(FaceBlendShapeChannel.CheekSquintLeft, cheekSquint);
            SetSymmetricSpeech(FaceBlendShapeChannel.CheekSquintRight, cheekSquint);
            SetSymmetricSpeech(FaceBlendShapeChannel.JawForward, jawForward);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthDimpleLeft, dimple);
            SetSymmetricSpeech(FaceBlendShapeChannel.MouthDimpleRight, dimple);

            EnhanceSpeechPresence();
        }

        private void ApplyBlendShapes()
        {
            foreach (var pair in bindings)
            {
                foreach (var binding in pair.Value)
                {
                    var weight = currentWeights[(int)pair.Key] * GetRendererGain(binding.Role, pair.Key) * 100f;
                    binding.Renderer.SetBlendShapeWeight(binding.Index, weight);
                }
            }
        }

        private void ApplyJawFallback()
        {
            if (!jawFallbackEnabled || jawTransform == null)
            {
                return;
            }

            var jawWeight = currentWeights[(int)FaceBlendShapeChannel.JawOpen];
            jawTransform.localRotation = jawBaseLocalRotation * Quaternion.Euler(-jawWeight * jawFallbackAngle, 0f, 0f);
        }

        private float SampleViseme(int index)
        {
            return index >= 0 && index < speechVisemes.Length ? speechVisemes[index] : 0f;
        }

        private void EnhanceSpeechPresence()
        {
            var browInnerUp = Mathf.Clamp01(speechEnergy * 0.10f);
            var browOuterUp = Mathf.Clamp01(speechEnergy * 0.05f);
            var smile = Mathf.Clamp01(speechWeights[(int)FaceBlendShapeChannel.MouthSmileLeft] + speechEnergy * 0.04f);
            var eyeSquint = Mathf.Clamp01(smile * 0.12f);

            speechWeights[(int)FaceBlendShapeChannel.BrowInnerUp] =
                Mathf.Max(speechWeights[(int)FaceBlendShapeChannel.BrowInnerUp], browInnerUp);
            speechWeights[(int)FaceBlendShapeChannel.BrowOuterUpLeft] =
                Mathf.Max(speechWeights[(int)FaceBlendShapeChannel.BrowOuterUpLeft], browOuterUp);
            speechWeights[(int)FaceBlendShapeChannel.BrowOuterUpRight] =
                Mathf.Max(speechWeights[(int)FaceBlendShapeChannel.BrowOuterUpRight], browOuterUp);
            speechWeights[(int)FaceBlendShapeChannel.EyeSquintLeft] =
                Mathf.Max(speechWeights[(int)FaceBlendShapeChannel.EyeSquintLeft], eyeSquint);
            speechWeights[(int)FaceBlendShapeChannel.EyeSquintRight] =
                Mathf.Max(speechWeights[(int)FaceBlendShapeChannel.EyeSquintRight], eyeSquint);
            speechWeights[(int)FaceBlendShapeChannel.MouthSmileLeft] = smile;
            speechWeights[(int)FaceBlendShapeChannel.MouthSmileRight] = smile;
        }

        private void ApplyLayer(float[] destination, float[] source)
        {
            for (var index = 0; index < destination.Length; index += 1)
            {
                destination[index] = Mathf.Clamp01(destination[index] + source[index]);
            }
        }

        private void ApplyBlinkDecorators()
        {
            targetWeights[(int)FaceBlendShapeChannel.BlinkLeft] =
                Mathf.Max(targetWeights[(int)FaceBlendShapeChannel.BlinkLeft], blinkLeft);
            targetWeights[(int)FaceBlendShapeChannel.BlinkRight] =
                Mathf.Max(targetWeights[(int)FaceBlendShapeChannel.BlinkRight], blinkRight);
            targetWeights[(int)FaceBlendShapeChannel.EyeSquintLeft] =
                Mathf.Clamp01(targetWeights[(int)FaceBlendShapeChannel.EyeSquintLeft] + blinkLeft * BlinkSquintScale);
            targetWeights[(int)FaceBlendShapeChannel.EyeSquintRight] =
                Mathf.Clamp01(targetWeights[(int)FaceBlendShapeChannel.EyeSquintRight] + blinkRight * BlinkSquintScale);
            targetWeights[(int)FaceBlendShapeChannel.CheekSquintLeft] =
                Mathf.Clamp01(targetWeights[(int)FaceBlendShapeChannel.CheekSquintLeft] + blinkLeft * BlinkCheekSquintScale);
            targetWeights[(int)FaceBlendShapeChannel.CheekSquintRight] =
                Mathf.Clamp01(targetWeights[(int)FaceBlendShapeChannel.CheekSquintRight] + blinkRight * BlinkCheekSquintScale);
        }

        private void SetSymmetricSpeech(FaceBlendShapeChannel channel, float weight)
        {
            speechWeights[(int)channel] = Mathf.Clamp01(weight);
        }

        private float GetRendererGain(FacialRendererRole role, FaceBlendShapeChannel channel)
        {
            if (!FaceBlendShapeChannels.IsMouthOrJawChannel(channel))
            {
                return role == FacialRendererRole.Teeth ? 0f : 1f;
            }

            return role switch
            {
                FacialRendererRole.Lashes => speechProfile != null ? speechProfile.lashesSpeechGain : 0.85f,
                FacialRendererRole.Teeth => speechProfile != null ? speechProfile.teethSpeechGain : 0.3f,
                _ => speechProfile != null ? speechProfile.headSpeechGain : 1f
            };
        }
    }
}
