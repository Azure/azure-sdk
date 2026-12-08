# Update package branding

You fill placeholder `DisplayName` and `ServiceName` values in the Azure SDK package CSVs under
`_data/releases/latest/`. Work from the repository root.

## Input

`$WORKLIST_PATH` (a JSON file) lists every row that still needs branding. A row qualifies when its
`Notes` column is `Needs Review` and its `DisplayName` or `ServiceName` is a placeholder (`unknown`,
`Unknown Display Name`, or `Unknown Service`). `eng/scripts/Update-Package-Branding.ps1` has already
copied `ServiceName` from `RepoPath` peers where they agreed on one value.

Each item has `Language`, `CsvFile`, `Repository`, `Package`, `GroupId`, `RepoPath`,
`NeedsDisplayName`, `NeedsServiceName`, `PeerServiceNames`, and `PeerDisplayNames`.

| CSV file | Source repository (main branch) | Source location |
|---|---|---|
| `android-packages.csv` | `Azure/azure-sdk-for-android` | `sdk/<RepoPath>/<Package>` |
| `c-packages.csv` | `Azure/azure-sdk-for-c` | `sdk/<RepoPath>` |
| `cpp-packages.csv` | `Azure/azure-sdk-for-cpp` | `sdk/<RepoPath>/<Package>` |
| `dotnet-packages.csv` | `Azure/azure-sdk-for-net` | `sdk/<RepoPath>/<Package>` |
| `go-packages.csv` | `Azure/azure-sdk-for-go` | `sdk/<RepoPath>` |
| `ios-packages.csv` | `Azure/azure-sdk-for-ios` | `sdk/<RepoPath>/<Package>` |
| `java-packages.csv` | `Azure/azure-sdk-for-java` | `sdk/<RepoPath>/<Package>` |
| `js-packages.csv` | `Azure/azure-sdk-for-js` | `sdk/<RepoPath>/<Package without @scope/>` |
| `python-packages.csv` | `Azure/azure-sdk-for-python` | `sdk/<RepoPath>/<Package>` |
| `rust-packages.csv` | `Azure/azure-sdk-for-rust` | `sdk/<RepoPath>/<Package>` |

If `RepoPath` is a full URL, use the `sdk/...` path inside it. If it is `NA`, find the package in the
repository, for example with `gh search code --repo <Repository> --filename <manifest> "<Package>"`
(manifests: `pyproject.toml`/`setup.py`, `package.json`, `pom.xml`, `*.csproj`, `go.mod`, `Cargo.toml`),
or by listing `sdk/` with `gh api repos/<Repository>/contents/sdk`.

## ServiceName

1. Use `PeerServiceNames` when present.
2. Otherwise, take the service directory (`sdk/<service>/...`) you found and look in the same CSV for
   other packages whose `RepoPath` is that directory (or a URL under it). Copy their `ServiceName`.
3. Otherwise, check the other `*-packages.csv` files for the same service and reuse its `ServiceName`.
4. Otherwise, derive it from the README title and the Azure product name (see Fallback).

## DisplayName

1. Read the package `README.md` on `main`:
   `gh api repos/<Repository>/contents/<source location>/README.md -H "Accept: application/vnd.github.raw"`.
2. Take the product name from the first heading, dropping words like "Azure", "client library for",
   "SDK", and the language name.
3. Match the format of other `DisplayName` values in the same CSV. Management-plane packages
   (`azure-mgmt-*`, `azure-resourcemanager-*`, `@azure/arm-*`, `sdk/resourcemanager/*`) use
   `Resource Management - <Service>`, for example `Resource Management - Container Registry`.
   Compare with `PeerDisplayNames` and with same-service rows in other CSVs so names stay consistent
   across languages.

## Fallback

If the repository does not give a clear answer, search [Azure updates](https://azure.microsoft.com/en-us/updates/)
and Microsoft Learn for the official product name. Only use a name you can attribute to a source.

## Output

Do not edit the CSV files. Write `$PROPOSALS_PATH` as a JSON array with one object per package you
could resolve:

```json
[
  {
    "Language": "python",
    "Package": "azure-mgmt-example",
    "GroupId": "",
    "DisplayName": "Resource Management - Example",
    "ServiceName": "Example",
    "Source": "README.md title at sdk/example/azure-mgmt-example on main"
  }
]
```

- Copy `Language`, `Package`, and `GroupId` exactly from the worklist.
- Include only fields that were placeholders. Omit a field, or the whole package, when you cannot
  find a confident value. Never propose a value containing "unknown".
- `Source` briefly records where each value came from for the reviewer.

Finish by printing a Markdown table of `Package`, `DisplayName`, `ServiceName`, and `Source`, plus a
list of packages you could not resolve and why.
