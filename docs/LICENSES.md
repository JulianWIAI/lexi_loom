# Third-party licenses

This file records the licenses of third-party data and software used by the
data pipeline.  See also `docs/DATA_SOURCES.md` for source URLs and versions.

---

## Princeton WordNet 3.1

Used by: `data-pipeline/pipeline/wordnet_categories.py` (via NLTK) for
supplementary semantic category assignment during `build-base`.

WordNet is not distributed with this repository.  It is downloaded at build
time by NLTK's downloader (`python -m nltk.downloader wordnet`).  The
generated `base.db` and language packs are derived from WordNet data and
therefore carry this license obligation.

**License (WordNet 3.1 License):**

```
WordNet Release 3.1

This software and database is being provided to you, the LICENSEE, by Princeton
University under the following license. By obtaining, using and/or copying this
software and database, you agree that you have read, understood, and will comply
with these terms and conditions.:

Permission to use, copy, modify and distribute this software and database and
its documentation for any purpose and without fee or royalty is hereby granted,
provided that you agree to comply with the following copyright notice and
statements, including the disclaimer, and that the same appear on ALL copies of
the software, database and documentation, including modifications that you make
for internal use or for distribution.

WordNet 3.1 Copyright 2011 by Princeton University. All rights reserved.

THIS SOFTWARE AND DATABASE IS PROVIDED "AS IS" AND PRINCETON UNIVERSITY MAKES NO
REPRESENTATIONS OR WARRANTIES, EXPRESS OR IMPLIED. BY WAY OF EXAMPLE, BUT NOT
LIMITATION, PRINCETON UNIVERSITY MAKES NO REPRESENTATIONS OR WARRANTIES OF
MERCHANT- ABILITY OR FITNESS FOR ANY PARTICULAR PURPOSE OR THAT THE USE OF THE
LICENSED SOFTWARE, DATABASE OR DOCUMENTATION WILL NOT INFRINGE ANY THIRD PARTY
PATENTS, COPYRIGHTS, TRADEMARKS OR OTHER RIGHTS.

The name of Princeton University or Princeton may not be used in advertising or
publicity pertaining to distribution of the software and/or database. Title to
copyright in this software, database and any associated documentation shall at
all times remain with Princeton University and LICENSEE agrees to preserve same.
```

**Attribution requirement:** The About page of the app must include the text:
"Portions of this software use WordNet 3.1, Copyright 2011 by Princeton
University. All rights reserved. See <https://wordnet.princeton.edu/>."

---

## NLTK (Natural Language Toolkit)

Used by: `data-pipeline/pipeline/wordnet_categories.py` to access WordNet.

NLTK is a build-time tool only; it is not bundled with the app or the
generated database files.  No attribution is required in the app itself.

License: Apache License 2.0  
Homepage: <https://www.nltk.org/>
