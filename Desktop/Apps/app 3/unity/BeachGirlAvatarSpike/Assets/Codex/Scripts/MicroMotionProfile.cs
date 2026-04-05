using UnityEngine;

namespace Codex.BeachGirlSpike
{
    [CreateAssetMenu(menuName = "Codex/Micro Motion Profile", fileName = "MicroMotionProfile")]
    public sealed class MicroMotionProfile : ScriptableObject
    {
        [Header("Blink")]
        public Vector2 blinkIntervalRange = new Vector2(2.6f, 4.8f);
        public float blinkDuration = 0.11f;
        public float doubleBlinkChance = 0.18f;
        public float doubleBlinkGap = 0.09f;

        [Header("Gaze")]
        public Vector2 microsaccadeIntervalRange = new Vector2(0.18f, 0.45f);
        public float lookHorizontalRange = 0.07f;
        public float lookVerticalRange = 0.05f;
        public float lookLeadDistance = 0.35f;
        public float gazeSmoothing = 12f;
        public float headTargetSmoothing = 5.5f;
        public float eyeTargetSmoothing = 11f;
        public float headOffsetScale = 0.55f;
        public float headHorizontalBias;
        public float headVerticalBias;
        public float headForwardClamp = 0.55f;
        public float headHorizontalClamp = 0.16f;
        public float headVerticalClampDown = 0.06f;
        public float headVerticalClampUp = 0.10f;
        public float eyeHorizontalBias;
        public float eyeVerticalBias;
        public float eyeForwardClamp = 0.45f;
        public float eyeHorizontalClamp = 0.30f;
        public float eyeVerticalClampDown = 0.10f;
        public float eyeVerticalClampUp = 0.16f;

        [Header("Hands")]
        public float listeningHandIKWeight;
        public float speakingHandIKWeight;
        public float thinkingHandIKWeight;
        public float handPoseBlendSpeed = 6f;
        public float handWeightBlendSpeed = 5f;
        public Vector2 listeningPoseIntervalRange = new Vector2(3.8f, 5.6f);
        public Vector2 speakingPoseIntervalRange = new Vector2(1.8f, 3.2f);
        public Vector2 thinkingPoseIntervalRange = new Vector2(2.1f, 3.4f);

        [Header("Breathing")]
        public float listeningBreathRate = 0.22f;
        public float speakingBreathRate = 0.31f;
        public float thinkingBreathRate = 0.18f;
        public float listeningChestPitch = 0.65f;
        public float speakingChestPitch = 1.05f;
        public float thinkingChestPitch = 0.82f;
        public float claviclePitch = 0.55f;
        public float clavicleRoll = 0.38f;
        public float breathSpeechEnergyScale = 0.42f;
        public float breathMotionSmoothing = 8f;
        public float speechChestPulse = 0.28f;
        public float speechChestPulseFrequency = 2.2f;

        public static MicroMotionProfile CreateDefault()
        {
            return CreateInstance<MicroMotionProfile>();
        }
    }
}
