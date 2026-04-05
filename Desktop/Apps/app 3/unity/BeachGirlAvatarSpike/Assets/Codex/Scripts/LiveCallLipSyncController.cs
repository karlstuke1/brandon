using System;
using System.Collections.Generic;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class LiveCallLipSyncController : MonoBehaviour
    {
        private const float AlignmentWindowMs = 110f;
        private const float SegmentOverlapMs = 18f;
        private const float FallbackCloseSpeed = 14f;
        private const float FallbackOpenSpeed = 10f;
        private const float DefaultLookAheadMs = 32f;

        private sealed class AlignmentSegment
        {
            public string token;
            public int startMs;
            public int durationMs;
            public int endMs;
        }

        [SerializeField] private FaceBlendShapeDriver faceDriver;
        [SerializeField] private FaceSpeechProfile speechProfile;
        [SerializeField] private BeachGirlConversationRigController motionController;

        private readonly float[] speechPose = new float[FaceBlendShapeChannels.Count];
        private readonly float[] smoothedSpeechPose = new float[FaceBlendShapeChannels.Count];
        private readonly List<AlignmentSegment> segments = new();

        private NativeAvatarState currentState;
        private NativeAudioAlignmentPacket currentPacket;
        private float fallbackOpen;
        private float fallbackRound;
        private float fallbackSpread;
        private bool speechPoseApplied;

        public bool IsDrivingSpeech { get; private set; }
        public float CurrentSpeechEnergy { get; private set; }

        public void Configure(
            FaceBlendShapeDriver configuredFaceDriver,
            FaceSpeechProfile configuredSpeechProfile,
            BeachGirlConversationRigController configuredMotionController)
        {
            faceDriver = configuredFaceDriver;
            speechProfile = configuredSpeechProfile;
            motionController = configuredMotionController;
        }

        public void ApplyConversationState(NativeAvatarState state)
        {
            currentState = state;
            if (state == null || !state.isCallActive || !NativeAvatarPhases.IsSpeaking(state.phase))
            {
                ClearSpeechPose();
            }
        }

        public void ApplyAudioAlignment(NativeAudioAlignmentPacket packet)
        {
            currentPacket = packet;
            RebuildSegments(packet);
        }

        private void Awake()
        {
            if (faceDriver == null)
            {
                faceDriver = GetComponent<FaceBlendShapeDriver>();
            }
        }

        private void LateUpdate()
        {
            if (faceDriver == null)
            {
                return;
            }

            if (currentState == null || !currentState.isCallActive)
            {
                CurrentSpeechEnergy = Mathf.MoveTowards(CurrentSpeechEnergy, 0f, Time.unscaledDeltaTime * 8f);
                ClearSpeechPose();
                motionController?.SetLiveCallOverride(false, ConversationMode.Listen, 0f, false);
                IsDrivingSpeech = false;
                return;
            }

            var phase = ResolveConversationMode(currentState.phase);
            if (NativeAvatarPhases.IsSpeaking(currentState.phase))
            {
                if (TryApplyAlignmentSpeechPose())
                {
                    motionController?.SetLiveCallOverride(true, ConversationMode.Talk, CurrentSpeechEnergy, true, currentState.emphasis);
                    IsDrivingSpeech = true;
                    return;
                }

                ApplyFallbackSpeechPose();
                motionController?.SetLiveCallOverride(true, ConversationMode.Talk, CurrentSpeechEnergy, true, currentState.emphasis);
                IsDrivingSpeech = true;
                return;
            }

            CurrentSpeechEnergy = Mathf.MoveTowards(CurrentSpeechEnergy, 0f, Time.unscaledDeltaTime * 8f);
            ClearSpeechPose();
            motionController?.SetLiveCallOverride(true, phase, 0f, false, currentState.emphasis);
            IsDrivingSpeech = false;
        }

        private ConversationMode ResolveConversationMode(string phase)
        {
            if (string.Equals(phase, NativeAvatarPhases.Thinking, StringComparison.OrdinalIgnoreCase))
            {
                return ConversationMode.Think;
            }

            if (string.Equals(phase, NativeAvatarPhases.Error, StringComparison.OrdinalIgnoreCase))
            {
                return ConversationMode.Error;
            }

            if (NativeAvatarPhases.IsSpeaking(phase))
            {
                return ConversationMode.Talk;
            }

            return ConversationMode.Listen;
        }

        private bool TryApplyAlignmentSpeechPose()
        {
            if (currentPacket == null || segments.Count == 0)
            {
                return false;
            }

            var elapsedMs = GetCurrentWallClockMs() - currentPacket.baseWallClockMs + GetLookAheadMs();
            if (elapsedMs < -80f)
            {
                return false;
            }

            Array.Clear(speechPose, 0, speechPose.Length);
            var totalWeight = 0f;
            var closureBias = false;
            var pressBias = false;

            foreach (var segment in segments)
            {
                var centerMs = segment.startMs + segment.durationMs * 0.5f;
                var halfWindow = Mathf.Max(segment.durationMs * 0.5f + SegmentOverlapMs, 26f);
                var influence = 1f - Mathf.Abs((float)elapsedMs - centerMs) / (halfWindow + AlignmentWindowMs);
                if (influence <= 0f)
                {
                    continue;
                }

                totalWeight += influence;
                ApplyToken(segment.token, influence);

                if (influence >= 0.24f && IsClosureToken(segment.token))
                {
                    closureBias = true;
                }

                if (influence >= 0.2f && IsPressToken(segment.token))
                {
                    pressBias = true;
                }
            }

            if (totalWeight <= 0.01f)
            {
                return false;
            }

            NormalizeSpeechPose();
            ClampSpeechPose();

            var targetEnergy = EstimateSpeechEnergy(speechPose);
            if (closureBias || targetEnergy < 0.34f)
            {
                ApplyClosureFloors(pressBias);
            }

            SmoothSpeechPose(Time.unscaledDeltaTime);
            CurrentSpeechEnergy = EstimateSpeechEnergy(smoothedSpeechPose);
            faceDriver.SetSpeechShapePose(smoothedSpeechPose, CurrentSpeechEnergy);
            speechPoseApplied = true;
            return true;
        }

        private void ApplyFallbackSpeechPose()
        {
            var dt = Mathf.Max(Time.unscaledDeltaTime, 0.0001f);
            var time = Time.unscaledTime;

            var openRange = speechProfile != null ? speechProfile.fallbackOpenRange : new Vector2(0.18f, 0.42f);
            var roundRange = speechProfile != null ? speechProfile.fallbackRoundRange : new Vector2(0.05f, 0.16f);
            var spreadRange = speechProfile != null ? speechProfile.fallbackSpreadRange : new Vector2(0.08f, 0.22f);

            var targetOpen = Mathf.Lerp(openRange.x, openRange.y, Mathf.PerlinNoise(time * 4.1f, 0.17f));
            var targetRound = Mathf.Lerp(roundRange.x, roundRange.y, Mathf.PerlinNoise(0.23f, time * 2.6f));
            var targetSpread = Mathf.Lerp(spreadRange.x, spreadRange.y, Mathf.PerlinNoise(0.61f, time * 3.1f));

            fallbackOpen = Mathf.Lerp(fallbackOpen, targetOpen, 1f - Mathf.Exp(-FallbackOpenSpeed * dt));
            fallbackRound = Mathf.Lerp(fallbackRound, targetRound, 1f - Mathf.Exp(-FallbackOpenSpeed * dt));
            fallbackSpread = Mathf.Lerp(fallbackSpread, targetSpread, 1f - Mathf.Exp(-FallbackOpenSpeed * dt));

            Array.Clear(speechPose, 0, speechPose.Length);
            var openNormalized = Mathf.InverseLerp(openRange.x, openRange.y, fallbackOpen);
            var closureBias = Mathf.Lerp(GetMouthCloseFloor(), GetMouthCloseFloor() + 0.14f, 1f - openNormalized);

            Blend(FaceBlendShapeChannel.JawOpen, fallbackOpen);
            Blend(FaceBlendShapeChannel.MouthClose, closureBias);
            Blend(FaceBlendShapeChannel.MouthRollUpper, Mathf.Lerp(GetMouthRollUpperFloor(), 0.16f, 1f - openNormalized));
            Blend(FaceBlendShapeChannel.MouthRollLower, Mathf.Lerp(GetMouthRollLowerFloor(), 0.14f, 1f - openNormalized));
            Blend(FaceBlendShapeChannel.MouthLowerDownLeft, fallbackOpen * 0.28f);
            Blend(FaceBlendShapeChannel.MouthLowerDownRight, fallbackOpen * 0.28f);
            Blend(FaceBlendShapeChannel.MouthUpperUpLeft, fallbackOpen * 0.12f);
            Blend(FaceBlendShapeChannel.MouthUpperUpRight, fallbackOpen * 0.12f);
            Blend(FaceBlendShapeChannel.MouthPucker, fallbackRound);
            Blend(FaceBlendShapeChannel.MouthFunnel, fallbackRound * 0.78f);
            Blend(FaceBlendShapeChannel.MouthStretchLeft, fallbackSpread);
            Blend(FaceBlendShapeChannel.MouthStretchRight, fallbackSpread);
            Blend(FaceBlendShapeChannel.CheekSquintLeft, fallbackSpread * 0.05f);
            Blend(FaceBlendShapeChannel.CheekSquintRight, fallbackSpread * 0.05f);

            ClampSpeechPose();
            ApplyClosureFloors(false);
            SmoothSpeechPose(dt);

            CurrentSpeechEnergy = EstimateSpeechEnergy(smoothedSpeechPose);
            faceDriver.SetSpeechShapePose(smoothedSpeechPose, CurrentSpeechEnergy);
            speechPoseApplied = true;
        }

        private void ClearSpeechPose()
        {
            fallbackOpen = Mathf.Lerp(fallbackOpen, 0f, 1f - Mathf.Exp(-FallbackCloseSpeed * Time.unscaledDeltaTime));
            fallbackRound = Mathf.Lerp(fallbackRound, 0f, 1f - Mathf.Exp(-FallbackCloseSpeed * Time.unscaledDeltaTime));
            fallbackSpread = Mathf.Lerp(fallbackSpread, 0f, 1f - Mathf.Exp(-FallbackCloseSpeed * Time.unscaledDeltaTime));
            Array.Clear(speechPose, 0, speechPose.Length);
            Array.Clear(smoothedSpeechPose, 0, smoothedSpeechPose.Length);

            if (!speechPoseApplied)
            {
                return;
            }

            faceDriver.ResetNeutral();
            speechPoseApplied = false;
        }

        private void RebuildSegments(NativeAudioAlignmentPacket packet)
        {
            segments.Clear();
            if (packet == null || packet.chars == null || packet.charStartTimesMs == null || packet.charDurationsMs == null)
            {
                return;
            }

            var count = Mathf.Min(packet.chars.Length, Mathf.Min(packet.charStartTimesMs.Length, packet.charDurationsMs.Length));
            var index = 0;
            while (index < count)
            {
                var tokenLength = TryResolveToken(packet.chars, index, count, out var token);
                if (tokenLength <= 0)
                {
                    index += 1;
                    continue;
                }

                var startMs = packet.charStartTimesMs[index];
                var lastIndex = Mathf.Min(index + tokenLength - 1, count - 1);
                var endMs = packet.charStartTimesMs[lastIndex] + packet.charDurationsMs[lastIndex];
                segments.Add(new AlignmentSegment
                {
                    token = token,
                    startMs = startMs,
                    endMs = endMs,
                    durationMs = Mathf.Max(24, endMs - startMs)
                });

                index += tokenLength;
            }
        }

        private static int TryResolveToken(string[] chars, int index, int count, out string token)
        {
            if (Matches(chars, index, count, "s", "c", "h"))
            {
                token = "sch";
                return 3;
            }

            if (Matches(chars, index, count, "c", "h"))
            {
                token = "ch";
                return 2;
            }

            if (Matches(chars, index, count, "e", "i"))
            {
                token = "ei";
                return 2;
            }

            if (Matches(chars, index, count, "i", "e"))
            {
                token = "ie";
                return 2;
            }

            if (Matches(chars, index, count, "a", "u"))
            {
                token = "au";
                return 2;
            }

            if (Matches(chars, index, count, "e", "u"))
            {
                token = "eu";
                return 2;
            }

            if (Matches(chars, index, count, "ä", "u"))
            {
                token = "äu";
                return 2;
            }

            token = Normalize(chars[index]);
            return 1;
        }

        private static bool Matches(string[] chars, int startIndex, int count, params string[] sequence)
        {
            if (startIndex + sequence.Length > count)
            {
                return false;
            }

            for (var index = 0; index < sequence.Length; index += 1)
            {
                if (!string.Equals(Normalize(chars[startIndex + index]), sequence[index], StringComparison.Ordinal))
                {
                    return false;
                }
            }

            return true;
        }

        private static string Normalize(string value)
        {
            return string.IsNullOrEmpty(value) ? string.Empty : value.Trim().ToLowerInvariant();
        }

        private void ApplyToken(string token, float weight)
        {
            switch (token)
            {
                case "a":
                    ApplyProfile(weight, 0.84f, 0.02f, 0.02f, 0.04f, 0.08f, 0.02f, 0.18f, 0.42f);
                    break;
                case "ä":
                    ApplyProfile(weight, 0.66f, 0.02f, 0.03f, 0.05f, 0.26f, 0.03f, 0.24f, 0.32f);
                    break;
                case "e":
                    ApplyProfile(weight, 0.34f, 0.04f, 0.04f, 0.05f, 0.44f, 0.06f, 0.20f, 0.16f);
                    break;
                case "i":
                case "ie":
                    ApplyProfile(weight, 0.24f, 0.04f, 0.03f, 0.04f, 0.64f, 0.08f, 0.16f, 0.10f);
                    break;
                case "ei":
                    ApplyProfile(weight, 0.42f, 0.03f, 0.06f, 0.06f, 0.48f, 0.05f, 0.18f, 0.18f);
                    break;
                case "o":
                    ApplyProfile(weight, 0.44f, 0.03f, 0.24f, 0.34f, 0.10f, 0.04f, 0.14f, 0.20f, 0.08f);
                    break;
                case "u":
                    ApplyProfile(weight, 0.28f, 0.05f, 0.34f, 0.56f, 0.08f, 0.05f, 0.10f, 0.12f, 0.12f);
                    break;
                case "ö":
                    ApplyProfile(weight, 0.30f, 0.04f, 0.24f, 0.40f, 0.18f, 0.05f, 0.12f, 0.14f, 0.08f);
                    break;
                case "ü":
                    ApplyProfile(weight, 0.22f, 0.04f, 0.24f, 0.48f, 0.28f, 0.04f, 0.08f, 0.08f, 0.06f);
                    break;
                case "au":
                    ApplyProfile(weight, 0.58f, 0.02f, 0.16f, 0.28f, 0.12f, 0.04f, 0.14f, 0.28f, 0.08f);
                    break;
                case "eu":
                case "äu":
                    ApplyProfile(weight, 0.36f, 0.04f, 0.18f, 0.28f, 0.22f, 0.05f, 0.12f, 0.18f, 0.06f);
                    break;
                case "sch":
                    ApplyProfile(weight, 0.16f, 0.06f, 0.10f, 0.06f, 0.58f, 0.20f, 0.04f, 0.05f);
                    break;
                case "ch":
                    ApplyProfile(weight, 0.18f, 0.04f, 0.16f, 0.08f, 0.34f, 0.16f, 0.06f, 0.08f);
                    break;
                case "p":
                case "b":
                case "m":
                    Blend(FaceBlendShapeChannel.MouthClose, weight * 0.92f);
                    Blend(FaceBlendShapeChannel.MouthPressLeft, weight * 0.52f);
                    Blend(FaceBlendShapeChannel.MouthPressRight, weight * 0.52f);
                    Blend(FaceBlendShapeChannel.MouthRollUpper, weight * 0.16f);
                    Blend(FaceBlendShapeChannel.MouthRollLower, weight * 0.16f);
                    break;
                case "f":
                case "v":
                case "w":
                    ApplyProfile(weight, 0.14f, 0.10f, 0.16f, 0.08f, 0.16f, 0.24f, 0.06f, 0.06f);
                    break;
                case "s":
                case "z":
                case "ß":
                case "x":
                    ApplyProfile(weight, 0.12f, 0.06f, 0.08f, 0.06f, 0.52f, 0.18f, 0.03f, 0.05f);
                    break;
                case "r":
                    ApplyProfile(weight, 0.22f, 0.04f, 0.12f, 0.20f, 0.18f, 0.08f, 0.05f, 0.08f, 0.04f, 0.12f);
                    break;
                case "l":
                    ApplyProfile(weight, 0.26f, 0.05f, 0.06f, 0.05f, 0.26f, 0.10f, 0.08f, 0.14f);
                    break;
                case "n":
                case "d":
                case "t":
                    ApplyProfile(weight, 0.20f, 0.04f, 0.06f, 0.04f, 0.20f, 0.12f, 0.08f, 0.12f);
                    break;
                case "k":
                case "g":
                case "q":
                    ApplyProfile(weight, 0.20f, 0.03f, 0.06f, 0.04f, 0.14f, 0.10f, 0.04f, 0.08f, 0f, 0.12f);
                    break;
                case " ":
                case "\n":
                case "\r":
                case ".":
                case ",":
                case "!":
                case "?":
                case ":":
                case ";":
                case "-":
                    Blend(FaceBlendShapeChannel.MouthClose, weight * 0.32f);
                    break;
                default:
                    ApplyProfile(weight, 0.18f, 0.04f, 0.06f, 0.05f, 0.18f, 0.10f, 0.04f, 0.08f);
                    break;
            }
        }

        private void ApplyProfile(
            float weight,
            float jawOpen,
            float mouthClose,
            float mouthFunnel,
            float mouthPucker,
            float mouthStretch,
            float mouthPress,
            float mouthUpperUp,
            float mouthLowerDown,
            float cheekPuff = 0f,
            float jawForward = 0f)
        {
            Blend(FaceBlendShapeChannel.JawOpen, weight * jawOpen);
            Blend(FaceBlendShapeChannel.MouthClose, weight * mouthClose);
            Blend(FaceBlendShapeChannel.MouthFunnel, weight * mouthFunnel);
            Blend(FaceBlendShapeChannel.MouthPucker, weight * mouthPucker);
            Blend(FaceBlendShapeChannel.MouthStretchLeft, weight * mouthStretch);
            Blend(FaceBlendShapeChannel.MouthStretchRight, weight * mouthStretch);
            Blend(FaceBlendShapeChannel.MouthPressLeft, weight * mouthPress);
            Blend(FaceBlendShapeChannel.MouthPressRight, weight * mouthPress);
            Blend(FaceBlendShapeChannel.MouthUpperUpLeft, weight * mouthUpperUp);
            Blend(FaceBlendShapeChannel.MouthUpperUpRight, weight * mouthUpperUp);
            Blend(FaceBlendShapeChannel.MouthLowerDownLeft, weight * mouthLowerDown);
            Blend(FaceBlendShapeChannel.MouthLowerDownRight, weight * mouthLowerDown);
            Blend(FaceBlendShapeChannel.CheekPuff, weight * cheekPuff);
            Blend(FaceBlendShapeChannel.JawForward, weight * jawForward);
        }

        private void NormalizeSpeechPose()
        {
            for (var index = 0; index < speechPose.Length; index += 1)
            {
                speechPose[index] = Mathf.Clamp01(speechPose[index]);
            }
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

        private void ApplyClosureFloors(bool applyPressFloor)
        {
            speechPose[(int)FaceBlendShapeChannel.MouthClose] =
                Mathf.Max(speechPose[(int)FaceBlendShapeChannel.MouthClose], GetMouthCloseFloor());
            speechPose[(int)FaceBlendShapeChannel.MouthRollUpper] =
                Mathf.Max(speechPose[(int)FaceBlendShapeChannel.MouthRollUpper], GetMouthRollUpperFloor());
            speechPose[(int)FaceBlendShapeChannel.MouthRollLower] =
                Mathf.Max(speechPose[(int)FaceBlendShapeChannel.MouthRollLower], GetMouthRollLowerFloor());

            if (applyPressFloor)
            {
                var pressFloor = GetMouthPressFloor();
                speechPose[(int)FaceBlendShapeChannel.MouthPressLeft] =
                    Mathf.Max(speechPose[(int)FaceBlendShapeChannel.MouthPressLeft], pressFloor);
                speechPose[(int)FaceBlendShapeChannel.MouthPressRight] =
                    Mathf.Max(speechPose[(int)FaceBlendShapeChannel.MouthPressRight], pressFloor);
                speechPose[(int)FaceBlendShapeChannel.MouthClose] =
                    Mathf.Max(speechPose[(int)FaceBlendShapeChannel.MouthClose], GetMouthCloseFloor() + 0.04f);
            }

            speechPose[(int)FaceBlendShapeChannel.JawOpen] =
                Mathf.Min(speechPose[(int)FaceBlendShapeChannel.JawOpen], GetJawOpenMax() * 0.9f);
            speechPose[(int)FaceBlendShapeChannel.MouthLowerDownLeft] =
                Mathf.Min(speechPose[(int)FaceBlendShapeChannel.MouthLowerDownLeft], GetMouthLowerDownMax() * 0.92f);
            speechPose[(int)FaceBlendShapeChannel.MouthLowerDownRight] =
                Mathf.Min(speechPose[(int)FaceBlendShapeChannel.MouthLowerDownRight], GetMouthLowerDownMax() * 0.92f);
        }

        private void SmoothSpeechPose(float deltaTime)
        {
            var dt = Mathf.Max(deltaTime, 0.0001f);
            for (var index = 0; index < speechPose.Length; index += 1)
            {
                var channel = FaceBlendShapeChannels.All[index];
                var target = speechPose[index];
                var current = smoothedSpeechPose[index];
                var attackMs = GetAttackMs(channel);
                var releaseMs = GetReleaseMs(channel);
                var timeConstantMs = target >= current ? attackMs : releaseMs;
                var blend = 1f - Mathf.Exp(-dt * 1000f / Mathf.Max(1f, timeConstantMs));
                smoothedSpeechPose[index] = Mathf.Lerp(current, target, blend);
            }
        }

        private float GetAttackMs(FaceBlendShapeChannel channel)
        {
            if (channel == FaceBlendShapeChannel.JawOpen)
            {
                return speechProfile != null ? speechProfile.jawAttackMs : 55f;
            }

            if (channel == FaceBlendShapeChannel.MouthClose ||
                channel == FaceBlendShapeChannel.MouthRollUpper ||
                channel == FaceBlendShapeChannel.MouthRollLower ||
                channel == FaceBlendShapeChannel.MouthPressLeft ||
                channel == FaceBlendShapeChannel.MouthPressRight)
            {
                return speechProfile != null ? speechProfile.mouthCloseAttackMs : 35f;
            }

            if (channel == FaceBlendShapeChannel.MouthFunnel ||
                channel == FaceBlendShapeChannel.MouthPucker ||
                channel == FaceBlendShapeChannel.CheekPuff)
            {
                return speechProfile != null ? speechProfile.roundAttackMs : 60f;
            }

            if (channel == FaceBlendShapeChannel.MouthStretchLeft ||
                channel == FaceBlendShapeChannel.MouthStretchRight)
            {
                return speechProfile != null ? speechProfile.spreadAttackMs : 45f;
            }

            return 50f;
        }

        private float GetReleaseMs(FaceBlendShapeChannel channel)
        {
            if (channel == FaceBlendShapeChannel.JawOpen)
            {
                return speechProfile != null ? speechProfile.jawReleaseMs : 85f;
            }

            if (channel == FaceBlendShapeChannel.MouthClose ||
                channel == FaceBlendShapeChannel.MouthRollUpper ||
                channel == FaceBlendShapeChannel.MouthRollLower ||
                channel == FaceBlendShapeChannel.MouthPressLeft ||
                channel == FaceBlendShapeChannel.MouthPressRight)
            {
                return speechProfile != null ? speechProfile.mouthCloseReleaseMs : 70f;
            }

            if (channel == FaceBlendShapeChannel.MouthFunnel ||
                channel == FaceBlendShapeChannel.MouthPucker ||
                channel == FaceBlendShapeChannel.CheekPuff)
            {
                return speechProfile != null ? speechProfile.roundReleaseMs : 90f;
            }

            if (channel == FaceBlendShapeChannel.MouthStretchLeft ||
                channel == FaceBlendShapeChannel.MouthStretchRight)
            {
                return speechProfile != null ? speechProfile.spreadReleaseMs : 75f;
            }

            return 80f;
        }

        private void Blend(FaceBlendShapeChannel channel, float weight)
        {
            var index = (int)channel;
            speechPose[index] = Mathf.Max(speechPose[index], Mathf.Clamp01(weight));
        }

        private static float EstimateSpeechEnergy(float[] pose)
        {
            var jawOpen = pose[(int)FaceBlendShapeChannel.JawOpen];
            var round = Mathf.Max(pose[(int)FaceBlendShapeChannel.MouthPucker], pose[(int)FaceBlendShapeChannel.MouthFunnel]);
            var spread = Mathf.Max(pose[(int)FaceBlendShapeChannel.MouthStretchLeft], pose[(int)FaceBlendShapeChannel.MouthStretchRight]);
            var close = pose[(int)FaceBlendShapeChannel.MouthClose];

            return Mathf.Clamp01(jawOpen * 0.64f + round * 0.18f + spread * 0.22f - close * 0.16f);
        }

        private float GetLookAheadMs() => speechProfile != null ? speechProfile.lookAheadMs : DefaultLookAheadMs;
        private float GetJawOpenMax() => speechProfile != null ? speechProfile.jawOpenMax : 0.52f;
        private float GetMouthLowerDownMax() => speechProfile != null ? speechProfile.mouthLowerDownMax : 0.26f;
        private float GetMouthUpperUpMax() => speechProfile != null ? speechProfile.mouthUpperUpMax : 0.18f;
        private float GetMouthFunnelMax() => speechProfile != null ? speechProfile.mouthFunnelMax : 0.32f;
        private float GetMouthPuckerMax() => speechProfile != null ? speechProfile.mouthPuckerMax : 0.34f;
        private float GetMouthCloseFloor() => speechProfile != null ? speechProfile.mouthCloseFloor : 0.18f;
        private float GetMouthRollUpperFloor() => speechProfile != null ? speechProfile.mouthRollUpperFloor : 0.10f;
        private float GetMouthRollLowerFloor() => speechProfile != null ? speechProfile.mouthRollLowerFloor : 0.08f;
        private float GetMouthPressFloor() => speechProfile != null ? speechProfile.mouthPressFloor : 0.08f;

        private static bool IsClosureToken(string token)
        {
            return token is " " or "\n" or "\r" or "." or "," or "!" or "?" or ":" or ";" or "-" or "p" or "b" or "m" or "f" or "v" or "w";
        }

        private static bool IsPressToken(string token)
        {
            return token is "p" or "b" or "m" or "f" or "v" or "w";
        }

        private static long GetCurrentWallClockMs()
        {
            return DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        }
    }
}
