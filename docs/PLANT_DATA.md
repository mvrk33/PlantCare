# Plant data

The catalogue and photos ship in the APK so search and care work offline from first launch. In 0.7.2 the 179 WebP photos were resized and recompressed (448 px target long edge, quality 72, keeping the smaller file). Use original sources rather than repeatedly recompressing these copies for future changes.

An addition to the requested documents, because plant data turned out to be the largest non-technical risk.

**No openly licensed, good-quality database of houseplant care was found.** Names are free. Care advice has to be written by us, with a source for each fact.

## The first 181 plants

`assets/species/plants.json` came with 0.5.0. Language models collected facts with their sources. Then each was checked:

| Check | Result |
|---|---|
| Does the source open, and is it about this plant? | Pages that did not open or were about another plant were dropped. Kew's own pages refuse automatic visits, so they were not opened |
| Is the scientific name accepted? | 167, by the World Checklist of Vascular Plants (Kew, June 2026) |
| Were sentences copied? | No nine words in a row are the same as on a source |
| Local names | On a source page or in Wikidata. 78 are not, and are marked `unchecked`. 49 plants have no local names yet |
| Is "harmless" proven? | Only said when two sources say so. Otherwise it is "unknown" |
| Photos | From Wikimedia Commons, under a free licence. Each was looked at, and its page and photographer are in the file. They show the kind of plant, so the app marks them as an example |
| Water with much salt | 72 plants have a source, mostly the FAO and universities. Tolerance of salty *wind* does not count. When sources disagree, the careful one does. Limits in mg/l (450, 1000, 2000) are our reading of FAO paper 29 |
| Dryness class | Our reading of what the sources say about water |

**No plant expert has checked them yet**, and the app says so on every page. `isReviewed` turns that off for one plant.

`test/domain/species_test.dart` holds the rules, so a change that breaks one cannot be merged.

## Sources

| Source | Content | Licence | Decision |
|---|---|---|---|
| [World Flora Online](https://zenodo.org/records/20782718) | Accepted names, synonyms | CC0 | **Bundle** |
| [Wikidata](https://www.wikidata.org/wiki/Wikidata:Licensing) | IDs, common names in Hindi, Tamil and more | CC0 | **Bundle**, names checked by a person |
| [WCVP, Kew](http://sftp.kew.org/pub/data-repositories/WCVP/) | Names, family, native range | CC BY 3.0 | **Bundle a part** |
| [Wikimedia Commons](https://commons.wikimedia.org/wiki/Commons:Reusing_content_outside_Wikimedia) | Pictures | Differs per file | Chosen files with credit |
| [Wikipedia](https://en.wikipedia.org/wiki/Wikipedia:Reusing_Wikipedia_content) | Descriptions | CC BY-SA | Link |
| [Trefle](https://trefle.io/terms) | 426,240 species, growth data for 1.5% | CC BY 4.0, plus the original source's terms | Not needed |
| [OpenPlantbook](https://open.plantbook.io/api/schema/) | Light, moisture and temperature ranges | Not found | Ask first. Useful for sensors |
| [Permapeople](https://permapeople.org/knowledgebase/api-docs.html) | Garden plants | CC BY-SA 4.0 | Separate file at most |
| [OpenFarm](https://github.com/openfarmcc/OpenFarm) | Crops | CC0, closed in April 2025 | Rescued copies perhaps, for vegetables |
| [Perenual](https://perenual.com/terms-of-service) | Care for 10,000 species | Terms forbid redistribution | **Avoid** |
| [PFAF](https://pfaf.org/user/cmspage.aspx?pageid=136) | Edible plants | Copyright, pictures non-commercial | **Avoid** |
| [ASPCA](https://www.aspca.org/about-us/legal-information) | Toxicity for pets | No copying | **Link only** |
| [iNaturalist](https://github.com/inaturalist/inaturalist-open-data) | Photos | Differs per photo | CC0 and CC BY only |

The official GBIF, POWO and USDA terms could not be opened. Read them before using anything from there.

## What we write ourselves

- **First 50 species for the MVP, 150 to 300 later.** Common houseplants, plus plants of Indian homes: tulsi, curry leaf, hibiscus, mogra, money plant, adenium.
- Facts are gathered from several university and garden society pages. Sentences and whole tables are never copied.
- Each fact has a source, a confidence (`good`, `fair`, `estimate`) and a review date.
- Every record is checked by a second person before it is marked reviewed. **Finding that person is an open task.**

| Must have for a record | Nice to have |
|---|---|
| Accepted name, common names, dryness class, light, lowest temperature, dormancy, sources | Size, growth, flowering, soil, feeding, propagation, pests, origin |

## When something is not known

Growth & seasons only displays a growth field when a catalogue source lists that field in `supports`. Months are typical seasons, not predictions for a particular garden or a harvest date. Missing months are not evidence that a plant never flowers. Personal milestones are dated `[Milestone] YYYY-MM-DD: Event` lines in the plant's notes, not changes to the species record. They follow notes through backup, export and optional sync.

| Case | What the app does |
|---|---|
| Species has no care record | Uses its genus or plant type, marked "estimated" |
| Nothing fits | Asks one question: "How dry should the soil get?" |
| A fact is missing | "Not known". Never guessed |
| **Toxicity is unknown** | **"Not known, so better keep it away". Never "safe"** |

Wrong toxicity data is the most harmful mistake possible here. One good source is enough for a warning. "Not known to be poisonous" needs two. Every page carries the text "This is no medical advice".

## Two layers in the profile

**About this species** is general, with sources, and cannot be edited. **Your plant** shows its room, pot, learned rhythm and history. They are never mixed in one sentence without saying which is which.

## Weather data

| Service | Terms | Decision |
|---|---|---|
| [Open-Meteo](https://open-meteo.com/en/terms) | No key. Free without ads or subscriptions, up to 10,000 calls a day. Donations are allowed. [Credit with a link](https://open-meteo.com/en/licence) | **Use.** Has ET0, rain, humidity |
| [MET Norway](https://api.met.no/doc/TermsOfService) | No key, identification required, apps should use a relay | Fallback |
| [OpenWeather](https://openweathermap.org/price) | Needs a key | No |
| [IMD](https://api.imd.gov.in/public/api_reference.html) | Public terms not found | No |

The limit may apply to the whole app, not each phone. **Write to Open-Meteo before release.** Adding ads or a subscription later would end free use. Coordinates are rounded to about 10 km, with one request a day at most. The soil values describe fields, not pots, and are not used.

## Building the file

With 181 plants, one readable JSON file is enough, and a database of its own is not needed. CI refuses a plant without sources, with a value that the app does not know, with a name in the wrong script, or called harmless without two sources. Corrections arrive through a GitHub form.
