using System;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class LiveSpeechPoseController : MonoBehaviour
    {
        private const float OpenAttackSpeed = 10f;
        private const float CloseReleaseSpeed = 14f;

        [SerializeField] private FaceBlendShapeDriver faceDriver;
        [SerializeField] private FaceSpeechProfile speechProfile;
        [SerializeField] private LiveCallLipSyncController liveCallLipSyncController;
        [SerializeField] private MainCharacterSpeechController mainCharacterSpeechController;

        private readonly float[] speechPose = new float[FaceBlendShapeChannels.Count];
        private readonly float[] smoothedSpeechPose = new float[FaceBlendShapeChannels.Count];

        private NativeAvatarAnimationFrame currentFrame = new NativeAvatarAnimationFrame();
        private float fallbackOpen;
        private float fallbackRound;
        private float fallbackSpread;
        private bool speechPoseApplied;

        public float CurrentSpeechEnergy { get; private set; }

        public void Configure(
            FaceBlendShapeDriver configuredFaceDriver,
            FaceSpeechProfile configuredSpeechProfile = null,
            LiveCallLipSyncController configuredLiveCallLipSyncController = null,
            MainCharacterSpeechController configuredMainCharacterSpeechController = null)
        {
            faceDriver = configuredFaceDriver;
            speechProfile = configuredSpeechProfile != null ? configuredSpeechProfile : FaceSpeechProfile.CreateDefault();
            liveCallLipSyncController = configuredLiveCallLipSyncController;
            mainCharacterSpeechController = configuredMainCharacterSpeechController;
        }

        public void ApplyAnimationFrame(NativeAvatarAnimationFrame frame)
        {
            currentFrame = frame ?? new NativeAvatarAnimationFrame();
            if (currentFrame.expression == null)
            {
                currentFrame.expression = new NativeAvatarExpression();
            }
        }

        private void Awake()
        {
            if (faceDriver == null)
            {
                faceDriver = GetComponent<FaceBlendShapeDriver>();
            }

            if (speechProfile == null)
            {
                speechProfile = FaceSpeechProfile.CreateDefault();
            }
        }

        private void LateUpdate()
        {
            if (faceDriver == null)
            {
                return;
            }

            var externalSpeechEnergy = ResolveExternalSpeechEnergy();
            if (externalSpeechEnergy > 0.001f)
            {
                CurrentSpeechEnergy = externalSpeechEnergy;
                ClearSpeechPose();
                return;
            }

            var speaking = NativeAvatarPhases.IsSpeaking(currentFrame.phase) || Mathf.Clamp01(currentFrame.speakingAmplitude) > 0.03f;
            if (speaking)
            {
                ApplyFallbackSpeechPose();
                return;
            }

            ClearSpeechPose();
        }

        private void ApplyFallbackSpeechPose()
        {
            var dt = Mathf.Max(Time.unscaledDeltaTime, 0.0001f);
            var time = Time.unscaledTime;
            var amplitude = Mathf.Clamp01(currentFrame.speakingAmplitude);
            var expression = currentFrame.expression ?? new NativeAvatarExpression();
            var emphasis = Mathf.Clamp01(currentFrame.emphasis);

            var openRange = speechProfile != null ? speechProfile.fallbackOpenRange : new Vector2(0.16f, 0.32f);
            var roundRange = speechProfile != null ? speechProfile.fallbackRoundRange : new Vector2(0.04f, 0.13f);
            var spreadRange = speechProfile != null ? speechProfile.fallbackSpreadRange : new Vector2(0.06f, 0.18f);

            var openPulse = 0.45f + (0.55f * Mathf.PerlinNoise(time * 5.3f, 0.17f));
            var roundPulse = 0.42f + (0.58f * Mathf.PerlinNoise(0.23f, time * 3.4f));
            var spreadPulse = 0.48f + (0.52f * Mathf.PerlinNoise(0.61f, time * 4.1f));

            var targetOpen = Mathf.Lerp(openRange.x, openRange.y, Mathf.Clamp01((amplitude * 0.85f) + (openPulse * 0.35f)));
            var targetRound = Mathf.Lerp(roundRange.x, roundRange.y, Mathf.Clamp01((expression.mouthFunnel * 0.45f) + (expression.mouthPucker * 0.55f) + (roundPulse * 0.28f) + (amplitude * 0.18f)));
            var targetSpread = Mathf.Lerp(spreadRange.x, spreadRange.y, Mathf.Clamp01((expression.smile * 0.30f) + (spreadPulse * 0.34f) + (amplitude * 0.24f) + (emphasis * 0.12f)));

            fallbackOpen = Mathf.Lerp(fallbackOpen, targetOpen, 1f - Mathf.Exp(-OpenAttackSpeed * dt));
            fallbackRound = Mathf.Lerp(fallbackRound, targetRound, 1f - Mathf.Exp(-OpenAttackSpeed * dt));
            fallbackSpread = Mathf.Lerp(fallbackSpread, targetSpread, 1f - Mathf.Exp(-OpenAttackSpeed * dt));

            Array.Clear(speechPose, 0, speechPose.Length);

            var openNormalized = Mathf.InverseLerp(openRange.x, openRange.y, fallbackOpen);
            var closureBias = Mathf.Lerp(GetMouthCloseFloor() + 0.08f, GetMouthCloseFloor(), openNormalized);
            var jawOpen = Mathf.Clamp01(Mathf.Lerp(expression.jawOpen * 0.6f, fallbackOpen, 0.78f));
            var lowerDown = Mathf.Clamp01(jawOpen * 0.38f);
            var upperUp = Mathf.Clamp01(jawOpen * 0.14f + expression.smile * 0.04f);

            Blend(FaceBlendShapeChannel.JawOpen, jawOpen);
            Blend(FaceBlendShapeChannel.MouthClose, closureBias);
            Blend(FaceBlendShapeChannel.MouthRollUpper, Mathf.Lerp(GetMouthRollUpperFloor(), 0.16f, 1f - openNormalized));
            Blend(FaceBlendShapeChannel.MouthRollLower, Mathf.Lerp(GetMouthRollLowerFloor(), 0.14f, 1f - openNormalized));
            Blend(FaceBlendShapeChannel.MouthLowerDownLeft, lowerDown);
            Blend(FaceBlendShapeChannel.MouthLowerDownRight, lowerDown);
            Blend(FaceBlendShapeChannel.MouthUpperUpLeft, upperUp);
            Blend(FaceBlendShapeChannel.MouthUpperUpRight, upperUp);
            Blend(FaceBlendShapeChannel.MouthPucker, fallbackRound);
            Blend(FaceBlendShapeChannel.MouthFunnel, fallbackRound * 0.78f);
            Blend(FaceBlendShapeChannel.MouthStretchLeft, fallbackSpread);
            Blend(FaceBlendShapeChannel.MouthStretchRight, fallbackSpread);
            Blend(FaceBlendShapeChannel.MouthSmileLeft, Mathf.Clamp01((expression.smile * 0.10f) + (fallbackSpread * 0.18f)));
            Blend(FaceBlendShapeChannel.MouthSmileRight, Mathf.Clamp01((expression.smile * 0.10f) + (fallbackSpread * 0.18f)));
            Blend(FaceBlendShapeChannel.CheekSquintLeft, fallbackSpread * 0.06f);
            Blend(FaceBlendShapeChannel.CheekSquintRight, fallbackSpread * 0.06f);

            ClampSpeechPose();
            ApplyClosureFloors();
            SmoothSpeechPose(dt);

            CurrentSpeechEnergy = EstimateSpeechEnergy(amplitude, jawOpen, fallbackSpread, emphasis);
            faceDriver.SetSpeechShapePose(smoothedSpeechPose, CurrentSpeechEnergy);
            speechPoseApplied = true;
        }

        private void ClearSpeechPose()
        {
            fallbackOpen = Mathf.Lerp(fallbackOpen, 0f, 1f - Mathf.Exp(-CloseReleaseSpeed * Time.unscaledDeltaTime));
            fallbackRound = Mathf.Lerp(fallbackRound, 0f, 1f - Mathf.Exp(-CloseReleaseSpeed * Time.unscaledDeltaTime));
            fallbackSpread = Mathf.Lerp(fallbackSpread, 0f, 1f - Mathf.Exp(-CloseReleaseSpeed * Time.unscaledDeltaTime));
            CurrentSpeechEnergy = Mathf.MoveTowards(CurrentSpeechEnergy, 0f, Time.unscaledDeltaTime * 8f);

            if (!speechPoseApplied)
            {
                return;
            }

            Array.Clear(speechPose, 0, speechPose.Length);
            Array.Clear(smoothedSpeechPose, 0, smoothedSpeechPose.Length);
            faceDriver.ClearSpeechPose();
            speechPoseApplied = false;
        }

        private float ResolveExternalSpeechEnergy()
        {
            if (liveCallLipSyncController != null && liveCallLipSyncController.IsDrivingSpeech)
            {
                return Mathf.Clamp01(liveCallLipSyncController.CurrentSpeechEnergy);
            }

            if (mainCharacterSpeechController != null && mainCharacterSpeechController.IsPlaying)
            {
                return Mathf.Clamp01(mainCharacterSpeechController.CurrentSpeechEnergy);
            }

            return 0f;
        }

        private void Blend(FaceBlendShapeChannel channel, float value)
        {
            speechPose[(int)channel] = Mathf.Clamp01(Mathf.Max(speechPose[(int)channel], value));
        }

        private void ClampSpeechPose()
        {
            ClampPair(FaceBlendShapeChannel.MouthLowerDownLeft, FaceBlendShapeChannel.MouthLowerDownRight, GetMouthLowerDownMax());
            ClampPair(FaceBlendShapeChannel.MouthUpperUpLeft, FaceBlendShapeChannel.MouthUpperUpRight, GetMouthUpperUpMax());

            speechPose[(int)FaceBlendShapeChannel.JawOpen] = Mathf.Min(speechPose[(int)FaceBlendShapeChannel.JawOpen], GetJawOpenMax());
            speechPose[(int)FaceBlendShapeChannel.MouthFunnel] = Mathf.Min(speechPose[(int)FaceBlendShapeChannel.MouthFunnel], GetMouthFunnelMax());
            speechPose[(int)FaceBlendShapeChannel.MouthPucker] = Mathf.Min(speechPose[(int)FaceBlendShapeChannel.MouthPucker], GetMouthPuckerMax());
        }

        private void ClampPair(FaceBlendShapeChannel left, FaceBlendShapeChannel right, float maxValue)
        {
            speechPose[(int)left] = Mathf.Min(speechPose[(int)left], maxValue);
            speechPose[(int)right] = Mathf.Min(speechPose[(int)right], maxValue);
        }

        private void ApplyClosureFloors()
        {
            speechPose[(int)FaceBlendShapeChannel.MouthClose] =
                Mathf.Max(speechPose[(int)FaceBlendShapeChannel.MouthClose], GetMouthCloseFloor());
            speechPose[(int)FaceBlendShapeChannel.MouthRollUpper] =
                Mathf.Max(speechPose[(int)FaceBlendShapeChannel.MouthRollUpper], GetMouthRollUpperFloor());
            speechPose[(int)FaceBlendShapeChannel.MouthRollLower] =
                Mathf.Max(speechPose[(int)FaceBlendShapeChannel.MouthRollLower], GetMouthRollLowerFloor());
            speechPose[(int)FaceBlendShapeChannel.MouthPressLeft] =
                Mathf.Max(speechPose[(int)FaceBlendShapeChannel.MouthPressLeft], GetMouthPressFloor());
            speechPose[(int)FaceBlendShapeChannel.MouthPressRight] =
                Mathf.Max(speechPose[(int)FaceBlendShapeChannel.MouthPressRight], GetMouthPressFloor());
        }

        private void SmoothSpeechPose(float deltaTime)
        {
            var blend = 1f - Mathf.Exp(-Mathf.Max(deltaTime, 0.0001f) * 18f);
            for (var index = 0; index < speechPose.Length; index++)
            {
                smoothedSpeechPose[index] = Mathf.Lerp(smoothedSpeechPose[index], speechPose[index], blend);
            }
        }

        private float EstimateSpeechEnergy(float amplitude, float jawOpen, float spread, float emphasis)
        {
            return Mathf.Clamp01((amplitude * 0.68f) + (jawOpen * 0.22f) + (spread * 0.08f) + (emphasis * 0.12f));
        }

        private float GetJawOpenMax() => speechProfile != null ? speechProfile.jawOpenMax : 0.44f;
        private float GetMouthLowerDownMax() => speechProfile != null ? speechProfile.mouthLowerDownMax : 0.18f;
        private float GetMouthUpperUpMax() => speechProfile != null ? speechProfile.mouthUpperUpMax : 0.12f;
        private float GetMouthFunnelMax() => speechProfile != null ? speechProfile.mouthFunnelMax : 0.24f;
        private float GetMouthPuckerMax() => speechProfile != null ? speechProfile.mouthPuckerMax : 0.28f;
        private float GetMouthCloseFloor() => speechProfile != null ? speechProfile.mouthCloseFloor : 0.06f;
        private float GetMouthRollUpperFloor() => speechProfile != null ? speechProfile.mouthRollUpperFloor : 0.025f;
        private float GetMouthRollLowerFloor() => speechProfile != null ? speechProfile.mouthRollLowerFloor : 0.02f;
        private float GetMouthPressFloor() => speechProfile != null ? speechProfile.mouthPressFloor : 0.015f;
    }
}
