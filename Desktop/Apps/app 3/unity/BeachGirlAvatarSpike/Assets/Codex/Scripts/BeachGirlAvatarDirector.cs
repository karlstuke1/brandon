using System;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace Codex.BeachGirlSpike
{
    public sealed class BeachGirlAvatarDirector : MonoBehaviour
    {
        [SerializeField] private BeachGirlRigResolver rigResolver;
        [SerializeField] private BeachGirlCameraRig cameraRig;
        [SerializeField] private BeachGirlMotionController motionController;
        [SerializeField] private BeachGirlExpressionController expressionController;
        [SerializeField] private BeachGirlBodyShapeController bodyShapeController;
        [SerializeField] private BeachGirlMaterialCompatibilityController materialCompatibilityController;
        [SerializeField] private BeachGirlLookAtController lookAtController;
        [SerializeField] private BeachGirlConversationRigController conversationRigController;
        [SerializeField] private BeachGirlPerformanceController performanceController;

        private NativeAvatarConfiguration configuration = new NativeAvatarConfiguration();
        private NativeAvatarState currentState = new NativeAvatarState();
        private NativeAvatarAnimationFrame currentFrame = new NativeAvatarAnimationFrame();
        private bool isPrepared;
        private int preparedAvatarInstanceId = -1;

        public bool IsExperienceReady => isPrepared && rigResolver != null && rigResolver.AvatarRoot != null;

        private void Awake()
        {
            EnsureDependencies();
            ResolveExperience(true);
        }

        public void ApplyConfiguration(NativeAvatarConfiguration nextConfiguration)
        {
            configuration = nextConfiguration ?? new NativeAvatarConfiguration();
            EnsureDependencies();
            ResolveExperience(true);
        }

        public void ApplyState(NativeAvatarState nextState)
        {
            currentState = nextState ?? new NativeAvatarState();
            ApplyAnimationFrame(ConvertState(currentState));
        }

        public void ApplyConversationState(NativeAvatarState nextState)
        {
            ApplyState(nextState);
        }

        public void ApplyAnimationFrame(NativeAvatarAnimationFrame nextFrame)
        {
            currentFrame = MergeStateIntoFrame(nextFrame ?? new NativeAvatarAnimationFrame(), currentState);
            EnsureDependencies();

            if (!isPrepared)
            {
                ResolveExperience(false);
            }

            if (!isPrepared)
            {
                return;
            }

            cameraRig.ApplyAnimationFrame(currentFrame);
            motionController.ApplyAnimationFrame(currentFrame);
            conversationRigController.ApplyAnimationFrame(currentFrame);
            expressionController.ApplyConversationState(currentState);
            expressionController.ApplyAnimationFrame(currentFrame);
            bodyShapeController.ApplyAnimationFrame(currentFrame);
            performanceController.ApplyAnimationFrame(currentFrame);
        }

        public void ApplyAudioAlignment(NativeAudioAlignmentPacket packet)
        {
            EnsureDependencies();

            if (!isPrepared)
            {
                ResolveExperience(false);
            }

            if (!isPrepared)
            {
                return;
            }

            expressionController.ApplyAudioAlignment(packet);
        }

        public void PlaySpeechUtterance(NativeSpeechUtterance utterance)
        {
            EnsureDependencies();

            if (!isPrepared)
            {
                ResolveExperience(false);
            }

            if (!isPrepared)
            {
                return;
            }

            expressionController.PlaySpeechUtterance(utterance);
        }

        public void StopSpeechUtterance()
        {
            expressionController?.StopSpeechUtterance();
        }

        public void ApplyCameraInteraction(NativeCameraInteraction interaction)
        {
            EnsureDependencies();

            if (!isPrepared)
            {
                ResolveExperience(false);
            }

            if (!isPrepared)
            {
                return;
            }

            cameraRig.ApplyInteraction(interaction);
            performanceController.NotifyInteraction();
        }

        public void ResetPresentationCamera()
        {
            EnsureDependencies();

            if (!isPrepared)
            {
                ResolveExperience(false);
            }

            if (!isPrepared)
            {
                return;
            }

            cameraRig.ResetToDefault(false);
            performanceController.NotifyInteraction();
        }

        private void ResolveExperience(bool forceReset)
        {
            EnsureDependencies();
            PrepareScene();
            if (rigResolver == null)
            {
                Debug.LogError("BeachGirlAvatarDirector.ResolveExperience missing rig resolver dependency.");
                isPrepared = false;
                preparedAvatarInstanceId = -1;
                return;
            }

            rigResolver.Resolve(configuration);
            if (rigResolver.AvatarRoot == null)
            {
                Debug.LogWarning(
                    $"BeachGirlAvatarDirector.ResolveExperience no avatar root in scene {SceneManager.GetActiveScene().path}"
                );
                isPrepared = false;
                preparedAvatarInstanceId = -1;
                return;
            }

            var avatarInstanceId = rigResolver.AvatarRoot.GetInstanceID();
            var avatarChanged = avatarInstanceId != preparedAvatarInstanceId;

            if (forceReset || avatarChanged || !isPrepared)
            {
                if (materialCompatibilityController == null
                    || motionController == null
                    || expressionController == null
                    || bodyShapeController == null
                    || cameraRig == null
                    || conversationRigController == null
                    || performanceController == null)
                {
                    Debug.LogError("BeachGirlAvatarDirector.ResolveExperience missing required runtime components.");
                    isPrepared = false;
                    preparedAvatarInstanceId = -1;
                    return;
                }

                materialCompatibilityController.Configure(rigResolver);
                motionController.Configure(rigResolver);
                expressionController.Configure(rigResolver, conversationRigController);
                bodyShapeController.Configure(rigResolver);
                cameraRig.Configure(rigResolver, performanceController);
                conversationRigController.Configure(rigResolver, cameraRig);
                performanceController.Configure(cameraRig.PresentationCamera);
                preparedAvatarInstanceId = avatarInstanceId;
            }

            Debug.Log(
                $"BeachGirlAvatarDirector.ResolveExperience prepared avatar={rigResolver.AvatarRoot.name} " +
                $"camera={(cameraRig.PresentationCamera != null ? cameraRig.PresentationCamera.name : "none")}"
            );
            isPrepared = true;
        }

        private void PrepareScene()
        {
            var scene = SceneManager.GetActiveScene();
            if (!scene.IsValid())
            {
                return;
            }

            foreach (var avatarRoot in EnumerateAvatarRoots(scene))
            {
                var isPreferred = string.Equals(
                    avatarRoot.name,
                    configuration.preferredPrefabName,
                    StringComparison.OrdinalIgnoreCase
                );
                avatarRoot.SetActive(isPreferred);

                if (isPreferred)
                {
                    avatarRoot.transform.position = Vector3.zero;
                    avatarRoot.transform.rotation = Quaternion.identity;
                    AlignAvatarToGround(avatarRoot.transform);
                }
            }

            DeactivateByName("Main Camera");
            DeactivateByName("All");
            DeactivateByName("Close");
            DeactivateByName("Half");
        }

        private static System.Collections.Generic.IEnumerable<GameObject> EnumerateAvatarRoots(Scene scene)
        {
            foreach (var rootObject in scene.GetRootGameObjects())
            {
                foreach (var animator in rootObject.GetComponentsInChildren<Animator>(true))
                {
                    var candidate = animator.gameObject;
                    if (!candidate.name.StartsWith("SK_", StringComparison.OrdinalIgnoreCase))
                    {
                        continue;
                    }

                    yield return candidate;
                }
            }
        }

        private static void AlignAvatarToGround(Transform avatarRoot)
        {
            var bounds = BeachGirlRigResolver.CalculateBounds(avatarRoot);
            if (bounds.size.y <= 0.001f)
            {
                return;
            }

            var plane = GameObject.Find("Floor") ?? GameObject.Find("Plane");
            var groundY = 0f;

            if (plane != null)
            {
                var renderer = plane.GetComponent<Renderer>();
                groundY = renderer != null ? renderer.bounds.max.y : plane.transform.position.y;
            }

            avatarRoot.position += Vector3.up * ((groundY + 0.01f) - bounds.min.y);
        }

        private static void DeactivateByName(string objectName)
        {
            var target = GameObject.Find(objectName);
            if (target != null)
            {
                target.SetActive(false);
            }
        }

        private void EnsureDependencies()
        {
            rigResolver = GetOrAdd<BeachGirlRigResolver>(rigResolver);
            cameraRig = GetOrAdd<BeachGirlCameraRig>(cameraRig);
            motionController = GetOrAdd<BeachGirlMotionController>(motionController);
            expressionController = GetOrAdd<BeachGirlExpressionController>(expressionController);
            bodyShapeController = GetOrAdd<BeachGirlBodyShapeController>(bodyShapeController);
            materialCompatibilityController = GetOrAdd<BeachGirlMaterialCompatibilityController>(materialCompatibilityController);
            lookAtController = GetOrAdd<BeachGirlLookAtController>(lookAtController);
            conversationRigController = GetOrAdd<BeachGirlConversationRigController>(conversationRigController);
            performanceController = GetOrAdd<BeachGirlPerformanceController>(performanceController);
        }

        private T GetOrAdd<T>(T existing) where T : Component
        {
            if (existing != null)
            {
                return existing;
            }

            var component = GetComponent<T>();
            if (component == null)
            {
                component = gameObject.AddComponent<T>();
            }

            return component;
        }

        private static NativeAvatarAnimationFrame ConvertState(NativeAvatarState state)
        {
            state ??= new NativeAvatarState();

            var phase = string.IsNullOrWhiteSpace(state.phase) ? NativeAvatarPhases.Disconnected : state.phase;
            var amplitude = Mathf.Clamp01(state.speakingLevel);
            var emphasis = Mathf.Clamp01(state.emphasis);
            var cue = NormalizeCue(state.agentCue);
            var affect = ResolveAffect(phase, cue);
            var gesture = ResolveGesture(phase, cue);
            var preset = ResolveCameraPreset(phase, cue, state.isCallActive);

            return new NativeAvatarAnimationFrame
            {
                mode = state.isCallActive ? "immersive" : "background",
                phase = phase,
                speakingAmplitude = amplitude,
                isCallActive = state.isCallActive,
                isMuted = state.isMuted,
                affect = affect,
                gesture = gesture,
                cameraPreset = preset,
                userTranscript = state.userTranscript ?? string.Empty,
                agentTranscript = state.agentTranscript ?? string.Empty,
                agentCue = cue,
                agentMessageRevision = state.agentMessageRevision,
                emphasis = emphasis,
                errorMessage = state.errorMessage ?? string.Empty,
                updatedAtMillis = state.updatedAtMillis,
                expression = BuildExpression(phase, cue, amplitude, emphasis)
            };
        }

        private static NativeAvatarAnimationFrame MergeStateIntoFrame(
            NativeAvatarAnimationFrame frame,
            NativeAvatarState state)
        {
            state ??= new NativeAvatarState();
            frame ??= new NativeAvatarAnimationFrame();
            frame.expression ??= new NativeAvatarExpression();

            frame.isCallActive = state.isCallActive;
            frame.isMuted = state.isMuted;
            frame.userTranscript = state.userTranscript ?? string.Empty;
            frame.agentTranscript = state.agentTranscript ?? string.Empty;
            frame.agentCue = NormalizeCue(state.agentCue);
            frame.agentMessageRevision = state.agentMessageRevision;
            frame.emphasis = Mathf.Clamp01(state.emphasis);
            frame.errorMessage = state.errorMessage ?? string.Empty;

            if (string.IsNullOrWhiteSpace(frame.phase))
            {
                frame.phase = string.IsNullOrWhiteSpace(state.phase) ? NativeAvatarPhases.Disconnected : state.phase;
            }

            return frame;
        }

        private static NativeAvatarExpression BuildExpression(
            string phase,
            string cue,
            float amplitude,
            float emphasis)
        {
            var smile = cue switch
            {
                NativeAvatarCues.Greeting => 0.17f,
                NativeAvatarCues.Affirmation => 0.15f,
                NativeAvatarCues.Reassuring => 0.13f,
                NativeAvatarCues.Flirty => 0.18f,
                NativeAvatarCues.Playful => 0.16f,
                NativeAvatarCues.Teasing => 0.15f,
                NativeAvatarCues.Laughing => 0.23f,
                NativeAvatarCues.Question => 0.05f,
                NativeAvatarCues.Curious => 0.06f,
                _ => NativeAvatarPhases.IsSpeaking(phase) ? 0.10f : 0.08f
            };

            if (string.Equals(phase, NativeAvatarPhases.Error, StringComparison.OrdinalIgnoreCase))
            {
                smile = 0.03f;
            }

            var browLift = cue switch
            {
                NativeAvatarCues.Question => 0.10f,
                NativeAvatarCues.Curious => 0.11f,
                NativeAvatarCues.Reassuring => 0.06f,
                _ => 0.02f
            };

            if (string.Equals(phase, NativeAvatarPhases.Thinking, StringComparison.OrdinalIgnoreCase))
            {
                browLift = Mathf.Max(browLift, 0.12f);
            }

            if (string.Equals(phase, NativeAvatarPhases.Error, StringComparison.OrdinalIgnoreCase))
            {
                browLift = Mathf.Max(browLift, 0.08f);
            }

            var pucker = cue switch
            {
                NativeAvatarCues.Flirty => 0.05f,
                NativeAvatarCues.Playful => 0.03f,
                _ => string.Equals(phase, NativeAvatarPhases.Thinking, StringComparison.OrdinalIgnoreCase) ? 0.02f : 0f
            };

            var funnel = cue switch
            {
                NativeAvatarCues.Question => amplitude * 0.14f,
                NativeAvatarCues.Curious => amplitude * 0.12f,
                NativeAvatarCues.Reassuring => amplitude * 0.08f,
                _ => amplitude * 0.09f
            };

            var eyeContact = string.Equals(phase, NativeAvatarPhases.Thinking, StringComparison.OrdinalIgnoreCase) ||
                             string.Equals(cue, NativeAvatarCues.Pause, StringComparison.OrdinalIgnoreCase)
                ? 0.24f
                : 0.52f;

            if (string.Equals(cue, NativeAvatarCues.Flirty, StringComparison.OrdinalIgnoreCase))
            {
                eyeContact = 0.66f;
            }

            if (string.Equals(cue, NativeAvatarCues.Question, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Curious, StringComparison.OrdinalIgnoreCase))
            {
                eyeContact = 0.38f;
            }

            return new NativeAvatarExpression
            {
                jawOpen = amplitude * Mathf.Lerp(0.72f, 0.88f, emphasis),
                mouthFunnel = Mathf.Clamp01(funnel + (emphasis * 0.02f)),
                mouthPucker = Mathf.Clamp01(pucker + (emphasis * 0.01f)),
                smile = Mathf.Clamp01(smile + (emphasis * 0.04f)),
                browInnerUp = Mathf.Clamp01(browLift + (emphasis * 0.03f)),
                eyeContact = eyeContact
            };
        }

        private static string ResolveAffect(string phase, string cue)
        {
            if (string.Equals(phase, NativeAvatarPhases.Thinking, StringComparison.OrdinalIgnoreCase))
            {
                return "thoughtful";
            }

            if (string.Equals(phase, NativeAvatarPhases.Error, StringComparison.OrdinalIgnoreCase))
            {
                return "concerned";
            }

            return cue switch
            {
                NativeAvatarCues.Greeting => "warm",
                NativeAvatarCues.Affirmation => "warm",
                NativeAvatarCues.Reassuring => "warm",
                NativeAvatarCues.Question => "curious",
                NativeAvatarCues.Curious => "curious",
                NativeAvatarCues.Flirty => "playful",
                NativeAvatarCues.Playful => "playful",
                NativeAvatarCues.Teasing => "playful",
                NativeAvatarCues.Laughing => "excited",
                _ => "warm"
            };
        }

        private static string ResolveGesture(string phase, string cue)
        {
            if (string.Equals(phase, NativeAvatarPhases.Thinking, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Pause, StringComparison.OrdinalIgnoreCase))
            {
                return "think";
            }

            if (string.Equals(cue, NativeAvatarCues.Laughing, StringComparison.OrdinalIgnoreCase))
            {
                return "laugh";
            }

            if (string.Equals(cue, NativeAvatarCues.Affirmation, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Reassuring, StringComparison.OrdinalIgnoreCase))
            {
                return "acknowledge";
            }

            if (NativeAvatarPhases.IsSpeaking(phase) ||
                string.Equals(cue, NativeAvatarCues.Greeting, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Flirty, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Playful, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Teasing, StringComparison.OrdinalIgnoreCase))
            {
                return "smile";
            }

            return "none";
        }

        private static string ResolveCameraPreset(string phase, string cue, bool isCallActive)
        {
            if (!isCallActive)
            {
                if (string.Equals(phase, NativeAvatarPhases.Thinking, StringComparison.OrdinalIgnoreCase) ||
                    string.Equals(cue, NativeAvatarCues.Question, StringComparison.OrdinalIgnoreCase) ||
                    string.Equals(cue, NativeAvatarCues.Curious, StringComparison.OrdinalIgnoreCase) ||
                    string.Equals(cue, NativeAvatarCues.Pause, StringComparison.OrdinalIgnoreCase))
                {
                    return "closeUp";
                }

                return "waistUp";
            }

            if (string.Equals(phase, NativeAvatarPhases.Thinking, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Question, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Curious, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Pause, StringComparison.OrdinalIgnoreCase))
            {
                return "closeUp";
            }

            if (NativeAvatarPhases.IsSpeaking(phase))
            {
                return "waistUp";
            }

            return "fullBody";
        }

        private static string NormalizeCue(string cue)
        {
            return string.IsNullOrWhiteSpace(cue) ? NativeAvatarCues.None : cue.Trim().ToLowerInvariant();
        }
    }
}
