using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Animations.Rigging;

namespace Codex.BeachGirlSpike
{
    public sealed class BeachGirlConversationRigController : MonoBehaviour
    {
        private struct HandPoseDefinition
        {
            public string Id;
            public Vector3 LeftHandOffset;
            public Vector3 RightHandOffset;
            public Vector3 LeftHintOffset;
            public Vector3 RightHintOffset;
            public Vector3 LeftHandEuler;
            public Vector3 RightHandEuler;
        }

        private struct LookRigConstraintCalibration
        {
            public MultiAimConstraintData.Axis AimAxis;
            public MultiAimConstraintData.Axis UpAxis;
            public float Weight;
            public float Limit;
        }

        private static readonly int ConversationModeHash = Animator.StringToHash("ConversationMode");
        private static readonly int SpeechEnergyHash = Animator.StringToHash("SpeechEnergy");

        [SerializeField] private float targetBlendSpeed = 7.5f;
        [SerializeField] private float handWeightBlendSpeed = 6f;
        [SerializeField] private float listeningHandIKWeight = 0f;
        [SerializeField] private float thinkingHandIKWeight = 0f;
        [SerializeField] private float speakingHandIKWeight = 0f;
        [SerializeField] private float errorHandIKWeight = 0f;
        [SerializeField] private bool enableBodyMicroMotion;
        [SerializeField] private float breathingSmoothing = 5.5f;
        [SerializeField] private Vector2 listeningPoseIntervalRange = new Vector2(2.5f, 3.8f);
        [SerializeField] private Vector2 thinkingPoseIntervalRange = new Vector2(1.8f, 2.9f);
        [SerializeField] private Vector2 speakingPoseIntervalRange = new Vector2(0.8f, 1.5f);

        private readonly HashSet<string> animatorParameters = new(StringComparer.Ordinal);

        private BeachGirlRigResolver rigResolver;
        private BeachGirlCameraRig cameraRig;
        private NativeAvatarAnimationFrame frame = new NativeAvatarAnimationFrame();

        private Transform animationRoot;
        private Transform targetsRoot;
        private Transform runtimeTargetsRoot;
        private Transform posesRoot;
        private Transform lookReferenceSpace;
        private Transform headLookTarget;
        private Transform eyeLookTarget;
        private Transform leftHandTarget;
        private Transform rightHandTarget;
        private Transform leftHandHint;
        private Transform rightHandHint;

        private RigBuilder rigBuilder;
        private Rig rig;
        private MultiAimConstraint neckAimConstraint;
        private MultiAimConstraint headAimConstraint;
        private MultiAimConstraint leftEyeAimConstraint;
        private MultiAimConstraint rightEyeAimConstraint;
        private TwoBoneIKConstraint leftArmConstraint;
        private TwoBoneIKConstraint rightArmConstraint;
        private ConversationTargets conversationTargets;
        private GazeController gazeController;
        private MicroMotionProfile motionProfile;

        private HandPoseDefinition[] poses = Array.Empty<HandPoseDefinition>();
        private HandPoseDefinition activePose;
        private ConversationMode mode = ConversationMode.Listen;
        private int configuredAvatarInstanceId = -1;
        private float nextPoseTime;
        private float speechEnergy;
        private float liveCallEmphasis;
        private float breathPhase;
        private Quaternion chestBaseRotation = Quaternion.identity;
        private Quaternion leftShoulderBaseRotation = Quaternion.identity;
        private Quaternion rightShoulderBaseRotation = Quaternion.identity;
        private bool liveCallOverrideActive;
        private bool speechPlaybackActive;
        private bool speaking;

        public void Configure(BeachGirlRigResolver resolver, BeachGirlCameraRig configuredCameraRig)
        {
            rigResolver = resolver;
            cameraRig = configuredCameraRig;
            ApplyRuntimeDefaults();

            if (resolver?.AvatarRoot == null || resolver.AvatarAnimator == null)
            {
                configuredAvatarInstanceId = -1;
                return;
            }

            CacheAnimatorParameters();

            var avatarInstanceId = resolver.AvatarRoot.GetInstanceID();
            if (avatarInstanceId != configuredAvatarInstanceId)
            {
                configuredAvatarInstanceId = avatarInstanceId;
                BuildRig();
            }

            if (poses.Length > 0)
            {
                activePose = poses[0];
            }

            nextPoseTime = Time.time + 0.15f;
            breathPhase = UnityEngine.Random.Range(0f, Mathf.PI * 2f);
            ConfigureAuxiliaryControllers();
            CacheMicroMotionBases();
        }

        public void ApplyAnimationFrame(NativeAvatarAnimationFrame nextFrame)
        {
            frame = nextFrame ?? new NativeAvatarAnimationFrame();
            if (frame.expression == null)
            {
                frame.expression = new NativeAvatarExpression();
            }

            if (!liveCallOverrideActive && !speechPlaybackActive)
            {
                speechEnergy = Mathf.Clamp01(Mathf.Max(frame.speakingAmplitude, frame.expression.jawOpen));
            }

            gazeController?.SetSpeechEnergy(speechEnergy);
        }

