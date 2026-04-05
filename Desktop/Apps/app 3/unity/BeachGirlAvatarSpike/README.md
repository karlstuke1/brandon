# Beach Girl Avatar Spike

This folder holds the Unity-side spike code for embedding a Beach Girl scene into the iOS app's call experience.

Current spike target:
- Scene: `Assets/IdaFaber/Maps/BeachGirls.unity`
- Prefab slot: `Assets/IdaFaber/Prefabs/Girl/SK_BeachGirl_04 Variant.prefab`

Notes:
- Unity `2022.3.62f3` with iOS support is installed locally, and the package is extracted into this project.
- Unity Hub must be signed in and license-activated on this machine before editor import/export can complete.
- `SK_BeachGirl_04` currently maps to `MAT_HAIR_STRAIGHT_06`, which is the red/copper hair candidate from material metadata.
- The bootstrap step now deactivates other `SK_BeachGirl_*` roots and moves the preferred avatar to origin for deterministic camera framing.

## What is already wired up

- Native iOS bridge: `app/app/UnityAvatarBridge.swift`
- Call-screen seam: `app/app/CallAvatarSceneView.swift`
- Unity receiver: `Assets/Codex/Scripts/AvatarBridgeReceiver.cs`
- Unity state driver: `Assets/Codex/Scripts/BeachGirlAvatarDirector.cs`
- Unity editor bootstrap: `Assets/Codex/Editor/BeachGirlSpikeBootstrap.cs`

## Import flow once Unity is available

1. Open Unity Hub and sign in, then ensure the Unity license is active.
2. Create or open a Unity project rooted at `unity/BeachGirlAvatarSpike`.
3. Extract the cached package into that project:

```bash
python3 tools/unity/extract_unitypackage.py \
  "$HOME/Library/Unity/Asset Store-5.x/Ida Faber/3D ModelsCharactersHumanoidsHumans/Beach Girls.unitypackage" \
  unity/BeachGirlAvatarSpike
```

4. Open Unity and let it import/rewrite the extracted assets.
5. In Unity, run `Codex > Beach Girl Spike > Prepare Provided Scene`.
6. Verify the chosen prefab visually in-scene and adjust `BeachGirlSpikeDefaults` if needed.
7. Export Unity for iOS as a library and link `UnityFramework` into the Xcode app.

## One-command batch export

After Unity Hub sign-in/license activation:

```bash
tools/unity/export_beachgirl_ios.sh
```

Optional environment overrides:
- `UNITY_EDITOR_PATH`
- `UNITY_IOS_EXPORT_PATH`
- `UNITY_BUILD_LOG_PATH`

## Native payload contract

The iOS app sends two messages to a Unity `GameObject` named `AvatarBridge`:

- `LoadExperience(json)`
- `ApplyNativeState(json)`

The state payload includes:
- scene name
- preferred prefab name
- conversation phase
- speaking level
- call-active flag
- user transcript
- agent transcript
- error message
