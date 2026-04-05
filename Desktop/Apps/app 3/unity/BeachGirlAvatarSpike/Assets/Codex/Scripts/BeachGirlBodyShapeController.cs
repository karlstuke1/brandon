using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class BeachGirlBodyShapeController : MonoBehaviour
    {
        [SerializeField] private float chestShapeWeight = 0f;
        [SerializeField] private float closeUpBonus = 0f;
        [SerializeField] private float shapingSmoothing = 4f;

        private BeachGirlRigResolver rigResolver;
        private NativeAvatarAnimationFrame frame = new NativeAvatarAnimationFrame();
        private int largerChestIndex = -1;
        private int smallerChestIndex = -1;
        private float currentLargerChestWeight;
        private float currentSmallerChestWeight;

        public void Configure(BeachGirlRigResolver resolver)
        {
            rigResolver = resolver;
            largerChestIndex = resolver.ResolveBodyBlendShapeIndex("breast_bigger", "bigger");
            smallerChestIndex = resolver.ResolveBodyBlendShapeIndex("brest_smaller", "breast_smaller", "smaller");
        }

        public void ApplyAnimationFrame(NativeAvatarAnimationFrame nextFrame)
        {
            frame = nextFrame ?? new NativeAvatarAnimationFrame();
        }

        private void Update()
        {
            if (rigResolver?.PrimaryBodyRenderer == null)
            {
                return;
            }

            if (largerChestIndex < 0 && smallerChestIndex < 0)
            {
                return;
            }

            var targetLargerWeight = chestShapeWeight;
            if (string.Equals(frame.cameraPreset, "closeUp", System.StringComparison.OrdinalIgnoreCase))
            {
                targetLargerWeight += closeUpBonus;
            }

            currentLargerChestWeight = Mathf.Lerp(
                currentLargerChestWeight,
                Mathf.Clamp(targetLargerWeight, 0f, 100f),
                Time.deltaTime * shapingSmoothing
            );
            currentSmallerChestWeight = Mathf.Lerp(
                currentSmallerChestWeight,
                0f,
                Time.deltaTime * shapingSmoothing
            );

            ApplyBlendShape(largerChestIndex, currentLargerChestWeight);
            ApplyBlendShape(smallerChestIndex, currentSmallerChestWeight);
        }

        private void ApplyBlendShape(int index, float weight)
        {
            if (index < 0)
            {
                return;
            }

            rigResolver.PrimaryBodyRenderer.SetBlendShapeWeight(index, Mathf.Clamp(weight, 0f, 100f));
        }
    }
}