        public void Begin(CharacterUtterance utterance, long _)
        {
            speechPlaybackActive = true;
            speaking = true;
            speechEnergy = utterance != null ? Mathf.Clamp01(utterance.averageEnergy) : 0.5f;
            mode = ConversationMode.Talk;
            nextPoseTime = Time.time;
            gazeController?.SetMode(mode);
            gazeController?.SetSpeechEnergy(speechEnergy);
        }

        public void Tick(float _, float energy)
        {
            speechPlaybackActive = true;
            speaking = true;
            speechEnergy = Mathf.Clamp01(energy);
            mode = ConversationMode.Talk;
            gazeController?.SetMode(mode);
            gazeController?.SetSpeechEnergy(speechEnergy);
        }

        public void End()
        {
            speechPlaybackActive = false;
            speaking = false;
            if (!liveCallOverrideActive)
            {
                speechEnergy = 0f;
                mode = ConversationMode.Listen;
                gazeController?.SetMode(mode);
            }

            gazeController?.SetSpeechEnergy(speechEnergy);
        }

        public void SetLiveCallOverride(
            bool active,
            ConversationMode overrideMode,
            float overrideSpeechEnergy,
            bool overrideSpeaking,
            float overrideEmphasis = 0f)
        {
            liveCallOverrideActive = active;
            liveCallEmphasis = Mathf.Clamp01(overrideEmphasis);
            if (!active)
            {
                if (!speechPlaybackActive)
                {
                    speaking = false;
                    speechEnergy = 0f;
                    mode = ConversationMode.Listen;
                }

                gazeController?.SetMode(mode);
                gazeController?.SetSpeechEnergy(speechEnergy);
                return;
            }

            speaking = overrideSpeaking;
            speechEnergy = Mathf.Clamp01(overrideSpeechEnergy);
            mode = overrideMode;
            if (overrideSpeaking)
            {
                nextPoseTime = Time.time + 0.6f;
            }

            gazeController?.SetMode(mode);
            gazeController?.SetSpeechEnergy(speechEnergy);
        }

        private void Update()
        {
            if (!IsReady())
            {
                return;
            }

            UpdateMode();
            if (Time.time >= nextPoseTime)
            {
                ChooseNextPose();
            }

            UpdateTargets();
            UpdateAnimator();
        }

        private void LateUpdate()
        {
            if (!IsReady())
            {
                return;
            }

            ApplyBodyMicroMotion();
        }

        private bool IsReady()
        {
            return rigResolver?.AvatarRoot != null
                && rigResolver.AvatarAnimator != null
                && leftHandTarget != null
                && rightHandTarget != null
                && headLookTarget != null
                && eyeLookTarget != null;
        }

        private void BuildRig()
        {
            animationRoot = rigResolver.AvatarAnimator.transform;
            DestroyChildIfPresent(animationRoot, "ConversationRig");
            DestroyChildIfPresent(rigResolver.AvatarRoot, "ConversationTargets");

            targetsRoot = new GameObject("ConversationTargets").transform;
            targetsRoot.SetParent(rigResolver.AvatarRoot, false);

            runtimeTargetsRoot = new GameObject("RuntimeTargets").transform;
            runtimeTargetsRoot.SetParent(targetsRoot, false);

            posesRoot = new GameObject("HandPoses").transform;
            posesRoot.SetParent(targetsRoot, false);

            CreateConversationTargets();
            CreateRig();
        }

