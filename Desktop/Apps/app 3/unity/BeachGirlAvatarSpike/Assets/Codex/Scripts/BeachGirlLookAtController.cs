using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class BeachGirlLookAtController : MonoBehaviour
    {
        [SerializeField] private bool enableLookAt;
        [SerializeField] private float neckWeight = 0.04f;
        [SerializeField] private float headWeight = 0.10f;
        [SerializeField] private float eyeWeight = 0.18f;
        [SerializeField] private float smoothing = 7.5f;
        [SerializeField] private float headLookMinDot = 0.68f;
        [SerializeField] private float headLookMaxDot = 0.94f;
        [SerializeField] private float eyeLookMinDot = 0.78f;
        [SerializeField] private float eyeLookMaxDot = 0.96f;

        private BeachGirlRigResolver rigResolver;
        private BeachGirlCameraRig cameraRig;
        private NativeAvatarAnimationFrame frame = new NativeAvatarAnimationFrame();

        private Quaternion neckBaseRotation;
        private Quaternion headBaseRotation;
        private Quaternion leftEyeBaseRotation;
        private Quaternion rightEyeBaseRotation;
        private int configuredAvatarInstanceId = -1;

        public void Configure(BeachGirlRigResolver resolver, BeachGirlCameraRig cameraRig)
        {
            rigResolver = resolver;
            this.cameraRig = cameraRig;
            ApplyRuntimeDefaults();

            if (resolver?.AvatarRoot == null)
            {
                configuredAvatarInstanceId = -1;
                return;
            }

            var avatarInstanceId = resolver.AvatarRoot.GetInstanceID();
            if (avatarInstanceId == configuredAvatarInstanceId)
            {
                return;
            }

            configuredAvatarInstanceId = avatarInstanceId;

            if (resolver.NeckBone != null)
            {
                neckBaseRotation = resolver.NeckBone.localRotation;
            }

            if (resolver.HeadBone != null)
            {
                headBaseRotation = resolver.HeadBone.localRotation;
            }

            if (resolver.LeftEyeBone != null)
            {
                leftEyeBaseRotation = resolver.LeftEyeBone.localRotation;
            }

            if (resolver.RightEyeBone != null)
            {
                rightEyeBaseRotation = resolver.RightEyeBone.localRotation;
            }
        }

        public void ApplyAnimationFrame(NativeAvatarAnimationFrame nextFrame)
        {
            frame = nextFrame ?? new NativeAvatarAnimationFrame();
            if (frame.expression == null)
            {
                frame.expression = new NativeAvatarExpression();
            }
        }

        private void LateUpdate()
        {
            if (rigResolver?.AvatarRoot == null)
            {
                return;
            }

            if (!enableLookAt || rigResolver.LookAtTarget == null)
            {
                SnapBaseLook();
                return;
            }

            var headConeWeight = ResolveFrontConeWeight(headLookMinDot, headLookMaxDot);
            var eyeConeWeight = ResolveFrontConeWeight(eyeLookMinDot, eyeLookMaxDot);

            if (headConeWeight <= 0.001f && eyeConeWeight <= 0.001f)
            {
                RestoreBaseLook();
                return;
            }

            rigResolver.LookAtTarget.position = ResolveTargetPosition();

            var phaseWeight = ResolvePhaseWeight();
            var eyeContactWeight = Mathf.Lerp(0.55f, 1f, Mathf.Clamp01(frame.expression.eyeContact));

            ApplyLook(rigResolver.NeckBone, neckBaseRotation, neckWeight * headConeWeight * phaseWeight, 4f, 3f);
            ApplyLook(rigResolver.HeadBone, headBaseRotation, headWeight * headConeWeight * phaseWeight, 8f, 6f);
            ApplyLook(rigResolver.LeftEyeBone, leftEyeBaseRotation, eyeWeight * eyeConeWeight * eyeContactWeight, 6f, 5f);
            ApplyLook(rigResolver.RightEyeBone, rightEyeBaseRotation, eyeWeight * eyeConeWeight * eyeContactWeight, 6f, 5f);
        }

        private void RestoreBaseLook()
        {
            RestoreBone(rigResolver.NeckBone, neckBaseRotation);
            RestoreBone(rigResolver.HeadBone, headBaseRotation);
            RestoreBone(rigResolver.LeftEyeBone, leftEyeBaseRotation);
            RestoreBone(rigResolver.RightEyeBone, rightEyeBaseRotation);
        }

        private void SnapBaseLook()
        {
            SnapBone(rigResolver.NeckBone, neckBaseRotation);
            SnapBone(rigResolver.HeadBone, headBaseRotation);
            SnapBone(rigResolver.LeftEyeBone, leftEyeBaseRotation);
            SnapBone(rigResolver.RightEyeBone, rightEyeBaseRotation);
        }

        private void RestoreBone(Transform bone, Quaternion referenceRotation)
        {
            if (bone == null)
            {
                return;
            }

            bone.localRotation = Quaternion.Slerp(
                bone.localRotation,
                referenceRotation,
                Time.deltaTime * smoothing
            );
        }

        private static void SnapBone(Transform bone, Quaternion referenceRotation)
        {
            if (bone == null)
            {
                return;
            }

            bone.localRotation = referenceRotation;
        }

        private float ResolvePhaseWeight()
        {
            switch (frame.phase)
            {
                case "thinking":
                    return 0.42f;
                case "speaking":
                    return 0.56f;
                case "error":
                    return 0.18f;
                default:
                    return 0.46f;
            }
        }

        private Vector3 ResolveTargetPosition()
        {
            var faceTarget = rigResolver.FaceFocusTarget?.position ?? (rigResolver.AvatarRoot.position + Vector3.up);
            var baseTarget = faceTarget + (rigResolver.AvatarRoot.forward * 0.92f) + (Vector3.up * 0.02f);
            var frontConeWeight = ResolveFrontConeWeight(headLookMinDot, headLookMaxDot);

            if (cameraRig?.PresentationCamera != null && frontConeWeight > 0.001f)
            {
                var cameraTransform = cameraRig.PresentationCamera.transform;
                var toCamera = cameraTransform.position - faceTarget;
                var horizontalDirection = Vector3.ProjectOnPlane(toCamera, Vector3.up);
                if (horizontalDirection.sqrMagnitude > 0.0001f)
                {
                    horizontalDirection.Normalize();
                    baseTarget += horizontalDirection * Mathf.Lerp(0.02f, 0.08f, frontConeWeight);
                }

                var verticalOffset = Mathf.Clamp((cameraTransform.position.y - faceTarget.y) * 0.08f, -0.03f, 0.05f);
                baseTarget += Vector3.up * verticalOffset;
            }

            if (frame.phase == "thinking")
            {
                return baseTarget + (rigResolver.AvatarRoot.right * 0.03f) + (Vector3.up * 0.03f);
            }

            var eyeContact = Mathf.Clamp01(frame.expression.eyeContact);
            return Vector3.Lerp(
                baseTarget + (rigResolver.AvatarRoot.right * 0.02f),
                baseTarget,
                eyeContact
            );
        }

        private float ResolveFrontConeWeight(float minimumDot, float maximumDot)
        {
            if (cameraRig?.PresentationCamera == null || rigResolver?.AvatarRoot == null)
            {
                return 0f;
            }

            var faceTarget = rigResolver.FaceFocusTarget?.position ?? (rigResolver.AvatarRoot.position + Vector3.up);
            var toCamera = cameraRig.PresentationCamera.transform.position - faceTarget;
            if (toCamera.sqrMagnitude <= 0.0001f)
            {
                return 0f;
            }

            var normalizedDot = Vector3.Dot(rigResolver.AvatarRoot.forward, toCamera.normalized);
            var t = Mathf.InverseLerp(minimumDot, maximumDot, normalizedDot);
            return Mathf.SmoothStep(0f, 1f, t);
        }

        private void ApplyLook(Transform bone, Quaternion referenceRotation, float weight, float maxYaw, float maxPitch)
        {
            if (bone == null || bone.parent == null || weight <= 0.001f)
            {
                return;
            }

            var localDirection = bone.parent.InverseTransformDirection(
                rigResolver.LookAtTarget.position - bone.position
            ).normalized;

            if (localDirection.z <= 0.35f)
            {
                RestoreBone(bone, referenceRotation);
                return;
            }

            var yaw = Mathf.Clamp(
                Mathf.Atan2(localDirection.x, Mathf.Max(localDirection.z, 0.001f)) * Mathf.Rad2Deg,
                -maxYaw,
                maxYaw
            );
            var pitch = Mathf.Clamp(
                -Mathf.Asin(Mathf.Clamp(localDirection.y, -1f, 1f)) * Mathf.Rad2Deg,
                -maxPitch,
                maxPitch
            );

            var targetRotation = referenceRotation * Quaternion.Euler(pitch * weight, yaw * weight, 0f);
            bone.localRotation = Quaternion.Slerp(
                bone.localRotation,
                targetRotation,
                Time.deltaTime * smoothing
            );
        }

        private void ApplyRuntimeDefaults()
        {
            enableLookAt = true;
            neckWeight = 0.05f;
            headWeight = 0.12f;
            eyeWeight = 0.22f;
            smoothing = 7.5f;
            headLookMinDot = 0.58f;
            headLookMaxDot = 0.94f;
            eyeLookMinDot = 0.7f;
            eyeLookMaxDot = 0.95f;
        }
    }
}
