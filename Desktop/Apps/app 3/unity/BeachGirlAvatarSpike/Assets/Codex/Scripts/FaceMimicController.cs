using System;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class FaceMimicController : MonoBehaviour
    {
        [SerializeField] private FaceBlendShapeDriver faceDriver;
        [SerializeField] private FaceMimicLibrary mimicLibrary;
        [SerializeField] private FaceSpeechProfile speechProfile;
        [SerializeField] private LiveSpeechPoseController speechPoseController;
        [SerializeField] private LiveCallLipSyncController liveCallLipSyncController;
        [SerializeField] private MainCharacterSpeechController mainCharacterSpeechController;

        private NativeAvatarAnimationFrame currentFrame = new NativeAvatarAnimationFrame();
        private float proceduralTime;
        private float accentStartTime = -100f;
        private float accentDuration = 0.55f;
        private string activeAccentCue = NativeAvatarCues.None;
        private float phraseAccentStartTime = -100f;
        private float phraseAccentDuration = 0.4f;
        private float phraseAccentInterval = 0.92f;
        private float nextPhraseAccentTime = float.PositiveInfinity;
        private string activePhraseAccentCue = NativeAvatarCues.None;
        private int remainingPhraseAccents;
        private long lastHandledMessageRevision;

        public FaceMimicPresetId CurrentPresetId { get; private set; } = FaceMimicPresetId.None;

        public void Configure(
            FaceBlendShapeDriver configuredFaceDriver,
            FaceMimicLibrary configuredMimicLibrary,
            FaceSpeechProfile configuredSpeechProfile,
            LiveSpeechPoseController configuredSpeechPoseController,
            LiveCallLipSyncController configuredLiveCallLipSyncController,
            MainCharacterSpeechController configuredMainCharacterSpeechController)
        {
            faceDriver = configuredFaceDriver;
            mimicLibrary = configuredMimicLibrary != null ? configuredMimicLibrary : FaceMimicLibrary.CreateDefault();
            speechProfile = configuredSpeechProfile != null ? configuredSpeechProfile : FaceSpeechProfile.CreateDefault();
            speechPoseController = configuredSpeechPoseController;
            liveCallLipSyncController = configuredLiveCallLipSyncController;
            mainCharacterSpeechController = configuredMainCharacterSpeechController;
        }

        public void ApplyAnimationFrame(NativeAvatarAnimationFrame frame)
        {
            var previousCue = currentFrame != null ? currentFrame.agentCue : NativeAvatarCues.None;
            var previousPhase = currentFrame != null ? currentFrame.phase : NativeAvatarPhases.Disconnected;

            currentFrame = frame ?? new NativeAvatarAnimationFrame();
            if (currentFrame.expression == null)
            {
                currentFrame.expression = new NativeAvatarExpression();
            }

            if (!currentFrame.isCallActive)
            {
                activeAccentCue = NativeAvatarCues.None;
                activePhraseAccentCue = NativeAvatarCues.None;
                remainingPhraseAccents = 0;
                nextPhraseAccentTime = float.PositiveInfinity;
                lastHandledMessageRevision = 0;
                return;
            }

            if (currentFrame.agentMessageRevision > 0 && currentFrame.agentMessageRevision != lastHandledMessageRevision)
            {
                lastHandledMessageRevision = currentFrame.agentMessageRevision;
                TriggerAccent(currentFrame.agentCue);
                SchedulePhraseAccents(currentFrame);
            }
            else if (!string.Equals(currentFrame.agentCue, previousCue, StringComparison.OrdinalIgnoreCase))
            {
                TriggerAccent(currentFrame.agentCue);
            }

            if (!NativeAvatarPhases.IsSpeaking(previousPhase) &&
                NativeAvatarPhases.IsSpeaking(currentFrame.phase) &&
                remainingPhraseAccents <= 0)
            {
                SchedulePhraseAccents(currentFrame);
            }
        }

        private void LateUpdate()
        {
            if (faceDriver == null || mimicLibrary == null)
            {
                return;
            }

            proceduralTime += Time.unscaledDeltaTime;
            faceDriver.ClearExpressionWeights();
            faceDriver.ClearProceduralWeights();

            UpdatePhraseAccentSchedule();
            var presetId = ResolvePresetId(currentFrame);
            CurrentPresetId = presetId;
            if (mimicLibrary.TryGetPreset(presetId, out var preset) && preset != null)
            {
                var intensity = ComputePresetIntensity(preset.defaultIntensity);
                ApplyPreset(preset, intensity);
                ApplyProceduralAccents(presetId, intensity);
            }

            ApplyAccentHit();
            ApplyPhraseAccentHit();
            if (speechPoseController == null)
            {
                faceDriver.SetSpeechShapePose(BuildSpeechShapePose(), CurrentSpeechEnergy);
            }
        }

        private void ApplyPreset(FaceMimicPreset preset, float intensity)
        {
            if (preset.weights == null)
            {
                return;
            }

            foreach (var entry in preset.weights)
            {
                if (!CanPresetDrive(entry.channel))
                {
                    continue;
                }

                faceDriver.SetExpressionWeight(entry.channel, Mathf.Clamp01(entry.weight * intensity));
            }
        }

        private void ApplyProceduralAccents(FaceMimicPresetId presetId, float intensity)
        {
            var speaking = CurrentSpeechEnergy;
            var emphasis = Mathf.Clamp01(currentFrame.emphasis);
            switch (presetId)
            {
                case FaceMimicPresetId.Listen:
                    var attentiveLift = Mathf.Clamp01(0.03f + (intensity * 0.04f));
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowInnerUp, attentiveLift);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.EyeSquintLeft, attentiveLift * 0.35f);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.EyeSquintRight, attentiveLift * 0.35f);
                    break;
                case FaceMimicPresetId.Thinking:
                    var pondering = Mathf.Clamp01(0.05f + (intensity * 0.05f));
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowInnerUp, pondering);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowDownLeft, pondering * 0.32f);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowDownRight, pondering * 0.32f);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthShrugUpper, pondering * 0.42f);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthShrugLower, pondering * 0.24f);
                    break;
                case FaceMimicPresetId.WarmSpeak:
                case FaceMimicPresetId.SoftSmile:
                case FaceMimicPresetId.Reassuring:
                    var smileSquint = Mathf.Clamp01(0.05f + (intensity * 0.09f) + (speaking * 0.06f));
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.EyeSquintLeft, smileSquint);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.EyeSquintRight, smileSquint);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintLeft, smileSquint * 0.82f);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintRight, smileSquint * 0.82f);
                    break;
                case FaceMimicPresetId.Flirty:
                    var drift = Mathf.Sin(proceduralTime * 1.8f) * 0.04f;
                    faceDriver.SetProceduralWeight(
                        FaceBlendShapeChannel.MouthSmileLeft,
                        Mathf.Clamp01(0.08f + drift + (intensity * 0.06f)));
                    faceDriver.SetProceduralWeight(
                        FaceBlendShapeChannel.MouthSmileRight,
                        Mathf.Clamp01(0.04f - (drift * 0.6f) + (intensity * 0.04f)));
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintLeft, Mathf.Clamp01(0.04f + intensity * 0.04f));
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintRight, Mathf.Clamp01(0.03f + intensity * 0.03f));
                    break;
                case FaceMimicPresetId.Playful:
                    var bounce = 0.5f + (0.5f * Mathf.Sin(proceduralTime * 2.6f));
                    faceDriver.SetProceduralWeight(
                        FaceBlendShapeChannel.MouthSmileLeft,
                        Mathf.Clamp01(0.08f + (intensity * 0.07f) + (bounce * 0.04f)));
                    faceDriver.SetProceduralWeight(
                        FaceBlendShapeChannel.MouthSmileRight,
                        Mathf.Clamp01(0.06f + (intensity * 0.06f) + ((1f - bounce) * 0.03f)));
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthDimpleLeft, Mathf.Clamp01(0.04f + intensity * 0.05f));
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthDimpleRight, Mathf.Clamp01(0.03f + intensity * 0.04f));
                    break;
                case FaceMimicPresetId.Laughing:
                    var laugh = Mathf.Clamp01(0.09f + (intensity * 0.10f) + (speaking * 0.07f));
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.EyeSquintLeft, laugh * 0.7f);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.EyeSquintRight, laugh * 0.7f);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintLeft, laugh * 0.9f);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintRight, laugh * 0.9f);
                    break;
                case FaceMimicPresetId.ConcernedQuestioning:
                    var inquiry = Mathf.Clamp01(0.04f + (intensity * 0.06f) + (emphasis * 0.05f));
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowInnerUp, inquiry);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowOuterUpLeft, inquiry * 0.55f);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowOuterUpRight, inquiry * 0.55f);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthShrugUpper, inquiry * 0.32f);
                    break;
            }

            if (emphasis > 0.05f)
            {
                var pulse = emphasis * (0.04f + (0.06f * Mathf.Abs(Mathf.Sin(proceduralTime * 5.2f))));
                faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowInnerUp, pulse);
                faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowOuterUpLeft, pulse * 0.75f);
                faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowOuterUpRight, pulse * 0.75f);
            }
        }

        private float ComputePresetIntensity(float defaultIntensity)
        {
            var emphasis = Mathf.Clamp01(currentFrame.emphasis);
            var speakingBoost = NativeAvatarPhases.IsSpeaking(currentFrame.phase)
                ? Mathf.Lerp(1f, 1.1f, CurrentSpeechEnergy)
                : 1f;

            var baseIntensity = ResolveBasePresetIntensity(CurrentPresetId);
            return Mathf.Clamp(
                baseIntensity * Mathf.Max(0.01f, defaultIntensity) * speakingBoost * Mathf.Lerp(0.96f, 1.18f, emphasis),
                0.55f,
                1.45f
            );
        }

        private float[] BuildSpeechShapePose()
        {
            var pose = new float[FaceBlendShapeChannels.Count];
            var expression = currentFrame.expression ?? new NativeAvatarExpression();
            var speaking = CurrentSpeechEnergy;
            var emphasis = Mathf.Clamp01(currentFrame.emphasis);
            var smile = Mathf.Clamp01(expression.smile);
            var jaw = Mathf.Clamp01(expression.jawOpen);
            var funnel = Mathf.Clamp01(expression.mouthFunnel);
            var pucker = Mathf.Clamp01(expression.mouthPucker);

            var mouthClose = Mathf.Clamp01(
                Mathf.Lerp(speechProfile.mouthCloseFloor, 0.015f, jaw) * Mathf.Lerp(1f, 0.72f, speaking) +
                (smile * 0.015f)
            );
            var smileWeight = Mathf.Clamp01((smile * 0.16f) + (speaking * 0.03f) + (emphasis * 0.02f));
            var stretch = Mathf.Clamp01((speaking * 0.07f) + (smile * 0.05f) + (emphasis * 0.02f));
            var upperUp = Mathf.Clamp01((jaw * 0.18f) + (smile * 0.10f) + (speaking * 0.04f));
            var lowerDown = Mathf.Clamp01((jaw * 0.72f) + (speaking * 0.06f));
            var press = Mathf.Clamp01((speechProfile.mouthPressFloor * (1f - speaking * 0.8f)) + (emphasis * 0.015f));
            var rollUpper = Mathf.Clamp01(speechProfile.mouthRollUpperFloor + (funnel * 0.02f) + (pucker * 0.015f));
            var rollLower = Mathf.Clamp01(speechProfile.mouthRollLowerFloor + (funnel * 0.012f));
            var cheekSquint = Mathf.Clamp01((smile * 0.08f) + (speaking * 0.03f));
            var dimple = Mathf.Clamp01((smile * 0.07f) + (emphasis * 0.02f));
            var jawForward = Mathf.Clamp01((funnel * 0.08f) + (pucker * 0.06f));
            var shrugUpper = Mathf.Clamp01((funnel * 0.04f) + (jaw * 0.03f));
            var shrugLower = Mathf.Clamp01((funnel * 0.02f) + (jaw * 0.02f));

            pose[(int)FaceBlendShapeChannel.JawOpen] = Mathf.Clamp01(jaw * speechProfile.jawOpenMax);
            pose[(int)FaceBlendShapeChannel.MouthClose] = mouthClose;
            pose[(int)FaceBlendShapeChannel.MouthFunnel] = Mathf.Clamp01(funnel * speechProfile.mouthFunnelMax);
            pose[(int)FaceBlendShapeChannel.MouthPucker] = Mathf.Clamp01(pucker * speechProfile.mouthPuckerMax);
            pose[(int)FaceBlendShapeChannel.MouthSmileLeft] = Mathf.Clamp01(smileWeight * 1.02f);
            pose[(int)FaceBlendShapeChannel.MouthSmileRight] = Mathf.Clamp01(smileWeight * 0.98f);
            pose[(int)FaceBlendShapeChannel.MouthStretchLeft] = stretch;
            pose[(int)FaceBlendShapeChannel.MouthStretchRight] = Mathf.Clamp01(stretch * 0.96f);
            pose[(int)FaceBlendShapeChannel.MouthUpperUpLeft] = Mathf.Clamp01(upperUp * speechProfile.mouthUpperUpMax);
            pose[(int)FaceBlendShapeChannel.MouthUpperUpRight] = Mathf.Clamp01(upperUp * speechProfile.mouthUpperUpMax);
            pose[(int)FaceBlendShapeChannel.MouthLowerDownLeft] = Mathf.Clamp01(lowerDown * speechProfile.mouthLowerDownMax);
            pose[(int)FaceBlendShapeChannel.MouthLowerDownRight] = Mathf.Clamp01(lowerDown * speechProfile.mouthLowerDownMax);
            pose[(int)FaceBlendShapeChannel.MouthRollUpper] = rollUpper;
            pose[(int)FaceBlendShapeChannel.MouthRollLower] = rollLower;
            pose[(int)FaceBlendShapeChannel.MouthPressLeft] = press;
            pose[(int)FaceBlendShapeChannel.MouthPressRight] = press;
            pose[(int)FaceBlendShapeChannel.MouthShrugUpper] = shrugUpper;
            pose[(int)FaceBlendShapeChannel.MouthShrugLower] = shrugLower;
            pose[(int)FaceBlendShapeChannel.JawForward] = jawForward;
            pose[(int)FaceBlendShapeChannel.BrowInnerUp] = Mathf.Clamp01((expression.browInnerUp * 0.18f) + (emphasis * 0.02f));
            pose[(int)FaceBlendShapeChannel.CheekSquintLeft] = cheekSquint;
            pose[(int)FaceBlendShapeChannel.CheekSquintRight] = cheekSquint;
            pose[(int)FaceBlendShapeChannel.MouthDimpleLeft] = dimple;
            pose[(int)FaceBlendShapeChannel.MouthDimpleRight] = Mathf.Clamp01(dimple * 0.94f);
            return pose;
        }

        private float CurrentSpeechEnergy =>
            liveCallLipSyncController != null && liveCallLipSyncController.IsDrivingSpeech
                ? Mathf.Clamp01(liveCallLipSyncController.CurrentSpeechEnergy)
                : mainCharacterSpeechController != null && mainCharacterSpeechController.IsPlaying
                    ? Mathf.Clamp01(mainCharacterSpeechController.CurrentSpeechEnergy)
                    : speechPoseController != null
                        ? Mathf.Clamp01(speechPoseController.CurrentSpeechEnergy)
                        : Mathf.Clamp01(currentFrame.speakingAmplitude);

        private static FaceMimicPresetId ResolvePresetId(NativeAvatarAnimationFrame frame)
        {
            var phase = frame.phase ?? NativeAvatarPhases.Listening;
            var affect = frame.affect ?? "warm";
            var gesture = frame.gesture ?? "none";
            var cue = string.IsNullOrWhiteSpace(frame.agentCue) ? NativeAvatarCues.None : frame.agentCue;

            if (string.Equals(phase, NativeAvatarPhases.Thinking, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Pause, StringComparison.OrdinalIgnoreCase))
            {
                return FaceMimicPresetId.Thinking;
            }

            if (string.Equals(phase, NativeAvatarPhases.Error, StringComparison.OrdinalIgnoreCase))
            {
                return FaceMimicPresetId.ConcernedQuestioning;
            }

            if (!NativeAvatarPhases.IsSpeaking(phase))
            {
                return affect switch
                {
                    "playful" => FaceMimicPresetId.SoftSmile,
                    "concerned" => FaceMimicPresetId.Reassuring,
                    _ => FaceMimicPresetId.Listen
                };
            }

            if (string.Equals(gesture, "laugh", StringComparison.OrdinalIgnoreCase))
            {
                return FaceMimicPresetId.Laughing;
            }

            return cue switch
            {
                NativeAvatarCues.Greeting => FaceMimicPresetId.SoftSmile,
                NativeAvatarCues.Affirmation => FaceMimicPresetId.WarmSpeak,
                NativeAvatarCues.Reassuring => FaceMimicPresetId.Reassuring,
                NativeAvatarCues.Question => FaceMimicPresetId.ConcernedQuestioning,
                NativeAvatarCues.Curious => FaceMimicPresetId.ConcernedQuestioning,
                NativeAvatarCues.Flirty => FaceMimicPresetId.Flirty,
                NativeAvatarCues.Playful => FaceMimicPresetId.Playful,
                NativeAvatarCues.Teasing => FaceMimicPresetId.Playful,
                NativeAvatarCues.Laughing => FaceMimicPresetId.Laughing,
                _ => affect switch
                {
                    "playful" => FaceMimicPresetId.Playful,
                    "excited" => FaceMimicPresetId.SoftSmile,
                    "warm" => FaceMimicPresetId.WarmSpeak,
                    _ => FaceMimicPresetId.Reassuring
                }
            };
        }

        private void ApplyAccentHit()
        {
            ApplyAccentCue(activeAccentCue, accentStartTime, accentDuration, 1f);
        }

        private void ApplyPhraseAccentHit()
        {
            ApplyAccentCue(activePhraseAccentCue, phraseAccentStartTime, phraseAccentDuration, 0.72f);
        }

        private void TriggerAccent(string cue)
        {
            if (string.IsNullOrWhiteSpace(cue) ||
                string.Equals(cue, NativeAvatarCues.None, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Pause, StringComparison.OrdinalIgnoreCase))
            {
                return;
            }

            activeAccentCue = cue;
            accentStartTime = Time.unscaledTime;
            accentDuration = cue switch
            {
                NativeAvatarCues.Greeting => 0.58f,
                NativeAvatarCues.Question => 0.62f,
                NativeAvatarCues.Curious => 0.62f,
                NativeAvatarCues.Flirty => 0.78f,
                NativeAvatarCues.Playful => 0.72f,
                NativeAvatarCues.Teasing => 0.72f,
                NativeAvatarCues.Laughing => 0.84f,
                _ => 0.56f
            };
        }

        private void TriggerPhraseAccent(string cue)
        {
            if (string.IsNullOrWhiteSpace(cue) ||
                string.Equals(cue, NativeAvatarCues.None, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Pause, StringComparison.OrdinalIgnoreCase))
            {
                cue = ResolvePresetPhraseCue();
            }

            if (string.IsNullOrWhiteSpace(cue) || string.Equals(cue, NativeAvatarCues.None, StringComparison.OrdinalIgnoreCase))
            {
                return;
            }

            activePhraseAccentCue = cue;
            phraseAccentStartTime = Time.unscaledTime;
            phraseAccentDuration = cue switch
            {
                NativeAvatarCues.Question => 0.46f,
                NativeAvatarCues.Curious => 0.44f,
                NativeAvatarCues.Laughing => 0.52f,
                NativeAvatarCues.Flirty => 0.56f,
                NativeAvatarCues.Playful => 0.5f,
                NativeAvatarCues.Teasing => 0.5f,
                _ => 0.4f
            };
        }

        private void UpdatePhraseAccentSchedule()
        {
            if (!currentFrame.isCallActive ||
                !NativeAvatarPhases.IsSpeaking(currentFrame.phase) ||
                remainingPhraseAccents <= 0 ||
                Time.unscaledTime < nextPhraseAccentTime)
            {
                return;
            }

            TriggerPhraseAccent(currentFrame.agentCue);
            remainingPhraseAccents--;
            nextPhraseAccentTime = Time.unscaledTime + phraseAccentInterval;
        }

        private void SchedulePhraseAccents(NativeAvatarAnimationFrame frame)
        {
            if (frame == null || !frame.isCallActive)
            {
                remainingPhraseAccents = 0;
                nextPhraseAccentTime = float.PositiveInfinity;
                activePhraseAccentCue = NativeAvatarCues.None;
                return;
            }

            remainingPhraseAccents = ComputePhraseAccentCount(frame.agentTranscript, frame.agentCue);
            phraseAccentInterval = ComputePhraseAccentInterval(frame.agentTranscript, frame.agentCue);
            nextPhraseAccentTime = Time.unscaledTime + ComputePhraseAccentInitialDelay(frame.agentCue);
            activePhraseAccentCue = NativeAvatarCues.None;
        }

        private static int ComputePhraseAccentCount(string transcript, string cue)
        {
            var boundaries = 0;
            if (!string.IsNullOrWhiteSpace(transcript))
            {
                foreach (var character in transcript)
                {
                    if (character is ',' or ';' or ':' or '!' or '?' or '。' or '、' or '！' or '？' or '…')
                    {
                        boundaries++;
                    }
                }
            }

            var characterCount = transcript != null ? transcript.Trim().Length : 0;
            var count = Mathf.Clamp(boundaries + (characterCount > 26 ? 1 : 0), 1, 3);
            if (string.Equals(cue, NativeAvatarCues.Laughing, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Playful, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Teasing, StringComparison.OrdinalIgnoreCase))
            {
                count = Mathf.Min(3, count + 1);
            }

            return count;
        }

        private static float ComputePhraseAccentInterval(string transcript, string cue)
        {
            var characterCount = transcript != null ? transcript.Trim().Length : 0;
            var interval = Mathf.Lerp(0.68f, 1.12f, Mathf.Clamp01(characterCount / 72f));
            return cue switch
            {
                NativeAvatarCues.Laughing => interval * 0.8f,
                NativeAvatarCues.Playful => interval * 0.86f,
                NativeAvatarCues.Teasing => interval * 0.86f,
                NativeAvatarCues.Flirty => interval * 0.92f,
                NativeAvatarCues.Question => interval * 0.9f,
                NativeAvatarCues.Curious => interval * 0.92f,
                NativeAvatarCues.Reassuring => interval * 1.08f,
                _ => interval
            };
        }

        private static float ComputePhraseAccentInitialDelay(string cue)
        {
            return cue switch
            {
                NativeAvatarCues.Greeting => 0.28f,
                NativeAvatarCues.Laughing => 0.22f,
                NativeAvatarCues.Playful => 0.3f,
                NativeAvatarCues.Teasing => 0.3f,
                NativeAvatarCues.Flirty => 0.34f,
                NativeAvatarCues.Question => 0.36f,
                NativeAvatarCues.Curious => 0.36f,
                _ => 0.42f
            };
        }

        private string ResolvePresetPhraseCue()
        {
            return CurrentPresetId switch
            {
                FaceMimicPresetId.SoftSmile => NativeAvatarCues.Greeting,
                FaceMimicPresetId.Flirty => NativeAvatarCues.Flirty,
                FaceMimicPresetId.Playful => NativeAvatarCues.Playful,
                FaceMimicPresetId.Reassuring => NativeAvatarCues.Reassuring,
                FaceMimicPresetId.ConcernedQuestioning => NativeAvatarCues.Question,
                FaceMimicPresetId.Laughing => NativeAvatarCues.Laughing,
                _ => NativeAvatarCues.Affirmation
            };
        }

        private void ApplyAccentCue(string cue, float startTime, float duration, float scale)
        {
            if (string.IsNullOrWhiteSpace(cue) ||
                string.Equals(cue, NativeAvatarCues.None, StringComparison.OrdinalIgnoreCase) ||
                string.Equals(cue, NativeAvatarCues.Pause, StringComparison.OrdinalIgnoreCase))
            {
                return;
            }

            var elapsed = Time.unscaledTime - startTime;
            if (elapsed < 0f || elapsed > duration)
            {
                if (scale >= 1f)
                {
                    activeAccentCue = NativeAvatarCues.None;
                }
                else
                {
                    activePhraseAccentCue = NativeAvatarCues.None;
                }

                return;
            }

            var normalized = Mathf.Clamp01(elapsed / Mathf.Max(0.05f, duration));
            var accentWeight = Mathf.Sin(normalized * Mathf.PI) * scale;
            if (accentWeight <= 0f)
            {
                return;
            }

            switch (cue)
            {
                case NativeAvatarCues.Greeting:
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthSmileLeft, 0.12f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthSmileRight, 0.12f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowOuterUpLeft, 0.08f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowOuterUpRight, 0.08f * accentWeight);
                    break;
                case NativeAvatarCues.Question:
                case NativeAvatarCues.Curious:
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowInnerUp, 0.12f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowOuterUpLeft, 0.07f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowOuterUpRight, 0.07f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthShrugUpper, 0.05f * accentWeight);
                    break;
                case NativeAvatarCues.Flirty:
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthSmileLeft, 0.14f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthSmileRight, 0.09f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintLeft, 0.10f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintRight, 0.07f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.EyeSquintLeft, 0.06f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.EyeSquintRight, 0.04f * accentWeight);
                    break;
                case NativeAvatarCues.Playful:
                case NativeAvatarCues.Teasing:
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthSmileLeft, 0.13f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthSmileRight, 0.11f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthDimpleLeft, 0.08f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthDimpleRight, 0.06f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowOuterUpLeft, 0.07f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowOuterUpRight, 0.05f * accentWeight);
                    break;
                case NativeAvatarCues.Reassuring:
                case NativeAvatarCues.Affirmation:
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthSmileLeft, 0.10f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthSmileRight, 0.10f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.BrowInnerUp, 0.05f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintLeft, 0.05f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintRight, 0.05f * accentWeight);
                    break;
                case NativeAvatarCues.Laughing:
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthSmileLeft, 0.16f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthSmileRight, 0.16f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintLeft, 0.13f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.CheekSquintRight, 0.13f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.NoseSneerLeft, 0.05f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.NoseSneerRight, 0.05f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthDimpleLeft, 0.08f * accentWeight);
                    faceDriver.SetProceduralWeight(FaceBlendShapeChannel.MouthDimpleRight, 0.08f * accentWeight);
                    break;
            }
        }

        private static float ResolveBasePresetIntensity(FaceMimicPresetId presetId)
        {
            return presetId switch
            {
                FaceMimicPresetId.Listen => 1.0f,
                FaceMimicPresetId.Thinking => 1.04f,
                FaceMimicPresetId.WarmSpeak => 1.10f,
                FaceMimicPresetId.SoftSmile => 1.14f,
                FaceMimicPresetId.Flirty => 1.18f,
                FaceMimicPresetId.ConcernedQuestioning => 1.02f,
                FaceMimicPresetId.Playful => 1.14f,
                FaceMimicPresetId.Reassuring => 1.08f,
                FaceMimicPresetId.Laughing => 1.22f,
                _ => 1f
            };
        }

        private static bool CanPresetDrive(FaceBlendShapeChannel channel)
        {
            return channel switch
            {
                FaceBlendShapeChannel.JawOpen or
                FaceBlendShapeChannel.MouthClose or
                FaceBlendShapeChannel.MouthFunnel or
                FaceBlendShapeChannel.MouthPucker or
                FaceBlendShapeChannel.MouthPressLeft or
                FaceBlendShapeChannel.MouthPressRight or
                FaceBlendShapeChannel.MouthUpperUpLeft or
                FaceBlendShapeChannel.MouthUpperUpRight or
                FaceBlendShapeChannel.MouthLowerDownLeft or
                FaceBlendShapeChannel.MouthLowerDownRight => false,
                _ => true
            };
        }
    }
}