        private void CreateConversationTargets()
        {
            var chest = rigResolver.ChestAnchorBone != null ? rigResolver.ChestAnchorBone : rigResolver.AvatarRoot;
            var (forward, right, up) = ResolveChestFrame(chest);

            var neutralPose = new HandPoseDefinition
            {
                Id = "HandsNeutral",
                LeftHandOffset = new Vector3(-0.20f, -0.66f, -0.04f),
                RightHandOffset = new Vector3(0.20f, -0.66f, -0.04f),
                LeftHintOffset = new Vector3(-0.12f, -0.18f, 0.14f),
                RightHintOffset = new Vector3(0.12f, -0.18f, 0.14f),
                LeftHandEuler = new Vector3(18f, -8f, 6f),
                RightHandEuler = new Vector3(18f, 8f, -6f)
            };

            var openSmallPose = new HandPoseDefinition
            {
                Id = "HandsOpenSmall",
                LeftHandOffset = new Vector3(-0.31f, -0.24f, 0.18f),
                RightHandOffset = new Vector3(0.31f, -0.24f, 0.18f),
                LeftHintOffset = new Vector3(-0.06f, 0.02f, 0.10f),
                RightHintOffset = new Vector3(0.06f, 0.02f, 0.10f),
                LeftHandEuler = new Vector3(-4f, -12f, 8f),
                RightHandEuler = new Vector3(-4f, 12f, -8f)
            };

            var chestEmphasisPose = new HandPoseDefinition
            {
                Id = "HandsChestEmphasis",
                LeftHandOffset = new Vector3(-0.18f, -0.12f, 0.14f),
                RightHandOffset = new Vector3(0.18f, -0.12f, 0.14f),
                LeftHintOffset = new Vector3(0f, 0.04f, 0f),
                RightHintOffset = new Vector3(0f, 0.04f, 0f),
                LeftHandEuler = new Vector3(-2f, -8f, 6f),
                RightHandEuler = new Vector3(-2f, 8f, -6f)
            };

            var explainLeftPose = new HandPoseDefinition
            {
                Id = "OneHandExplain_L",
                LeftHandOffset = new Vector3(-0.38f, -0.16f, 0.26f),
                RightHandOffset = neutralPose.RightHandOffset,
                LeftHintOffset = new Vector3(-0.06f, -0.02f, 0.10f),
                RightHintOffset = Vector3.zero,
                LeftHandEuler = new Vector3(-10f, -18f, 10f),
                RightHandEuler = Vector3.zero
            };

            var explainRightPose = new HandPoseDefinition
            {
                Id = "OneHandExplain_R",
                LeftHandOffset = neutralPose.LeftHandOffset,
                RightHandOffset = new Vector3(0.38f, -0.16f, 0.26f),
                LeftHintOffset = Vector3.zero,
                RightHintOffset = new Vector3(0.06f, -0.02f, 0.10f),
                LeftHandEuler = Vector3.zero,
                RightHandEuler = new Vector3(-10f, 18f, -10f)
            };

            var selfTouchPose = new HandPoseDefinition
            {
                Id = "SelfTouchClavicle",
                LeftHandOffset = new Vector3(-0.10f, -0.02f, 0.03f),
                RightHandOffset = new Vector3(0.24f, -0.28f, 0.04f),
                LeftHintOffset = new Vector3(-0.05f, 0.12f, 0f),
                RightHintOffset = new Vector3(0.04f, -0.02f, 0.08f),
                LeftHandEuler = new Vector3(-4f, 6f, -14f),
                RightHandEuler = new Vector3(2f, -6f, 8f)
            };

            poses = new[]
            {
                neutralPose,
                openSmallPose,
                chestEmphasisPose,
                explainLeftPose,
                explainRightPose,
                selfTouchPose
            };
            activePose = neutralPose;

            var (faceForward, faceUp) = CalculateFaceReferenceAxes();
            var eyeMidpoint = ResolveEyeMidpoint(faceForward);
            lookReferenceSpace = CreateTransform(
                runtimeTargetsRoot,
                "LookReferenceSpace",
                eyeMidpoint + faceUp * 0.01f,
                Quaternion.LookRotation(faceForward, faceUp)
            );
            headLookTarget = CreateTransform(
                runtimeTargetsRoot,
                "HeadLookTarget",
                lookReferenceSpace.position + (lookReferenceSpace.forward * 0.95f),
                Quaternion.identity
            );
            eyeLookTarget = CreateTransform(
                runtimeTargetsRoot,
                "EyeLookTarget",
                lookReferenceSpace.position + (lookReferenceSpace.forward * 1.02f),
                Quaternion.identity
            );

            var leftHintBase = EstimateHintPosition(
                rigResolver.LeftUpperArmBone,
                rigResolver.LeftLowerArmBone,
                rigResolver.LeftHandBone,
                -right
            );
            var rightHintBase = EstimateHintPosition(
                rigResolver.RightUpperArmBone,
                rigResolver.RightLowerArmBone,
                rigResolver.RightHandBone,
                right
            );

            leftHandTarget = CreateTransform(
                runtimeTargetsRoot,
                "LeftHandTarget",
                ResolvePosePosition(chest, neutralPose.LeftHandOffset),
                rigResolver.LeftHandBone != null ? rigResolver.LeftHandBone.rotation : Quaternion.identity
            );
            rightHandTarget = CreateTransform(
                runtimeTargetsRoot,
                "RightHandTarget",
                ResolvePosePosition(chest, neutralPose.RightHandOffset),
                rigResolver.RightHandBone != null ? rigResolver.RightHandBone.rotation : Quaternion.identity
            );
            leftHandHint = CreateTransform(runtimeTargetsRoot, "LeftHandHint", leftHintBase, Quaternion.identity);
            rightHandHint = CreateTransform(runtimeTargetsRoot, "RightHandHint", rightHintBase, Quaternion.identity);

            conversationTargets = targetsRoot.GetComponent<ConversationTargets>();
            if (conversationTargets == null)
            {
                conversationTargets = targetsRoot.gameObject.AddComponent<ConversationTargets>();
            }

            conversationTargets.Configure(
                lookReferenceSpace,
                headLookTarget,
                eyeLookTarget,
                leftHandTarget,
                rightHandTarget,
                leftHandHint,
                rightHandHint,
                Array.Empty<ConversationHandPose>()
            );
        }

