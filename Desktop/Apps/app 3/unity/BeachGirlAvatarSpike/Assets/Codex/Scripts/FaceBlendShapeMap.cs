using System;
using System.Collections.Generic;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public enum FaceBlendShapeChannel
    {
        BlinkLeft,
        BlinkRight,
        JawOpen,
        MouthClose,
        MouthFunnel,
        MouthPucker,
        MouthSmileLeft,
        MouthSmileRight,
        MouthStretchLeft,
        MouthStretchRight,
        MouthPressLeft,
        MouthPressRight,
        MouthShrugUpper,
        MouthShrugLower,
        BrowInnerUp,
        BrowDownLeft,
        BrowDownRight,
        BrowOuterUpLeft,
        BrowOuterUpRight,
        CheekPuff,
        CheekSquintLeft,
        CheekSquintRight,
        EyeLookDownLeft,
        EyeLookDownRight,
        EyeLookInLeft,
        EyeLookInRight,
        EyeLookOutLeft,
        EyeLookOutRight,
        EyeLookUpLeft,
        EyeLookUpRight,
        EyeSquintLeft,
        EyeSquintRight,
        EyeWideLeft,
        EyeWideRight,
        JawForward,
        JawLeft,
        JawRight,
        MouthDimpleLeft,
        MouthDimpleRight,
        MouthFrownLeft,
        MouthFrownRight,
        MouthLeft,
        MouthLowerDownLeft,
        MouthLowerDownRight,
        MouthRight,
        MouthRollLower,
        MouthRollUpper,
        MouthUpperUpLeft,
        MouthUpperUpRight,
        NoseSneerLeft,
        NoseSneerRight,
        TongueOut
    }

    [Serializable]
    public struct FaceBlendShapeChannelDefinition
    {
        public FaceBlendShapeChannel channel;
        public string blendShapeName;
    }

    [CreateAssetMenu(menuName = "Codex/Face BlendShape Map", fileName = "FaceBlendShapeMap")]
    public sealed class FaceBlendShapeMap : ScriptableObject
    {
        [SerializeField] private FaceBlendShapeChannelDefinition[] channels = Array.Empty<FaceBlendShapeChannelDefinition>();

        public IReadOnlyList<FaceBlendShapeChannelDefinition> Channels => channels;

        public void SetChannels(FaceBlendShapeChannelDefinition[] updatedChannels)
        {
            channels = updatedChannels ?? Array.Empty<FaceBlendShapeChannelDefinition>();
        }

        public static FaceBlendShapeMap CreateDefault()
        {
            var map = CreateInstance<FaceBlendShapeMap>();
            var definitions = new List<FaceBlendShapeChannelDefinition>();
            foreach (var channel in FaceBlendShapeChannels.All)
            {
                if (FaceBlendShapeChannels.TryGetDefaultBlendShapeName(channel, out var blendShapeName))
                {
                    definitions.Add(new FaceBlendShapeChannelDefinition
                    {
                        channel = channel,
                        blendShapeName = blendShapeName
                    });
                }
            }

            map.SetChannels(definitions.ToArray());
            return map;
        }
    }

    public static class FaceBlendShapeChannels
    {
        private static readonly FaceBlendShapeChannel[] AllChannelsInternal =
            (FaceBlendShapeChannel[])Enum.GetValues(typeof(FaceBlendShapeChannel));

        private static readonly Dictionary<FaceBlendShapeChannel, string> DefaultBlendShapeNames = new()
        {
            { FaceBlendShapeChannel.BlinkLeft, "eyeBlinkLeft" },
            { FaceBlendShapeChannel.BlinkRight, "eyeBlinkRight" },
            { FaceBlendShapeChannel.JawOpen, "jawOpen" },
            { FaceBlendShapeChannel.MouthClose, "mouthClose" },
            { FaceBlendShapeChannel.MouthFunnel, "mouthFunnel" },
            { FaceBlendShapeChannel.MouthPucker, "mouthPucker" },
            { FaceBlendShapeChannel.MouthSmileLeft, "mouthSmileLeft" },
            { FaceBlendShapeChannel.MouthSmileRight, "mouthSmileRight" },
            { FaceBlendShapeChannel.MouthStretchLeft, "mouthStretchLeft" },
            { FaceBlendShapeChannel.MouthStretchRight, "mouthStretchRight" },
            { FaceBlendShapeChannel.MouthPressLeft, "mouthPressLeft" },
            { FaceBlendShapeChannel.MouthPressRight, "mouthPressRight" },
            { FaceBlendShapeChannel.MouthShrugUpper, "mouthShrugUpper" },
            { FaceBlendShapeChannel.MouthShrugLower, "mouthShrugLower" },
            { FaceBlendShapeChannel.BrowInnerUp, "browInnerUp" },
            { FaceBlendShapeChannel.BrowDownLeft, "browDownLeft" },
            { FaceBlendShapeChannel.BrowDownRight, "browDownRight" },
            { FaceBlendShapeChannel.BrowOuterUpLeft, "browOuterUpLeft" },
            { FaceBlendShapeChannel.BrowOuterUpRight, "browOuterUpRight" },
            { FaceBlendShapeChannel.CheekPuff, "cheekPuff" },
            { FaceBlendShapeChannel.CheekSquintLeft, "cheekSquintLeft" },
            { FaceBlendShapeChannel.CheekSquintRight, "cheekSquintRight" },
            { FaceBlendShapeChannel.EyeLookDownLeft, "eyeLookDownLeft" },
            { FaceBlendShapeChannel.EyeLookDownRight, "eyeLookDownRight" },
            { FaceBlendShapeChannel.EyeLookInLeft, "eyeLookInLeft" },
            { FaceBlendShapeChannel.EyeLookInRight, "eyeLookInRight" },
            { FaceBlendShapeChannel.EyeLookOutLeft, "eyeLookOutLeft" },
            { FaceBlendShapeChannel.EyeLookOutRight, "eyeLookOutRight" },
            { FaceBlendShapeChannel.EyeLookUpLeft, "eyeLookUpLeft" },
            { FaceBlendShapeChannel.EyeLookUpRight, "eyeLookUpRight" },
            { FaceBlendShapeChannel.EyeSquintLeft, "eyeSquintLeft" },
            { FaceBlendShapeChannel.EyeSquintRight, "eyeSquintRight" },
            { FaceBlendShapeChannel.EyeWideLeft, "eyeWideLeft" },
            { FaceBlendShapeChannel.EyeWideRight, "eyeWideRight" },
            { FaceBlendShapeChannel.JawForward, "jawForward" },
            { FaceBlendShapeChannel.JawLeft, "jawLeft" },
            { FaceBlendShapeChannel.JawRight, "jawRight" },
            { FaceBlendShapeChannel.MouthDimpleLeft, "mouthDimpleLeft" },
            { FaceBlendShapeChannel.MouthDimpleRight, "mouthDimpleRight" },
            { FaceBlendShapeChannel.MouthFrownLeft, "mouthFrownLeft" },
            { FaceBlendShapeChannel.MouthFrownRight, "mouthFrownRight" },
            { FaceBlendShapeChannel.MouthLeft, "mouthLeft" },
            { FaceBlendShapeChannel.MouthLowerDownLeft, "mouthLowerDownLeft" },
            { FaceBlendShapeChannel.MouthLowerDownRight, "mouthLowerDownRight" },
            { FaceBlendShapeChannel.MouthRight, "mouthRight" },
            { FaceBlendShapeChannel.MouthRollLower, "mouthRollLower" },
            { FaceBlendShapeChannel.MouthRollUpper, "mouthRollUpper" },
            { FaceBlendShapeChannel.MouthUpperUpLeft, "mouthUpperUpLeft" },
            { FaceBlendShapeChannel.MouthUpperUpRight, "mouthUpperUpRight" },
            { FaceBlendShapeChannel.NoseSneerLeft, "noseSneerLeft" },
            { FaceBlendShapeChannel.NoseSneerRight, "noseSneerRight" },
            { FaceBlendShapeChannel.TongueOut, "tongueOut" }
        };

        public static IReadOnlyList<FaceBlendShapeChannel> All => AllChannelsInternal;
        public static int Count => AllChannelsInternal.Length;

        public static bool TryGetDefaultBlendShapeName(FaceBlendShapeChannel channel, out string blendShapeName)
        {
            return DefaultBlendShapeNames.TryGetValue(channel, out blendShapeName);
        }

        public static bool IsMouthOrJawChannel(FaceBlendShapeChannel channel)
        {
            return channel switch
            {
                FaceBlendShapeChannel.JawOpen or
                FaceBlendShapeChannel.JawForward or
                FaceBlendShapeChannel.JawLeft or
                FaceBlendShapeChannel.JawRight or
                FaceBlendShapeChannel.MouthClose or
                FaceBlendShapeChannel.MouthFunnel or
                FaceBlendShapeChannel.MouthPucker or
                FaceBlendShapeChannel.MouthSmileLeft or
                FaceBlendShapeChannel.MouthSmileRight or
                FaceBlendShapeChannel.MouthStretchLeft or
                FaceBlendShapeChannel.MouthStretchRight or
                FaceBlendShapeChannel.MouthPressLeft or
                FaceBlendShapeChannel.MouthPressRight or
                FaceBlendShapeChannel.MouthShrugUpper or
                FaceBlendShapeChannel.MouthShrugLower or
                FaceBlendShapeChannel.MouthDimpleLeft or
                FaceBlendShapeChannel.MouthDimpleRight or
                FaceBlendShapeChannel.MouthFrownLeft or
                FaceBlendShapeChannel.MouthFrownRight or
                FaceBlendShapeChannel.MouthLeft or
                FaceBlendShapeChannel.MouthLowerDownLeft or
                FaceBlendShapeChannel.MouthLowerDownRight or
                FaceBlendShapeChannel.MouthRight or
                FaceBlendShapeChannel.MouthRollLower or
                FaceBlendShapeChannel.MouthRollUpper or
                FaceBlendShapeChannel.MouthUpperUpLeft or
                FaceBlendShapeChannel.MouthUpperUpRight or
                FaceBlendShapeChannel.TongueOut => true,
                _ => false
            };
        }
    }
}
