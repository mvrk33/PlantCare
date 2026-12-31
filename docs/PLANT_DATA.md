# Plant data

An addition to the requested documents, because plant data turned out to be the largest non-technical risk.

**No openly licensed, good-quality database of houseplant care was found.** Names are free. Care advice has to be written by us, with a source for each fact.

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

| Case | What the app does |
|---|---|
| Species has no care record | Uses its genus or plant type, marked "estimated" |
| Nothing fits | Asks one question: "How dry should the soil get?" |
| A fact is missing | "Not known". Never guessed |
| **Toxicity is unknown** | **"Not known, keep away from children and pets". Never "safe"** |

Wrong toxicity data is the most harmful mistake possible here. It needs two sources and carries the text "Not medical advice".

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

`tool/species/` holds the sources as readable text files. A script checks them and writes the SQLite file. CI refuses a record without a source, with a licence that is not on the list, or with a value out of range. Corrections arrive through a GitHub form.