        private void CreateRig()
        {
            var rigRoot = new GameObject("ConversationRig").transform;
            rigRoot.SetParent(animationRoot, false);
            rig = rigRoot.gameObject.AddComponent<Rig>();

            neckAimConstraint = CreateAimConstraint(
                rigRoot,
                "NeckAim",
                rigResolver.NeckBone,
                headLookTarget,
                CreateCalibrationForBone(rigResolver.NeckBone, 0.10f, 10f)
            );
            headAimConstraint = CreateAimConstraint(
                rigRoot,
                "HeadAim",
                rigResolver.HeadBone,
                headLookTarget,
                CreateCalibrationForBone(rigResolver.HeadBone, 0.22f, 16f)
            );
            leftEyeAimConstraint = CreateAimConstraint(
                rigRoot,
                "LeftEyeAim",
                rigResolver.LeftEyeBone,
                eyeLookTarget,
                CreateCalibrationForBone(rigResolver.LeftEyeBone, 0.08f, 8f)
            );
            rightEyeAimConstraint = CreateAimConstraint(
                rigRoot,
                "RightEyeAim",
                rigResolver.RightEyeBone,
                eyeLookTarget,
                CreateCalibrationForBone(rigResolver.RightEyeBone, 0.08f, 8f)
            );

            leftArmConstraint = CreateArmConstraint(
                rigRoot,
                "LeftArmIK",
                rigResolver.LeftUpperArmBone,
                rigResolver.LeftLowerArmBone,
                rigResolver.LeftHandBone,
                leftHandTarget,
                leftHandHint
            );
            rightArmConstraint = CreateArmConstraint(
                rigRoot,
                "RightArmIK",
                rigResolver.RightUpperArmBone,
                rigResolver.RightLowerArmBone,
                rigResolver.RightHandBone,
                rightHandTarget,
                rightHandHint
            );

            rigBuilder = rigResolver.AvatarAnimator.GetComponent<RigBuilder>();
            if (rigBuilder == null)
            {
                rigBuilder = rigResolver.AvatarAnimator.gameObject.AddComponent<RigBuilder>();
            }

            rigBuilder.layers = new List<RigLayer> { new RigLayer(rig) };
            rigBuilder.Build();
        }

        private void UpdateMode()
        {
            if (liveCallOverrideActive)
            {
                gazeController?.SetMode(mode);
                return;
            }

            if (speechPlaybackActive)
            {
                mode = ConversationMode.Talk;
                gazeController?.SetMode(mode);
                return;
            }

            var phase = frame.phase?.ToLowerInvariant() ?? "listening";
            mode = phase switch
            {
                "speaking" => ConversationMode.Talk,
                "thinking" => ConversationMode.Think,
                "error" => ConversationMode.Error,
                _ => ConversationMode.Listen
            };
            gazeController?.SetMode(mode);
        }

        private void ChooseNextPose()
        {
            if (Mathf.Max(listeningHandIKWeight, thinkingHandIKWeight, speakingHandIKWeight, errorHandIKWeight) <= 0.001f)
            {
                if (poses.Length > 0)
                {
                    activePose = poses[0];
                }

                nextPoseTime = Time.time + 4f;
                return;
            }

            const string nextPoseId = "HandsNeutral";

            for (var index = 0; index < poses.Length; index += 1)
            {
                if (string.Equals(poses[index].Id, nextPoseId, StringComparison.Ordinal))
                {
                    activePose = poses[index];
                    break;
                }
            }

            var intervalRange = mode switch
            {
                ConversationMode.Talk => speakingPoseIntervalRange,
                ConversationMode.Think => thinkingPoseIntervalRange,
                _ => listeningPoseIntervalRange
            };
            nextPoseTime = Time.time + UnityEngine.Random.Range(intervalRange.x, intervalRange.y);
        }

        private void UpdateTargets()
        {
            var chest = rigResolver.ChestAnchorBone != null ? rigResolver.ChestAnchorBone : rigResolver.AvatarRoot;
            var leftHintBase = EstimateHintPosition(
                rigResolver.LeftUpperArmBone,
                rigResolver.LeftLowerArmBone,
                rigResolver.LeftHandBone,
                -chest.right
            );
            var rightHintBase = EstimateHintPosition(
                rigResolver.RightUpperArmBone,
                rigResolver.RightLowerArmBone,
                rigResolver.RightHandBone,
                chest.right
            );

            var blend = 1f - Mathf.Exp(-targetBlendSpeed * Time.deltaTime);
            LerpTransform(
                leftHandTarget,
                ResolvePosePosition(chest, activePose.LeftHandOffset),
                ResolveHandRotation(rigResolver.LeftHandBone, activePose.LeftHandEuler),
                blend
            );
            LerpTransform(
                rightHandTarget,
                ResolvePosePosition(chest, activePose.RightHandOffset),
                ResolveHandRotation(rigResolver.RightHandBone, activePose.RightHandEuler),
                blend
            );
            LerpTransform(leftHandHint, leftHintBase + ResolveDirectionOffset(chest, activePose.LeftHintOffset), Quaternion.identity, blend);
            LerpTransform(rightHandHint, rightHintBase + ResolveDirectionOffset(chest, activePose.RightHintOffset), Quaternion.identity, blend);
            if (gazeController == null)
            {
                UpdateLookTargets();
            }
            UpdateConstraintWeights();
        }

