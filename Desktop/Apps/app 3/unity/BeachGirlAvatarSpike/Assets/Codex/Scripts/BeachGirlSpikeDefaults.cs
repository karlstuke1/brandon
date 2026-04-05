using System;

namespace Codex.BeachGirlSpike
{
    public static class BeachGirlSpikeDefaults
    {
        public const string PreferredScenePath = "Assets/Codex/Scenes/LolaStage.unity";
        public const string PreferredSceneName = "LolaStage";
        public const string PreferredPrefabPath = "Assets/Ida Faber/KPOP Lola/Prefabs/SK_LOLA_PERFORMANCE Blue.prefab";
        public const string PreferredPrefabName = "SK_LOLA_PERFORMANCE Blue";
        public const string BridgeObjectName = "AvatarBridge";
        public const string BridgeComponentName = "AvatarBridgeReceiver";
        public const string CameraRigObjectName = "Avatar_CameraRig";
        public const string FaceFocusObjectName = "Avatar_Focus_Face";
        public const string ChestFocusObjectName = "Avatar_Focus_Chest";
        public const string LookAtTargetObjectName = "Avatar_LookAtTarget";
    }

    [Serializable]
    public sealed class NativeAvatarConfiguration
    {
        public string sceneName = BeachGirlSpikeDefaults.PreferredSceneName;
        public string scenePath = BeachGirlSpikeDefaults.PreferredScenePath;
        public string preferredPrefabName = BeachGirlSpikeDefaults.PreferredPrefabName;
        public string preferredPrefabPath = BeachGirlSpikeDefaults.PreferredPrefabPath;
        public string bridgeObjectName = BeachGirlSpikeDefaults.BridgeObjectName;
        public string bridgeComponentName = BeachGirlSpikeDefaults.BridgeComponentName;
        public string experienceLabel = "Lola Spike";
    }

    [Serializable]
    public sealed class NativeAvatarState
    {
        public string sceneName = BeachGirlSpikeDefaults.PreferredSceneName;
        public string preferredPrefabName = BeachGirlSpikeDefaults.PreferredPrefabName;
        public string phase = "disconnected";
        public float speakingLevel;
        public bool isCallActive;
        public bool isMuted;
        public string userTranscript = string.Empty;
        public string agentTranscript = string.Empty;
        public string agentCue = NativeAvatarCues.None;
        public long agentMessageRevision;
        public float emphasis;
        public string errorMessage = string.Empty;
        public long updatedAtMillis;
    }

    [Serializable]
    public sealed class NativeAvatarExpression
    {
        public float jawOpen;
        public float mouthFunnel;
        public float mouthPucker;
        public float smile;
        public float blinkLeft;
        public float blinkRight;
        public float browInnerUp;
        public float eyeContact = 1f;
    }

    [Serializable]
    public sealed class NativeAvatarAnimationFrame
    {
        public string mode = "background";
        public string phase = "listening";
        public float speakingAmplitude;
        public bool isCallActive;
        public bool isMuted;
        public string gesture = "none";
        public string affect = "warm";
        public string cameraPreset = "waistUp";
        public string userTranscript = string.Empty;
        public string agentTranscript = string.Empty;
        public string agentCue = NativeAvatarCues.None;
        public long agentMessageRevision;
        public float emphasis;
        public string errorMessage = string.Empty;
        public NativeAvatarExpression expression = new NativeAvatarExpression();
        public long updatedAtMillis;
    }

    [Serializable]
    public sealed class NativeCameraInteraction
    {
        public float yawDeltaDegrees;
        public float pitchDeltaDegrees;
        public float zoomScale = 1f;
        public bool resetToDefault;
        public long updatedAtMillis;
    }

    [Serializable]
    public sealed class NativeAudioAlignmentPacket
    {
        public long baseWallClockMs;
        public string[] chars = Array.Empty<string>();
        public int[] charStartTimesMs = Array.Empty<int>();
        public int[] charDurationsMs = Array.Empty<int>();
        public long revision;
    }

    [Serializable]
    public sealed class NativeSpeechUtterance
    {
        public long baseWallClockMs;
        public string[] chars = Array.Empty<string>();
        public int[] charStartTimesMs = Array.Empty<int>();
        public int[] charDurationsMs = Array.Empty<int>();
        public long revision;
        public float averageEnergy = 0.5f;
        public float leadTimeSeconds;
        public float valence;
    }

    public static class NativeAvatarCues
    {
        public const string None = "none";
        public const string Greeting = "greeting";
        public const string Affirmation = "affirmation";
        public const string Question = "question";
        public const string Flirty = "flirty";
        public const string Playful = "playful";
        public const string Teasing = "teasing";
        public const string Reassuring = "reassuring";
        public const string Curious = "curious";
        public const string Laughing = "laughing";
        public const string Pause = "pause";
    }

    public static class NativeAvatarPhases
    {
        public const string Dialing = "dialing";
        public const string Connecting = "connecting";
        public const string Listening = "listening";
        public const string Thinking = "thinking";
        public const string Speaking = "speaking";
        public const string Disconnected = "disconnected";
        public const string Error = "error";

        public static bool IsSpeaking(string phase)
        {
            return string.Equals(phase, Speaking, StringComparison.OrdinalIgnoreCase);
        }
    }
}
