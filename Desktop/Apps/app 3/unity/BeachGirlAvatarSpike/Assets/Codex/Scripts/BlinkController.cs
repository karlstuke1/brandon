using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class BlinkController : MonoBehaviour
    {
        [SerializeField] private FaceBlendShapeDriver face;
        [SerializeField] private MicroMotionProfile profile;
        [SerializeField] private FaceMimicController mimicController;

        private float nextBlinkTime;
        private float blinkTimer;
        private int remainingBlinks;
        private FaceMimicPresetId lastPresetId = FaceMimicPresetId.None;
        private bool softBlink;

        public void Configure(
            FaceBlendShapeDriver configuredFace,
            MicroMotionProfile configuredProfile,
            FaceMimicController configuredMimicController = null)
        {
            face = configuredFace;
            profile = configuredProfile != null ? configuredProfile : MicroMotionProfile.CreateDefault();
            mimicController = configuredMimicController;
            ScheduleNextBlink();
        }

        private void OnEnable()
        {
            ScheduleNextBlink();
        }

        private void Update()
        {
            if (face == null || profile == null)
            {
                return;
            }

            var currentPreset = mimicController != null ? mimicController.CurrentPresetId : FaceMimicPresetId.None;
            if (remainingBlinks == 0 &&
                lastPresetId == FaceMimicPresetId.Thinking &&
                currentPreset != FaceMimicPresetId.Thinking &&
                currentPreset != FaceMimicPresetId.None &&
                Random.value < 0.45f)
            {
                remainingBlinks = 2;
                blinkTimer = 0f;
                nextBlinkTime = float.PositiveInfinity;
                softBlink = true;
            }

            lastPresetId = currentPreset;

            if (remainingBlinks == 0 && Time.time >= nextBlinkTime)
            {
                remainingBlinks = Random.value < profile.doubleBlinkChance ? 2 : 1;
                blinkTimer = 0f;
                nextBlinkTime = float.PositiveInfinity;
                softBlink = currentPreset == FaceMimicPresetId.WarmSpeak ||
                            currentPreset == FaceMimicPresetId.SoftSmile ||
                            currentPreset == FaceMimicPresetId.Playful ||
                            currentPreset == FaceMimicPresetId.Reassuring ||
                            currentPreset == FaceMimicPresetId.Laughing;
            }

            if (remainingBlinks == 0)
            {
                face.SetBlink(0f, 0f);
                return;
            }

            blinkTimer += Time.deltaTime;
            if (blinkTimer < 0f)
            {
                face.SetBlink(0f, 0f);
                return;
            }

            var normalized = Mathf.Clamp01(blinkTimer / Mathf.Max(0.02f, profile.blinkDuration));
            var blinkWeight = Mathf.Sin(normalized * Mathf.PI) * (softBlink ? 0.82f : 1f);
            face.SetBlink(blinkWeight, blinkWeight);

            if (normalized < 1f)
            {
                return;
            }

            remainingBlinks -= 1;
            if (remainingBlinks > 0)
            {
                blinkTimer = -profile.doubleBlinkGap;
                return;
            }

            face.SetBlink(0f, 0f);
            softBlink = false;
            ScheduleNextBlink();
        }

        private void ScheduleNextBlink()
        {
            if (profile == null)
            {
                return;
            }

            remainingBlinks = 0;
            blinkTimer = 0f;
            softBlink = false;
            nextBlinkTime = Time.time + Random.Range(profile.blinkIntervalRange.x, profile.blinkIntervalRange.y);
        }
    }
}