        private void UpdateLookTargets()
        {
            var (faceForward, faceUp) = CalculateFaceReferenceAxes();
            var eyeMidpoint = ResolveEyeMidpoint(faceForward);
            lookReferenceSpace.position = eyeMidpoint + faceUp * 0.01f;
            lookReferenceSpace.rotation = Quaternion.LookRotation(faceForward, faceUp);

            var baseHeadTarget = lookReferenceSpace.position + (lookReferenceSpace.forward * 0.95f);
            var baseEyeTarget = lookReferenceSpace.position + (lookReferenceSpace.forward * 1.02f);
            var eyeContact = Mathf.Clamp01(frame.expression.eyeContact);
            var headTargetPosition = baseHeadTarget;
            var eyeTargetPosition = baseEyeTarget;

            if (cameraRig?.PresentationCamera != null)
            {
                var cameraTransform = cameraRig.PresentationCamera.transform;
                var cameraToFace = eyeMidpoint - cameraTransform.position;
                var lookDistance = Mathf.Clamp(cameraToFace.magnitude * 0.36f, 0.65f, 1.25f);
                var cameraAim = cameraTransform.position + (cameraTransform.forward * lookDistance);
                var lateralBias = Vector3.ProjectOnPlane(cameraTransform.right, faceUp).normalized * Mathf.Lerp(0.015f, 0.045f, eyeContact);
                headTargetPosition = Vector3.Lerp(baseHeadTarget, cameraAim + lateralBias, 0.28f + (eyeContact * 0.18f));
                eyeTargetPosition = Vector3.Lerp(baseEyeTarget, cameraAim, 0.58f + (eyeContact * 0.22f));
            }

            if (mode == ConversationMode.Think)
            {
                headTargetPosition += rigResolver.AvatarRoot.right * 0.05f + Vector3.up * 0.04f;
                eyeTargetPosition += rigResolver.AvatarRoot.right * 0.03f + Vector3.up * 0.02f;
            }

            var blend = 1f - Mathf.Exp(-targetBlendSpeed * Time.deltaTime);
            headLookTarget.position = Vector3.Lerp(headLookTarget.position, headTargetPosition, blend);
            eyeLookTarget.position = Vector3.Lerp(eyeLookTarget.position, eyeTargetPosition, blend);
        }

        private void UpdateConstraintWeights()
        {
            var eyeMidpoint = ResolveEyeMidpoint(rigResolver.AvatarRoot.forward);
            var frontWeight = 0f;
            if (cameraRig?.PresentationCamera != null)
            {
                var toCamera = (cameraRig.PresentationCamera.transform.position - eyeMidpoint).normalized;
                var bodyForward = Vector3.ProjectOnPlane(rigResolver.ChestAnchorBone != null ? rigResolver.ChestAnchorBone.forward : rigResolver.AvatarRoot.forward, Vector3.up);
                if (bodyForward.sqrMagnitude < 0.0001f)
                {
                    bodyForward = rigResolver.AvatarRoot.forward;
                }

                bodyForward.Normalize();
                frontWeight = Mathf.SmoothStep(0f, 1f, Mathf.InverseLerp(0.35f, 0.94f, Vector3.Dot(bodyForward, toCamera)));
            }

            var eyeContact = Mathf.Clamp01(frame.expression.eyeContact);
            if (neckAimConstraint != null)
            {
                neckAimConstraint.weight = 0.10f * frontWeight;
            }

            if (headAimConstraint != null)
            {
                headAimConstraint.weight = Mathf.Lerp(0.08f, 0.16f, eyeContact) * frontWeight;
            }

            var eyeWeight = Mathf.Lerp(0.02f, 0.10f, eyeContact) * frontWeight;
            eyeWeight = Mathf.Min(eyeWeight, 0.06f);
            if (leftEyeAimConstraint != null)
            {
                leftEyeAimConstraint.weight = eyeWeight;
            }

            if (rightEyeAimConstraint != null)
            {
                rightEyeAimConstraint.weight = eyeWeight;
            }

            var weightTarget = mode switch
            {
                ConversationMode.Talk => speakingHandIKWeight,
                ConversationMode.Think => thinkingHandIKWeight,
                ConversationMode.Error => errorHandIKWeight,
                _ => listeningHandIKWeight
            };
            var weightBlend = 1f - Mathf.Exp(-handWeightBlendSpeed * Time.deltaTime);

            if (leftArmConstraint != null)
            {
                leftArmConstraint.weight = Mathf.Lerp(leftArmConstraint.weight, weightTarget, weightBlend);
            }

            if (rightArmConstraint != null)
            {
                rightArmConstraint.weight = Mathf.Lerp(rightArmConstraint.weight, weightTarget, weightBlend);
            }
        }

        private void UpdateAnimator()
        {
            if (rigResolver?.AvatarAnimator == null || !rigResolver.AvatarAnimator.enabled)
            {
                return;
            }

            if (animatorParameters.Contains("ConversationMode"))
            {
                rigResolver.AvatarAnimator.SetInteger(ConversationModeHash, (int)mode);
            }

            if (animatorParameters.Contains("SpeechEnergy"))
            {
                rigResolver.AvatarAnimator.SetFloat(SpeechEnergyHash, speechEnergy);
            }
        }

