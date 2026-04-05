using System;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class MainCharacterSpeechController : MonoBehaviour
    {
        [SerializeField] private FaceBlendShapeDriver face;
        [SerializeField] private BeachGirlConversationRigController motion;

        private readonly float[] sampledVisemes = new float[CharacterUtterance.ExpectedVisemeCount];

        private CharacterUtterance current;
        private long startWallClockMs;
        private bool active;

        public bool IsPlaying => active && current != null;
        public float CurrentSpeechEnergy { get; private set; }

        public void Configure(FaceBlendShapeDriver configuredFace, BeachGirlConversationRigController configuredMotion)
        {
            face = configuredFace;
            motion = configuredMotion;
        }

        public void Play(CharacterUtterance utterance, long wallClockMs)
        {
            if (utterance == null)
            {
                return;
            }

            StopPlayback();

            current = utterance;
            startWallClockMs = wallClockMs + (long)Mathf.Round(Mathf.Max(0f, utterance.leadTimeSeconds) * 1000f);
            motion?.Begin(utterance, startWallClockMs);
            active = true;
        }

        public void StopPlayback()
        {
            Array.Clear(sampledVisemes, 0, sampledVisemes.Length);
            CurrentSpeechEnergy = 0f;
            face?.ResetNeutral();
            motion?.End();
            current = null;
            active = false;
        }

        private void LateUpdate()
        {
            if (!active || current == null || face == null)
            {
                return;
            }

            var time = (GetCurrentWallClockMs() - startWallClockMs) / 1000f;
            if (time < 0f)
            {
                return;
            }

            if (time >= current.Duration)
            {
                StopPlayback();
                return;
            }

            current.Sample(time, sampledVisemes, out var jawOpen, out var laughter, out var energy);
            CurrentSpeechEnergy = Mathf.Clamp01(energy + (laughter * 0.15f));
            face.SetSpeech(sampledVisemes, jawOpen, CurrentSpeechEnergy);
            motion?.Tick(time, CurrentSpeechEnergy);
        }

        private void OnDisable()
        {
            StopPlayback();
        }

        private static long GetCurrentWallClockMs()
        {
            return DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
        }
    }
}
