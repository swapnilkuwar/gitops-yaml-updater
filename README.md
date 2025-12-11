# GitOps Update Tag Action

A public GitHub Action that:

✔ Clones a GitOps repo  
✔ Updates any YAML key (tag, image.tag, chart.version, etc.)  
✔ Commits + pushes changes  
✔ Works with public/private repos  
✔ Uses PAT or default `${{ github.token }}`

---

## Usage

```yaml
name: Update GitOps

on:
  push:

jobs:
  update:
    runs-on: ubuntu-latest
    steps:
      - name: Update image tag
        uses: swapnilkuwar/gitops-yaml-updater-action@v1
        with:
          repo: "swapnilkuwar/argocd-app"
          branch: "main" # optional
          file: "charts/app/values.yaml"
          key: "image.tag" # optional, image.tag will be default value.
          value: "build-${{ github.run_number }}"
          token: ${{ secrets.GHCR_PAT }} # optional, if its in the same org then no need to pass
```
