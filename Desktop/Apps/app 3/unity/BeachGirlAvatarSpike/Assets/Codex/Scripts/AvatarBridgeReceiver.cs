using UnityEngine;
using System.Runtime.InteropServices;

namespace Codex.BeachGirlSpike
{
    public sealed class AvatarBridgeReceiver : MonoBehaviour
    {
#if UNITY_IOS && !UNITY_EDITOR
        [DllImport("__Internal")]
        private static extern void NativeAvatarBridgeReady();

        [DllImport("__Internal")]
        private static extern void NativeAvatarExperienceReady();
#endif

        [SerializeField] private BeachGirlAvatarDirector director;
        [SerializeField] private bool verboseLogging = true;

        private bool didNotifyExperienceReady;

        private void Awake()
        {
            if (director == null)
            {
                director = GetComponent<BeachGirlAvatarDirector>();
            }

            if (director == null)
            {
                director = GetComponentInChildren<BeachGirlAvatarDirector>(true);
            }
        }

        private void Start()
        {
            if (verboseLogging)
            {
                Debug.Log($"AvatarBridgeReceiver.Start scene={UnityEngine.SceneManagement.SceneManager.GetActiveScene().path}");
            }
#if UNITY_IOS && !UNITY_EDITOR
            NativeAvatarBridgeReady();
#endif
        }

        public void LoadExperience(string json)
        {
            var configuration = string.IsNullOrWhiteSpace(json)
                ? new NativeAvatarConfiguration()
                : JsonUtility.FromJson<NativeAvatarConfiguration>(json);

            if (configuration == null)
            {
                configuration = new NativeAvatarConfiguration();
            }

            if (verboseLogging)
            {
                Debug.Log($"AvatarBridgeReceiver.LoadExperience -> {configuration.preferredPrefabName}");
            }

            director?.ApplyConfiguration(configuration);
            TryNotifyExperienceReady();
        }

        public void ApplyNativeState(string json)
        {
            if (string.IsNullOrWhiteSpace(json))
            {
                return;
            }

            var state = JsonUtility.FromJson<NativeAvatarState>(json);
            if (state == null)
            {
                return;
            }

            if (verboseLogging)
            {
                Debug.Log($"AvatarBridgeReceiver.ApplyNativeState -> {state.phase} ({state.speakingLevel:0.00})");
            }

            director?.ApplyState(state);
            TryNotifyExperienceReady();
        }

        public void ApplyConversationState(string json)
        {
            ApplyNativeState(json);
        }

        public void ApplyAnimationFrame(string json)
        {
            if (string.IsNullOrWhiteSpace(json))
            {
                return;
            }

            var frame = JsonUtility.FromJson<NativeAvatarAnimationFrame>(json);
            if (frame == null)
            {
                return;
            }

            if (frame.expression == null)
            {
                frame.expression = new NativeAvatarExpression();
            }

            if (verboseLogging)
            {
                Debug.Log(
                    $"AvatarBridgeReceiver.ApplyAnimationFrame -> {frame.mode}/{frame.phase}, " +
                    $"amp {frame.speakingAmplitude:0.00}, preset {frame.cameraPreset}"
                );
            }

            director?.ApplyAnimationFrame(frame);
            TryNotifyExperienceReady();
        }

        public void ApplyCameraInteraction(string json)
        {
            var interaction = string.IsNullOrWhiteSpace(json)
                ? new NativeCameraInteraction()
                : JsonUtility.FromJson<NativeCameraInteraction>(json);

            if (interaction == null)
            {
                return;
            }

            if (verboseLogging)
            {
                Debug.Log(
                    $"AvatarBridgeReceiver.ApplyCameraInteraction -> yaw {interaction.yawDeltaDegrees:0.00}, " +
                    $"pitch {interaction.pitchDeltaDegrees:0.00}, zoom {interaction.zoomScale:0.00}, reset {interaction.resetToDefault}"
                );
            }

            if (interaction.resetToDefault)
            {
                director?.ResetPresentationCamera();
                return;
            }

            director?.ApplyCameraInteraction(interaction);
        }

        public void ApplyAudioAlignment(string json)
        {
            if (string.IsNullOrWhiteSpace(json))
            {
                return;
            }

            var packet = JsonUtility.FromJson<NativeAudioAlignmentPacket>(json);
            if (packet == null)
            {
                return;
            }

            if (verboseLogging)
            {
                Debug.Log(
                    $"AvatarBridgeReceiver.ApplyAudioAlignment -> chars {packet.chars?.Length ?? 0}, rev {packet.revision}"
                );
            }

            director?.ApplyAudioAlignment(packet);
            TryNotifyExperienceReady();
        }

        public void PlaySpeechUtterance(string json)
        {
            if (string.IsNullOrWhiteSpace(json))
            {
                return;
            }

            var utterance = JsonUtility.FromJson<NativeSpeechUtterance>(json);
            if (utterance == null)
            {
                return;
            }

            if (verboseLogging)
            {
                Debug.Log(
                    $"AvatarBridgeReceiver.PlaySpeechUtterance -> chars {utterance.chars?.Length ?? 0}, rev {utterance.revision}"
                );
            }

            director?.PlaySpeechUtterance(utterance);
            TryNotifyExperienceReady();
        }

        public void StopSpeechUtterance(string _)
        {
            if (verboseLogging)
            {
                Debug.Log("AvatarBridgeReceiver.StopSpeechUtterance");
            }

            director?.StopSpeechUtterance();
        }

        private void TryNotifyExperienceReady()
        {
            if (didNotifyExperienceReady || director == null || !director.IsExperienceReady)
            {
                return;
            }

#if UNITY_IOS && !UNITY_EDITOR
            if (verboseLogging)
            {
                Debug.Log("AvatarBridgeReceiver.TryNotifyExperienceReady -> native ready");
            }
            NativeAvatarExperienceReady();
#endif
            didNotifyExperienceReady = true;
        }
    }
}
