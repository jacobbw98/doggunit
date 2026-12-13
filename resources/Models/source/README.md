# Editing scenery and the dolphin saddle

These assets were built with [Sculta](https://github.com/wrong-nebula/sculta/tree/74e1f9d) 0.4.6. From the project root, use a native Sculta CLI or the repository's Node CLI for the standalone models.

```sh
sculta eval --strict --scene --out resources/Models/well.glb resources/Models/source/well.sculta
sculta eval --strict --scene --out assets/enemies/dog_saddle.glb assets/enemies/dolphins/source/dog_saddle.sculta
```

The well uses twelve separate blocks in each course over a shared mortar lining. Sculta's assembly lint reports the separate bricks and their overlap with the lining. Both are intentional. The unused original at the project root is retained for reference.

The house repair takes the original house as input. Run the native CLI in a scratch directory containing the original `house2.2.glb` from commit `445c48a` and a copy of `house2.2.sculta`. For WASM, pass that input using `session.insertAsset("house2.2.glb", bytes)` before evaluating the script and exporting the entire scene.

```sh
sculta eval --strict --scene --out repaired.glb house2.2.sculta
```

Replace the runtime house with the repaired GLB. Import the project in Godot 4.5.1 and run the world generation and enemy visual regressions. Keep animated GLBs in their original hierarchy because Sculta mesh exports omit animation channels.