        private void ApplyBodyMicroMotion()
        {
            if (!enableBodyMicroMotion)
            {
                return;
            }

            var chest = rigResolver.ChestAnchorBone;
            if (chest == null)
            {
                return;
            }

            var dt = Mathf.Max(Time.deltaTime, 0.0001f);
            var profile = motionProfile ?? MicroMotionProfile.CreateDefault();
            var breathRate = mode switch
            {
                ConversationMode.Talk => profile.speakingBreathRate,
                ConversationMode.Think => profile.thinkingBreathRate,
                _ => profile.listeningBreathRate
            };

            breathPhase += dt * breathRate * Mathf.PI * 2f;
            var breathWave = 0.5f + (0.5f * Mathf.Sin(breathPhase));
            var chestPitchAmplitude = mode switch
            {
                ConversationMode.Talk => profile.speakingChestPitch,
                ConversationMode.Think => profile.thinkingChestPitch,
                _ => profile.listeningChestPitch
            };
            chestPitchAmplitude *= 1f + (speechEnergy * profile.breathSpeechEnergyScale);
            chestPitchAmplitude *= 1f + (liveCallEmphasis * 0.12f);
            var blend = 1f - Mathf.Exp(-Mathf.Max(0.01f, profile.breathMotionSmoothing) * dt);

            var chestPitch = Mathf.Lerp(-0.12f, 1f, breathWave) * chestPitchAmplitude;
            var chestRoll = Mathf.Sin(breathPhase * 0.5f) * profile.clavicleRoll * 0.28f;
            chest.localRotation = Quaternion.Slerp(
                chest.localRotation,
                chestBaseRotation * Quaternion.Euler(-chestPitch, 0f, chestRoll),
                blend
            );

            if (rigResolver.LeftShoulderBone != null)
            {
                var shoulderPitch = Mathf.Lerp(0.08f, 1f, breathWave) * profile.claviclePitch;
                var shoulderRoll = Mathf.Lerp(0.06f, 1f, breathWave) * profile.clavicleRoll;
                rigResolver.LeftShoulderBone.localRotation = Quaternion.Slerp(
                    rigResolver.LeftShoulderBone.localRotation,
                    leftShoulderBaseRotation * Quaternion.Euler(-shoulderPitch, 0f, -shoulderRoll),
                    blend
                );
            }

            if (rigResolver.RightShoulderBone != null)
            {
                var shoulderPitch = Mathf.Lerp(0.08f, 1f, breathWave) * profile.claviclePitch;
                var shoulderRoll = Mathf.Lerp(0.06f, 1f, breathWave) * profile.clavicleRoll;
                rigResolver.RightShoulderBone.localRotation = Quaternion.Slerp(
                    rigResolver.RightShoulderBone.localRotation,
                    rightShoulderBaseRotation * Quaternion.Euler(-shoulderPitch, 0f, shoulderRoll),
                    blend
                );
            }
        }

        private void CacheAnimatorParameters()
        {
            animatorParameters.Clear();
            if (rigResolver?.AvatarAnimator == null)
            {
                return;
            }

            foreach (var parameter in rigResolver.AvatarAnimator.parameters)
            {
                animatorParameters.Add(parameter.name);
            }
        }

        private static string Pick(params string[] options)
        {
            if (options == null || options.Length == 0)
            {
                return string.Empty;
            }

            return options[UnityEngine.Random.Range(0, options.Length)];
        }

        private void ApplyRuntimeDefaults()
        {
            targetBlendSpeed = 7.5f;
            handWeightBlendSpeed = 6f;
            listeningHandIKWeight = 0f;
            thinkingHandIKWeight = 0f;
            speakingHandIKWeight = 0f;
            errorHandIKWeight = 0f;
            enableBodyMicroMotion = true;
            motionProfile ??= MicroMotionProfile.CreateDefault();
            breathingSmoothing = motionProfile.breathMotionSmoothing;
            listeningPoseIntervalRange = motionProfile.listeningPoseIntervalRange;
            thinkingPoseIntervalRange = motionProfile.thinkingPoseIntervalRange;
            speakingPoseIntervalRange = motionProfile.speakingPoseIntervalRange;
        }

        private void ConfigureAuxiliaryControllers()
        {
            motionProfile ??= MicroMotionProfile.CreateDefault();
            gazeController = GetComponent<GazeController>();
            if (gazeController == null)
            {
                gazeController = gameObject.AddComponent<GazeController>();
            }

            gazeController.Configure(
                cameraRig != null && cameraRig.PresentationCamera != null ? cameraRig.PresentationCamera.transform : null,
                rigResolver.ChestAnchorBone != null ? rigResolver.ChestAnchorBone : rigResolver.AvatarRoot,
                rigResolver.HeadBone,
                conversationTargets,
                motionProfile
            );
            gazeController.SetMode(mode);
            gazeController.SetSpeechEnergy(speechEnergy);
        }

        private void CacheMicroMotionBases()
        {
            var chest = rigResolver.ChestAnchorBone;
            if (chest != null)
            {
                chestBaseRotation = chest.localRotation;
            }

            if (rigResolver.LeftShoulderBone != null)
            {
                leftShoulderBaseRotation = rigResolver.LeftShoulderBone.localRotation;
            }

            if (rigResolver.RightShoulderBone != null)
            {
                rightShoulderBaseRotation = rigResolver.RightShoulderBone.localRotation;
            }
        }

        private Vector3 ResolvePosePosition(Transform chest, Vector3 offset)
        {
            return chest.position + ResolveDirectionOffset(chest, offset);
        }

        private static Vector3 ResolveDirectionOffset(Transform chest, Vector3 offset)
        {
            var (forward, right, up) = ResolveChestFrame(chest);
            return (right * offset.x) + (up * offset.y) + (forward * offset.z);
        }

        private static (Vector3 forward, Vector3 right, Vector3 up) ResolveChestFrame(Transform chest)
        {
            var forward = Vector3.ProjectOnPlane(chest.forward, Vector3.up);
            if (forward.sqrMagnitude < 0.0001f)
            {
                forward = Vector3.forward;
            }

            forward.Normalize();
            var up = chest.up.sqrMagnitude > 0.0001f ? chest.up.normalized : Vector3.up;
            var right = Vector3.Cross(up, forward);
            if (right.sqrMagnitude < 0.0001f)
            {
                right = chest.right;
            }

            right.Normalize();
            return (forward, right, up);
        }

