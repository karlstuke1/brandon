using System;
using System.Collections.Generic;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public enum FaceMimicPresetId
    {
        None,
        Listen,
        WarmSpeak,
        Thinking,
        SoftSmile,
        Flirty,
        ConcernedQuestioning,
        Playful,
        Reassuring,
        Laughing
    }

    [Serializable]
    public struct FaceBlendShapeWeight
    {
        public FaceBlendShapeChannel channel;
        [Range(0f, 1f)] public float weight;
    }

    [Serializable]
    public sealed class FaceMimicPreset
    {
        public FaceMimicPresetId presetId = FaceMimicPresetId.None;
        [Range(0f, 2f)] public float defaultIntensity = 1f;
        public FaceBlendShapeWeight[] weights = Array.Empty<FaceBlendShapeWeight>();
    }

    [CreateAssetMenu(menuName = "Codex/Face Mimic Library", fileName = "FaceMimicLibrary")]
    public sealed class FaceMimicLibrary : ScriptableObject
    {
        [SerializeField] private FaceMimicPreset[] presets = Array.Empty<FaceMimicPreset>();

        public IReadOnlyList<FaceMimicPreset> Presets => presets;

        public void SetPresets(FaceMimicPreset[] updatedPresets)
        {
            presets = updatedPresets ?? Array.Empty<FaceMimicPreset>();
        }

        public bool TryGetPreset(FaceMimicPresetId presetId, out FaceMimicPreset preset)
        {
            foreach (var candidate in presets)
            {
                if (candidate != null && candidate.presetId == presetId)
                {
                    preset = candidate;
                    return true;
                }
            }

            preset = null;
            return false;
        }

        public static FaceMimicLibrary CreateDefault()
        {
            var library = CreateInstance<FaceMimicLibrary>();
            library.SetPresets(new[]
            {
                Preset(FaceMimicPresetId.Listen, 1.0f,
                    Weight(FaceBlendShapeChannel.BrowInnerUp, 0.03f),
                    Weight(FaceBlendShapeChannel.MouthClose, 0.10f)),
                Preset(FaceMimicPresetId.Thinking, 1.0f,
                    Weight(FaceBlendShapeChannel.BrowInnerUp, 0.10f),
                    Weight(FaceBlendShapeChannel.BrowDownLeft, 0.05f),
                    Weight(FaceBlendShapeChannel.BrowDownRight, 0.05f),
                    Weight(FaceBlendShapeChannel.MouthShrugUpper, 0.05f),
                    Weight(FaceBlendShapeChannel.MouthClose, 0.14f)),
                Preset(FaceMimicPresetId.WarmSpeak, 1.0f,
                    Weight(FaceBlendShapeChannel.MouthSmileLeft, 0.10f),
                    Weight(FaceBlendShapeChannel.MouthSmileRight, 0.10f),
                    Weight(FaceBlendShapeChannel.CheekSquintLeft, 0.05f),
                    Weight(FaceBlendShapeChannel.CheekSquintRight, 0.05f)),
                Preset(FaceMimicPresetId.SoftSmile, 1.0f,
                    Weight(FaceBlendShapeChannel.MouthSmileLeft, 0.14f),
                    Weight(FaceBlendShapeChannel.MouthSmileRight, 0.14f),
                    Weight(FaceBlendShapeChannel.CheekSquintLeft, 0.08f),
                    Weight(FaceBlendShapeChannel.CheekSquintRight, 0.08f)),
                Preset(FaceMimicPresetId.Flirty, 1.0f,
                    Weight(FaceBlendShapeChannel.MouthSmileLeft, 0.14f),
                    Weight(FaceBlendShapeChannel.MouthSmileRight, 0.08f),
                    Weight(FaceBlendShapeChannel.BrowOuterUpLeft, 0.06f),
                    Weight(FaceBlendShapeChannel.CheekSquintLeft, 0.06f)),
                Preset(FaceMimicPresetId.ConcernedQuestioning, 1.0f,
                    Weight(FaceBlendShapeChannel.BrowInnerUp, 0.09f),
                    Weight(FaceBlendShapeChannel.BrowOuterUpLeft, 0.04f),
                    Weight(FaceBlendShapeChannel.BrowOuterUpRight, 0.04f),
                    Weight(FaceBlendShapeChannel.MouthShrugUpper, 0.03f),
                    Weight(FaceBlendShapeChannel.MouthShrugLower, 0.02f)),
                Preset(FaceMimicPresetId.Playful, 1.0f,
                    Weight(FaceBlendShapeChannel.MouthSmileLeft, 0.15f),
                    Weight(FaceBlendShapeChannel.MouthSmileRight, 0.12f),
                    Weight(FaceBlendShapeChannel.MouthDimpleLeft, 0.05f),
                    Weight(FaceBlendShapeChannel.MouthDimpleRight, 0.05f),
                    Weight(FaceBlendShapeChannel.BrowOuterUpLeft, 0.04f)),
                Preset(FaceMimicPresetId.Reassuring, 1.0f,
                    Weight(FaceBlendShapeChannel.MouthSmileLeft, 0.11f),
                    Weight(FaceBlendShapeChannel.MouthSmileRight, 0.11f),
                    Weight(FaceBlendShapeChannel.CheekSquintLeft, 0.07f),
                    Weight(FaceBlendShapeChannel.CheekSquintRight, 0.07f),
                    Weight(FaceBlendShapeChannel.BrowInnerUp, 0.05f)),
                Preset(FaceMimicPresetId.Laughing, 1.0f,
                    Weight(FaceBlendShapeChannel.MouthSmileLeft, 0.20f),
                    Weight(FaceBlendShapeChannel.MouthSmileRight, 0.20f),
                    Weight(FaceBlendShapeChannel.CheekSquintLeft, 0.16f),
                    Weight(FaceBlendShapeChannel.CheekSquintRight, 0.16f),
                    Weight(FaceBlendShapeChannel.EyeSquintLeft, 0.10f),
                    Weight(FaceBlendShapeChannel.EyeSquintRight, 0.10f))
            });
            return library;
        }

        private static FaceMimicPreset Preset(
            FaceMimicPresetId presetId,
            float defaultIntensity,
            params FaceBlendShapeWeight[] weights)
        {
            return new FaceMimicPreset
            {
                presetId = presetId,
                defaultIntensity = defaultIntensity,
                weights = weights ?? Array.Empty<FaceBlendShapeWeight>()
            };
        }

        private static FaceBlendShapeWeight Weight(FaceBlendShapeChannel channel, float weight)
        {
            return new FaceBlendShapeWeight
            {
                channel = channel,
                weight = weight
            };
        }
    }
}
