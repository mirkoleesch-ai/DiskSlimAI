# How Ollama stores models on your Mac (and a 50-line script to check for orphaned blobs)


If you pull, swap and delete local models often, you eventually wonder where your SSD went. `~/.ollama/models` is the first place I look. Here is how that folder is laid out, what I measured on my machine, and a read-only script so you can check yours.

## The layout

```
~/.ollama/models/
  manifests/registry.ollama.ai/library/<model>/<tag>   <- small JSON per model tag
  blobs/sha256-<hash>                                  <- the actual data
```

- A **manifest** is a JSON file per model tag. It lists a `config` digest and a list of `layers`, each with a `sha256:...` digest.
- A **blob** is one file per digest. The big one is the model weights (the GGUF layer). Other blobs hold the template, license, parameters and so on.
- Blobs are shared: two tags that use the same base layer point at the same blob. That is why you cannot just delete big files by hand.

So a blob is only safe to remove if **no manifest references its digest**. Anything else is "orphaned".

## What I measured on my Mac

| | |
|---|---|
| Models installed | 1 (`qwen3.5:4b`) |
| Files in `blobs/` | 734 |
| Total size | 3.97 GB |
| Referenced by a manifest | 3.97 GB |
| **Orphaned** | **0.00 GB** |
| Leftover `-partial` files | 0.00 GB |

So on my machine there is nothing to reclaim. That is the honest result, and it is also the point of the exercise: you should know your number before trusting any cleaner, including mine.

## Check yours (read-only)

The script is also in this repo: [](../tools/ollama_orphans.py) (MIT, applies to that file only).

The script walks every manifest, collects the referenced digests, then sums the blobs that nobody references. **It deletes nothing.**

```python
#!/usr/bin/env python3
import json, os, sys

root = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/.ollama/models")
manifests, blobs = os.path.join(root, "manifests"), os.path.join(root, "blobs")

referenced, models = set(), []
for d, _, files in os.walk(manifests):
    for name in files:
        try:
            m = json.load(open(os.path.join(d, name)))
        except Exception:
            continue
        parts = os.path.relpath(os.path.join(d, name), manifests).split(os.sep)
        models.append(parts[-2] + ":" + parts[-1])
        referenced.add(m["config"]["digest"].replace(":", "-"))
        referenced |= {l["digest"].replace(":", "-") for l in m.get("layers", [])}

total = orphan = partial = 0
for b in os.listdir(blobs):
    size = os.path.getsize(os.path.join(blobs, b))
    total += size
    if "-partial" in b:
        partial += size
    elif b not in referenced:
        orphan += size

gb = lambda x: "%.2f GB" % (x / 1e9)
print("models:", ", ".join(models) or "-")
print("blobs total:", gb(total), "| orphaned:", gb(orphan), "| partial:", gb(partial))
```

Run it with `python3 ollama_orphans.py`. If the orphaned number is not zero, **move those files to the Trash instead of `rm`-ing them**, and run `ollama list` afterwards to confirm your models still load.

## Why I care

I build a small native Mac app (DiskSlim AI) that does this check, plus Xcode DerivedData and browser caches, and moves things to the Trash only. Writing the script above made me realise two things:

1. The check is easy. The hard part is being **conservative**: never touch a blob that any manifest still references.
2. Many people probably have a number of exactly zero, and that is fine.

## Help me get real data

If you run the script, I would love to see your numbers: how many models, total size, orphaned size, and which Ollama version. Reply here or open an issue at https://github.com/mirkoleesch-ai/DiskSlimAI. I will publish the aggregate (no names, no paths).

*Community results: to be added.*