        private Quaternion ResolveHandRotation(Transform handBone, Vector3 eulerOffset)
        {
            if (handBone == null)
            {
                return Quaternion.Euler(eulerOffset);
            }

            return handBone.rotation * Quaternion.Euler(eulerOffset);
        }

        private Vector3 ResolveEyeMidpoint(Vector3 faceForward)
        {
            if (rigResolver.LeftEyeBone != null && rigResolver.RightEyeBone != null)
            {
                return (rigResolver.LeftEyeBone.position + rigResolver.RightEyeBone.position) * 0.5f;
            }

            if (rigResolver.HeadBone != null)
            {
                return rigResolver.HeadBone.position + (faceForward * 0.06f);
            }

            return rigResolver.FaceFocusTarget != null ? rigResolver.FaceFocusTarget.position : rigResolver.AvatarRoot.position + Vector3.up;
        }

        private (Vector3 forward, Vector3 up) CalculateFaceReferenceAxes()
        {
            var chest = rigResolver.ChestAnchorBone != null ? rigResolver.ChestAnchorBone : rigResolver.AvatarRoot;
            var bodyForward = Vector3.ProjectOnPlane(chest.forward, Vector3.up);
            if (bodyForward.sqrMagnitude < 0.0001f)
            {
                bodyForward = Vector3.ProjectOnPlane(rigResolver.AvatarRoot.forward, Vector3.up);
            }

            if (bodyForward.sqrMagnitude < 0.0001f)
            {
                bodyForward = Vector3.forward;
            }

            bodyForward.Normalize();

            var eyeMidpoint = ResolveEyeMidpoint(bodyForward);
            var lateral = rigResolver.LeftEyeBone != null && rigResolver.RightEyeBone != null
                ? rigResolver.RightEyeBone.position - rigResolver.LeftEyeBone.position
                : chest.right;
            if (lateral.sqrMagnitude < 0.0001f)
            {
                lateral = chest.right;
            }

            var up = rigResolver.JawBone != null ? eyeMidpoint - rigResolver.JawBone.position : chest.up;
            if (up.sqrMagnitude < 0.0001f)
            {
                up = chest.up;
            }

            up.Normalize();
            lateral = Vector3.ProjectOnPlane(lateral, up);
            if (lateral.sqrMagnitude < 0.0001f)
            {
                lateral = Vector3.Cross(up, bodyForward);
            }

            lateral.Normalize();
            var forward = Vector3.Cross(lateral, up);
            if (forward.sqrMagnitude < 0.0001f)
            {
                forward = bodyForward;
            }

            forward.Normalize();
            if (Vector3.Dot(forward, bodyForward) < 0f)
            {
                forward = -forward;
            }

            up = Vector3.ProjectOnPlane(up, forward);
            if (up.sqrMagnitude < 0.0001f)
            {
                up = chest.up;
            }

            up.Normalize();
            if (Vector3.Dot(up, rigResolver.AvatarRoot.up) < 0f)
            {
                up = -up;
            }

            return (forward, up);
        }

        private LookRigConstraintCalibration CreateCalibrationForBone(Transform bone, float weight, float limit)
        {
            if (bone == null)
            {
                return new LookRigConstraintCalibration
                {
                    AimAxis = MultiAimConstraintData.Axis.Z,
                    UpAxis = MultiAimConstraintData.Axis.Y,
                    Weight = weight,
                    Limit = limit
                };
            }

            var (forward, up) = CalculateFaceReferenceAxes();
            return new LookRigConstraintCalibration
            {
                AimAxis = PickNearestAxis(bone, forward, null),
                UpAxis = PickNearestAxis(bone, up, PickNearestAxis(bone, forward, null)),
                Weight = weight,
                Limit = limit
            };
        }

        private static MultiAimConstraintData.Axis PickNearestAxis(
            Transform bone,
            Vector3 worldDirection,
            MultiAimConstraintData.Axis? excludedAxis
        )
        {
            var localDirection = bone.InverseTransformDirection(worldDirection);
            if (localDirection.sqrMagnitude < 0.0001f)
            {
                localDirection = Vector3.forward;
            }

            localDirection.Normalize();
            var bestAxis = MultiAimConstraintData.Axis.Z;
            var bestDot = float.NegativeInfinity;

            foreach (var candidate in new[]
                     {
                         MultiAimConstraintData.Axis.X,
                         MultiAimConstraintData.Axis.X_NEG,
                         MultiAimConstraintData.Axis.Y,
                         MultiAimConstraintData.Axis.Y_NEG,
                         MultiAimConstraintData.Axis.Z,
                         MultiAimConstraintData.Axis.Z_NEG
                     })
            {
                if (excludedAxis.HasValue && AxisIndex(candidate) == AxisIndex(excludedAxis.Value))
                {
                    continue;
                }

                var dot = Vector3.Dot(localDirection, AxisVector(candidate));
                if (dot > bestDot)
                {
                    bestDot = dot;
                    bestAxis = candidate;
                }
            }

            return bestAxis;
        }

