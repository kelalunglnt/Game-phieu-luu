"""Discover candidate 3D assets without downloading entire repositories.
Run: python tools/catalog_3d.py
Review generated catalog and license before downloading any model.
"""
import json, re, urllib.request, urllib.parse
from pathlib import Path

SOURCES = ["scenario-labs/3d-collection", "nvidia/simready-assets"]
KEYWORDS = {
"01": "car sedan brick wall house rubble door sewing",
"02": "garage taxi bus jack tool ventilation",
"03": "market boat ferry pump valve pipe",
"04": "church cathedral organ gramophone archive",
"05": "factory boiler gear generator truck coal",
"06": "car tram bus speaker cinema fence",
"07": "clock gear bridge counterweight tower",
"08": "railway train switch lever luggage telegraph",
"09": "locomotive station train gate suitcase",
"characters": "human person zombie character skeleton"
}
def get(url):
    with urllib.request.urlopen(url, timeout=60) as response:
        return json.load(response), response.headers
def main():
    output = {"sources": [], "candidates": [], "errors": []}
    for source in SOURCES:
        base = "https://huggingface.co/api/datasets/" + source
        try:
            meta, _ = get(base)
            license_id = (meta.get("cardData") or {}).get("license")
            revision = meta.get("sha", "main")
            output["sources"].append({"repo":source,"license":license_id,"revision":revision})
            url = base + "/tree/" + revision + "?recursive=true&expand=false"
            while url:
                rows, headers = get(url)
                for row in rows:
                    path = row.get("path", "")
                    if not path.lower().endswith((".glb",".gltf",".usd",".usda",".usdc",".usdz",".blend",".zip")):
                        continue
                    words = set(re.findall(r"[a-z0-9]+", path.lower()))
                    chapters = [k for k,v in KEYWORDS.items() if words.intersection(v.split())]
                    if chapters:
                        output["candidates"].append({"repo":source,"revision":revision,"path":path,"bytes":row.get("size"),"chapters":chapters,"dataset_license":license_id,"approved":False})
                link = headers.get("Link", "")
                match = re.search(r'<([^>]+)>;\s*rel="next"', link)
                url = urllib.parse.urljoin(base,match.group(1)) if match else None
        except Exception as exc:
            output["errors"].append({"repo":source,"error":str(exc)})
    dest=Path("art3d_catalog.json")
    dest.write_text(json.dumps(output, indent=2, ensure_ascii=False),encoding="utf-8")
    print(f"{len(output['candidates'])} candidates; {len(output['errors'])} source errors. Review {dest}.")
    if output["errors"]:
        raise SystemExit(1)
if __name__ == "__main__":
    main()
