using System;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class BeachGirlCameraRig : MonoBehaviour
    {
        [SerializeField] private float rotationSmoothing = 8f;
        [SerializeField] private float distanceSmoothing = 8f;
        [SerializeField] private float panSmoothing = 6f;
        [SerializeField] private float minimumPitch = -18f;
        [SerializeField] private float maximumPitch = 22f;
        [SerializeField] private float minimumYawOffset = -180f;
        [SerializeField] private float maximumYawOffset = 180f;
        [SerializeField] private float touchRotationSensitivity = 0.16f;
        [SerializeField] private float pinchZoomSensitivity = 0.01f;
        [SerializeField] private float beautyLightIntensity = 0.56f;
        [SerializeField] private float beautyLightRange = 9.5f;
        [SerializeField] private Vector3 beautyLightLocalOffset = new(0.10f, 0.26f, 0.34f);

        private BeachGirlRigResolver rigResolver;
        private BeachGirlPerformanceController performanceController;

        private Transform rigRoot;
        private Transform pivotTransform;
        private Transform cameraTransform;
        private Camera presentationCamera;
        private Component cameraData;
        private Light beautyLight;
        private CharacterCameraFocusTarget focusTarget;

        private string currentPreset = "waistUp";
        private float baseYaw;
        private float targetYaw;
        private float currentYaw;
        private float targetPitch;
        private float currentPitch;
        private float targetDistance = 6f;
        private float currentDistance = 6f;
        private Vector3 targetPanOffset = Vector3.zero;
        private Vector3 currentPanOffset = Vector3.zero;
        private bool hasManualCameraOverride;

        public Camera PresentationCamera => presentationCamera;

        public void Configure(BeachGirlRigResolver resolver, BeachGirlPerformanceController performanceController)
        {
            rigResolver = resolver;
            this.performanceController = performanceController;
            rotationSmoothing = Mathf.Max(rotationSmoothing, 12f);
            distanceSmoothing = Mathf.Max(distanceSmoothing, 12f);
            EnsureRigObjects();
            EnsureFocusTarget();
            ResetToDefault(true);
        }

        public void ApplyAnimationFrame(NativeAvatarAnimationFrame frame)
        {
            if (frame == null)
            {
                return;
            }

            SetCameraPreset(frame.cameraPreset, false);
        }

        public void ApplyInteraction(NativeCameraInteraction interaction)
        {
            if (interaction == null)
            {
                return;
            }

            EnsureRigObjects();
            performanceController?.NotifyInteraction();

            if (interaction.resetToDefault)
            {
                hasManualCameraOverride = false;
                ResetToDefault(false);
                return;
            }

            hasManualCameraOverride = true;
            targetYaw += interaction.yawDeltaDegrees;
            targetPitch += interaction.pitchDeltaDegrees;

            if (interaction.zoomScale > 0.001f)
            {
                targetDistance /= interaction.zoomScale;
            }

            ClampTargets();
        }

        public void ResetToDefault(bool snap)
        {
            if (rigResolver?.AvatarRoot == null)
            {
                return;
            }

            EnsureRigObjects();

            baseYaw = rigResolver.AvatarRoot.eulerAngles.y + DefaultYawForPreset(currentPreset);
            targetYaw = baseYaw;
            targetPitch = DefaultPitchForPreset(currentPreset);
            targetDistance = DefaultDistanceForPreset(currentPreset);
            targetPanOffset = Vector3.zero;
            ClampTargets();

            Debug.Log(
                $"LolaCameraRig.ResetToDefault preset={currentPreset} " +
                $"baseDistance={ResolveBaseDistance():0.00} targetDistance={targetDistance:0.00} " +
                $"boundsSize={rigResolver.AvatarBounds.size} boundsMin={rigResolver.AvatarBounds.min} boundsMax={rigResolver.AvatarBounds.max}"
            );

            if (snap)
            {
                currentYaw = targetYaw;
                currentPitch = targetPitch;
                currentDistance = targetDistance;
                currentPanOffset = targetPanOffset;
                ApplyCameraTransform(true);
            }
        }

        private void LateUpdate()
        {
            HandleDirectInput();
            ApplyCameraTransform(false);
        }

        private void ApplyCameraTransform(bool snap)
        {
            if (rigResolver?.AvatarRoot == null)
            {
                return;
            }

            EnsureRigObjects();

            var deltaTime = Mathf.Max(Time.unscaledDeltaTime, 0.0001f);
            var rotationLerp = snap ? 1f : 1f - Mathf.Exp(-rotationSmoothing * deltaTime);
            var distanceLerp = snap ? 1f : 1f - Mathf.Exp(-distanceSmoothing * deltaTime);
            var panLerp = snap ? 1f : 1f - Mathf.Exp(-panSmoothing * deltaTime);

            currentYaw = Mathf.LerpAngle(currentYaw, targetYaw, rotationLerp);
            currentPitch = Mathf.Lerp(currentPitch, targetPitch, rotationLerp);
            currentDistance = Mathf.Lerp(currentDistance, targetDistance, distanceLerp);
            currentPanOffset = Vector3.Lerp(currentPanOffset, targetPanOffset, panLerp);

            var focusPoint = ResolveFocusPoint() + currentPanOffset;
            var rotation = Quaternion.Euler(currentPitch, currentYaw, 0f);
            var shoulderBias = rotation * new Vector3(ShoulderOffsetForPreset(currentPreset), VerticalOffsetForPreset(currentPreset), 0f);
            var cameraPosition = focusPoint - (rotation * Vector3.forward * currentDistance) + shoulderBias;

            rigRoot.position = focusPoint;
            rigRoot.rotation = Quaternion.identity;
            presentationCamera.transform.position = cameraPosition;
            presentationCamera.transform.rotation = Quaternion.LookRotation(focusPoint - cameraPosition, Vector3.up);
            UpdateBeautyLight();
        }

        private void HandleDirectInput()
        {
            if (presentationCamera == null)
            {
                return;
            }

            var touched = false;

            if (Input.touchCount == 1)
            {
                var touch = Input.GetTouch(0);
                if (touch.phase == TouchPhase.Moved)
                {
                    targetYaw += touch.deltaPosition.x * touchRotationSensitivity;
                    targetPitch -= touch.deltaPosition.y * touchRotationSensitivity;
                    touched = true;
                }
            }
            else if (Input.touchCount >= 2)
            {
                var firstTouch = Input.GetTouch(0);
                var secondTouch = Input.GetTouch(1);

                var previousFirstPosition = firstTouch.position - firstTouch.deltaPosition;
                var previousSecondPosition = secondTouch.position - secondTouch.deltaPosition;

                var previousMagnitude = (previousFirstPosition - previousSecondPosition).magnitude;
                var currentMagnitude = (firstTouch.position - secondTouch.position).magnitude;
                var zoomDelta = (currentMagnitude - previousMagnitude) * pinchZoomSensitivity;

                if (!Mathf.Approximately(zoomDelta, 0f))
                {
                    targetDistance -= zoomDelta;
                    touched = true;
                }
            }

#if UNITY_EDITOR || UNITY_STANDALONE || UNITY_WEBGL
            if (Input.GetMouseButton(0))
            {
                targetYaw += Input.GetAxis("Mouse X") * 4f;
                targetPitch -= Input.GetAxis("Mouse Y") * 4f;
                touched = true;
            }

            var scrollDelta = Input.mouseScrollDelta.y;
            if (!Mathf.Approximately(scrollDelta, 0f))
            {
                targetDistance -= scrollDelta * 0.28f;
                touched = true;
            }
#endif

            if (!touched)
            {
                return;
            }

            hasManualCameraOverride = true;
            performanceController?.NotifyInteraction();
            ClampTargets();
        }

        private Vector3 ResolveFocusPoint()
        {
            if (rigResolver?.AvatarRoot == null)
            {
                return Vector3.zero;
            }

            var face = rigResolver.FaceFocusTarget != null
                ? rigResolver.FaceFocusTarget.position
                : rigResolver.AvatarRoot.position + Vector3.up;
            var chest = rigResolver.ChestFocusTarget != null
                ? rigResolver.ChestFocusTarget.position
                : rigResolver.AvatarRoot.position + Vector3.up * 0.75f;
            var trackedFocus = focusTarget != null
                ? focusTarget.transform.position
                : Vector3.Lerp(chest, face, 0.54f);

            switch (currentPreset)
            {
                case "closeUp":
                    return Vector3.Lerp(chest, trackedFocus, 0.94f);
                case "waistUp":
                    return Vector3.Lerp(chest, trackedFocus, 0.82f);
                default:
                    var lowerBodyFocus = new Vector3(
                        rigResolver.AvatarBounds.center.x,
                        Mathf.Lerp(rigResolver.AvatarBounds.min.y, rigResolver.AvatarBounds.max.y, 0.48f),
                        rigResolver.AvatarBounds.center.z
                    );
                    return Vector3.Lerp(lowerBodyFocus, trackedFocus, 0.48f);
            }
        }

        private void SetCameraPreset(string preset, bool snap)
        {
            if (string.IsNullOrWhiteSpace(preset))
            {
                preset = "fullBody";
            }

            if (!snap && hasManualCameraOverride)
            {
                return;
            }

            if (preset == currentPreset)
            {
                return;
            }

            currentPreset = preset;
            targetDistance = Mathf.Clamp(
                targetDistance,
                MinimumDistanceForPreset(currentPreset),
                MaximumDistanceForPreset(currentPreset)
            );
            ResetToDefault(snap);
        }

        private void EnsureRigObjects()
        {
            if (rigRoot == null)
            {
                var existingRig = GameObject.Find(BeachGirlSpikeDefaults.CameraRigObjectName);
                rigRoot = existingRig != null ? existingRig.transform : new GameObject(BeachGirlSpikeDefaults.CameraRigObjectName).transform;
            }

            if (pivotTransform == null)
            {
                var pivot = rigRoot.Find("Pivot");
                if (pivot == null)
                {
                    pivot = new GameObject("Pivot").transform;
                    pivot.SetParent(rigRoot, false);
                }
                pivotTransform = pivot;
            }

            if (cameraTransform == null)
            {
                var cameraNode = pivotTransform.Find("PresentationCamera");
                if (cameraNode == null)
                {
                    cameraNode = new GameObject("PresentationCamera").transform;
                    cameraNode.SetParent(pivotTransform, false);
                }
                cameraTransform = cameraNode;
            }

            if (presentationCamera == null)
            {
                presentationCamera = cameraTransform.GetComponent<Camera>();
                if (presentationCamera == null)
                {
                    presentationCamera = cameraTransform.gameObject.AddComponent<Camera>();
                }
            }

            if (cameraTransform.GetComponent<AudioListener>() == null)
            {
                cameraTransform.gameObject.AddComponent<AudioListener>();
            }

            if (cameraData == null)
            {
                var cameraDataType = Type.GetType(
                    "UnityEngine.Rendering.Universal.UniversalAdditionalCameraData, Unity.RenderPipelines.Universal.Runtime"
                );
                if (cameraDataType != null)
                {
                    cameraData = cameraTransform.GetComponent(cameraDataType);
                    if (cameraData == null)
                    {
                        cameraData = cameraTransform.gameObject.AddComponent(cameraDataType);
                    }
                }
            }

            presentationCamera.enabled = true;
            presentationCamera.depth = 100f;
            presentationCamera.clearFlags = CameraClearFlags.SolidColor;
            presentationCamera.backgroundColor = new Color(0.985f, 0.975f, 0.98f, 1f);
            presentationCamera.nearClipPlane = 0.03f;
            presentationCamera.farClipPlane = 600f;
            presentationCamera.fieldOfView = 27f;

            if (beautyLight == null)
            {
                var lightTransform = cameraTransform.Find("BeautyFill");
                if (lightTransform == null)
                {
                    lightTransform = new GameObject("BeautyFill").transform;
                    lightTransform.SetParent(cameraTransform, false);
                }

                beautyLight = lightTransform.GetComponent<Light>();
                if (beautyLight == null)
                {
                    beautyLight = lightTransform.gameObject.AddComponent<Light>();
                }
            }

            beautyLight.type = LightType.Point;
            beautyLight.range = beautyLightRange;
            beautyLight.intensity = beautyLightIntensity;
            beautyLight.color = new Color(1f, 0.95f, 0.91f);
            beautyLight.shadows = LightShadows.None;
            beautyLight.renderMode = LightRenderMode.ForcePixel;
            beautyLight.transform.localPosition = beautyLightLocalOffset;
        }

        private void EnsureFocusTarget()
        {
            if (rigResolver?.AvatarRoot == null)
            {
                return;
            }

            if (focusTarget == null)
            {
                var targetTransform = rigResolver.AvatarRoot.Find("CameraFocusTarget");
                if (targetTransform == null)
                {
                    targetTransform = new GameObject("CameraFocusTarget").transform;
                    targetTransform.SetParent(rigResolver.AvatarRoot, false);
                }

                focusTarget = targetTransform.GetComponent<CharacterCameraFocusTarget>();
                if (focusTarget == null)
                {
                    focusTarget = targetTransform.gameObject.AddComponent<CharacterCameraFocusTarget>();
                }
            }

            var chestPosition = rigResolver.ChestFocusTarget != null
                ? rigResolver.ChestFocusTarget.position
                : rigResolver.AvatarRoot.position + Vector3.up * 0.82f;
            var headPosition = rigResolver.FaceFocusTarget != null
                ? rigResolver.FaceFocusTarget.position
                : rigResolver.AvatarRoot.position + Vector3.up * 1.46f;
            var initialPosition = Vector3.Lerp(chestPosition, headPosition, 0.42f);

            focusTarget.Configure(
                rigResolver.AvatarRoot,
                rigResolver.ChestAnchorBone != null ? rigResolver.ChestAnchorBone : rigResolver.ChestFocusTarget,
                rigResolver.HeadBone != null ? rigResolver.HeadBone : rigResolver.FaceFocusTarget,
                initialPosition
            );
        }

        private void UpdateBeautyLight()
        {
            if (beautyLight == null)
            {
                return;
            }

            beautyLight.range = beautyLightRange;
            beautyLight.intensity = beautyLightIntensity;
            beautyLight.transform.localPosition = beautyLightLocalOffset;
        }

        private void ClampTargets()
        {
            targetPitch = Mathf.Clamp(targetPitch, minimumPitch, maximumPitch);
            targetYaw = Mathf.Clamp(targetYaw, baseYaw + minimumYawOffset, baseYaw + maximumYawOffset);
            targetDistance = Mathf.Clamp(
                targetDistance,
                MinimumDistanceForPreset(currentPreset),
                MaximumDistanceForPreset(currentPreset)
            );
        }

        private float DefaultYawForPreset(string preset)
        {
            switch (preset)
            {
                case "closeUp":
                    return 156f;
                case "waistUp":
                    return 156f;
                default:
                    return 158f;
            }
        }

        private float DefaultPitchForPreset(string preset)
        {
            switch (preset)
            {
                case "closeUp":
                    return 8.4f;
                case "waistUp":
                    return 8f;
                default:
                    return 7.6f;
            }
        }

        private float DefaultDistanceForPreset(string preset)
        {
            var baseDistance = ResolveBaseDistance();
            switch (preset)
            {
                case "closeUp":
                    return baseDistance * 0.82f;
                case "waistUp":
                    return baseDistance * 1.0f;
                default:
                    return baseDistance * 1.16f;
            }
        }

        private float MinimumDistanceForPreset(string preset)
        {
            var baseDistance = ResolveBaseDistance();
            switch (preset)
            {
                case "closeUp":
                    return baseDistance * 0.72f;
                case "waistUp":
                    return baseDistance * 0.88f;
                default:
                    return baseDistance * 1.0f;
            }
        }

        private float MaximumDistanceForPreset(string preset)
        {
            var baseDistance = ResolveBaseDistance();
            switch (preset)
            {
                case "closeUp":
                    return baseDistance * 1.18f;
                case "waistUp":
                    return baseDistance * 1.35f;
                default:
                    return baseDistance * 1.55f;
            }
        }

        private float ShoulderOffsetForPreset(string preset)
        {
            switch (preset)
            {
                case "closeUp":
                    return 0.15f;
                case "waistUp":
                    return 0.12f;
                default:
                    return 0.10f;
            }
        }

        private float VerticalOffsetForPreset(string preset)
        {
            switch (preset)
            {
                case "closeUp":
                    return 0.10f;
                case "waistUp":
                    return 0.08f;
                default:
                    return 0.06f;
            }
        }

        private float ResolveBaseDistance()
        {
            if (rigResolver == null)
            {
                return 2.6f;
            }

            var bounds = rigResolver.AvatarBounds;
            if (bounds.size.sqrMagnitude <= 0.0001f)
            {
                return 2.6f;
            }

            return Mathf.Clamp(Mathf.Max(bounds.size.y * 1.02f, bounds.size.x * 1.6f), 1.8f, 2.45f);
        }
    }
}
