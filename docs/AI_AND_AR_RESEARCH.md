# AI and AR research

Researched 31 December 2026. Nothing here has been run on a phone yet. How AR is used in the product is in [SPATIAL_INTELLIGENCE.md](SPATIAL_INTELLIGENCE.md).

## Verdicts

| Capability | Maturity | Decision |
|---|---|---|
| Species identification online | Proven | Phase 3, optional, user confirms |
| Species identification on the phone | Experimental | Test in Phase 3 |
| Diagnosis from a photo alone | Not reliable | Do not promise |
| Symptom checklist with care history | Proven method, needs good content | Phase 3 |
| Recognising one of the user's own plants | Experimental | QR label first, then top-three suggestions |
| Persistent AR | Experimental | Only if a test succeeds |
| WebXR, Unity | Ruled out | |

## Two different problems

**"What species is this?"** compares a photo with thousands of species and has the same answer for everybody. **"Which of my plants is this?"** compares it with 10 to 50 plants in one home, and two of them may be the same species. A species model cannot answer the second question.

## Species identification

| Option | Licence and cost | Facts | Decision |
|---|---|---|---|
| **Pl@ntNet API** | [500 a day free, commercial use allowed. Pro €1,000 a year](https://my.plantnet.org/pricing) | [Photos are not stored, the query history is](https://my.plantnet.org/terms_of_use) | **First choice**, with the user's own key |
| Kindwise plant.id | [€0.05 to €0.01 a call](https://www.kindwise.com/pricing) | [Advises against calling it directly from an app](https://www.kindwise.com/faq) | Paid alternative |
| **Iris** | [Code Apache-2.0, weights CC BY 4.0](https://huggingface.co/brunopaiva15/iris) | 9 MB, 1,567 species, 336 indoor. Claims 81.2% on indoor plants, measured by its author on similar data. Has no "not a plant" answer | **Best offline lead**, one author, project from September 2026 |
| PlantNet-300K ResNet18 | [Weights Apache-2.0](https://huggingface.co/litert-community/PlantNet-300K-ResNet18-LiteRT), [data CC BY 4.0](https://zenodo.org/records/4726653) | 47 MB, 1,081 species | To test the technical path |
| PlantCLEF 2024 | [CC BY 4.0](https://zenodo.org/records/10848263) | Wild plants of south-western Europe | Wrong plants |
| BioCLIP 2 | [Weights MIT, some training images non-commercial](https://huggingface.co/datasets/imageomics/TreeOfLife-200M) | 1.7 GB | Too large |
| iNaturalist, Seek | [Only small models are public](https://github.com/inaturalist/model-files) | | No |
| Google AIY plants | Licence not found | | No |

**Keys.** The code is public, so a key inside the app is public too, and everyone would share one daily limit. Start with a key the user enters. If many people want identification, a small relay is a later decision with cost and privacy duties.

## Plant health

| Test | Result |
|---|---|
| Lab photos, then photos taken elsewhere | [99.35% fell to 31.4%](https://arxiv.org/abs/1604.03169) |
| Trained on PlantVillage, tested on PlantDoc (F1) | [98.91% fell to 11.46%](https://arxiv.org/pdf/2610.04456). Training on PlantDoc itself reached 57.37% |
| GPT-4o, multiple choice | [92.5% on healthy or not, 51.6 to 65.3% on the three hardest tasks](https://arxiv.org/pdf/2602.13662v2) |
| Best of eight open models, open questions | [35.6%](https://arxiv.org/abs/2512.15977) |
| Kindwise plant.health, own figure | [Right answer among the first three in 73%](https://www.kindwise.com/plant-health) |

Most public data shows crop leaves, not houseplants. One indoor set has [787 photos of three species](https://data.mendeley.com/datasets/7wbstnfpjy/2). [IP102](https://github.com/xpwu95/IP102) (pests) is for academic use, and sources disagree on PlantVillage's licence.

Yellow leaves can mean too much water, too little, poor light or damaged roots. A photo of the leaf often cannot tell them apart. The care history often can, and only PlantCare has it.

### Design

1. The user picks what they see: which part, colour, pattern, old or new leaves, insects.
2. The app adds what it knows: last waterings, soil checks, season, recent repotting, a move to another room.
3. It shows two or three **possible causes**, each with the reason and a check to do, such as "Is the soil wet 5 cm down?"
4. It suggests the mildest useful step. It never names a pesticide dose and never changes the plan by itself.
5. "Not sure" is always possible.
6. The observation is saved with a dated photo, and the app asks after about a week whether it got better.

A cloud opinion is optional, uses the user's key, and is shown as a suggestion with its source. Confidence is shown in words, not as an exact percentage, unless it was measured on houseplants.

## Recognising an individual plant

| Model | Licence | Size | Decision |
|---|---|---|---|
| **DINOv2 ViT-S/14** | [Apache-2.0](https://github.com/facebookresearch/dinov2) | [88 MB](https://huggingface.co/facebook/dinov2-small), perhaps 22 MB compressed | First to test |
| MediaPipe Image Embedder | [Package Apache-2.0](https://pub.dev/packages/mediapipe_vision), model licence not found | Not found | Baseline |
| DINOv3 | [Own licence with duties for recipients](https://ai.meta.com/resources/models-and-libraries/dinov3-license/) | 86 MB | No |
| MobileCLIP 2 | [Weights for research only](https://github.com/apple/ml-mobileclip/blob/main/LICENSE_MODELS) | | No |

No study of whole houseplants over months was found. The nearest is a test with [306 similar statues](https://arxiv.org/pdf/2611.27490): 93.1% correct, 81.8% with a new photographer, and a setting that accepted 90% of known statues also accepted 38.3% of unknown ones. Plants also grow, get pruned and move.

So the app may **suggest three plants to tap**, ranked by picture, room and species. It must not decide alone.

**QR labels solve this today.** A printed label opens the plant offline with [`mobile_scanner`](https://pub.dev/packages/mobile_scanner). On Android its default scanner uses Google ML Kit, which F-Droid users [report is not accepted](https://forum.f-droid.org/t/ml-kit-for-qr-code-scanning/32971), so the F-Droid build needs a zxing-cpp scanner. NFC works with [`nfc_manager`](https://pub.dev/packages/nfc_manager).

## Running models in Flutter

| Package | State | Decision |
|---|---|---|
| **[flutter_litert](https://pub.dev/packages/flutter_litert)** | 4.5.0, December 2026, Apache-2.0, by Google | **Use** |
| [flutter_onnxruntime](https://pub.dev/packages/flutter_onnxruntime) | 1.10.0, MIT, iOS 16 and later | Fallback |
| [mediapipe_vision](https://pub.dev/packages/mediapipe_vision) | 0.7.0, Apache-2.0 | Simple tasks |
| [executorch_flutter](https://pub.dev/packages/executorch_flutter) | 0.9.1, community | Watch |
| [tflite_flutter](https://pub.dev/packages/tflite_flutter) | Discontinued | No |
| [ultralytics_yolo](https://pub.dev/packages/ultralytics_yolo) | AGPL-3.0 | No |

Models are downloaded on request with a checksum, never bundled in the first download.

## Experiments

Each is small, can stop an idea cheaply, and needs no app. The limits are proposals.

| Question | Test | Stop if |
|---|---|---|
| Is Pl@ntNet good enough for houseplants? | 50 of your own photos, free tier | Right species in the first three in under 80% |
| Is Iris useful offline? | Same 50 photos, 20 unknown plants or objects, on a cheap phone | Under 70%, or wrong answers look certain |
| Does a photo add to the checklist? | 30 photos with known causes: checklist, Kindwise's free credits, one general model | No clear gain over the checklist |
| Can one plant be recognised over time? | On the PC: 20 plants with look-alikes, 5 photos each, again after 4 and 8 weeks | Under 90% in the first three after 8 weeks |
| Does AR find a room again? | Google's ARCore sample, one room, 10 visits in a week, different light | Fewer than 8 of 10 within 10 seconds |

The plant recognition test takes eight weeks of waiting, so **take the first photos early**. It costs one afternoon.
