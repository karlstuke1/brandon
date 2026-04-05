using UnityEngine;

namespace Codex.BeachGirlSpike
{
    [CreateAssetMenu(menuName = "Codex/Face Speech Profile", fileName = "FaceSpeechProfile")]
    public sealed class FaceSpeechProfile : ScriptableObject
    {
        [Header("Renderer Gains")]
        public float headSpeechGain = 1f;
        public float lashesSpeechGain = 0.85f;
        public float teethSpeechGain = 0.3f;

        [Header("Articulation Limits")]
        public float jawOpenMax = 0.52f;
        public float mouthLowerDownMax = 0.26f;
        public float mouthUpperUpMax = 0.18f;
        public float mouthFunnelMax = 0.32f;
        public float mouthPuckerMax = 0.34f;

        [Header("Closure Floors")]
        public float mouthCloseFloor = 0.18f;
        public float mouthRollUpperFloor = 0.1f;
        public float mouthRollLowerFloor = 0.08f;
        public float mouthPressFloor = 0.08f;

        [Header("Coarticulation")]
        public float lookAheadMs = 32f;
        public float jawAttackMs = 55f;
        public float jawReleaseMs = 85f;
        public float mouthCloseAttackMs = 35f;
        public float mouthCloseReleaseMs = 70f;
        public float roundAttackMs = 60f;
        public float roundReleaseMs = 90f;
        public float spreadAttackMs = 45f;
        public float spreadReleaseMs = 75f;

        [Header("Fallback Speech")]
        public Vector2 fallbackOpenRange = new Vector2(0.18f, 0.42f);
        public Vector2 fallbackRoundRange = new Vector2(0.05f, 0.16f);
        public Vector2 fallbackSpreadRange = new Vector2(0.08f, 0.22f);

        public static FaceSpeechProfile CreateDefault()
        {
            return CreateInstance<FaceSpeechProfile>();
        }
    }
}
