using System;
using System.Reflection;
using UnityEngine;
using UnityEngine.Rendering;

namespace Codex.BeachGirlSpike
{
    public sealed class BeachGirlPerformanceController : MonoBehaviour
    {
        [SerializeField] private float interactionBoostSeconds = 1.4f;

        private string currentMode = "background";
        private float speakingAmplitude;
        private float lastInteractionTime = -100f;
        private Camera targetCamera;
        private Component cameraData;
        private PropertyInfo renderPostProcessingProperty;

        public void Configure(Camera camera)
        {
            targetCamera = camera;
            if (camera != null)
            {
                var cameraDataType = Type.GetType(
                    "UnityEngine.Rendering.Universal.UniversalAdditionalCameraData, Unity.RenderPipelines.Universal.Runtime"
                );
                if (cameraDataType != null)
                {
                    cameraData = camera.GetComponent(cameraDataType);
                    renderPostProcessingProperty = cameraDataType.GetProperty("renderPostProcessing");
                }
            }
            ApplyBudget();
        }

        public void ApplyAnimationFrame(NativeAvatarAnimationFrame frame)
        {
            if (frame == null)
            {
                return;
            }

            currentMode = string.IsNullOrWhiteSpace(frame.mode) ? "background" : frame.mode;
            speakingAmplitude = Mathf.Clamp01(frame.speakingAmplitude);
        }

        public void NotifyInteraction()
        {
            lastInteractionTime = Time.unscaledTime;
        }

        private void Update()
        {
            ApplyBudget();
        }

        private void ApplyBudget()
        {
            var boosted = speakingAmplitude > 0.05f || (Time.unscaledTime - lastInteractionTime) < interactionBoostSeconds;
            var immersive = string.Equals(currentMode, "immersive", System.StringComparison.OrdinalIgnoreCase);

            var desiredTargetFrameRate = immersive || boosted ? 60 : 30;
            var desiredRenderInterval = immersive || boosted ? 1 : 2;

            if (Application.targetFrameRate != desiredTargetFrameRate)
            {
                Application.targetFrameRate = desiredTargetFrameRate;
            }

            if (OnDemandRendering.renderFrameInterval != desiredRenderInterval)
            {
                OnDemandRendering.renderFrameInterval = desiredRenderInterval;
            }

            if (cameraData != null)
            {
                var desiredPostProcessing = immersive || boosted;
                var currentValue = renderPostProcessingProperty?.GetValue(cameraData);
                if (!(currentValue is bool boolValue) || boolValue != desiredPostProcessing)
                {
                    renderPostProcessingProperty?.SetValue(cameraData, desiredPostProcessing);
                }
            }
        }
    }
}