        private static int AxisIndex(MultiAimConstraintData.Axis axis)
        {
            return axis switch
            {
                MultiAimConstraintData.Axis.X or MultiAimConstraintData.Axis.X_NEG => 0,
                MultiAimConstraintData.Axis.Y or MultiAimConstraintData.Axis.Y_NEG => 1,
                _ => 2
            };
        }

        private static Vector3 AxisVector(MultiAimConstraintData.Axis axis)
        {
            return axis switch
            {
                MultiAimConstraintData.Axis.X => Vector3.right,
                MultiAimConstraintData.Axis.X_NEG => Vector3.left,
                MultiAimConstraintData.Axis.Y => Vector3.up,
                MultiAimConstraintData.Axis.Y_NEG => Vector3.down,
                MultiAimConstraintData.Axis.Z => Vector3.forward,
                _ => Vector3.back
            };
        }

        private static void SetConstrainedAxes(ref MultiAimConstraintData data, MultiAimConstraintData.Axis aimAxis)
        {
            data.constrainedXAxis = AxisIndex(aimAxis) != 0;
            data.constrainedYAxis = AxisIndex(aimAxis) != 1;
            data.constrainedZAxis = AxisIndex(aimAxis) != 2;
        }

        private static MultiAimConstraint CreateAimConstraint(
            Transform parent,
            string name,
            Transform constrainedObject,
            Transform sourceTarget,
            LookRigConstraintCalibration calibration
        )
        {
            if (constrainedObject == null || sourceTarget == null)
            {
                return null;
            }

            var gameObject = new GameObject(name);
            gameObject.transform.SetParent(parent, false);
            var constraint = gameObject.AddComponent<MultiAimConstraint>();
            constraint.weight = Mathf.Clamp01(calibration.Weight);

            var data = constraint.data;
            data.constrainedObject = constrainedObject;
            data.aimAxis = calibration.AimAxis;
            data.upAxis = calibration.UpAxis;
            data.worldUpType = MultiAimConstraintData.WorldUpType.SceneUp;
            data.worldUpObject = null;
            data.worldUpAxis = MultiAimConstraintData.Axis.Y;
            data.maintainOffset = true;
            SetConstrainedAxes(ref data, calibration.AimAxis);
            data.limits = new Vector2(-Mathf.Abs(calibration.Limit), Mathf.Abs(calibration.Limit));
            data.offset = Vector3.zero;

            var weightedSources = new WeightedTransformArray(0);
            weightedSources.Add(new WeightedTransform(sourceTarget, 1f));
            data.sourceObjects = weightedSources;
            constraint.data = data;
            return constraint;
        }

        private static TwoBoneIKConstraint CreateArmConstraint(
            Transform parent,
            string name,
            Transform root,
            Transform mid,
            Transform tip,
            Transform target,
            Transform hint
        )
        {
            if (root == null || mid == null || tip == null || target == null || hint == null)
            {
                return null;
            }

            var gameObject = new GameObject(name);
            gameObject.transform.SetParent(parent, false);
            var constraint = gameObject.AddComponent<TwoBoneIKConstraint>();
            constraint.weight = 0f;

            var data = constraint.data;
            data.root = root;
            data.mid = mid;
            data.tip = tip;
            data.target = target;
            data.hint = hint;
            data.targetPositionWeight = 1f;
            data.targetRotationWeight = 0.85f;
            data.hintWeight = 1f;
            data.maintainTargetPositionOffset = false;
            data.maintainTargetRotationOffset = false;
            constraint.data = data;
            return constraint;
        }

        private static Vector3 EstimateHintPosition(Transform root, Transform mid, Transform tip, Vector3 fallbackDirection)
        {
            if (root == null || mid == null || tip == null)
            {
                return Vector3.zero;
            }

            var upperDirection = (mid.position - root.position).normalized;
            var lowerDirection = (tip.position - mid.position).normalized;
            var planeNormal = Vector3.Cross(upperDirection, lowerDirection);
            if (planeNormal.sqrMagnitude < 0.0001f)
            {
                planeNormal = fallbackDirection.normalized;
            }
            else
            {
                planeNormal.Normalize();
            }

            return mid.position + (planeNormal * 0.28f) + (root.up * 0.04f);
        }

        private static Transform CreateTransform(Transform parent, string name, Vector3 position, Quaternion rotation)
        {
            var gameObject = new GameObject(name);
            gameObject.transform.SetParent(parent, true);
            gameObject.transform.position = position;
            gameObject.transform.rotation = rotation;
            return gameObject.transform;
        }

        private static void LerpTransform(Transform target, Vector3 position, Quaternion rotation, float blend)
        {
            if (target == null)
            {
                return;
            }

            target.position = Vector3.Lerp(target.position, position, blend);
            target.rotation = Quaternion.Slerp(target.rotation, rotation, blend);
        }

        private static void DestroyChildIfPresent(Transform parent, string childName)
        {
            if (parent == null)
            {
                return;
            }

            var child = parent.Find(childName);
            if (child == null)
            {
                return;
            }

            if (Application.isPlaying)
            {
                UnityEngine.Object.Destroy(child.gameObject);
            }
            else
            {
                UnityEngine.Object.DestroyImmediate(child.gameObject);
            }
        }
    }
}
