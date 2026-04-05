using System;
using System.Collections.Generic;
using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public static class CharacterUtteranceBuilder
    {
        private sealed class TimedToken
        {
            public string value;
            public int startMs;
            public int endMs;
        }

        private const int VisemePP = 1;
        private const int VisemeFF = 2;
        private const int VisemeTH = 3;
        private const int VisemeDD = 4;
        private const int VisemeKK = 5;
        private const int VisemeCH = 6;
        private const int VisemeSS = 7;
        private const int VisemeNN = 8;
        private const int VisemeRR = 9;
        private const int VisemeAA = 10;
        private const int VisemeE = 11;
        private const int VisemeIH = 12;
        private const int VisemeOH = 13;
        private const int VisemeOU = 14;

        public static CharacterUtterance Build(NativeSpeechUtterance payload)
        {
            if (payload == null)
            {
                return null;
            }

            var tokens = BuildTokens(payload);
            if (tokens.Count == 0)
            {
                return null;
            }

            var frames = new List<VisemeFrame>
            {
                new VisemeFrame
                {
                    time = 0f,
                    weights = new float[CharacterUtterance.ExpectedVisemeCount],
                    jawOpen = 0f,
                    laughter = 0f,
                    energy = Mathf.Clamp01(payload.averageEnergy * 0.35f)
                }
            };

            var wordCues = new List<WordCue>();
            var wordBuilder = new System.Text.StringBuilder();
            var wordStartMs = -1;

            foreach (var token in tokens)
            {
                var weights = new float[CharacterUtterance.ExpectedVisemeCount];
                ApplyToken(token.value, weights, out var jawOpen, out var laughter);

                frames.Add(new VisemeFrame
                {
                    time = token.startMs / 1000f,
                    weights = weights,
                    jawOpen = jawOpen,
                    laughter = laughter,
                    energy = EstimateEnergy(payload.averageEnergy, weights, jawOpen)
                });

                if (string.IsNullOrWhiteSpace(token.value) || IsWordBoundary(token.value))
                {
                    FlushWordCue(wordCues, wordBuilder, ref wordStartMs, token.startMs / 1000f);
                }
                else
                {
                    if (wordStartMs < 0)
                    {
                        wordStartMs = token.startMs;
                    }

                    wordBuilder.Append(token.value);
                }
            }

            if (wordStartMs >= 0)
            {
                var endTime = tokens[tokens.Count - 1].endMs / 1000f;
                FlushWordCue(wordCues, wordBuilder, ref wordStartMs, endTime);
            }

            var finalTime = tokens[tokens.Count - 1].endMs / 1000f + 0.08f;
            frames.Add(new VisemeFrame
            {
                time = finalTime,
                weights = new float[CharacterUtterance.ExpectedVisemeCount],
                jawOpen = 0f,
                laughter = 0f,
                energy = 0f
            });

            return new CharacterUtterance
            {
                leadTimeSeconds = Mathf.Max(0f, payload.leadTimeSeconds),
                visemeFrames = frames.ToArray(),
                wordCues = wordCues.ToArray(),
                averageEnergy = Mathf.Clamp01(payload.averageEnergy),
                valence = payload.valence
            };
        }

        private static List<TimedToken> BuildTokens(NativeSpeechUtterance payload)
        {
            var tokens = new List<TimedToken>();
            if (payload.chars == null || payload.charStartTimesMs == null || payload.charDurationsMs == null)
            {
                return tokens;
            }

            var count = Mathf.Min(payload.chars.Length, Mathf.Min(payload.charStartTimesMs.Length, payload.charDurationsMs.Length));
            var index = 0;
            while (index < count)
            {
                var tokenLength = TryResolveToken(payload.chars, index, count, out var token);
                if (tokenLength <= 0)
                {
                    index += 1;
                    continue;
                }

                var startMs = payload.charStartTimesMs[index];
                var endIndex = Mathf.Min(index + tokenLength - 1, count - 1);
                var endMs = payload.charStartTimesMs[endIndex] + payload.charDurationsMs[endIndex];
                tokens.Add(new TimedToken
                {
                    value = token,
                    startMs = startMs,
                    endMs = Mathf.Max(startMs + 24, endMs)
                });
                index += tokenLength;
            }

            return tokens;
        }

        private static void FlushWordCue(
            List<WordCue> cues,
            System.Text.StringBuilder builder,
            ref int wordStartMs,
            float endTime)
        {
            if (wordStartMs < 0 || builder.Length <= 0)
            {
                builder.Clear();
                wordStartMs = -1;
                return;
            }

            cues.Add(new WordCue
            {
                word = builder.ToString(),
                startTime = wordStartMs / 1000f,
                endTime = Mathf.Max(wordStartMs / 1000f, endTime)
            });

            builder.Clear();
            wordStartMs = -1;
        }

        private static bool IsWordBoundary(string token)
        {
            return token is " " or "\n" or "\r" or "." or "," or "!" or "?" or ":" or ";" or "-";
        }

        private static float EstimateEnergy(float averageEnergy, float[] weights, float jawOpen)
        {
            var rounded = Mathf.Max(weights[VisemeOH], weights[VisemeOU]);
            var spread = Mathf.Max(weights[VisemeE], weights[VisemeIH]);
            return Mathf.Clamp01(Mathf.Max(averageEnergy, jawOpen * 0.62f + rounded * 0.18f + spread * 0.12f));
        }

        private static void ApplyToken(string token, float[] weights, out float jawOpen, out float laughter)
        {
            jawOpen = 0.08f;
            laughter = token is "h" ? 0.04f : 0f;

            switch (token)
            {
                case "a":
                    Set(weights, VisemeAA, 1f);
                    jawOpen = 0.64f;
                    break;
                case "ä":
                    Set(weights, VisemeAA, 0.44f);
                    Set(weights, VisemeE, 0.56f);
                    jawOpen = 0.52f;
                    break;
                case "e":
                    Set(weights, VisemeE, 1f);
                    jawOpen = 0.34f;
                    break;
                case "i":
                case "ie":
                    Set(weights, VisemeIH, 1f);
                    jawOpen = 0.24f;
                    break;
                case "ei":
                    Set(weights, VisemeE, 0.42f);
                    Set(weights, VisemeIH, 0.58f);
                    jawOpen = 0.42f;
                    break;
                case "o":
                    Set(weights, VisemeOH, 1f);
                    jawOpen = 0.44f;
                    break;
                case "u":
                case "ü":
                    Set(weights, VisemeOU, 1f);
                    jawOpen = 0.28f;
                    break;
                case "ö":
                    Set(weights, VisemeOH, 0.72f);
                    Set(weights, VisemeOU, 0.28f);
                    jawOpen = 0.3f;
                    break;
                case "au":
                    Set(weights, VisemeAA, 0.48f);
                    Set(weights, VisemeOU, 0.72f);
                    jawOpen = 0.58f;
                    break;
                case "eu":
                case "äu":
                    Set(weights, VisemeE, 0.36f);
                    Set(weights, VisemeOU, 0.64f);
                    jawOpen = 0.36f;
                    break;
                case "sch":
                    Set(weights, VisemeCH, 0.68f);
                    Set(weights, VisemeSS, 0.32f);
                    jawOpen = 0.16f;
                    break;
                case "ch":
                    Set(weights, VisemeCH, 1f);
                    jawOpen = 0.18f;
                    break;
                case "p":
                case "b":
                case "m":
                    Set(weights, VisemePP, 1f);
                    jawOpen = 0.05f;
                    break;
                case "f":
                case "v":
                case "w":
                    Set(weights, VisemeFF, 1f);
                    jawOpen = 0.12f;
                    break;
                case "s":
                case "z":
                case "ß":
                case "x":
                    Set(weights, VisemeSS, 1f);
                    jawOpen = 0.12f;
                    break;
                case "r":
                    Set(weights, VisemeRR, 1f);
                    jawOpen = 0.18f;
                    break;
                case "l":
                case "n":
                    Set(weights, VisemeNN, 1f);
                    jawOpen = 0.2f;
                    break;
                case "d":
                case "t":
                    Set(weights, VisemeDD, 1f);
                    jawOpen = 0.18f;
                    break;
                case "k":
                case "g":
                case "q":
                    Set(weights, VisemeKK, 1f);
                    jawOpen = 0.2f;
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
                    jawOpen = 0f;
                    break;
                default:
                    Set(weights, VisemeDD, 0.24f);
                    Set(weights, VisemeE, 0.22f);
                    jawOpen = 0.16f;
                    break;
            }
        }

        private static void Set(float[] weights, int index, float value)
        {
            if (index < 0 || index >= weights.Length)
            {
                return;
            }

            weights[index] = Mathf.Max(weights[index], Mathf.Clamp01(value));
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
    }
}
