# Third-party components

Code written by others and bundled (vendored) in this repository. Each component keeps its own
license; the license file or header named here is the authority. Versions and licenses are read
from the files themselves; "not stated" means the bundled file does not say it.

| Component | Version | License | Path |
|---|---|---|---|
| geoip-csv-to-dat (Kalle Olavi Niemitalo, Patrick Matthäi, Andrew Moise) | not stated | ISC (file header) | `setup/src/geoip-csv-to-dat.cpp` |

Tlania has made no modification to the converter (git history shows no Tlania commit touching it).

The GeoIP C library (geoip-api-c, MaxMind, LGPL-2.1-or-later) is no longer bundled: the
converter links the system libGeoIP (Debian `libgeoip-dev`).

## Cross-check

Every `LICENSE*` and `COPYING*` file of the repository, except the root `LICENSE`, maps to an
entry above: there is none; the converter's license is its file header.
