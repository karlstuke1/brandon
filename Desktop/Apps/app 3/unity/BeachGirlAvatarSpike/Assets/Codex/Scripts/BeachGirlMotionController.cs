using System;
using System.Collections.Generic;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class BeachGirlMotionController : MonoBehaviour
    {
        [SerializeField] private float speakingSmoothing = 10f;
        [SerializeField] private float armRelaxSmoothing = 7.5f;
        [SerializeField] private bool enableProceduralArmPose;
        [SerializeField] private bool freezeVendorAnimator = true;
        [SerializeField] private float stablePoseNormalizedTime = 0f;

        private readonly HashSet<string> animatorParameters = new(StringComparer.Ordinal);
        private BeachGirlRigResolver rigResolver;
        private NativeAvatarAnimationFrame frame = new NativeAvatarAnimationFrame();
        private float smoothedAmplitude;
        private Quaternion leftShoulderBaseRotation;
        private Quaternion rightShoulderBaseRotation;
        private Quaternion leftUpperArmBaseRotation;
        private Quaternion rightUpperArmBaseRotation;
        private Quaternion leftLowerArmBaseRotation;
        private Quaternion rightLowerArmBaseRotation;
        private Quaternion leftHandBaseRotation;
        private Quaternion rightHandBaseRotation;

        public void Configure(BeachGirlRigResolver resolver)
        {
            rigResolver = resolver;
            ApplyRuntimeDefaults();
            StabilizeVendorAnimatorIfNeeded();
            WarmAnimatorPoseIfNeeded();
            ApplyStaticPresentationPoseIfNeeded();
            CacheAnimatorParameters();
            CacheBaseArmRotations();
        }

        public void ApplyAnimationFrame(NativeAvatarAnimationFrame nextFrame)
        {
            frame = nextFrame ?? new NativeAvatarAnimationFrame();
        }

        private void Update()
        {
            if (rigResolver?.AvatarRoot == null)
            {
                return;
            }

            smoothedAmplitude = Mathf.Lerp(
                smoothedAmplitude,
                Mathf.Clamp01(frame.speakingAmplitude),
                Time.deltaTime * speakingSmoothing
            );

            ApplyAnimatorParameters();
        }

        private void LateUpdate()
        {
            if (rigResolver?.AvatarRoot == null || !enableProceduralArmPose)
            {
                return;
            }

            ApplyUpperBodyPose();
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

        private void CacheBaseArmRotations()
        {
            leftShoulderBaseRotation = rigResolver?.LeftShoulderBone != null
                ? rigResolver.LeftShoulderBone.localRotation
                : Quaternion.identity;
            rightShoulderBaseRotation = rigResolver?.RightShoulderBone != null
                ? rigResolver.RightShoulderBone.localRotation
                : Quaternion.identity;
            leftUpperArmBaseRotation = rigResolver?.LeftUpperArmBone != null
                ? rigResolver.LeftUpperArmBone.localRotation
                : Quaternion.identity;
            rightUpperArmBaseRotation = rigResolver?.RightUpperArmBone != null
                ? rigResolver.RightUpperArmBone.localRotation
                : Quaternion.identity;
            leftLowerArmBaseRotation = rigResolver?.LeftLowerArmBone != null
                ? rigResolver.LeftLowerArmBone.localRotation
                : Quaternion.identity;
            rightLowerArmBaseRotation = rigResolver?.RightLowerArmBone != null
                ? rigResolver.RightLowerArmBone.localRotation
                : Quaternion.identity;
            leftHandBaseRotation = rigResolver?.LeftHandBone != null
                ? rigResolver.LeftHandBone.localRotation
                : Quaternion.identity;
            rightHandBaseRotation = rigResolver?.RightHandBone != null
                ? rigResolver.RightHandBone.localRotation
                : Quaternion.identity;
        }

        private void ApplyAnimatorParameters()
        {
            if (rigResolver?.AvatarAnimator == null || !rigResolver.AvatarAnimator.enabled)
            {
                return;
            }

            SetFloat("SpeakingLevel", smoothedAmplitude);
            SetFloat("SpeechAmplitude", smoothedAmplitude);
            SetInt("ConversationPhase", PhaseIndex(frame.phase));
            SetBool("IsListening", IsPhase("listening"));
            SetBool("IsThinking", IsPhase("thinking"));
            SetBool("IsSpeaking", IsPhase("speaking"));
        }

        private void ApplyUpperBodyPose()
        {
            var phase = frame.phase?.ToLowerInvariant() ?? "listening";
            var weight = ResolvePoseWeight(phase);

            var leftShoulderEuler = new Vector3(0.5f, 0.2f, 5.8f);
            var rightShoulderEuler = new Vector3(0.5f, -0.2f, 5.8f);
            var leftUpperArmEuler = new Vector3(1.1f, 0.5f, 12f);
            var rightUpperArmEuler = new Vector3(1.1f, -0.5f, 12f);
            var leftLowerArmEuler = new Vector3(2.2f, -0.2f, 4.4f);
            var rightLowerArmEuler = new Vector3(2.2f, 0.2f, 4.4f);
            var leftHandEuler = new Vector3(0.8f, -0.2f, 1.5f);
            var rightHandEuler = new Vector3(0.8f, 0.2f, 1.5f);

            switch (phase)
            {
                case "thinking":
                    leftShoulderEuler = new Vector3(0.8f, 0.3f, 7.2f);
                    rightShoulderEuler = new Vector3(0.8f, -0.3f, 7.2f);
                    leftUpperArmEuler = new Vector3(1.5f, 0.7f, 14f);
                    rightUpperArmEuler = new Vector3(1.5f, -0.7f, 14f);
                    leftLowerArmEuler = new Vector3(2.8f, -0.3f, 5.2f);
                    rightLowerArmEuler = new Vector3(2.8f, 0.3f, 5.2f);
                    leftHandEuler = new Vector3(1.0f, -0.3f, 1.8f);
                    rightHandEuler = new Vector3(1.0f, 0.3f, 1.8f);
                    break;

                case "speaking":
                    leftShoulderEuler = new Vector3(0.3f, 0.2f, 4.0f);
                    rightShoulderEuler = new Vector3(0.3f, -0.2f, 4.0f);
                    leftUpperArmEuler = new Vector3(0.8f, 0.4f, 8.5f);
                    rightUpperArmEuler = new Vector3(0.8f, -0.4f, 8.5f);
                    leftLowerArmEuler = new Vector3(1.8f, -0.2f, 3.2f);
                    rightLowerArmEuler = new Vector3(1.8f, 0.2f, 3.2f);
                    leftHandEuler = new Vector3(0.8f, -0.2f, 1.2f);
                    rightHandEuler = new Vector3(0.8f, 0.2f, 1.2f);

                    var speakingLift = smoothedAmplitude * 0.9f;
                    var speakingOpen = smoothedAmplitude * 1.6f;
                    leftUpperArmEuler.x -= speakingLift;
                    rightUpperArmEuler.x -= speakingLift;
                    leftUpperArmEuler.z += speakingOpen;
                    rightUpperArmEuler.z += speakingOpen;
                    leftLowerArmEuler.z += smoothedAmplitude * 1.2f;
                    rightLowerArmEuler.z += smoothedAmplitude * 1.2f;
                    break;

                case "error":
                case "disconnected":
                    weight = 0.54f;
                    break;
            }

            ApplyBoneRelax(
                rigResolver.LeftShoulderBone,
                ResolveReferenceRotation(rigResolver.LeftShoulderBone, leftShoulderBaseRotation),
                leftShoulderEuler,
                weight * 0.56f
            );
            ApplyBoneRelax(
                rigResolver.RightShoulderBone,
                ResolveReferenceRotation(rigResolver.RightShoulderBone, rightShoulderBaseRotation),
                rightShoulderEuler,
                weight * 0.56f
            );
            ApplyBoneRelax(
                rigResolver.LeftUpperArmBone,
                ResolveReferenceRotation(rigResolver.LeftUpperArmBone, leftUpperArmBaseRotation),
                leftUpperArmEuler,
                weight
            );
            ApplyBoneRelax(
                rigResolver.RightUpperArmBone,
                ResolveReferenceRotation(rigResolver.RightUpperArmBone, rightUpperArmBaseRotation),
                rightUpperArmEuler,
                weight
            );
            ApplyBoneRelax(
                rigResolver.LeftLowerArmBone,
                ResolveReferenceRotation(rigResolver.LeftLowerArmBone, leftLowerArmBaseRotation),
                leftLowerArmEuler,
                weight
            );
            ApplyBoneRelax(
                rigResolver.RightLowerArmBone,
                ResolveReferenceRotation(rigResolver.RightLowerArmBone, rightLowerArmBaseRotation),
                rightLowerArmEuler,
                weight
            );
            ApplyBoneRelax(
                rigResolver.LeftHandBone,
                ResolveReferenceRotation(rigResolver.LeftHandBone, leftHandBaseRotation),
                leftHandEuler,
                weight * 0.7f
            );
            ApplyBoneRelax(
                rigResolver.RightHandBone,
                ResolveReferenceRotation(rigResolver.RightHandBone, rightHandBaseRotation),
                rightHandEuler,
                weight * 0.7f
            );
        }

        private float ResolvePoseWeight(string phase)
        {
            switch (phase)
            {
                case "thinking":
                    return 0.22f;
                case "speaking":
                    return 0.10f;
                default:
                    return 0.16f;
            }
        }

        private Quaternion ResolveReferenceRotation(Transform bone, Quaternion fallback)
        {
            if (bone == null)
            {
                return fallback;
            }

            return fallback;
        }

        private void StabilizeVendorAnimatorIfNeeded()
        {
            var animator = rigResolver?.AvatarAnimator;
            if (!freezeVendorAnimator || animator == null || !animator.enabled)
            {
                return;
            }

            var controller = animator.runtimeAnimatorController;
            if (!ShouldFreezeVendorAnimator(controller))
            {
                return;
            }

            var stableClip = ResolveStablePoseClip(controller);
            if (stableClip == null)
            {
                return;
            }

            animator.Rebind();
            animator.Update(0f);
            var sampleTime = Mathf.Clamp01(stablePoseNormalizedTime) * stableClip.length;
            stableClip.SampleAnimation(rigResolver.AvatarRoot.gameObject, sampleTime);
            animator.enabled = false;
        }

        private void ApplyStaticPresentationPoseIfNeeded()
        {
            if (rigResolver?.AvatarAnimator == null || rigResolver.AvatarAnimator.enabled)
            {
                return;
            }

            // Lola lowers both arm chains along positive local Z; mirroring the sign pushes one side into a broken pose.
            ApplyBoneImmediate(rigResolver.LeftShoulderBone, new Vector3(1.0f, 0.4f, 9.0f));
            ApplyBoneImmediate(rigResolver.RightShoulderBone, new Vector3(1.0f, -0.4f, 9.0f));
            ApplyBoneImmediate(rigResolver.LeftUpperArmBone, new Vector3(4.5f, 0.9f, 24f));
            ApplyBoneImmediate(rigResolver.RightUpperArmBone, new Vector3(4.5f, -0.9f, 24f));
            ApplyBoneImmediate(rigResolver.LeftLowerArmBone, new Vector3(3.0f, -0.4f, 10f));
            ApplyBoneImmediate(rigResolver.RightLowerArmBone, new Vector3(3.0f, 0.4f, 10f));
            ApplyBoneImmediate(rigResolver.LeftHandBone, new Vector3(1.2f, -0.6f, 3.0f));
            ApplyBoneImmediate(rigResolver.RightHandBone, new Vector3(1.2f, 0.6f, 3.0f));
        }

        private void WarmAnimatorPoseIfNeeded()
        {
            var animator = rigResolver?.AvatarAnimator;
            if (animator == null || !animator.enabled || animator.runtimeAnimatorController == null)
            {
                return;
            }

            animator.Rebind();
            animator.Update(0f);
            animator.Update(0.45f);
            animator.Update(1f / 60f);
        }

        private static void ApplyBoneImmediate(Transform bone, Vector3 eulerOffset)
        {
            if (bone == null)
            {
                return;
            }

            bone.localRotation = bone.localRotation * Quaternion.Euler(eulerOffset);
        }

        private static bool ShouldFreezeVendorAnimator(RuntimeAnimatorController controller)
        {
            if (controller == null)
            {
                return false;
            }

            if (controller.name.StartsWith("AC_AnimState", StringComparison.OrdinalIgnoreCase))
            {
                return true;
            }

            foreach (var clip in controller.animationClips)
            {
                if (clip != null && clip.name.Equals("A_Idle_F", StringComparison.OrdinalIgnoreCase))
                {
                    return true;
                }
            }

            return false;
        }

        private static AnimationClip ResolveStablePoseClip(RuntimeAnimatorController controller)
        {
            if (controller == null)
            {
                return null;
            }

            foreach (var clip in controller.animationClips)
            {
                if (clip != null && clip.name.Equals("A_Idle_F", StringComparison.OrdinalIgnoreCase))
                {
                    return clip;
                }
            }

            foreach (var clip in controller.animationClips)
            {
                if (clip != null)
                {
                    return clip;
                }
            }

            return null;
        }

        private void ApplyBoneRelax(Transform bone, Quaternion referenceRotation, Vector3 eulerOffset, float weight)
        {
            if (bone == null || weight <= 0.001f)
            {
                return;
            }

            var relaxedRotation = referenceRotation * Quaternion.Euler(eulerOffset * weight);
            bone.localRotation = Quaternion.Slerp(
                bone.localRotation,
                relaxedRotation,
                Time.deltaTime * armRelaxSmoothing
            );
        }

        private static int PhaseIndex(string phase)
        {
            switch (phase?.ToLowerInvariant())
            {
                case "dialing":
                    return 0;
                case "connecting":
                    return 1;
                case "listening":
                    return 2;
                case "thinking":
                    return 3;
                case "speaking":
                    return 4;
                case "error":
                    return 5;
                default:
                    return 6;
            }
        }

        private bool IsPhase(string phaseName)
        {
            return string.Equals(frame.phase, phaseName, StringComparison.OrdinalIgnoreCase);
        }

        private void SetBool(string parameterName, bool value)
        {
            if (animatorParameters.Contains(parameterName))
            {
                rigResolver.AvatarAnimator.SetBool(parameterName, value);
            }
        }

        private void SetInt(string parameterName, int value)
        {
            if (animatorParameters.Contains(parameterName))
            {
                rigResolver.AvatarAnimator.SetInteger(parameterName, value);
            }
        }

        private void SetFloat(string parameterName, float value)
        {
            if (animatorParameters.Contains(parameterName))
            {
                rigResolver.AvatarAnimator.SetFloat(parameterName, value);
            }
        }

        private void ApplyRuntimeDefaults()
        {
            speakingSmoothing = 10f;
            armRelaxSmoothing = 7.5f;
            enableProceduralArmPose = true;
            freezeVendorAnimator = false;
            stablePoseNormalizedTime = 0f;
        }
    }
}
