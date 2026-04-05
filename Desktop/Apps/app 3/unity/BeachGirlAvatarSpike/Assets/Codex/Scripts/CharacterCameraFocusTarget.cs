using UnityEngine;

namespace Codex.BeachGirlSpike
{
    public sealed class CharacterCameraFocusTarget : MonoBehaviour
    {
        [SerializeField] private Transform rootTransform;
        [SerializeField] private Transform chestTransform;
        [SerializeField] private Transform headTransform;
        [SerializeField] private Vector3 baseLocalPosition;
        [SerializeField] private float horizontalFollowWeight = 0.28f;
        [SerializeField] private float verticalFollowWeight = 0.72f;
        [SerializeField] private float depthFollowWeight = 0.1f;
        [SerializeField] private float maxDepthOffset = 0.08f;
        [SerializeField] private float smoothing = 10f;

        public void Configure(
            Transform configuredRoot,
            Transform configuredChest,
            Transform configuredHead,
            Vector3 initialWorldPosition)
        {
            rootTransform = configuredRoot;
            chestTransform = configuredChest;
            headTransform = configuredHead;

            if (rootTransform != null)
            {
                baseLocalPosition = rootTransform.InverseTransformPoint(initialWorldPosition);
                transform.position = rootTransform.TransformPoint(baseLocalPosition);
            }
            else
            {
                baseLocalPosition = initialWorldPosition;
                transform.position = initialWorldPosition;
            }
        }

        private void LateUpdate()
        {
            if (rootTransform == null)
            {
                return;
            }

            var desiredLocalPosition = baseLocalPosition;
            var chestLocalPosition = chestTransform != null
                ? rootTransform.InverseTransformPoint(chestTransform.position)
                : baseLocalPosition;
            var headLocalPosition = headTransform != null
                ? rootTransform.InverseTransformPoint(headTransform.position + new Vector3(0f, -0.1f, 0f))
                : chestLocalPosition;

            desiredLocalPosition.x = Mathf.Lerp(baseLocalPosition.x, headLocalPosition.x, horizontalFollowWeight);
            desiredLocalPosition.y = Mathf.Lerp(
                baseLocalPosition.y,
                Mathf.Lerp(chestLocalPosition.y, headLocalPosition.y, 0.65f),
                verticalFollowWeight);

            var trackedDepth = Mathf.Lerp(chestLocalPosition.z, headLocalPosition.z, 0.2f);
            desiredLocalPosition.z = baseLocalPosition.z + Mathf.Clamp(
                (trackedDepth - baseLocalPosition.z) * depthFollowWeight,
                -maxDepthOffset,
                maxDepthOffset);

            var desiredWorldPosition = rootTransform.TransformPoint(desiredLocalPosition);
            var blend = 1f - Mathf.Exp(-Mathf.Max(0.01f, smoothing) * Time.deltaTime);
            transform.position = Vector3.Lerp(transform.position, desiredWorldPosition, blend);
        }
    }
}
