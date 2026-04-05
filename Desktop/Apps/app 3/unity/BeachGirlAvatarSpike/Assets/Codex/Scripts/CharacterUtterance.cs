using System;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    [Serializable]
    public sealed class CharacterUtterance
    {
        public const int ExpectedVisemeCount = 15;

        public float leadTimeSeconds = 0.15f;
        public VisemeFrame[] visemeFrames = Array.Empty<VisemeFrame>();
        public WordCue[] wordCues = Array.Empty<WordCue>();
        public GestureCue[] gestureCues = Array.Empty<GestureCue>();
        public float averageEnergy;
        public float valence;

        public float Duration => visemeFrames.Length > 0 ? visemeFrames[visemeFrames.Length - 1].time : 0f;

        public void Sample(float time, float[] visemeBuffer, out float jawOpen, out float laughter, out float energy)
        {
            if (visemeBuffer == null || visemeBuffer.Length < ExpectedVisemeCount)
            {
                throw new ArgumentException(
                    $"Viseme buffer must be at least {ExpectedVisemeCount} entries long.",
                    nameof(visemeBuffer)
                );
            }

            Array.Clear(visemeBuffer, 0, visemeBuffer.Length);
            jawOpen = 0f;
            laughter = 0f;
            energy = averageEnergy;

            if (visemeFrames == null || visemeFrames.Length == 0)
            {
                return;
            }

            if (time <= visemeFrames[0].time)
            {
                CopyFrame(visemeFrames[0], visemeBuffer, out jawOpen, out laughter, out energy);
                return;
            }

            for (var index = 0; index < visemeFrames.Length - 1; index += 1)
            {
                var from = visemeFrames[index];
                var to = visemeFrames[index + 1];
                if (time > to.time)
                {
                    continue;
                }

                var duration = Mathf.Max(0.0001f, to.time - from.time);
                var blend = Mathf.Clamp01((time - from.time) / duration);
                LerpFrames(from, to, blend, visemeBuffer, out jawOpen, out laughter, out energy);
                return;
            }

            CopyFrame(visemeFrames[visemeFrames.Length - 1], visemeBuffer, out jawOpen, out laughter, out energy);
        }

        private static void CopyFrame(VisemeFrame frame, float[] visemeBuffer, out float jawOpen, out float laughter, out float energy)
        {
            CopyWeights(frame.weights, visemeBuffer);
            jawOpen = frame.jawOpen;
            laughter = frame.laughter;
            energy = frame.energy;
        }

        private static void LerpFrames(
            VisemeFrame from,
            VisemeFrame to,
            float blend,
            float[] visemeBuffer,
            out float jawOpen,
            out float laughter,
            out float energy)
        {
            for (var index = 0; index < ExpectedVisemeCount; index += 1)
            {
                var fromValue = from.weights != null && index < from.weights.Length ? from.weights[index] : 0f;
                var toValue = to.weights != null && index < to.weights.Length ? to.weights[index] : 0f;
                visemeBuffer[index] = Mathf.Lerp(fromValue, toValue, blend);
            }

            jawOpen = Mathf.Lerp(from.jawOpen, to.jawOpen, blend);
            laughter = Mathf.Lerp(from.laughter, to.laughter, blend);
            energy = Mathf.Lerp(from.energy, to.energy, blend);
        }

        private static void CopyWeights(float[] source, float[] destination)
        {
            if (source == null)
            {
                return;
            }

            var count = Mathf.Min(source.Length, ExpectedVisemeCount, destination.Length);
            Array.Copy(source, destination, count);
        }
    }

    [Serializable]
    public struct VisemeFrame
    {
        public float time;
        public float[] weights;
        public float jawOpen;
        public float laughter;
        public float energy;
    }

    [Serializable]
    public struct WordCue
    {
        public string word;
        public float startTime;
        public float endTime;
    }

    [Serializable]
    public struct GestureCue
    {
        public string poseId;
        public float startTime;
        public float weight;
    }
}
